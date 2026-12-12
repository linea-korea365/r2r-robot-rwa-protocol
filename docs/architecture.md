# R2R-RWA Protocol: Detailed Architecture & Specification

## 1. Robot Capability Score (RCS) Model

`RobotYieldVault.sol` tracks a normalized score (`robotCapabilityScore`) on a `0` to `10000` scale (representing `0.00` to `100.00` with two decimal precision).

$$\text{RCS} = w_1 S_{\text{uptime}} + w_2 S_{\text{efficiency}} + w_3 S_{\text{sla}} + w_4 S_{\text{safety}} + w_5 S_{\text{hardware}}$$

* **Weights (`w_1` through `w_5`):** Sum to `1.0` (`100%`) and can be tuned per fleet profile (logistics, inspection, charging, or micro-fulfillment).
* **Sub-scores (`S_i`):** Normalized to `0–10000` from attested edge telemetry.
* **Oracle Updates:** Only `oracleVerifier` (`onlyOracle`) can call `updateCapabilityScore(uint256 newScore)` after verifying attested telemetry or ZK proofs.

## 2. Revenue Waterfall & OPEX Accounting

When a robot or fleet settles R2R revenue via `settleR2RRevenue(uint256 grossAmount)`:

1. **Gross Settlement:** `grossAmount` in the vault's ERC-20 settlement token (such as USDC on Linea) transfers into `RobotYieldVault`.
2. **OPEX Allocation:** `opexAmount = (grossAmount * opexRatioBps) / 10000` transfers to `opexTreasury` to fund charging, maintenance, and wear reserves.
3. **Net Yield Retention:** `netYield = grossAmount - opexAmount` remains in the vault contract, increasing assets backing outstanding vault shares (`sharesOf`).
4. **Pro-Rata Redemption:** Depositors redeem shares via `withdraw(uint256 shares)` for `(shares * totalAssets) / totalShares`.

## 3. ZK Proof of Physical Work (ZK-PoPW) & A2A/RWA Flow

1. **Edge Attestation:** Hardware sensors and Trusted Execution Environments (TEE) sign task execution logs and energy usage.
2. **ZK Verification on Linea:** Zero-knowledge proofs attest to valid task execution and capability updates without exposing proprietary routes, sensor streams, or AI model weights.
3. **RWA & A2A Integration:** Vault share accounting provides transparent net-asset backing for downstream RWA wrappers (such as compliant RWA structures on Plume) and automated AI agent (A2A) allocation strategies.

## 4. Security & Operational Considerations

* **Oracle Trust:** `oracleVerifier` is a privileged role in this v1 vault; production deployments should replace single-key oracles with multi-party attestation, decentralized oracles, or on-chain ZK proof verifiers.
* **ERC-20 Approval & Decimal Scaling:** Callers must approve `RobotYieldVault` for `assets` (in `deposit`) or `grossAmount` (in `settleR2RRevenue`) beforehand, and pass amounts scaled to the underlying token's decimals.
* **Share Rounding:** Integer division in share calculation follows standard Solidity floor rounding; production vaults should consider virtual shares/assets offset against inflation attacks.
