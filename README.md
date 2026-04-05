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

## Install Foundry

If `forge` is not installed on your machine, run:

```powershell
$version = "1.5.0"
$zip = Join-Path $env:TEMP "foundry_$version.zip"
$dir = Join-Path $env:TEMP "foundry_$version"
curl.exe -L "https://github.com/foundry-rs/foundry/releases/download/v$version/foundry_v$version`_win32_amd64.zip" -o $zip
Expand-Archive -Path $zip -DestinationPath $dir -Force
$env:Path = "$dir;$env:Path"
forge --version
```

## Commands

Build:

```powershell
forge build
```

Run all tests:

```powershell
forge test
```

Run tests with more logs:

```powershell
forge test -vv
```

Run coverage:

```powershell
forge coverage
```

Run gas report:

```powershell
forge test --gas-report
```

Run only fork tests after setting `MAINNET_RPC_URL`:

```powershell
forge test --match-contract ForkTest -vv
```

Run the local deploy script:

```powershell
forge script script/DeployLocal.s.sol:DeployLocalScript
```

## Fork Test Setup

Copy `.env.example` to `.env` and replace the example value with your Ethereum mainnet RPC URL.
