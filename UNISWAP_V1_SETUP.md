# Uniswap V1 Setup

This project includes the official Uniswap V1 contracts as a Git submodule and provides the necessary artifacts for deployment.

## Overview

- **Original Source**: [Uniswap V1 GitHub Repository](https://github.com/Uniswap/uniswap-v1)
- **Language**: Vyper (original implementation)
- **Artifacts**: Pre-compiled JSON artifacts are available in `out/` directory

## Files Structure

```
lib/uniswap-v1/           # Git submodule with original Vyper contracts
├── contracts/
│   ├── uniswap_factory.vy
│   └── uniswap_exchange.vy
├── abi/                   # Pre-compiled ABIs
│   ├── uniswap_factory.json
│   └── uniswap_exchange.json
└── bytecode/             # Pre-compiled bytecode
    ├── factory.txt
    └── exchange.txt

out/                      # Generated artifacts for Foundry
├── UniswapV1Factory.json
└── UniswapV1Exchange.json
```

## Usage

The deployment script `script/DeployPuppet.s.sol` uses these artifacts to deploy Uniswap V1 contracts:

```solidity
// Deploy Uniswap V1 Exchange template
address uniswapV1ExchangeTemplate = vm.deployCode("out/UniswapV1Exchange.json");

// Deploy Uniswap V1 Factory and initialize with template
address uniswapV1FactoryAddr = vm.deployCode("out/UniswapV1Factory.json");
IUniswapV1Factory uniswapV1Factory = IUniswapV1Factory(uniswapV1FactoryAddr);
uniswapV1Factory.initializeFactory(uniswapV1ExchangeTemplate);
```

## Important Notes

1. **Vyper vs Solidity**: The original Uniswap V1 contracts are written in Vyper, not Solidity
2. **Version Compatibility**: The Vyper contracts use older syntax that's not compatible with current Vyper versions
3. **Pre-compiled Artifacts**: We use the pre-compiled artifacts from the repository instead of recompiling
4. **Interface Compatibility**: The Solidity interfaces in `src/` are compatible with the Vyper contracts

## Recreating Artifacts

If you need to recreate the JSON artifacts from the Vyper source:

```bash
# Install Vyper (if not already installed)
pip install vyper

# Run the artifact creation script
python create_artifacts.py
```

## Deployment

To deploy the contracts:

```bash
# Dry run (simulation only)
forge script script/DeployPuppet.s.sol --rpc-url sepolia

# Actual deployment
forge script script/DeployPuppet.s.sol --rpc-url sepolia --broadcast --private-key YOUR_PRIVATE_KEY
```

## Contract Addresses

After deployment, the script will output the addresses of all deployed contracts:

- `DamnValuableToken`: The ERC20 token
- `UniswapV1Factory`: The Uniswap V1 factory contract
- `UniswapV1Exchange`: The Uniswap V1 exchange contract
- `PuppetPool`: The lending pool contract
- `AttackPuppet`: The exploiter contract 