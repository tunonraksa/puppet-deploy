// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import "./IUniswapV1Factory.sol";

// ERC20 interface
interface IERC20 {
    function balanceOf(address owner) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
    function allowance(address owner, address spender) external view returns (uint256);
}

contract UniswapV1Factory is IUniswapV1Factory {
    address public exchangeTemplate;
    uint256 public tokenCount;
    
    mapping(address => address) public token_to_exchange;
    mapping(address => address) public exchange_to_token;
    mapping(uint256 => address) public id_to_token;



    function initializeFactory(address template) external {
        require(exchangeTemplate == address(0), "Factory already initialized");
        require(template != address(0), "Invalid template");
        exchangeTemplate = template;
    }

    function createExchange(address token) external returns (address) {
        require(token != address(0), "Invalid token");
        require(exchangeTemplate != address(0), "Factory not initialized");
        require(token_to_exchange[token] == address(0), "Exchange already exists");
        
        // Create new exchange using the template
        bytes memory bytecode = type(UniswapV1Exchange).creationCode;
        bytes memory constructorArgs = abi.encode(token);
        bytes memory code = bytes.concat(bytecode, constructorArgs);
        
        address exchange;
        assembly {
            exchange := create(0, add(code, 0x20), mload(code))
        }
        require(exchange != address(0), "Exchange creation failed");
        
        // Initialize the exchange
        UniswapV1Exchange(payable(exchange)).setup(token);
        
        token_to_exchange[token] = exchange;
        exchange_to_token[exchange] = token;
        tokenCount++;
        id_to_token[tokenCount] = token;
        
        emit NewExchange(token, exchange);
        return exchange;
    }

    function getExchange(address token) external view returns (address) {
        return token_to_exchange[token];
    }

    function getToken(address exchange) external view returns (address) {
        return exchange_to_token[exchange];
    }

    function getTokenWithId(uint256 token_id) external view returns (address) {
        return id_to_token[token_id];
    }
}

contract UniswapV1Exchange {
    // Events
    event TokenPurchase(address indexed buyer, uint256 eth_sold, uint256 tokens_bought);
    event EthPurchase(address indexed buyer, uint256 tokens_sold, uint256 eth_bought);
    event AddLiquidity(address indexed provider, uint256 eth_amount, uint256 token_amount);
    event RemoveLiquidity(address indexed provider, uint256 eth_amount, uint256 token_amount);
    event Transfer(address indexed _from, address indexed _to, uint256 _value);
    event Approval(address indexed _owner, address indexed _spender, uint256 _value);

    // State variables
    bytes32 public name = 0x556e697377617020563100000000000000000000000000000000000000000000; // "Uniswap V1"
    bytes32 public symbol = 0x554e492d56310000000000000000000000000000000000000000000000000000; // "UNI-V1"
    uint256 public decimals = 18;
    uint256 public totalSupply;
    mapping(address => uint256) public balances;
    mapping(address => mapping(address => uint256)) public allowances;
    address public token;
    address public factory;

    function setup(address token_addr) external {
        require(factory == address(0) && token == address(0), "Already initialized");
        require(token_addr != address(0), "Invalid token");
        factory = msg.sender;
        token = token_addr;
    }

    function addLiquidity(uint256 min_liquidity, uint256 max_tokens, uint256 deadline) 
        external 
        payable 
        returns (uint256) 
    {
        require(deadline > block.timestamp, "Deadline passed");
        require(max_tokens > 0 && msg.value > 0, "Invalid amounts");
        
        uint256 total_liquidity = totalSupply;
        
        if (total_liquidity > 0) {
            require(min_liquidity > 0, "Min liquidity required");
            uint256 eth_reserve = address(this).balance - msg.value;
            uint256 token_reserve = IERC20(token).balanceOf(address(this));
            uint256 token_amount = (msg.value * token_reserve) / eth_reserve + 1;
            uint256 liquidity_minted = (msg.value * total_liquidity) / eth_reserve;
            
            require(max_tokens >= token_amount, "Exceeds max tokens");
            require(liquidity_minted >= min_liquidity, "Insufficient liquidity");
            
            balances[msg.sender] += liquidity_minted;
            totalSupply = total_liquidity + liquidity_minted;
            
            require(IERC20(token).transferFrom(msg.sender, address(this), token_amount), "Transfer failed");
            
            emit AddLiquidity(msg.sender, msg.value, token_amount);
            emit Transfer(address(0), msg.sender, liquidity_minted);
            
            return liquidity_minted;
        } else {
            require(factory != address(0) && token != address(0), "Not initialized");
            require(msg.value >= 1000000000, "Min ETH required");
            
            uint256 token_amount = max_tokens;
            uint256 initial_liquidity = address(this).balance;
            
            totalSupply = initial_liquidity;
            balances[msg.sender] = initial_liquidity;
            
            require(IERC20(token).transferFrom(msg.sender, address(this), token_amount), "Transfer failed");
            
            emit AddLiquidity(msg.sender, msg.value, token_amount);
            emit Transfer(address(0), msg.sender, initial_liquidity);
            
            return initial_liquidity;
        }
    }

    function removeLiquidity(uint256 amount, uint256 min_eth, uint256 min_tokens, uint256 deadline) 
        external 
        returns (uint256, uint256) 
    {
        require(amount > 0 && deadline > block.timestamp, "Invalid parameters");
        require(min_eth > 0 && min_tokens > 0, "Min amounts required");
        
        uint256 total_liquidity = totalSupply;
        require(total_liquidity > 0, "No liquidity");
        
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        uint256 eth_amount = (amount * address(this).balance) / total_liquidity;
        uint256 token_amount = (amount * token_reserve) / total_liquidity;
        
        require(eth_amount >= min_eth, "Insufficient ETH");
        require(token_amount >= min_tokens, "Insufficient tokens");
        
        balances[msg.sender] -= amount;
        totalSupply = total_liquidity - amount;
        
        (bool success, ) = msg.sender.call{value: eth_amount}("");
        require(success, "ETH transfer failed");
        
        require(IERC20(token).transfer(msg.sender, token_amount), "Token transfer failed");
        
        emit RemoveLiquidity(msg.sender, eth_amount, token_amount);
        emit Transfer(msg.sender, address(0), amount);
        
        return (eth_amount, token_amount);
    }

    function getInputPrice(uint256 input_amount, uint256 input_reserve, uint256 output_reserve) 
        private 
        pure 
        returns (uint256) 
    {
        require(input_reserve > 0 && output_reserve > 0, "Invalid reserves");
        uint256 input_amount_with_fee = input_amount * 997;
        uint256 numerator = input_amount_with_fee * output_reserve;
        uint256 denominator = (input_reserve * 1000) + input_amount_with_fee;
        return numerator / denominator;
    }

    function getOutputPrice(uint256 output_amount, uint256 input_reserve, uint256 output_reserve) 
        private 
        pure 
        returns (uint256) 
    {
        require(input_reserve > 0 && output_reserve > 0, "Invalid reserves");
        uint256 numerator = input_reserve * output_amount * 1000;
        uint256 denominator = (output_reserve - output_amount) * 997;
        return numerator / denominator + 1;
    }

    function ethToTokenInput(uint256 eth_sold, uint256 min_tokens, uint256 deadline, address buyer, address recipient) 
        private 
        returns (uint256) 
    {
        require(deadline >= block.timestamp, "Deadline passed");
        require(eth_sold > 0 && min_tokens > 0, "Invalid amounts");
        
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        uint256 tokens_bought = getInputPrice(eth_sold, address(this).balance - eth_sold, token_reserve);
        
        require(tokens_bought >= min_tokens, "Insufficient tokens");
        require(IERC20(token).transfer(recipient, tokens_bought), "Transfer failed");
        
        emit TokenPurchase(buyer, eth_sold, tokens_bought);
        return tokens_bought;
    }

    function ethToTokenSwapInput(uint256 min_tokens, uint256 deadline) 
        external 
        payable 
        returns (uint256) 
    {
        return ethToTokenInput(msg.value, min_tokens, deadline, msg.sender, msg.sender);
    }

    function ethToTokenTransferInput(uint256 min_tokens, uint256 deadline, address recipient) 
        external 
        payable 
        returns (uint256) 
    {
        require(recipient != address(this) && recipient != address(0), "Invalid recipient");
        return ethToTokenInput(msg.value, min_tokens, deadline, msg.sender, recipient);
    }

    function ethToTokenOutput(uint256 tokens_bought, uint256 max_eth, uint256 deadline, address buyer, address recipient) 
        private 
        returns (uint256) 
    {
        require(deadline >= block.timestamp, "Deadline passed");
        require(tokens_bought > 0 && max_eth > 0, "Invalid amounts");
        
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        uint256 eth_sold = getOutputPrice(tokens_bought, address(this).balance - max_eth, token_reserve);
        
        uint256 eth_refund = max_eth - eth_sold;
        if (eth_refund > 0) {
            (bool success, ) = buyer.call{value: eth_refund}("");
            require(success, "ETH refund failed");
        }
        
        require(IERC20(token).transfer(recipient, tokens_bought), "Transfer failed");
        
        emit TokenPurchase(buyer, eth_sold, tokens_bought);
        return eth_sold;
    }

    function ethToTokenSwapOutput(uint256 tokens_bought, uint256 deadline) 
        external 
        payable 
        returns (uint256) 
    {
        return ethToTokenOutput(tokens_bought, msg.value, deadline, msg.sender, msg.sender);
    }

    function ethToTokenTransferOutput(uint256 tokens_bought, uint256 deadline, address recipient) 
        external 
        payable 
        returns (uint256) 
    {
        require(recipient != address(this) && recipient != address(0), "Invalid recipient");
        return ethToTokenOutput(tokens_bought, msg.value, deadline, msg.sender, recipient);
    }

    // Pricing functions
    function getEthToTokenInputPrice(uint256 eth_sold) external view returns (uint256) {
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        return getInputPrice(eth_sold, address(this).balance - eth_sold, token_reserve);
    }

    function getEthToTokenOutputPrice(uint256 tokens_bought) external view returns (uint256) {
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        return getOutputPrice(tokens_bought, address(this).balance, token_reserve);
    }

    function getTokenToEthInputPrice(uint256 tokens_sold) external view returns (uint256) {
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        return getInputPrice(tokens_sold, token_reserve, address(this).balance);
    }

    function getTokenToEthOutputPrice(uint256 eth_bought) external view returns (uint256) {
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        return getOutputPrice(eth_bought, token_reserve, address(this).balance);
    }

    // Token to ETH functions
    function tokenToEthInput(uint256 tokens_sold, uint256 min_eth, uint256 deadline, address buyer, address recipient) 
        private 
        returns (uint256) 
    {
        require(deadline >= block.timestamp, "Deadline passed");
        require(tokens_sold > 0 && min_eth > 0, "Invalid amounts");
        
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        uint256 eth_bought = getInputPrice(tokens_sold, token_reserve, address(this).balance);
        
        require(eth_bought >= min_eth, "Insufficient ETH");
        require(IERC20(token).transferFrom(buyer, address(this), tokens_sold), "Transfer failed");
        
        (bool success, ) = recipient.call{value: eth_bought}("");
        require(success, "ETH transfer failed");
        
        emit EthPurchase(buyer, tokens_sold, eth_bought);
        return eth_bought;
    }

    function tokenToEthSwapInput(uint256 tokens_sold, uint256 min_eth, uint256 deadline) 
        external 
        returns (uint256) 
    {
        return tokenToEthInput(tokens_sold, min_eth, deadline, msg.sender, msg.sender);
    }

    function tokenToEthTransferInput(uint256 tokens_sold, uint256 min_eth, uint256 deadline, address recipient) 
        external 
        returns (uint256) 
    {
        require(recipient != address(this) && recipient != address(0), "Invalid recipient");
        return tokenToEthInput(tokens_sold, min_eth, deadline, msg.sender, recipient);
    }

    function tokenToEthOutput(uint256 eth_bought, uint256 max_tokens, uint256 deadline, address buyer, address recipient) 
        private 
        returns (uint256) 
    {
        require(deadline >= block.timestamp, "Deadline passed");
        require(eth_bought > 0 && max_tokens > 0, "Invalid amounts");
        
        uint256 token_reserve = IERC20(token).balanceOf(address(this));
        uint256 tokens_sold = getOutputPrice(eth_bought, token_reserve, address(this).balance);
        
        require(tokens_sold <= max_tokens, "Exceeds max tokens");
        require(IERC20(token).transferFrom(buyer, address(this), tokens_sold), "Transfer failed");
        
        (bool success, ) = recipient.call{value: eth_bought}("");
        require(success, "ETH transfer failed");
        
        emit EthPurchase(buyer, tokens_sold, eth_bought);
        return tokens_sold;
    }

    function tokenToEthSwapOutput(uint256 eth_bought, uint256 max_tokens, uint256 deadline) 
        external 
        returns (uint256) 
    {
        return tokenToEthOutput(eth_bought, max_tokens, deadline, msg.sender, msg.sender);
    }

    function tokenToEthTransferOutput(uint256 eth_bought, uint256 max_tokens, uint256 deadline, address recipient) 
        external 
        returns (uint256) 
    {
        require(recipient != address(this) && recipient != address(0), "Invalid recipient");
        return tokenToEthOutput(eth_bought, max_tokens, deadline, msg.sender, recipient);
    }

    function tokenAddress() external view returns (address) {
        return token;
    }

    function factoryAddress() external view returns (address) {
        return factory;
    }

    // ERC20 functions for the UNI token
    function balanceOf(address owner) external view returns (uint256) {
        return balances[owner];
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        require(balances[msg.sender] >= amount, "Insufficient balance");
        balances[msg.sender] -= amount;
        balances[to] += amount;
        emit Transfer(msg.sender, to, amount);
        return true;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowances[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function allowance(address owner, address spender) external view returns (uint256) {
        return allowances[owner][spender];
    }

    // Fallback function for ETH to token swaps
    receive() external payable {
        ethToTokenInput(msg.value, 1, block.timestamp, msg.sender, msg.sender);
    }
} 