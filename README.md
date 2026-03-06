
MortDAO is a decentralized autonomous organization that provides collective lender protection through blockchain-based mortgage insurance. This system allows lenders to pool resources, share risk, and collectively manage mortgage insurance claims through transparent, on-chain governance.

## Core Features

### Insurance Pool Management
- **Premium Collection**: Lenders contribute insurance premiums based on their loan portfolio
- **Pool Capitalization**: Collective fund that grows through premiums and potential investment returns
- **Dynamic Risk Assessment**: Premium rates adjust based on pool utilization and risk metrics

### Claim Processing
- **Decentralized Claims**: Lenders can file claims for defaulted mortgages
- **Voting Mechanism**: DAO members vote on claim validity and payout amounts
- **Automated Disbursement**: Approved claims are paid directly from the insurance pool

### Governance System
- **Member Voting Rights**: Voting power proportional to stake in the insurance pool
- **Policy Proposals**: Members can propose changes to coverage terms, premium rates, and payout limits
- **Threshold-Based Decisions**: Configurable quorum and approval thresholds for different decision types

### Risk Management
- **Exposure Limits**: Maximum coverage per lender and per claim
- **Reserve Requirements**: Minimum pool balance maintained for solvency
- **Performance Tracking**: Historical data on claims, payouts, and pool health

## System Architecture

The smart contract manages:
- Member registration and stake tracking
- Premium collection and pool accounting
- Claim submission and validation
- Voting processes and proposal execution
- Payout calculations and distributions

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
clarinet check
clarinet test
```

### Usage

Members interact with the contract through:
1. Joining the DAO by staking tokens
2. Paying periodic insurance premiums
3. Filing claims when borrowers default
4. Voting on pending claims and governance proposals
5. Withdrawing available funds or claim payouts

## Technical Details

- **Language**: Clarity
- **Platform**: Stacks Blockchain
- **Consensus**: Proof of Transfer (PoX)

## Security Considerations

- All member stakes and premiums are locked in the contract
- Claims require majority approval before payout
- Emergency pause mechanism for critical issues
- Time-locks on governance changes to prevent rushed decisions

## License

MIT License
