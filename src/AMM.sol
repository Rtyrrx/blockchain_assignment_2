pragma solidity ^0.8.24;

import "./SimpleERC20.sol";
import "./LPToken.sol";

contract AMM {
    SimpleERC20 public immutable tokenA;
    SimpleERC20 public immutable tokenB;
    LPToken public immutable lpToken;

    event LiquidityAdded(address indexed provider, uint256 amountA, uint256 amountB, uint256 lpMinted);
    event LiquidityRemoved(address indexed provider, uint256 amountA, uint256 amountB, uint256 lpBurned);
    event Swapped(address indexed trader, address indexed tokenIn, address indexed tokenOut, uint256 amountIn, uint256 amountOut);

    constructor(address _tokenA, address _tokenB) {
        require(_tokenA != address(0) && _tokenB != address(0), "zero address");
        require(_tokenA != _tokenB, "same token");

        tokenA = SimpleERC20(_tokenA);
        tokenB = SimpleERC20(_tokenB);
        lpToken = new LPToken();
    }

    function addLiquidity(uint256 amountA, uint256 amountB, uint256 minLpTokens) external returns (uint256 lpMinted) {
        require(amountA > 0 && amountB > 0, "zero amount");

        uint256 reserveA = tokenA.balanceOf(address(this));
        uint256 reserveB = tokenB.balanceOf(address(this));
        uint256 lpSupply = lpToken.totalSupply();

        if (lpSupply == 0) {
            lpMinted = _sqrt(amountA * amountB);
        } else {
            require(reserveA * amountB == reserveB * amountA, "invalid ratio");
            lpMinted = _min((amountA * lpSupply) / reserveA, (amountB * lpSupply) / reserveB);
        }

        require(lpMinted > 0, "zero lp");
        require(lpMinted >= minLpTokens, "slippage");

        require(tokenA.transferFrom(msg.sender, address(this), amountA), "transfer failed");
        require(tokenB.transferFrom(msg.sender, address(this), amountB), "transfer failed");

        lpToken.mint(msg.sender, lpMinted);

        emit LiquidityAdded(msg.sender, amountA, amountB, lpMinted);
    }

    function removeLiquidity(uint256 lpAmount, uint256 minAmountA, uint256 minAmountB)
        external
        returns (uint256 amountA, uint256 amountB)
    {
        require(lpAmount > 0, "zero amount");

        uint256 lpSupply = lpToken.totalSupply();
        require(lpSupply > 0, "no liquidity");

        uint256 reserveA = tokenA.balanceOf(address(this));
        uint256 reserveB = tokenB.balanceOf(address(this));

        amountA = (lpAmount * reserveA) / lpSupply;
        amountB = (lpAmount * reserveB) / lpSupply;

        require(amountA > 0 && amountB > 0, "zero output");
        require(amountA >= minAmountA && amountB >= minAmountB, "slippage");

        require(lpToken.transferFrom(msg.sender, address(this), lpAmount), "lp transfer failed");
        lpToken.burn(address(this), lpAmount);

        require(tokenA.transfer(msg.sender, amountA), "transfer failed");
        require(tokenB.transfer(msg.sender, amountB), "transfer failed");

        emit LiquidityRemoved(msg.sender, amountA, amountB, lpAmount);
    }

    function swap(address tokenIn, uint256 amountIn, uint256 minAmountOut) external returns (uint256 amountOut) {
        require(amountIn > 0, "zero amount");

        bool isTokenAIn = tokenIn == address(tokenA);
        bool isTokenBIn = tokenIn == address(tokenB);
        require(isTokenAIn || isTokenBIn, "invalid token");

        SimpleERC20 inputToken = isTokenAIn ? tokenA : tokenB;
        SimpleERC20 outputToken = isTokenAIn ? tokenB : tokenA;

        uint256 reserveIn = inputToken.balanceOf(address(this));
        uint256 reserveOut = outputToken.balanceOf(address(this));
        require(reserveIn > 0 && reserveOut > 0, "no liquidity");

        amountOut = getAmountOut(amountIn, reserveIn, reserveOut);

        require(amountOut > 0, "zero output");
        require(amountOut >= minAmountOut, "slippage");

        require(inputToken.transferFrom(msg.sender, address(this), amountIn), "transfer failed");
        require(outputToken.transfer(msg.sender, amountOut), "transfer failed");

        emit Swapped(msg.sender, tokenIn, address(outputToken), amountIn, amountOut);
    }

    function getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut) public pure returns (uint256) {
        require(amountIn > 0, "zero amount");
        require(reserveIn > 0 && reserveOut > 0, "no liquidity");

        uint256 amountInWithFee = amountIn * 997;
        return (amountInWithFee * reserveOut) / ((reserveIn * 1000) + amountInWithFee);
    }

    function getReserves() external view returns (uint256 reserveA, uint256 reserveB) {
        reserveA = tokenA.balanceOf(address(this));
        reserveB = tokenB.balanceOf(address(this));
    }

    function _min(uint256 x, uint256 y) internal pure returns (uint256) {
        return x < y ? x : y;
    }

    function _sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y == 0) {
            return 0;
        }

        if (y <= 3) {
            return 1;
        }

        z = y;
        uint256 x = (y / 2) + 1;

        while (x < z) {
            z = x;
            x = ((y / x) + x) / 2;
        }
    }
}
