# 💳 Subscription Payment Smart Contract

An auto-renewing subscription payment system built on Stacks blockchain with Clarity smart contracts.

## 🚀 Features

- 💰 **Deposit-based subscriptions** - Users deposit STX tokens for automatic renewals
- 🔄 **Auto-renewal system** - Subscriptions automatically renew when expired
- ⚙️ **Configurable fees** - Contract owner can adjust service fees
- 📊 **Usage tracking** - Track payment history and renewal counts
- 🛡️ **Secure withdrawals** - Only contract owner can withdraw collected funds
- ❌ **Cancellation support** - Users can cancel and get refunded remaining deposits

## 📋 Contract Functions

### 🔧 Admin Functions
- `set-service-fee(new-fee)` - Update subscription service fee (owner only)
- `withdraw-funds(amount)` - Withdraw collected funds (owner only)

### 👤 User Functions
- `create-subscription(duration-days, deposit-amount)` - Create new subscription with deposit
- `add-deposit(additional-amount)` - Add more funds to existing subscription
- `toggle-auto-renew()` - Enable/disable automatic renewals
- `cancel-subscription()` - Cancel subscription and get refund
- `process-renewal(subscriber)` - Process renewal for expired subscription

### 📖 Read-Only Functions
- `get-subscription(subscriber)` - Get subscription details
- `get-subscription-history(subscriber)` - Get payment history
- `is-subscription-active(subscriber)` - Check if subscription is active
- `get-contract-stats()` - Get contract statistics

## 💡 Usage Example

### Creating a Subscription
```clarity
;; Create 30-day subscription with 2 STX deposit
(contract-call? .subscription-payment-smart-contract create-subscription u30 u2000000)
```

### Adding More Deposit
```clarity
;; Add 1 STX to existing subscription
(contract-call? .subscription-payment-smart-contract add-deposit u1000000)
```

### Checking Subscription Status
```clarity
;; Check if user has active subscription
(contract-call? .subscription-payment-smart-contract is-subscription-active 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 🔧 Configuration

- **Minimum deposit**: 1 STX (1,000,000 microSTX)
- **Default service fee**: 0.1 STX (100,000 microSTX)
- **Blocks per day**: 144 (average Stacks block time)
- **Default subscription**: 30 days

## 🏗️ Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- Node.js and npm

### Setup
```bash
clarinet new subscription-project
cd subscription-project
# Copy contract files
clarinet check
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## 📊 Contract Statistics

The contract tracks:
- Total active subscribers
- Contract balance
- Current service fee
- Block height information

## 🔒 Security Features

- Owner-only administrative functions
- Input validation on all public functions
- Safe STX transfer handling
- Balance verification before operations
- Auto-renewal protection against insufficient funds

## 📝 License

MIT License - Feel free to use and modify!
