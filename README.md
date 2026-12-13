# On-Chain SQL Analytics Library

A curated collection of production-grade SQL queries built to analyze DeFi protocol mechanics, advanced user retention & behavioral dynamics, and low-level smart contract event decoding across EVM and non-EVM blockchains.

*Note: Queries were originally authored for Snowflake / Flipside and DuneSQL engines using modular CTEs for readability, auditability, and query performance.*

---

## 📂 Repository Structure

### 1. DeFi Protocols (`/01-defi-protocols/icecreamswap`)
End-to-end protocol and DEX aggregator analysis for **IceCreamSwap**, covering:
- **TVL & Liquidity Depth:** Tracks total value locked across liquidity pools, capital efficiency, and liquidity provider (LP) flows.
- **Swap Volume & Transactions:** Measures daily/monthly trading volume, swap frequency, average trade size, and aggregator routing activity.
- **User & Trader Metrics:** Analyzes unique swappers, new vs. returning traders, and user activity trends across supported chains.

### 2. User Behavior & Protocol Health (`/02-user-behavior-and-retention/aerodrome`)
Comprehensive user lifecycle, retention, and concentration modeling on **Aerodrome**, including:
- **Cohort & Retention Matrices:** Monthly Cohort Retention Heatmap, MAU & MoM Retention Rates, Monthly Retained Users, and Retention segmented by User Scores.
- **Activity Density & Engagement:** Timing-Weighted Activity Density (TWAD) and TWAD vs. TAD (Time-Adjusted Density) correlation analysis.
- **Growth Momentum:** Users Acceleration and Velocity metrics alongside Month-over-Month (MoM) Trades Growth Rate.
- **Decentralization & Concentration:** Gini Coefficient calculations to measure trading volume and liquidity distribution across users.

### 3. Smart Contract Decoders (`/03-smart-contract-decoders/gitcoin-passport`)
Low-level raw transaction and event log decoding for **Gitcoin Passport**:
- **Gitcoin Stamps Decoder:** Parses raw smart contract interactions and transaction calldata/logs to extract verified user stamps.
- **On-Chain Reputation Scoring:** Reconstructs user Gitcoin Passport scores directly from decoded on-chain transactions and stamp weights.

---

## 🛠️ Query Design Principles
- **Modular CTEs:** Step-by-step transformations (`raw_txs` -> `decoded_events` -> `user_metrics` -> `aggregations`) for transparent auditing.
- **Statistical & Behavioral Rigor:** Goes beyond basic vanity metrics by incorporating cohort matrices, velocity/acceleration rates, and Gini concentration indices.
- **Edge-Case Handling:** Explicit filtering for failed transactions, zero-value calls, and token decimal normalization.
