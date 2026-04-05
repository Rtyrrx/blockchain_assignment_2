pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/TokenA.sol";
import "../src/TokenB.sol";
import "../src/LendingPool.sol";

contract LendingPoolTest is Test {
    TokenA internal collateralToken;
    TokenB internal borrowToken;
    LendingPool internal pool;

    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");
    address internal liquidator = makeAddr("liquidator");

    function setUp() public {
        collateralToken = new TokenA();
        borrowToken = new TokenB();
        pool = new LendingPool(address(collateralToken), address(borrowToken), 2_000 ether, 1 ether, 500, 1_500);

        collateralToken.mint(alice, 100 ether);
        collateralToken.mint(bob, 100 ether);
        collateralToken.mint(liquidator, 100 ether);

        borrowToken.mint(address(pool), 1_000_000 ether);
        borrowToken.mint(alice, 50_000 ether);
        borrowToken.mint(bob, 50_000 ether);
        borrowToken.mint(liquidator, 50_000 ether);

        vm.prank(alice);
        collateralToken.approve(address(pool), type(uint256).max);
        vm.prank(alice);
        borrowToken.approve(address(pool), type(uint256).max);
        vm.prank(bob);
        collateralToken.approve(address(pool), type(uint256).max);
        vm.prank(bob);
        borrowToken.approve(address(pool), type(uint256).max);
        vm.prank(liquidator);
        collateralToken.approve(address(pool), type(uint256).max);
        vm.prank(liquidator);
        borrowToken.approve(address(pool), type(uint256).max);
    }

    function testDepositFlow() public {
        vm.prank(alice);
        pool.deposit(10 ether);

        assertEq(pool.collateralOf(alice), 10 ether);
        assertEq(collateralToken.balanceOf(address(pool)), 10 ether);
    }

    function testWithdrawFlow() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        pool.withdraw(4 ether);
        vm.stopPrank();

        assertEq(pool.collateralOf(alice), 6 ether);
        assertEq(collateralToken.balanceOf(alice), 94 ether);
    }

    function testBorrowWithinLimit() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        pool.borrow(5_000 ether);
        vm.stopPrank();

        assertEq(pool.debtOf(alice), 5_000 ether);
        assertEq(borrowToken.balanceOf(alice), 55_000 ether);
    }

    function testBorrowAboveLimitReverts() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        vm.expectRevert(bytes("borrow exceeds limit"));
        pool.borrow(16_000 ether);
        vm.stopPrank();
    }

    function testPartialRepay() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        pool.borrow(5_000 ether);
        pool.repay(2_000 ether);
        vm.stopPrank();

        assertEq(pool.debtOf(alice), 3_000 ether);
    }

    function testFullRepay() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        pool.borrow(5_000 ether);
        pool.repay(10_000 ether);
        vm.stopPrank();

        assertEq(pool.debtOf(alice), 0);
    }

    function testLiquidationAfterPriceDrop() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        pool.borrow(10_000 ether);
        vm.stopPrank();

        pool.setPrices(1_000 ether, 1 ether);

        uint256 liquidatorCollateralBefore = collateralToken.balanceOf(liquidator);
        uint256 aliceDebtBefore = pool.getDebtWithInterest(alice);

        vm.prank(liquidator);
        pool.liquidate(alice, 2_000 ether);

        assertLt(pool.getDebtWithInterest(alice), aliceDebtBefore);
        assertGt(collateralToken.balanceOf(liquidator), liquidatorCollateralBefore);
    }

    function testInterestAccrualAfterTimePasses() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        pool.borrow(1_000 ether);
        vm.stopPrank();

        uint256 debtBefore = pool.getDebtWithInterest(alice);

        vm.warp(block.timestamp + 365 days);

        uint256 debtAfter = pool.getDebtWithInterest(alice);

        assertGt(debtAfter, debtBefore);
    }

    function testBorrowWithZeroCollateralReverts() public {
        vm.prank(alice);
        vm.expectRevert(bytes("no collateral"));
        pool.borrow(1 ether);
    }

    function testWithdrawWithUnsafeHealthFactorReverts() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        pool.borrow(10_000 ether);
        vm.expectRevert(bytes("unsafe position"));
        pool.withdraw(4 ether);
        vm.stopPrank();
    }

    function testWithdrawMoreThanDepositReverts() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        vm.expectRevert(bytes("insufficient collateral"));
        pool.withdraw(11 ether);
        vm.stopPrank();
    }

    function testGetPositionTracksValues() public {
        vm.startPrank(alice);
        pool.deposit(10 ether);
        pool.borrow(5_000 ether);
        vm.stopPrank();

        (uint256 collateralAmount, uint256 debtAmount, uint256 healthFactor) = pool.getPosition(alice);

        assertEq(collateralAmount, 10 ether);
        assertEq(debtAmount, 5_000 ether);
        assertGt(healthFactor, 1e18);
    }
}
