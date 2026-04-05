pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/SimpleERC20.sol";

contract SimpleERC20Handler is Test {
    SimpleERC20 public immutable token;
    address[] internal actors;
    uint256 public immutable initialSupply;

    constructor(SimpleERC20 _token) {
        token = _token;

        actors.push(makeAddr("actor1"));
        actors.push(makeAddr("actor2"));
        actors.push(makeAddr("actor3"));

        token.mint(actors[0], 1_000 ether);
        token.mint(actors[1], 1_000 ether);
        token.mint(actors[2], 1_000 ether);

        initialSupply = token.totalSupply();
    }

    function transfer(uint256 fromSeed, uint256 toSeed, uint256 amount) public {
        address from = actors[fromSeed % actors.length];
        address to = actors[toSeed % actors.length];

        if (from == to) {
            return;
        }

        uint256 balance = token.balanceOf(from);
        if (balance == 0) {
            return;
        }

        amount = bound(amount, 1, balance);

        vm.prank(from);
        token.transfer(to, amount);
    }

    function approve(uint256 ownerSeed, uint256 spenderSeed, uint256 amount) public {
        address owner = actors[ownerSeed % actors.length];
        address spender = actors[spenderSeed % actors.length];

        amount = bound(amount, 0, 1_000 ether);

        vm.prank(owner);
        token.approve(spender, amount);
    }

    function transferFrom(uint256 spenderSeed, uint256 fromSeed, uint256 toSeed, uint256 amount) public {
        address spender = actors[spenderSeed % actors.length];
        address from = actors[fromSeed % actors.length];
        address to = actors[toSeed % actors.length];

        uint256 allowed = token.allowance(from, spender);
        uint256 balance = token.balanceOf(from);
        uint256 maxAmount = allowed < balance ? allowed : balance;

        if (maxAmount == 0) {
            return;
        }

        amount = bound(amount, 1, maxAmount);

        vm.prank(spender);
        token.transferFrom(from, to, amount);
    }

    function getActors() external view returns (address[] memory) {
        return actors;
    }
}
