pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/SimpleERC20.sol";

contract SimpleERC20Test is Test {
    SimpleERC20 internal token;
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");
    address internal carol = makeAddr("carol");

    function setUp() public {
        token = new SimpleERC20("Simple Token", "SIM", 18);
        token.mint(alice, 1_000 ether);
    }

    function testMintIncreasesBalanceAndSupply() public {
        token.mint(bob, 250 ether);

        assertEq(token.balanceOf(bob), 250 ether);
        assertEq(token.totalSupply(), 1_250 ether);
    }

    function testMintToZeroAddressReverts() public {
        vm.expectRevert(bytes("zero address"));
        token.mint(address(0), 1 ether);
    }

    function testTransferMovesBalance() public {
        vm.prank(alice);
        token.transfer(bob, 300 ether);

        assertEq(token.balanceOf(alice), 700 ether);
        assertEq(token.balanceOf(bob), 300 ether);
    }

    function testTransferToZeroAddressReverts() public {
        vm.prank(alice);
        vm.expectRevert(bytes("zero address"));
        token.transfer(address(0), 1 ether);
    }

    function testTransferFailsForInsufficientBalance() public {
        vm.prank(bob);
        vm.expectRevert(bytes("insufficient balance"));
        token.transfer(alice, 1 ether);
    }

    function testApproveSetsAllowance() public {
        vm.prank(alice);
        token.approve(bob, 400 ether);

        assertEq(token.allowance(alice, bob), 400 ether);
    }

    function testApproveOverwriteAllowance() public {
        vm.startPrank(alice);
        token.approve(bob, 400 ether);
        token.approve(bob, 150 ether);
        vm.stopPrank();

        assertEq(token.allowance(alice, bob), 150 ether);
    }

    function testTransferFromMovesTokens() public {
        vm.prank(alice);
        token.approve(bob, 250 ether);

        vm.prank(bob);
        token.transferFrom(alice, carol, 250 ether);

        assertEq(token.balanceOf(alice), 750 ether);
        assertEq(token.balanceOf(carol), 250 ether);
    }

    function testTransferFromReducesAllowance() public {
        vm.prank(alice);
        token.approve(bob, 250 ether);

        vm.prank(bob);
        token.transferFrom(alice, carol, 100 ether);

        assertEq(token.allowance(alice, bob), 150 ether);
    }

    function testTransferFromWithInfiniteAllowanceDoesNotReduceAllowance() public {
        vm.prank(alice);
        token.approve(bob, type(uint256).max);

        vm.prank(bob);
        token.transferFrom(alice, carol, 100 ether);

        assertEq(token.allowance(alice, bob), type(uint256).max);
    }

    function testTransferFromInsufficientAllowanceReverts() public {
        vm.prank(alice);
        token.approve(bob, 50 ether);

        vm.prank(bob);
        vm.expectRevert(bytes("insufficient allowance"));
        token.transferFrom(alice, carol, 60 ether);
    }

    function testTransferFromInsufficientBalanceReverts() public {
        vm.prank(bob);
        token.approve(alice, 1 ether);

        vm.prank(alice);
        vm.expectRevert(bytes("insufficient balance"));
        token.transferFrom(bob, carol, 1 ether);
    }

    function testFuzzTransfer(uint256 amount) public {
        amount = bound(amount, 1, 1_000 ether);

        vm.prank(alice);
        token.transfer(bob, amount);

        assertEq(token.balanceOf(bob), amount);
        assertEq(token.balanceOf(alice), 1_000 ether - amount);
        assertEq(token.totalSupply(), 1_000 ether);
    }

    function testFuzzTransferPreservesSupply(uint256 mintAmount, uint256 transferAmount) public {
        mintAmount = bound(mintAmount, 1, 10_000 ether);
        transferAmount = bound(transferAmount, 0, mintAmount);

        token = new SimpleERC20("Simple Token", "SIM", 18);
        token.mint(alice, mintAmount);

        vm.prank(alice);
        token.transfer(bob, transferAmount);

        assertEq(token.totalSupply(), mintAmount);
        assertEq(token.balanceOf(alice) + token.balanceOf(bob), mintAmount);
    }
}
