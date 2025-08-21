// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import "forge-std/Script.sol";
import {DamnValuableToken} from "lib/damn-vulnerable-defi/src/DamnValuableToken.sol";
import {PuppetPool} from "src/PuppetPool.sol";
import {IUniswapV1Exchange} from "src/IUniswapV1Exchange.sol";
import {IUniswapV1Factory} from "src/IUniswapV1Factory.sol";
import {UniswapV1Factory, UniswapV1Exchange} from "src/UniswapV1Factory.sol";

contract DeployPuppet is Script {
    // All values below are scaled down by 1/1000 from the original challenge for Sepolia testing.
    // Constants for initial setup
    uint256 constant UNISWAP_INITIAL_TOKEN_RESERVE = 0.01e18; // 10e15
    uint256 constant UNISWAP_INITIAL_ETH_RESERVE = 0.01e18;   // 10e15
    uint256 constant PLAYER_INITIAL_TOKEN_BALANCE = 1e18;
    uint256 constant PLAYER_INITIAL_ETH_BALANCE = 0.025e18;   // 2.5e16
    uint256 constant POOL_INITIAL_TOKEN_BALANCE = 100e18;

    // Set these to your desired addresses
    address constant PLAYER_ADDR = 0xf5EAb1dE78288853Fe46BD327e219ee92bEDFc60; // Replace with your player address
    address constant RECOVERY_ADDR = 0xcC19f63A584C47465099445E7D925C8AE91cfB5E; // Replace with your recovery address

    function run() external {
        // Load private key securely from the .env file
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        // Start broadcasting from the deployer
        vm.startBroadcast(deployerPrivateKey);

        // Deploy Uniswap V1 Exchange template (Solidity version)
        UniswapV1Exchange exchangeTemplate = new UniswapV1Exchange();

        // Deploy Uniswap V1 Factory and initialize with template
        UniswapV1Factory uniswapV1Factory = new UniswapV1Factory();
        uniswapV1Factory.initializeFactory(address(exchangeTemplate));

        // Deploy token
        DamnValuableToken token = new DamnValuableToken();

        // Create Uniswap exchange for the token
        address uniswapV1ExchangeAddr = uniswapV1Factory.createExchange(address(token));
        IUniswapV1Exchange uniswapV1Exchange = IUniswapV1Exchange(uniswapV1ExchangeAddr);

        // Deploy PuppetPool
        PuppetPool lendingPool = new PuppetPool(address(token), address(uniswapV1Exchange));

        // Add initial liquidity to Uniswap
        token.approve(address(uniswapV1Exchange), UNISWAP_INITIAL_TOKEN_RESERVE);
        uniswapV1Exchange.addLiquidity{value: UNISWAP_INITIAL_ETH_RESERVE}(
            0, // min_liquidity
            UNISWAP_INITIAL_TOKEN_RESERVE,
            block.timestamp * 2 // deadline
        );

        // Fund player with ETH (real Sepolia ETH)
        (bool sentPlayer, ) = PLAYER_ADDR.call{value: PLAYER_INITIAL_ETH_BALANCE}("");
        require(sentPlayer, "Failed to fund player");
        // Fund player with tokens
        token.transfer(PLAYER_ADDR, PLAYER_INITIAL_TOKEN_BALANCE);

        // Fund pool with tokens
        token.transfer(address(lendingPool), POOL_INITIAL_TOKEN_BALANCE);

        // Log the recovery address's ETH balance
        console.log("Recovery ETH Balance: %s wei", RECOVERY_ADDR.balance);

        // Log the deployed contract's address
        console.log("\n===DEPLOYED CONTRACT ADDRESS===");
        console.log("DamnValuableToken: %s", address(token));
        console.log("UniswapV1Factory: %s", address(uniswapV1Factory));
        console.log("UniswapV1Exchange: %s", address(uniswapV1Exchange));
        console.log("PuppetPool: %s", address(lendingPool));
        console.log("Player Address: %s", PLAYER_ADDR);
        console.log("Recovery Address: %s", RECOVERY_ADDR);
       
        // Log the pool's token balance
        uint256 poolTokenBalance = token.balanceOf(address(lendingPool));
        console.log("Pool DVT Balance: %s", poolTokenBalance);

        vm.stopBroadcast();
    }
}




