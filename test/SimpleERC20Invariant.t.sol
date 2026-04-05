pragma solidity ^0.8.24;

import "forge-std/StdInvariant.sol";
import "forge-std/Test.sol";
import "../src/SimpleERC20.sol";
import "./SimpleERC20Handler.t.sol";

contract SimpleERC20InvariantTest is StdInvariant, Test {
    SimpleERC20 internal token;
    SimpleERC20Handler internal handler;

    function setUp() public {
        token = new SimpleERC20("Simple Token", "SIM", 18);
        handler = new SimpleERC20Handler(token);
        targetContract(address(handler));
    }

    function invariantTotalSupplyDoesNotChangeFromTransfersAlone() public view {
        assertEq(token.totalSupply(), handler.initialSupply());
    }

    function invariantNoBalanceExceedsTotalSupply() public view {
        address[] memory actors = handler.getActors();
        uint256 supply = token.totalSupply();

        for (uint256 i = 0; i < actors.length; i++) {
            assertLe(token.balanceOf(actors[i]), supply);
        }
    }
}
