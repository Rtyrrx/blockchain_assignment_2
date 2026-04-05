pragma solidity ^0.8.24;

import "./SimpleERC20.sol";

contract TokenA is SimpleERC20 {
    constructor() SimpleERC20("Token A", "TKA", 18) {}
}
