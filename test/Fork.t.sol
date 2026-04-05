pragma solidity ^0.8.24;

import "forge-std/Test.sol";

interface IERC20Fork {
    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
}

interface IUniswapV2Router02 {
    function swapExactTokensForTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external returns (uint256[] memory amounts);
}

contract ForkTest is Test {
    address internal constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address internal constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address internal constant ROUTER = 0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D;
    uint256 internal constant FORK_BLOCK = 19_000_000;

    function testReadUsdcTotalSupplyOnMainnet() public {
        string memory rpcUrl = vm.envOr("MAINNET_RPC_URL", string(""));
        if (bytes(rpcUrl).length == 0) {
            return;
        }

        vm.createSelectFork(rpcUrl, FORK_BLOCK);

        uint256 supply = IERC20Fork(USDC).totalSupply();

        assertGt(supply, 1_000_000_000e6);
    }

    function testRollForkMovesBlockNumber() public {
        string memory rpcUrl = vm.envOr("MAINNET_RPC_URL", string(""));
        if (bytes(rpcUrl).length == 0) {
            return;
        }

        vm.createSelectFork(rpcUrl, FORK_BLOCK);
        assertEq(block.number, FORK_BLOCK);

        vm.rollFork(FORK_BLOCK + 5);

        assertEq(block.number, FORK_BLOCK + 5);
    }

    function testUniswapV2SwapOnMainnetFork() public {
        string memory rpcUrl = vm.envOr("MAINNET_RPC_URL", string(""));
        if (bytes(rpcUrl).length == 0) {
            return;
        }

        vm.createSelectFork(rpcUrl, FORK_BLOCK);

        address user = makeAddr("fork-user");
        deal(WETH, user, 1 ether, true);

        address[] memory path = new address[](2);
        path[0] = WETH;
        path[1] = USDC;

        uint256 balanceBefore = IERC20Fork(USDC).balanceOf(user);

        vm.startPrank(user);
        IERC20Fork(WETH).approve(ROUTER, 1 ether);
        uint256[] memory amounts =
            IUniswapV2Router02(ROUTER).swapExactTokensForTokens(1 ether, 1, path, user, block.timestamp + 1 hours);
        vm.stopPrank();

        uint256 balanceAfter = IERC20Fork(USDC).balanceOf(user);

        assertEq(amounts.length, 2);
        assertGt(balanceAfter, balanceBefore);
        assertEq(amounts[1], balanceAfter - balanceBefore);
    }
}
