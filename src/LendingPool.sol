pragma solidity ^0.8.24;

import "./SimpleERC20.sol";

contract LendingPool {
    uint256 public constant MAX_LTV_BPS = 7500;
    uint256 public constant LIQUIDATION_BONUS_BPS = 11000;
    uint256 public constant YEAR = 365 days;

    SimpleERC20 public immutable collateralToken;
    SimpleERC20 public immutable borrowToken;
    address public immutable owner;

    uint256 public collateralPrice;
    uint256 public debtPrice;
    uint256 public baseRateBps;
    uint256 public slopeRateBps;
    uint256 public totalDebt;

    mapping(address => uint256) public collateralOf;
    mapping(address => uint256) public debtOf;
    mapping(address => uint256) public lastAccrued;

    event Deposited(address indexed user, uint256 amount);
    event Borrowed(address indexed user, uint256 amount);
    event Repaid(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event Liquidated(address indexed liquidator, address indexed user, uint256 repaidAmount, uint256 collateralSeized);
    event PricesUpdated(uint256 collateralPrice, uint256 debtPrice);

    constructor(
        address _collateralToken,
        address _borrowToken,
        uint256 _collateralPrice,
        uint256 _debtPrice,
        uint256 _baseRateBps,
        uint256 _slopeRateBps
    ) {
        require(_collateralToken != address(0) && _borrowToken != address(0), "zero address");
        require(_collateralToken != _borrowToken, "same token");
        require(_collateralPrice > 0 && _debtPrice > 0, "invalid price");

        collateralToken = SimpleERC20(_collateralToken);
        borrowToken = SimpleERC20(_borrowToken);
        collateralPrice = _collateralPrice;
        debtPrice = _debtPrice;
        baseRateBps = _baseRateBps;
        slopeRateBps = _slopeRateBps;
        owner = msg.sender;
    }

    function deposit(uint256 amount) external {
        require(amount > 0, "zero amount");

        _accrueInterest(msg.sender);
        require(collateralToken.transferFrom(msg.sender, address(this), amount), "transfer failed");

        collateralOf[msg.sender] += amount;

        if (lastAccrued[msg.sender] == 0) {
            lastAccrued[msg.sender] = block.timestamp;
        }

        emit Deposited(msg.sender, amount);
    }

    function borrow(uint256 amount) external {
        require(amount > 0, "zero amount");
        require(collateralOf[msg.sender] > 0, "no collateral");

        _accrueInterest(msg.sender);
        require(borrowToken.balanceOf(address(this)) >= amount, "insufficient pool liquidity");

        uint256 newDebt = debtOf[msg.sender] + amount;
        require(_healthFactorFromAmounts(collateralOf[msg.sender], newDebt) >= 1e18, "borrow exceeds limit");

        debtOf[msg.sender] = newDebt;
        totalDebt += amount;
        lastAccrued[msg.sender] = block.timestamp;

        require(borrowToken.transfer(msg.sender, amount), "transfer failed");

        emit Borrowed(msg.sender, amount);
    }

    function repay(uint256 amount) external returns (uint256 repaidAmount) {
        require(amount > 0, "zero amount");

        _accrueInterest(msg.sender);

        uint256 userDebt = debtOf[msg.sender];
        require(userDebt > 0, "no debt");

        repaidAmount = amount > userDebt ? userDebt : amount;

        require(borrowToken.transferFrom(msg.sender, address(this), repaidAmount), "transfer failed");

        debtOf[msg.sender] = userDebt - repaidAmount;
        totalDebt -= repaidAmount;
        lastAccrued[msg.sender] = block.timestamp;

        emit Repaid(msg.sender, repaidAmount);
    }

    function withdraw(uint256 amount) external {
        require(amount > 0, "zero amount");
        require(collateralOf[msg.sender] >= amount, "insufficient collateral");

        _accrueInterest(msg.sender);

        uint256 remainingCollateral = collateralOf[msg.sender] - amount;
        require(_healthFactorFromAmounts(remainingCollateral, debtOf[msg.sender]) >= 1e18, "unsafe position");

        collateralOf[msg.sender] = remainingCollateral;

        require(collateralToken.transfer(msg.sender, amount), "transfer failed");

        emit Withdrawn(msg.sender, amount);
    }

    function liquidate(address user, uint256 repayAmount)
        external
        returns (uint256 actualRepayAmount, uint256 collateralSeized)
    {
        require(repayAmount > 0, "zero amount");

        _accrueInterest(user);

        require(getHealthFactor(user) < 1e18, "position healthy");

        uint256 userDebt = debtOf[user];
        require(userDebt > 0, "no debt");

        actualRepayAmount = repayAmount > userDebt ? userDebt : repayAmount;
        collateralSeized = (actualRepayAmount * debtPrice * LIQUIDATION_BONUS_BPS) / (collateralPrice * 10000);

        if (collateralSeized > collateralOf[user]) {
            collateralSeized = collateralOf[user];
            actualRepayAmount = (collateralSeized * collateralPrice * 10000) / (debtPrice * LIQUIDATION_BONUS_BPS);
        }

        require(actualRepayAmount > 0, "zero repay");
        require(collateralSeized > 0, "zero collateral");

        require(borrowToken.transferFrom(msg.sender, address(this), actualRepayAmount), "transfer failed");

        debtOf[user] = userDebt - actualRepayAmount;
        totalDebt -= actualRepayAmount;
        collateralOf[user] -= collateralSeized;
        lastAccrued[user] = block.timestamp;

        require(collateralToken.transfer(msg.sender, collateralSeized), "transfer failed");

        emit Liquidated(msg.sender, user, actualRepayAmount, collateralSeized);
    }

    function setPrices(uint256 newCollateralPrice, uint256 newDebtPrice) external {
        require(msg.sender == owner, "not owner");
        require(newCollateralPrice > 0 && newDebtPrice > 0, "invalid price");

        collateralPrice = newCollateralPrice;
        debtPrice = newDebtPrice;

        emit PricesUpdated(newCollateralPrice, newDebtPrice);
    }

    function getInterestRateBps() public view returns (uint256) {
        uint256 cash = borrowToken.balanceOf(address(this));
        uint256 denominator = cash + totalDebt;

        if (denominator == 0) {
            return baseRateBps;
        }

        uint256 utilizationBps = (totalDebt * 10000) / denominator;
        return baseRateBps + ((utilizationBps * slopeRateBps) / 10000);
    }

    function getDebtWithInterest(address user) public view returns (uint256) {
        uint256 userDebt = debtOf[user];
        uint256 last = lastAccrued[user];

        if (userDebt == 0 || last == 0 || block.timestamp <= last) {
            return userDebt;
        }

        uint256 elapsed = block.timestamp - last;
        uint256 interest = (userDebt * getInterestRateBps() * elapsed) / YEAR / 10000;

        return userDebt + interest;
    }

    function getAccountCollateralValue(address user) public view returns (uint256) {
        return (collateralOf[user] * collateralPrice) / 1e18;
    }

    function getAccountDebtValue(address user) public view returns (uint256) {
        return (getDebtWithInterest(user) * debtPrice) / 1e18;
    }

    function getHealthFactor(address user) public view returns (uint256) {
        return _healthFactorFromAmounts(collateralOf[user], getDebtWithInterest(user));
    }

    function getPosition(address user) external view returns (uint256 collateralAmount, uint256 debtAmount, uint256 healthFactor) {
        collateralAmount = collateralOf[user];
        debtAmount = getDebtWithInterest(user);
        healthFactor = _healthFactorFromAmounts(collateralAmount, debtAmount);
    }

    function _accrueInterest(address user) internal {
        uint256 userDebt = debtOf[user];
        uint256 last = lastAccrued[user];

        if (last == 0) {
            lastAccrued[user] = block.timestamp;
            return;
        }

        if (userDebt == 0 || block.timestamp <= last) {
            lastAccrued[user] = block.timestamp;
            return;
        }

        uint256 elapsed = block.timestamp - last;
        uint256 interest = (userDebt * getInterestRateBps() * elapsed) / YEAR / 10000;

        if (interest > 0) {
            debtOf[user] = userDebt + interest;
            totalDebt += interest;
        }

        lastAccrued[user] = block.timestamp;
    }

    function _healthFactorFromAmounts(uint256 collateralAmount, uint256 debtAmount) internal view returns (uint256) {
        if (debtAmount == 0) {
            return type(uint256).max;
        }

        uint256 collateralValue = (collateralAmount * collateralPrice) / 1e18;
        uint256 debtValue = (debtAmount * debtPrice) / 1e18;
        uint256 maxDebtValue = (collateralValue * MAX_LTV_BPS) / 10000;

        if (debtValue == 0) {
            return type(uint256).max;
        }

        return (maxDebtValue * 1e18) / debtValue;
    }
}
