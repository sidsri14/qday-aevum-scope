// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 {
    function transfer(address to, uint256 value) external returns (bool);
    function transferFrom(address from, address to, uint256 value) external returns (bool);
    function balanceOf(address owner) external view returns (uint256);
}

/**
 * @title MocktUSD8
 * @notice Minimal ERC-20 test stablecoin (8 decimals) for local verification.
 */
contract MocktUSD8 {
    string public name = "Test USD8";
    string public symbol = "tUSD8";
    uint8 public constant decimals = 8;
    uint256 public totalSupply;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    function mint(address to, uint256 amount) external {
        totalSupply += amount;
        balanceOf[to] += amount;
        emit Transfer(address(0), to, amount);
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        return _transfer(msg.sender, to, amount);
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        uint256 allowed = allowance[from][msg.sender];
        require(allowed >= amount, "INSUFFICIENT_ALLOWANCE");
        if (allowed != type(uint256).max) {
            allowance[from][msg.sender] = allowed - amount;
        }
        return _transfer(from, to, amount);
    }

    function _transfer(address from, address to, uint256 amount) internal returns (bool) {
        require(to != address(0), "ZERO_ADDRESS");
        require(balanceOf[from] >= amount, "INSUFFICIENT_BALANCE");
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
        return true;
    }
}

/**
 * @title AevumScopeVault
 * @notice Scoped tUSD8 stablecoin invoice escrow and agentic spending-cap vault for QDay Aevum Testnet (Chain ID 44005).
 */
contract AevumScopeVault {
    struct AgentBudget {
        uint256 maxPerTx;
        uint256 totalCap;
        uint256 spent;
        uint64 expiresAt;
        bool active;
    }

    enum InvoiceStatus {
        OPEN,
        FUNDED,
        RELEASED,
        REFUNDED
    }

    struct Invoice {
        address payer;
        address payee;
        uint256 amount;
        uint64 deadline;
        InvoiceStatus status;
        string memo;
    }

    IERC20 public immutable token;
    address public immutable owner;
    uint256 public nextInvoiceId = 1;
    uint256 private locked = 1;

    mapping(address => AgentBudget) public agentBudgets;
    mapping(uint256 => Invoice) public invoices;

    event AgentBudgetGranted(address indexed agent, uint256 maxPerTx, uint256 totalCap, uint64 expiresAt);
    event AgentRevoked(address indexed agent);
    event InvoiceCreated(uint256 indexed invoiceId, address indexed payer, address indexed payee, uint256 amount, uint64 deadline, string memo);
    event InvoiceFunded(uint256 indexed invoiceId, address indexed caller, bool byAgent);
    event InvoiceReleased(uint256 indexed invoiceId, address indexed payee, uint256 amount);
    event InvoiceRefunded(uint256 indexed invoiceId, address indexed payer, uint256 amount);

    modifier onlyOwner() {
        require(msg.sender == owner, "NOT_OWNER");
        _;
    }

    modifier nonReentrant() {
        require(locked == 1, "REENTRANT");
        locked = 2;
        _;
        locked = 1;
    }

    constructor(address tokenAddress) {
        require(tokenAddress != address(0), "ZERO_TOKEN");
        token = IERC20(tokenAddress);
        owner = msg.sender;
    }

    function grantAgentBudget(
        address agent,
        uint256 maxPerTx,
        uint256 totalCap,
        uint64 expiresAt
    ) external onlyOwner {
        require(agent != address(0), "ZERO_AGENT");
        require(maxPerTx > 0 && totalCap >= maxPerTx, "INVALID_CAPS");
        require(expiresAt > block.timestamp, "EXPIRED_TIMESTAMP");

        agentBudgets[agent] = AgentBudget({
            maxPerTx: maxPerTx,
            totalCap: totalCap,
            spent: 0,
            expiresAt: expiresAt,
            active: true
        });
        emit AgentBudgetGranted(agent, maxPerTx, totalCap, expiresAt);
    }

    function revokeAgent(address agent) external onlyOwner {
        agentBudgets[agent].active = false;
        emit AgentRevoked(agent);
    }

    function createInvoice(
        address payee,
        uint256 amount,
        uint64 deadline,
        string calldata memo
    ) external returns (uint256 invoiceId) {
        require(payee != address(0), "ZERO_PAYEE");
        require(amount > 0, "ZERO_AMOUNT");
        require(deadline > block.timestamp, "PAST_DEADLINE");

        invoiceId = nextInvoiceId++;
        invoices[invoiceId] = Invoice({
            payer: msg.sender,
            payee: payee,
            amount: amount,
            deadline: deadline,
            status: InvoiceStatus.OPEN,
            memo: memo
        });

        emit InvoiceCreated(invoiceId, msg.sender, payee, amount, deadline, memo);
    }

    function fundInvoice(uint256 invoiceId) external nonReentrant {
        Invoice storage inv = invoices[invoiceId];
        require(inv.status == InvoiceStatus.OPEN, "NOT_OPEN");
        require(msg.sender == inv.payer, "NOT_PAYER");
        require(token.transferFrom(inv.payer, address(this), inv.amount), "TRANSFER_FAILED");
        inv.status = InvoiceStatus.FUNDED;
        emit InvoiceFunded(invoiceId, msg.sender, false);
    }

    function payInvoiceAsAgent(uint256 invoiceId) external nonReentrant {
        Invoice storage inv = invoices[invoiceId];
        require(inv.status == InvoiceStatus.OPEN, "NOT_OPEN");
        require(inv.payer == owner, "PAYER_NOT_OWNER");

        AgentBudget storage budget = agentBudgets[msg.sender];
        require(budget.active, "AGENT_INACTIVE");
        require(block.timestamp <= budget.expiresAt, "BUDGET_EXPIRED");
        require(inv.amount <= budget.maxPerTx, "EXCEEDS_PER_TX_CAP");
        require(budget.spent + inv.amount <= budget.totalCap, "EXCEEDS_TOTAL_CAP");

        budget.spent += inv.amount;
        inv.status = InvoiceStatus.FUNDED;
        require(token.transferFrom(owner, address(this), inv.amount), "TRANSFER_FAILED");
        emit InvoiceFunded(invoiceId, msg.sender, true);
    }

    function releaseInvoice(uint256 invoiceId) external nonReentrant {
        Invoice storage inv = invoices[invoiceId];
        require(inv.status == InvoiceStatus.FUNDED, "NOT_FUNDED");
        require(msg.sender == inv.payer || msg.sender == owner, "UNAUTHORIZED");

        inv.status = InvoiceStatus.RELEASED;
        require(token.transfer(inv.payee, inv.amount), "PAYOUT_FAILED");
        emit InvoiceReleased(invoiceId, inv.payee, inv.amount);
    }

    function refundExpired(uint256 invoiceId) external nonReentrant {
        Invoice storage inv = invoices[invoiceId];
        require(inv.status == InvoiceStatus.FUNDED, "NOT_FUNDED");
        require(block.timestamp > inv.deadline, "NOT_EXPIRED");
        require(msg.sender == inv.payer || msg.sender == owner, "UNAUTHORIZED");

        inv.status = InvoiceStatus.REFUNDED;
        require(token.transfer(inv.payer, inv.amount), "REFUND_FAILED");
        emit InvoiceRefunded(invoiceId, inv.payer, inv.amount);
    }
}
