pragma solidity ^0.8.24;

import "./SimpleERC20.sol";

contract TokenB is SimpleERC20 {
    constructor() SimpleERC20("Token B", "TKB", 18) {}
}
