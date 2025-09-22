# BTCInsurance

BTCInsurance is a cross-chain AMM liquidity pool for Bitcoin transaction insurance on Stacks. This decentralized insurance protocol provides coverage for Bitcoin transactions through an automated market maker mechanism with liquidity pools.

## Features

- **Bitcoin Transaction Insurance**: Purchase insurance policies for Bitcoin transactions with customizable coverage amounts
- **Automated Market Maker (AMM)**: Swap between STX and insurance tokens with constant product formula
- **Liquidity Pool Management**: Add and remove liquidity to earn fees from trading and insurance premiums
- **NFT Policy Certificates**: Each insurance policy is represented as a unique NFT
- **Cross-chain Coverage**: Insure Bitcoin transactions while operating on the Stacks blockchain
- **Premium Calculation**: Risk-based premium calculation based on coverage amount and BTC value
- **Claim Processing**: Simplified claim submission and processing system
- **Protocol Fees**: Configurable protocol fee structure for sustainable operations

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity v2
- **Epoch**: 2.5
- **Token Standards**:
  - Fungible Token (SIP-010) for insurance tokens
  - Non-Fungible Token (SIP-009) for insurance policies
- **Precision**: 6 decimal places (1,000,000)
- **Maximum Slippage**: 5% (5000 basis points)
- **Protocol Fee**: 0.3% (300 basis points)
- **Policy Duration**: ~2 weeks (2016 blocks)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- [Node.js](https://nodejs.org/) v18+
- [TypeScript](https://www.typescriptlang.org/) v5.3+

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd BTCInsurance
```

2. Navigate to the contract directory:
```bash
cd BTCInsurance_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Run tests with coverage:
```bash
npm run test:report
```

## Usage Examples

### Initialize Pool (Owner Only)

```clarity
;; Initialize the AMM pool with initial STX and token reserves
(contract-call? .BTCInsurance initialize-pool u1000000 u1000000)
```

### Add Liquidity

```clarity
;; Add 100 STX and allow up to 150 tokens for slippage
(contract-call? .BTCInsurance add-liquidity u100000000 u150000000)
```

### Purchase Insurance

```clarity
;; Purchase insurance for 1 BTC transaction with 1.5 BTC coverage
(contract-call? .BTCInsurance purchase-insurance
  u100000000  ;; 1 BTC in satoshis
  u150000000  ;; 1.5 BTC coverage
  0x1234567890abcdef1234567890abcdef12345678) ;; BTC transaction ID
```

### Submit Insurance Claim

```clarity
;; Submit a claim for policy ID 1 with claim amount
(contract-call? .BTCInsurance submit-claim u1 u50000000)
```

### Swap STX for Insurance Tokens

```clarity
;; Swap 10 STX for insurance tokens with minimum 5 tokens expected
(contract-call? .BTCInsurance swap-stx-for-tokens u10000000 u5000000)
```

### Remove Liquidity

```clarity
;; Remove 1000 liquidity tokens from the pool
(contract-call? .BTCInsurance remove-liquidity u1000)
```

## Contract Functions Documentation

### Public Functions

#### Pool Management

- **`initialize-pool(initial-stx: uint, initial-tokens: uint)`**
  - Initializes the AMM pool with initial reserves
  - Only callable by contract owner
  - Returns: `(response uint uint)`

- **`add-liquidity(stx-amount: uint, max-tokens: uint)`**
  - Adds liquidity to the pool and mints liquidity tokens
  - Parameters: STX amount to add, maximum tokens willing to provide
  - Returns: `(response uint uint)` - liquidity tokens minted

- **`remove-liquidity(liquidity-amount: uint)`**
  - Removes liquidity and burns liquidity tokens
  - Returns: `(response {stx-amount: uint, token-amount: uint} uint)`

#### Insurance Operations

- **`purchase-insurance(btc-amount: uint, coverage-amount: uint, btc-tx-id: (buff 32))`**
  - Purchases insurance policy for a Bitcoin transaction
  - Maximum coverage is 2x the BTC amount
  - Returns: `(response uint uint)` - policy ID

- **`submit-claim(policy-id: uint, claim-amount: uint)`**
  - Submits an insurance claim for a policy
  - Must be called by policy owner before expiry
  - Returns: `(response bool uint)`

- **`process-claim(policy-id: uint)`**
  - Processes a valid claim (owner/oracle only)
  - Transfers claim amount to policy holder
  - Returns: `(response uint uint)`

#### AMM Trading

- **`swap-stx-for-tokens(stx-amount: uint, min-tokens: uint)`**
  - Swaps STX for insurance tokens
  - Includes 0.3% trading fee
  - Returns: `(response uint uint)` - tokens received

- **`swap-tokens-for-stx(token-amount: uint, min-stx: uint)`**
  - Swaps insurance tokens for STX
  - Includes 0.3% trading fee
  - Returns: `(response uint uint)` - STX received

### Read-Only Functions

- **`get-policy(policy-id: uint)`** - Get insurance policy details
- **`get-claim(policy-id: uint)`** - Get claim information
- **`get-liquidity-balance(user: principal)`** - Get user's liquidity tokens
- **`get-pool-info()`** - Get current pool reserves and liquidity
- **`calculate-premium(btc-amount: uint, coverage-amount: uint)`** - Calculate insurance premium
- **`get-amount-out(amount-in: uint, reserve-in: uint, reserve-out: uint)`** - Get AMM swap quote
- **`get-liquidity-quote(stx-amount: uint)`** - Get required tokens for liquidity
- **`is-contract-enabled()`** - Check if contract is operational
- **`get-protocol-fee-rate()`** - Get current protocol fee rate

### Admin Functions (Owner Only)

- **`set-contract-enabled(enabled: bool)`** - Enable/disable contract
- **`set-protocol-fee-rate(new-rate: uint)`** - Update protocol fee (max 10%)

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and initialize:
```clarity
(contract-call? .BTCInsurance initialize-pool u1000000000 u1000000000)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`
2. Thoroughly test on testnet first
3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

## Security Notes

### Important Considerations

- **Oracle Dependency**: Claim processing currently requires manual verification by the contract owner. In production, integrate with Bitcoin oracles for automated verification
- **Slippage Protection**: All AMM operations include slippage protection with configurable maximum slippage
- **Access Control**: Critical functions are protected with owner-only access modifiers
- **Integer Overflow**: All arithmetic operations use safe math practices
- **Policy Expiry**: Insurance policies automatically expire after 2016 blocks (~2 weeks)

### Risk Factors

- **Liquidity Risk**: Pool liquidity affects swap rates and available claim funds
- **Smart Contract Risk**: Code has not been audited - use at your own risk
- **Oracle Risk**: Claim verification depends on external data sources
- **Market Risk**: Token prices may fluctuate affecting coverage value

### Recommended Security Practices

1. **Audit the Contract**: Conduct thorough security audit before mainnet deployment
2. **Test Extensively**: Use comprehensive test coverage including edge cases
3. **Gradual Rollout**: Start with limited pool sizes and coverage amounts
4. **Monitor Continuously**: Implement monitoring for unusual activity
5. **Emergency Procedures**: Establish procedures for contract upgrades or emergency stops

## Testing

Run the test suite:
```bash
npm test
```

Run tests with watch mode:
```bash
npm run test:watch
```

Generate test coverage report:
```bash
npm run test:report
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

ISC License - see package.json for details.

## Disclaimer

This software is provided as-is without any warranty. Users should conduct their own security review and testing before using in production. The developers are not responsible for any losses incurred through the use of this software.