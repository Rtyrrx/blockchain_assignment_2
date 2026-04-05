pragma solidity ^0.8.24;

import "./SimpleERC20.sol";

contract LPToken is SimpleERC20 {
    address public immutable owner;

    constructor() SimpleERC20("LP Token", "LPT", 18) {
        owner = msg.sender;
    }

    function mint(address to, uint256 amount) public override returns (bool) {
        require(msg.sender == owner, "not owner");
        return super.mint(to, amount);
    }

    function burn(address from, uint256 amount) external {
        require(msg.sender == owner, "not owner");
        _burn(from, amount);
    }
}
