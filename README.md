# AevumScope — Scoped tUSD8 Agentic Invoice Vault

Built for **Aevum Builder Challenge #1 (QDay)** (`$1,500 USDT` prize pool).

AevumScope enables businesses and autonomous AI agents to pay `tUSD8` stablecoin invoices on **QDay Aevum Testnet (Chain ID `44005`)** under strict, owner-enforced on-chain guardrails:
- **Per-Transaction Cap (`maxPerTx`)** & **Total Session Cap (`totalCap`)**
- **Time-Bounded Expiration (`expiresAt`)** & **Instant Revocation (`revokeAgent`)**
- **Milestone-Gated Escrow (`createInvoice`, `fundInvoice`, `payInvoiceAsAgent`, `releaseInvoice`, `refundExpired`)**

## Network Details
- **Network**: QDay Aevum Testnet
- **Chain ID**: `44005` (`0xABE5`)
- **RPC**: `https://rpc-test.qday.info`
- **Explorer**: `https://explorer-test.qday.info`

## Quickstart & Tests
```bash
npm install
npm run compile
npm test
```

## Live Demo & Video
- **Live Interactive Demo**: https://sidsri14.github.io/qday-aevum-scope/
- **Walkthrough Video**: https://youtu.be/MusqAYKBSKY
