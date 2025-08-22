# Workdeal - Job Contract NFTs

A Stacks smart contract for creating immutable freelance contracts with milestone-based payments and dispute resolution.

## Features

- **NFT Contracts**: Each job contract is minted as an NFT to the freelancer
- **Milestone System**: Break contracts into trackable milestones with deadlines and payments
- **Escrow Payments**: Client funds are held securely until milestone completion
- **Dispute Resolution**: Built-in dispute mechanism with admin resolution
- **Immutable Terms**: Contract details cannot be changed once created

## Contract Functions

### Core Functions

**`create-contract`**
Creates a new job contract NFT with escrow funding.
```clarity
(create-contract freelancer-principal title description total-amount)
```

**`add-milestone`**
Adds milestones to an active contract (client only).
```clarity
(add-milestone contract-id description amount deadline-block)
```

### Milestone Management

**`complete-milestone`**
Marks a milestone as completed (freelancer only).
```clarity
(complete-milestone contract-id milestone-id)
```

**`approve-milestone`**
Approves and pays for a completed milestone (client only).
```clarity
(approve-milestone contract-id milestone-id)
```

**`reject-milestone`**
Rejects a completed milestone, returning it to pending (client only).
```clarity
(reject-milestone contract-id milestone-id)
```

### Contract Management

**`complete-contract`**
Marks contract as complete and refunds remaining balance (client only).
```clarity
(complete-contract contract-id)
```

**`raise-dispute`**
Raises a dispute for contract resolution (client or freelancer).
```clarity
(raise-dispute contract-id reason)
```

**`resolve-dispute`**
Resolves disputes with fund distribution (admin only).
```clarity
(resolve-dispute contract-id resolution client-refund-percent)
```

### Read-Only Functions

- `get-contract(contract-id)` - Get contract details
- `get-milestone(contract-id, milestone-id)` - Get milestone details
- `get-milestone-count(contract-id)` - Get total milestones for contract
- `get-contract-balance(contract-id)` - Get remaining contract balance
- `get-dispute(contract-id)` - Get dispute information
- `get-last-contract-id()` - Get the latest contract ID

## Usage Flow

1. **Client creates contract**: Calls `create-contract` with freelancer address, transferring total payment to escrow
2. **Freelancer receives NFT**: Contract NFT is minted to freelancer's address
3. **Add milestones**: Client calls `add-milestone` to define work phases with deadlines and payments
4. **Work completion**: Freelancer calls `complete-milestone` when work is done
5. **Payment approval**: Client calls `approve-milestone` to release payment
6. **Contract completion**: Client calls `complete-contract` to finish and refund remaining balance

## Error Codes

- `u100` - Owner only action
- `u101` - Contract/milestone not found
- `u102` - Unauthorized access
- `u103` - Invalid milestone parameters
- `u104` - Milestone already completed
- `u105` - Insufficient funds
- `u106` - Contract already complete
- `u107` - Dispute is active
- `u108` - Invalid status transition

## Security Features

- Funds held in contract escrow until milestone approval
- Role-based access control (client/freelancer/admin)
- Dispute resolution prevents fund lockup
- Immutable contract terms prevent tampering

## Testing

Run the test suite:
```bash
npm install
npm test
```

## Deployment

Deploy using Clarinet:
```bash
clarinet deploy
```
