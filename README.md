# AMM and Lending Foundry Project

This repository is a single Foundry project for a DeFi university assignment. It includes:

- a simple ERC20 token
- ERC20 unit, fuzz, and invariant tests
- mainnet fork tests for USDC and Uniswap V2
- a constant product AMM with LP token
- a simple lending pool with interest, health factor, and liquidation
- short documentation files for testing, AMM math, lending flow, and CI/CD

## Project Tree

```text
.
├── .env.example
├── .github
│   └── workflows
│       └── test.yml
├── docs
│   ├── amm-math-analysis.md
│   ├── ci-cd-explanation.md
│   ├── fork-testing-benefits-limitations.md
│   ├── fuzz-vs-unit-testing.md
│   └── lending-workflow.md
├── foundry.toml
├── script
│   └── DeployLocal.s.sol
├── src
│   ├── AMM.sol
│   ├── LPToken.sol
│   ├── LendingPool.sol
│   ├── SimpleERC20.sol
│   ├── TokenA.sol
│   └── TokenB.sol
└── test
    ├── AMM.t.sol
    ├── Fork.t.sol
    ├── LendingPool.t.sol
    ├── SimpleERC20.t.sol
    ├── SimpleERC20Handler.t.sol
    └── SimpleERC20Invariant.t.sol
```


