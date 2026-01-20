# FiberCert

A supply chain protocol that tokenizes cotton batches, ensuring on-chain fair trade and sustainability proofs via verifiable data feeds.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Considerations](#security-considerations)
- [License](#license)

## Overview

FiberCert is a Clarity smart contract built on the Stacks blockchain that enables transparent tracking and verification of cotton batches throughout the supply chain. The protocol provides immutable records of batch origins, ownership transfers, and certifications, ensuring consumers and businesses can verify fair trade compliance and sustainability credentials.

### Problem Statement

The cotton supply chain lacks transparency regarding:
- Origin and authenticity of cotton batches
- Fair trade compliance verification
- Environmental sustainability metrics
- Chain of custody tracking

### Solution

FiberCert addresses these challenges by:
- Creating on-chain tokens representing cotton batches
- Recording complete supply chain events
- Integrating with authorized oracles for sustainability scoring
- Enabling verified certifications from authorized bodies

## Features

### Batch Tokenization
- Register cotton batches with origin farm, weight, and metadata
- Unique batch IDs with complete lifecycle tracking
- Ownership transfer with full history preservation

### Certification System
- **Fair Trade Certification** (Type 1): Verifies ethical labor practices
- **Organic Certification** (Type 2): Confirms organic farming methods
- **Sustainable Certification** (Type 3): Validates sustainable practices
- **Carbon Neutral Certification** (Type 4): Attests carbon neutrality

All certifications include:
- Validity period (~30 days / 4320 blocks)
- Evidence hash for off-chain proof linking
- Revocation capability

### Supply Chain Tracking
- Status progression: Created -> Harvested -> Processed -> In-Transit -> Delivered -> Finalized
- Event logging with location and notes
- Complete audit trail per batch

### Oracle Integration
- Authorized oracles submit sustainability scores (0-100)
- Decentralized data verification
- Admin-controlled oracle authorization

### Access Control
- Contract owner administration
- Authorized certifiers per certification type
- Authorized oracles for data feeds
- Batch owner permissions

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity |
| Contract Version | 1.0.0 |
| Certification Validity | 4320 blocks (~30 days) |
| Sustainability Score Range | 0-100 |
| Maximum Certifier Types | 10 per certifier |

### Data Structures

**Cotton Batch**
```
{
    owner: principal,
    origin-farm: string-ascii (100),
    weight-kg: uint,
    harvest-block: uint,
    status: uint,
    sustainability-score: uint,
    fair-trade-verified: bool,
    is-finalized: bool,
    metadata-uri: string-ascii (256)
}
```

**Certification**
```
{
    certifier: principal,
    issued-block: uint,
    expiry-block: uint,
    is-valid: bool,
    evidence-hash: buff (32)
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-BATCH-NOT-FOUND | Batch ID does not exist |
| u102 | ERR-BATCH-ALREADY-EXISTS | Batch already registered |
| u103 | ERR-INVALID-STATUS | Invalid status value |
| u104 | ERR-INVALID-CERTIFICATION | Invalid certification type |
| u105 | ERR-ALREADY-CERTIFIED | Batch already has this certification |
| u106 | ERR-CERTIFICATION-EXPIRED | Certification has expired |
| u107 | ERR-INVALID-TRANSFER | Invalid ownership transfer |
| u108 | ERR-ORACLE-NOT-AUTHORIZED | Oracle not authorized |
| u109 | ERR-INVALID-SCORE | Score out of valid range |
| u110 | ERR-BATCH-FINALIZED | Batch is finalized and immutable |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/FiberCert.git
cd FiberCert
```

2. Install dependencies:
```bash
cd FiberCert_contract
npm install
```

3. Verify Clarinet installation:
```bash
clarinet --version
```

4. Run contract checks:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

## Usage Examples

### Register a New Cotton Batch

```clarity
;; Register a batch from "Green Valley Farm" weighing 500kg
(contract-call? .FiberCert register-batch
    "Green Valley Farm, India"
    u500
    "ipfs://QmYourMetadataHash"
)
;; Returns: (ok u1) - the new batch ID
```

### Update Batch Status

```clarity
;; Update batch #1 to "Harvested" status
(contract-call? .FiberCert update-batch-status
    u1
    u2
    "Processing Facility, Mumbai"
    "Batch harvested and quality checked"
)
```

### Transfer Batch Ownership

```clarity
;; Transfer batch #1 to a new owner for 1000 STX
(contract-call? .FiberCert transfer-batch
    u1
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u1000000000
)
```

### Issue Certification (Authorized Certifiers Only)

```clarity
;; Issue Fair Trade certification for batch #1
(contract-call? .FiberCert issue-certification
    u1
    u1
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
)
```

### Query Batch Information

```clarity
;; Get batch details
(contract-call? .FiberCert get-batch u1)

;; Check certification validity
(contract-call? .FiberCert is-certification-valid u1 u1)

;; Get sustainability status
(contract-call? .FiberCert get-sustainability-status u1)

;; Check if batch has full certification
(contract-call? .FiberCert has-full-certification u1)
```

### Admin Operations

```clarity
;; Authorize an oracle
(contract-call? .FiberCert authorize-oracle
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    "SustainabilityOracle"
)

;; Authorize a certifier for Fair Trade and Organic certifications
(contract-call? .FiberCert authorize-certifier
    'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
    (list u1 u2)
)
```

## Contract Functions

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-batch` | origin-farm, weight-kg, metadata-uri | Register a new cotton batch |
| `update-batch-status` | batch-id, new-status, location, notes | Update batch supply chain status |
| `transfer-batch` | batch-id, new-owner, price-ustx | Transfer batch ownership |
| `issue-certification` | batch-id, cert-type, evidence-hash | Issue certification (certifiers only) |
| `revoke-certification` | batch-id, cert-type | Revoke an existing certification |
| `submit-sustainability-score` | batch-id, score | Submit sustainability score (oracles only) |
| `log-supply-chain-event` | batch-id, event-type, location, notes | Log a supply chain event |

### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `authorize-oracle` | oracle, name | Authorize a new oracle |
| `revoke-oracle` | oracle | Revoke oracle authorization |
| `authorize-certifier` | certifier, cert-types | Authorize a certifier |
| `revoke-certifier` | certifier | Revoke certifier authorization |
| `transfer-ownership` | new-owner | Transfer contract ownership |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-batch` | batch-id | Batch details or none |
| `get-certification` | batch-id, cert-type | Certification details or none |
| `is-certification-valid` | batch-id, cert-type | Boolean validity status |
| `get-supply-chain-event` | batch-id, event-index | Event details or none |
| `get-batch-event-count` | batch-id | Event count for batch |
| `get-ownership-transfer` | batch-id, transfer-index | Transfer record or none |
| `get-batch-transfer-count` | batch-id | Transfer count for batch |
| `get-oracle-info` | oracle | Oracle details or none |
| `get-certifier-info` | certifier | Certifier details or none |
| `get-total-batches` | - | Total registered batches |
| `get-total-certified-batches` | - | Total fair-trade certified batches |
| `get-contract-owner` | - | Contract owner principal |
| `has-full-certification` | batch-id | Boolean if fully certified |
| `get-sustainability-status` | batch-id | Sustainability metrics |

## Deployment Guide

### Local Development

1. Start the Clarinet console:
```bash
cd FiberCert_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your testnet account in `settings/Testnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your mainnet account in `settings/Mainnet.toml`

2. Ensure sufficient STX for deployment fees

3. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Authorize trusted oracles:
```clarity
(contract-call? .FiberCert authorize-oracle 'ORACLE_PRINCIPAL "OracleName")
```

2. Authorize certifying bodies:
```clarity
(contract-call? .FiberCert authorize-certifier 'CERTIFIER_PRINCIPAL (list u1 u2 u3 u4))
```

3. Verify deployment:
```clarity
(contract-call? .FiberCert get-contract-owner)
(contract-call? .FiberCert get-total-batches)
```

## Security Considerations

### Access Control

- **Contract Owner**: Single admin with authority to authorize oracles and certifiers. Consider implementing multi-sig governance for production.
- **Batch Owners**: Only batch owners can update status and transfer ownership.
- **Certifiers**: Restricted to issuing certifications they are authorized for.
- **Oracles**: Only authorized oracles can submit sustainability scores.

### Best Practices

1. **Private Key Security**: Store deployment keys securely; use hardware wallets for mainnet.

2. **Oracle Trust**: Carefully vet oracles before authorization. Oracle manipulation could affect sustainability scores.

3. **Certifier Vetting**: Only authorize reputable certification bodies.

4. **Finalization**: Once a batch is finalized (status = 6), it becomes immutable. Ensure all data is correct before finalizing.

5. **Evidence Hash**: Store actual evidence documents off-chain (IPFS recommended) and record only the hash on-chain.

### Known Limitations

- Certifications expire after ~30 days and must be renewed
- Sustainability scores can be overwritten by oracles until batch finalization
- No built-in dispute resolution mechanism
- Single contract owner (consider upgrading to multi-sig)

### Audit Recommendations

Before mainnet deployment:
- Conduct a professional smart contract audit
- Perform extensive testnet testing
- Implement monitoring for contract events
- Establish incident response procedures

## Project Structure

```
FiberCert/
├── README.md
├── FiberCert_contract/
│   ├── Clarinet.toml
│   ├── contracts/
│   │   └── FiberCert.clar
│   ├── tests/
│   ├── settings/
│   ├── package.json
│   ├── tsconfig.json
│   └── vitest.config.js
└── .gitignore
```

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

**Disclaimer**: This smart contract is provided as-is. Users should conduct their own security audits and due diligence before deploying to mainnet or using in production environments.
