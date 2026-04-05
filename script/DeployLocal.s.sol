pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/TokenA.sol";
import "../src/TokenB.sol";
import "../src/AMM.sol";
import "../src/LendingPool.sol";

contract DeployLocalScript is Script {
    function run() external {
        vm.startBroadcast();

        TokenA tokenA = new TokenA();
        TokenB tokenB = new TokenB();
        new AMM(address(tokenA), address(tokenB));
        new LendingPool(address(tokenA), address(tokenB), 2_000 ether, 1 ether, 500, 1_500);

        vm.stopBroadcast();
    }
}
