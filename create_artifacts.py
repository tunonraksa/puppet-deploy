#!/usr/bin/env python3
"""
Script to create Uniswap V1 JSON artifacts from the official repository.
Run this script if you need to regenerate the artifacts.
"""

import json
import os

def create_artifact(contract_name, abi_file, bytecode_file, output_dir):
    """Create a JSON artifact from existing ABI and bytecode files."""
    
    # Read ABI
    with open(abi_file, 'r') as f:
        abi = json.loads(f.read())
    
    # Read bytecode
    with open(bytecode_file, 'r') as f:
        bytecode = f.read().strip()
    
    # Create artifact
    artifact = {
        "abi": abi,
        "bytecode": bytecode,
        "contractName": contract_name
    }
    
    # Save to file
    output_file = os.path.join(output_dir, f"{contract_name}.json")
    with open(output_file, 'w') as f:
        json.dump(artifact, f, indent=2)
    
    print(f"Created {contract_name}.json -> {output_file}")

def main():
    # Create output directory
    output_dir = "out"
    os.makedirs(output_dir, exist_ok=True)
    
    # Create artifacts from existing compiled files
    artifacts = [
        {
            "name": "UniswapV1Factory",
            "abi_file": "lib/uniswap-v1/abi/uniswap_factory.json",
            "bytecode_file": "lib/uniswap-v1/bytecode/factory.txt"
        },
        {
            "name": "UniswapV1Exchange", 
            "abi_file": "lib/uniswap-v1/abi/uniswap_exchange.json",
            "bytecode_file": "lib/uniswap-v1/bytecode/exchange.txt"
        }
    ]
    
    for artifact in artifacts:
        create_artifact(
            artifact["name"],
            artifact["abi_file"], 
            artifact["bytecode_file"],
            output_dir
        )
    
    print("\n✅ All artifacts created successfully!")
    print(f"Artifacts saved to {output_dir}/")
    print("\nYou can now use these artifacts in your deployment scripts.")

if __name__ == "__main__":
    main() 