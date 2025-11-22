# AgendaVote

Collaborative conference agenda voting platform enabling workshop prioritization and session scheduling through multi-round voting and escrow-based program commitment.

## Overview

AgendaVote is a decentralized application built on the Stacks blockchain that facilitates democratic conference agenda planning. It allows participants to propose sessions, vote on workshops using weighted preferences, and commit to attendance through a transparent escrow mechanism. This ensures that the most desired sessions are prioritized and participants are genuinely committed to attending.

## Features

- **Session Proposals**: Community members can propose conference sessions with titles, descriptions, and participant limits
- **Multi-Round Voting**: Support for multiple voting rounds to refine session priorities over time
- **Weighted Voting**: Participants can express preference intensity with vote weights from 1-5
- **Escrow-Based Commitment**: Attendees deposit STX tokens to commit to sessions, ensuring serious participation
- **Attendance Verification**: Organizers can mark attendance to enable escrow refunds
- **Role-Based Access Control**: Distinction between contract owner, organizers, and general participants
- **Session Management**: Track participant counts, vote totals, and session status
- **Transparent Vote Tracking**: All votes and commitments are recorded on-chain

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity v3
- **Contract Name**: AgendaVote
- **Version**: 1.0.0
- **Default Escrow Amount**: 1 STX (1,000,000 micro-STX)

### Contract Architecture

The smart contract utilizes the following data structures:

- **Sessions**: Store session proposals with metadata and participant tracking
- **Voting Rounds**: Time-bound voting periods with start/end block heights
- **Session Votes**: Aggregate vote counts and weighted scores per session per round
- **User Votes**: Individual vote records to prevent double-voting
- **User Escrow**: Track escrow deposits and withdrawal status
- **Session Participants**: Record participant commitment and attendance
- **Organizers**: Authorized users with administrative privileges

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed (for local development and testing)
- [Stacks Wallet](https://www.hiro.so/wallet) (for deployment and interaction)
- Node.js and npm (optional, for additional tooling)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd AgendaVote
```

2. Navigate to the contract directory:
```bash
cd AgendaVote_contract
```

3. Check the contract syntax:
```bash
clarinet check
```

4. Run the Clarinet console for testing:
```bash
clarinet console
```

## Usage Examples

### Propose a Session

Any participant can propose a new session:

```clarity
(contract-call? .AgendaVote propose-session
  "Introduction to Clarity Smart Contracts"
  u"Learn the fundamentals of writing secure smart contracts on Stacks"
  u50
)
```

Returns the new session ID.

### Create a Voting Round (Organizer Only)

Organizers can create voting rounds with a specified duration:

```clarity
(contract-call? .AgendaVote create-voting-round u144)
```

Creates a voting round lasting 144 blocks (approximately 24 hours). Returns the round ID.

### Vote for a Session

Participants vote with a weight between 1-5:

```clarity
(contract-call? .AgendaVote vote-for-session u0 u0 u5)
```

Parameters: session-id, round-id, vote-weight (1-5)

### Commit to Attending a Session

Commit by depositing escrow:

```clarity
(contract-call? .AgendaVote commit-to-session u0)
```

This transfers the escrow amount (default 1 STX) to the contract.

### Mark Attendance (Organizer Only)

After a session concludes, organizers mark attendance:

```clarity
(contract-call? .AgendaVote mark-attendance u0 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Withdraw Escrow

Participants who attended can withdraw their escrow:

```clarity
(contract-call? .AgendaVote withdraw-escrow u0)
```

## Contract Functions Documentation

### Public Functions

#### Administrative Functions

- **add-organizer(principal)**: Add a new organizer (owner only)
- **remove-organizer(principal)**: Remove an organizer (owner only)
- **set-escrow-amount(uint)**: Update the required escrow amount (organizers only)

#### Voting Round Management

- **create-voting-round(duration-blocks)**: Create a new voting round (organizers only)
- **close-voting-round(round-id)**: Manually close a voting round (organizers only)

#### Session Management

- **propose-session(title, description, max-participants)**: Create a new session proposal
  - title: ASCII string up to 100 characters
  - description: UTF-8 string up to 500 characters
  - max-participants: Maximum number of participants
  - Returns: session-id

- **deactivate-session(session-id)**: Deactivate a session (proposer or organizers only)

#### Voting and Commitment

- **vote-for-session(session-id, round-id, vote-weight)**: Cast a weighted vote
  - vote-weight: Integer from 1-5
  - Cannot vote twice for the same session in the same round

- **commit-to-session(session-id)**: Deposit escrow to commit to attending
  - Transfers escrow amount to contract
  - Session must not be full
  - Cannot commit twice to the same session

- **mark-attendance(session-id, participant)**: Mark participant attendance (organizers only)

- **withdraw-escrow(session-id)**: Withdraw escrow after attendance confirmation
  - Must have attended the session
  - Cannot withdraw twice

### Read-Only Functions

- **is-organizer(address)**: Check if an address is an authorized organizer
- **is-round-active(round-id)**: Check if a voting round is currently active
- **get-session(session-id)**: Retrieve session details
- **get-voting-round(round-id)**: Retrieve voting round information
- **get-session-votes(session-id, round-id)**: Get vote counts for a session in a round
- **get-user-vote(voter, session-id, round-id)**: Get a specific user's vote
- **get-user-escrow(user, session-id)**: Get user's escrow status for a session
- **get-participant-status(session-id, participant)**: Get participant attendance status
- **get-escrow-amount()**: Get current escrow amount requirement
- **get-current-round-id()**: Get the current active round ID
- **get-next-session-id()**: Get the next session ID that will be assigned

## Deployment Guide

### Local Deployment (Devnet)

1. Start a local Clarinet devnet:
```bash
clarinet integrate
```

2. Deploy the contract in the Clarinet console:
```clarity
::deploy_contract AgendaVote
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply --testnet
```

3. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy with Clarinet:
```bash
clarinet deployments apply --mainnet
```

4. Initialize the contract by adding organizers:
```clarity
(contract-call? .AgendaVote add-organizer '<organizer-principal>)
```

## Security Notes

### Access Control

- **Contract Owner**: Has exclusive rights to add/remove organizers
- **Organizers**: Can create voting rounds, close rounds, set escrow amounts, and mark attendance
- **Session Proposers**: Can deactivate their own sessions
- **Participants**: Can propose sessions, vote, and commit to sessions

### Important Security Considerations

1. **Double-Voting Prevention**: The contract prevents users from voting multiple times for the same session in the same round

2. **Escrow Protection**:
   - Escrow can only be withdrawn after attendance is marked by an organizer
   - Withdrawn flag prevents double-withdrawal
   - Escrow transfers are atomic operations

3. **Session Capacity**: The contract enforces maximum participant limits to prevent overcrowding

4. **Voting Round Integrity**: Rounds have defined start and end heights; votes are only accepted during active periods

5. **Authorization Checks**: All administrative functions verify caller permissions before execution

### Known Limitations

- Once a vote is cast, it cannot be changed or retracted
- Escrow amounts are uniform across all sessions (not per-session configurable)
- No built-in mechanism for partial escrow refunds
- Session proposals cannot be edited after creation
- Attendance marking is manual and requires organizer intervention

### Best Practices

1. **Organizer Trust**: Only add trusted organizers as they control attendance verification
2. **Escrow Amount**: Set appropriate escrow amounts based on conference value and participant base
3. **Voting Duration**: Choose round durations that give adequate time for participation
4. **Session Limits**: Set realistic max-participants values based on venue capacity
5. **Testing**: Thoroughly test all workflows on testnet before mainnet deployment

## Error Codes

- `u100`: Owner-only function
- `u101`: Resource not found
- `u102`: Resource already exists
- `u103`: Unauthorized access
- `u104`: Voting round closed
- `u105`: Voting round not started
- `u106`: Already voted in this round
- `u107`: Insufficient escrow
- `u108`: Invalid round
- `u109`: Session at full capacity
- `u110`: Not a participant
- `u111`: Invalid vote weight (must be 1-5)

## Contributing

Contributions are welcome. Please ensure all changes pass Clarinet checks and include appropriate test coverage.

## License

This project is provided as-is for conference agenda management on the Stacks blockchain.

## Support

For issues, questions, or contributions, please open an issue in the repository or contact the development team.
