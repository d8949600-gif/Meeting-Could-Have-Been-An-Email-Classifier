# Meeting-Could-Have-Been-An-Email-Classifier

A smart contract system built on the Stacks blockchain using Clarity that uses machine learning principles to retroactively score whether meetings were necessary or could have been handled via email.

## Overview

This project implements a decentralized meeting evaluation system that tracks meeting metadata and calculates relevance scores. The system helps organizations and individuals identify patterns in their meeting culture and make data-driven decisions about when synchronous communication is truly necessary.

## Features

### Action Item Amnesia Predictor
- Calculates probability scores for action item recall
- Tracks meeting outcomes and follow-up completion rates
- Provides historical data on decision retention
- Generates amnesia risk scores based on meeting characteristics

### Multitasking Subterfuge Monitor
- Monitors engagement indicators during meetings
- Tracks attention metrics and distraction patterns
- Calculates genuine participation scores
- Identifies meetings with high multitasking rates

## Smart Contracts

### 1. action-item-amnesia-predictor.clar
Manages the prediction and tracking of action item recall rates. This contract stores meeting data, calculates amnesia probability scores, and maintains historical records of meeting outcomes.

**Key Functions:**
- Record meeting metadata and action items
- Calculate amnesia probability based on meeting duration, participant count, and historical data
- Track action item completion rates
- Generate retrospective analysis reports

### 2. multitasking-subterfuge-monitor.clar
Tracks engagement metrics and identifies when meeting participants are likely multitasking or disengaged. Uses behavioral patterns to calculate authentic engagement scores.

**Key Functions:**
- Record engagement indicators (tab switches, response times, interaction patterns)
- Calculate engagement scores using weighted metrics
- Track individual and aggregate distraction patterns
- Generate meeting attention reports

## Architecture

The system uses two independent smart contracts that work together conceptually but don't require cross-contract calls:

```
Meeting Evaluation System
│
├── action-item-amnesia-predictor
│   ├── Meeting records storage
│   ├── Amnesia probability calculation
│   └── Historical analysis
│
└── multitasking-subterfuge-monitor
    ├── Engagement metrics tracking
    ├── Distraction pattern analysis
    └── Attention score calculation
```

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Stacks wallet for deployment

### Installation

1. Clone the repository:
```bash
git clone https://github.com/d8949600-gif/Meeting-Could-Have-Been-An-Email-Classifier.git
cd Meeting-Could-Have-Been-An-Email-Classifier
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
```

### Development

Create a new contract:
```bash
clarinet contract new <contract-name>
```

Run the Clarinet console:
```bash
clarinet console
```

Deploy to testnet:
```bash
clarinet deploy --testnet
```

## Contract Interactions

### Recording a Meeting (action-item-amnesia-predictor)
```clarity
(contract-call? .action-item-amnesia-predictor record-meeting 
  u60 ;; duration in minutes
  u8  ;; participant count
  u5  ;; action items count
)
```

### Tracking Engagement (multitasking-subterfuge-monitor)
```clarity
(contract-call? .multitasking-subterfuge-monitor record-engagement
  u45 ;; tab switches
  u3  ;; response delay score
  u12 ;; interaction count
)
```

## Data Models

### Meeting Record
- Meeting ID (unique identifier)
- Duration (minutes)
- Participant count
- Action items count
- Timestamp
- Amnesia probability score
- Outcome tracked (boolean)

### Engagement Record
- Session ID (unique identifier)
- Meeting reference
- Tab switch count
- Response delays
- Interaction frequency
- Engagement score
- Timestamp

## Testing

The project includes comprehensive test suites for both contracts:

```bash
npm test
```

Test files are located in the `tests/` directory and cover:
- Contract deployment
- Function calls and state changes
- Edge cases and error conditions
- Score calculation accuracy
- Data integrity

## Contributing

Contributions are welcome! Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## Use Cases

- **Organizations**: Audit meeting culture and identify unnecessary meetings
- **Teams**: Make data-driven decisions about meeting frequency
- **Individuals**: Track personal meeting effectiveness
- **Consultants**: Provide objective meeting efficiency analysis
- **Researchers**: Study organizational communication patterns

## Technical Details

- **Language**: Clarity (Stacks blockchain smart contract language)
- **Blockchain**: Stacks (Bitcoin-secured)
- **Testing Framework**: Vitest
- **Development Tool**: Clarinet

## Security Considerations

- All meeting data is stored on-chain with participant consent
- Access controls ensure only authorized parties can record data
- Privacy settings allow anonymous participation tracking
- No personally identifiable information required

## Roadmap

- [ ] Integration with calendar APIs
- [ ] Machine learning model improvements
- [ ] Multi-organization benchmarking
- [ ] Real-time engagement tracking
- [ ] Mobile application for meeting scoring
- [ ] Dashboard analytics and visualizations

## License

MIT License - See LICENSE file for details

## Support

For questions, issues, or feature requests, please open an issue on GitHub.

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem. Thanks to the Stacks community for their support and tools.
