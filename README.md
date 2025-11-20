# Clarity IP Licensing Hub

A blockchain-based intellectual property licensing platform built on the Stacks blockchain using Clarity smart contracts. This system empowers creators to manage licensing for music, art, photography, and inventions with automated royalty distribution.

## Overview

The Clarity IP Licensing Hub provides a decentralized solution for creators to:
- Issue licenses for their intellectual property
- Track usage through NFT-based licensing
- Automatically split and distribute royalty payments
- Maintain transparent records of all licensing activities

## Features

### Automated Royalty Management
- Transparent royalty calculation and distribution
- Multi-party revenue splits
- Automated settlement processes
- Usage-based licensing tracking

### NFT-Based Licensing
- Each license is represented as an NFT
- Verifiable ownership and transfer history
- Built-in expiration and renewal mechanisms
- Support for multiple license types

### Creator Empowerment
- Direct control over licensing terms
- Flexible pricing models
- Automated payments
- Real-time revenue tracking

## Smart Contracts

### royalty-settlement-manager
The core contract that handles:
- License issuance and management
- Royalty allocation and distribution
- NFT-based usage tracking
- Automated revenue splits between multiple parties

## Technology Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Tool**: Clarinet
- **Testing Framework**: Vitest

## Getting Started

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) installed
- Node.js and npm

### Installation

1. Clone the repository:
```bash
git clone https://github.com/Anthonylucusmia/clarity-ip-licensing-hub.git
cd clarity-ip-licensing-hub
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

## Project Structure

```
clarity-ip-licensing-hub/
├── contracts/              # Clarity smart contracts
├── tests/                  # Contract tests
├── settings/               # Network configurations
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml          # Clarinet configuration
└── package.json           # Node.js dependencies
```

## Use Cases

### Music Licensing
Artists can license their music with automated royalty splits between composers, performers, and producers.

### Art and Photography
Visual artists can issue limited or unlimited licenses for their work with usage tracking.

### Patent and Invention Licensing
Inventors can manage licensing agreements with automated payment distribution to multiple stakeholders.

## Development

### Creating New Contracts
```bash
clarinet contract new <contract-name>
```

### Testing
```bash
clarinet test
npm test
```

### Deployment
Deploy to Stacks testnet or mainnet using Clarinet deployment plans.

## Contributing

Contributions are welcome! Please ensure all contracts pass `clarinet check` before submitting pull requests.

## License

This project is open source and available under the MIT License.

## Contact

For questions or support, please open an issue on GitHub.

---

**Built with Clarity on Stacks** - Empowering creators through decentralized IP licensing.
