
A blockchain-based cooperative management system that enables decentralized governance, transparent funding allocation, and measurable social impact tracking for cooperative enterprises.

## Overview

This smart contract provides the foundational infrastructure for cooperative organizations to operate autonomously on the blockchain. Members can participate in democratic decision-making, propose and fund initiatives, and track the social impact of their collective efforts.

## Core Features

### Member Management
- Member registration with stake-based participation
- Role-based permissions (member, admin)
- Membership status tracking and management

### Democratic Voting System
- Proposal creation for funding requests and governance decisions
- Weighted voting based on member stake
- Configurable voting periods and quorum requirements
- Multiple proposal types: funding, governance, impact milestone

### Treasury Management
- Pooled fund deposits and tracking
- Transparent allocation to approved proposals
- Withdrawal mechanisms for approved initiatives
- Real-time treasury balance monitoring

### Impact Tracking
- Milestone-based impact measurement
- Verifiable impact reports linked to funded initiatives
- Historical impact data preservation
- Quantifiable social outcome metrics

### Governance Features
- Adjustable voting thresholds
- Quorum requirements for proposal validity
- Emergency pause functionality
- Member stake adjustments

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Contract Type**: Single-file implementation
- **Testing Framework**: Clarinet

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm (for testing)

### Installation

```bash
cd social-enterprise-dao
clarinet check
```

### Running Tests

```bash
npm test
```

## Contract Functions

### Public Functions
- `register-member`: Join the cooperative with initial stake
- `create-proposal`: Submit new proposals for voting
- `cast-vote`: Vote on active proposals
- `execute-proposal`: Finalize approved proposals
- `deposit-funds`: Contribute to the treasury
- `record-impact`: Log impact milestones
- `update-member-stake`: Adjust member participation level

### Read-Only Functions
- `get-member`: Retrieve member information
- `get-proposal`: Fetch proposal details
- `get-treasury-balance`: Check available funds
- `get-impact-record`: View impact achievements
- `is-proposal-passed`: Check proposal status

## Security Considerations

- Only registered members can participate in governance
- Stake requirements prevent spam proposals
- Time-locked voting prevents manipulation
- Admin functions restricted to authorized addresses
- Treasury withdrawals require proposal approval

## License

MIT

## Contributing

Contributions welcome. Please ensure all contracts pass `clarinet check` before submitting.
