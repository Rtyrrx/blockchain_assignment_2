pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/TokenA.sol";
import "../src/TokenB.sol";
import "../src/AMM.sol";
import "../src/LPToken.sol";

contract AMMTest is Test {
    TokenA internal tokenA;
    TokenB internal tokenB;
    AMM internal amm;
    LPToken internal lpToken;

    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");
    address internal carol = makeAddr("carol");

    function setUp() public {
        tokenA = new TokenA();
        tokenB = new TokenB();
        amm = new AMM(address(tokenA), address(tokenB));
        lpToken = amm.lpToken();

        tokenA.mint(alice, 10_000 ether);
        tokenB.mint(alice, 10_000 ether);
        tokenA.mint(bob, 10_000 ether);
        tokenB.mint(bob, 10_000 ether);
        tokenA.mint(carol, 10_000 ether);
        tokenB.mint(carol, 10_000 ether);

        vm.prank(alice);
        tokenA.approve(address(amm), type(uint256).max);
        vm.prank(alice);
        tokenB.approve(address(amm), type(uint256).max);
        vm.prank(bob);
        tokenA.approve(address(amm), type(uint256).max);
        vm.prank(bob);
        tokenB.approve(address(amm), type(uint256).max);
        vm.prank(carol);
        tokenA.approve(address(amm), type(uint256).max);
        vm.prank(carol);
        tokenB.approve(address(amm), type(uint256).max);
    }

    function testFirstLiquidityAddition() public {
        vm.prank(alice);
        uint256 lpMinted = amm.addLiquidity(100 ether, 400 ether, 200 ether);

        assertEq(lpMinted, 200 ether);
        assertEq(lpToken.balanceOf(alice), 200 ether);
        assertEq(tokenA.balanceOf(address(amm)), 100 ether);
        assertEq(tokenB.balanceOf(address(amm)), 400 ether);
    }

    function testFirstLiquidityZeroAmountReverts() public {
        vm.prank(alice);
        vm.expectRevert(bytes("zero amount"));
        amm.addLiquidity(0, 100 ether, 0);
    }

    function testLaterLiquidityMustBeProportional() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        vm.prank(bob);
        vm.expectRevert(bytes("invalid ratio"));
        amm.addLiquidity(200 ether, 100 ether, 0);
    }

    function testLaterProportionalLiquidityMintsExpectedLP() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        vm.prank(bob);
        uint256 lpMinted = amm.addLiquidity(500 ether, 500 ether, 500 ether);

        assertEq(lpMinted, 500 ether);
        assertEq(lpToken.balanceOf(bob), 500 ether);
        assertEq(lpToken.totalSupply(), 1_500 ether);
    }

    function testAddLiquiditySlippageReverts() public {
        vm.prank(alice);
        vm.expectRevert(bytes("slippage"));
        amm.addLiquidity(100 ether, 100 ether, 101 ether);
    }

    function testPartialRemoveLiquidity() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);
        _approveLp(alice);

        vm.prank(alice);
        (uint256 amountA, uint256 amountB) = amm.removeLiquidity(400 ether, 400 ether, 400 ether);

        assertEq(amountA, 400 ether);
        assertEq(amountB, 400 ether);
        assertEq(lpToken.balanceOf(alice), 600 ether);
    }

    function testFullRemoveLiquidity() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);
        _approveLp(alice);

        vm.prank(alice);
        (uint256 amountA, uint256 amountB) = amm.removeLiquidity(1_000 ether, 1_000 ether, 1_000 ether);

        assertEq(amountA, 1_000 ether);
        assertEq(amountB, 1_000 ether);
        assertEq(lpToken.totalSupply(), 0);
        assertEq(tokenA.balanceOf(address(amm)), 0);
        assertEq(tokenB.balanceOf(address(amm)), 0);
    }

    function testRemoveLiquiditySlippageReverts() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);
        _approveLp(alice);

        vm.prank(alice);
        vm.expectRevert(bytes("slippage"));
        amm.removeLiquidity(500 ether, 600 ether, 500 ether);
    }

    function testSwapTokenAForTokenB() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        uint256 quoted = amm.getAmountOut(100 ether, 1_000 ether, 1_000 ether);

        vm.prank(bob);
        uint256 amountOut = amm.swap(address(tokenA), 100 ether, quoted);

        assertEq(amountOut, quoted);
        assertEq(tokenB.balanceOf(bob), 10_000 ether + quoted);
        assertEq(tokenA.balanceOf(address(amm)), 1_100 ether);
        assertEq(tokenB.balanceOf(address(amm)), 1_000 ether - quoted);
    }

    function testSwapTokenBForTokenA() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        uint256 quoted = amm.getAmountOut(50 ether, 1_000 ether, 1_000 ether);

        vm.prank(bob);
        uint256 amountOut = amm.swap(address(tokenB), 50 ether, quoted);

        assertEq(amountOut, quoted);
        assertEq(tokenA.balanceOf(bob), 10_000 ether + quoted);
    }

    function testGetAmountOutMatchesSwap() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        uint256 quoted = amm.getAmountOut(25 ether, 1_000 ether, 1_000 ether);

        vm.prank(carol);
        uint256 amountOut = amm.swap(address(tokenA), 25 ether, 0);

        assertEq(amountOut, quoted);
    }

    function testSwapSlippageProtectionReverts() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);
        uint256 quoted = amm.getAmountOut(100 ether, 1_000 ether, 1_000 ether);

        vm.prank(bob);
        vm.expectRevert(bytes("slippage"));
        amm.swap(address(tokenA), 100 ether, quoted + 1);
    }

    function testSwapWithZeroAmountReverts() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        vm.prank(bob);
        vm.expectRevert(bytes("zero amount"));
        amm.swap(address(tokenA), 0, 0);
    }

    function testSwapWithInvalidTokenReverts() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        vm.prank(bob);
        vm.expectRevert(bytes("invalid token"));
        amm.swap(address(0x1234), 1 ether, 0);
    }

    function testLargeSwapHasHigherPriceImpact() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        uint256 smallSwapOut = amm.getAmountOut(10 ether, 1_000 ether, 1_000 ether);
        uint256 largeSwapOut = amm.getAmountOut(500 ether, 1_000 ether, 1_000 ether);

        uint256 smallPerToken = (smallSwapOut * 1e18) / 10 ether;
        uint256 largePerToken = (largeSwapOut * 1e18) / 500 ether;

        assertLt(largePerToken, smallPerToken);
    }

    function testKDoesNotDecreaseAfterSwap() public {
        _addAliceLiquidity(1_000 ether, 1_000 ether);

        uint256 initialK = tokenA.balanceOf(address(amm)) * tokenB.balanceOf(address(amm));

        vm.prank(bob);
        amm.swap(address(tokenA), 100 ether, 0);

        uint256 finalK = tokenA.balanceOf(address(amm)) * tokenB.balanceOf(address(amm));

        assertGe(finalK, initialK);
    }

    function testFuzzSwapAmountOut(uint256 amountIn) public {
        _addAliceLiquidity(5_000 ether, 5_000 ether);

        amountIn = bound(amountIn, 1 ether, 500 ether);

        uint256 reserveABefore = tokenA.balanceOf(address(amm));
        uint256 reserveBBefore = tokenB.balanceOf(address(amm));
        uint256 initialK = reserveABefore * reserveBBefore;
        uint256 quoted = amm.getAmountOut(amountIn, reserveABefore, reserveBBefore);

        vm.prank(bob);
        uint256 amountOut = amm.swap(address(tokenA), amountIn, 0);

        uint256 reserveAAfter = tokenA.balanceOf(address(amm));
        uint256 reserveBAfter = tokenB.balanceOf(address(amm));

        assertEq(amountOut, quoted);
        assertGt(amountOut, 0);
        assertGe(reserveAAfter * reserveBAfter, initialK);
        assertEq(reserveAAfter, reserveABefore + amountIn);
        assertEq(reserveBAfter, reserveBBefore - amountOut);
    }

    function _addAliceLiquidity(uint256 amountA, uint256 amountB) internal {
        vm.prank(alice);
        amm.addLiquidity(amountA, amountB, 0);
    }

    function _approveLp(address user) internal {
        vm.prank(user);
        lpToken.approve(address(amm), type(uint256).max);
    }
}
