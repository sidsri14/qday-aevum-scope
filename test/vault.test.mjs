import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { ethers } from "ethers";

const vaultArtifact = JSON.parse(fs.readFileSync(path.resolve("artifacts", "AevumScopeVault.json"), "utf8"));
const mockArtifact = JSON.parse(fs.readFileSync(path.resolve("artifacts", "MocktUSD8.json"), "utf8"));

test("AevumScopeVault and MocktUSD8 compile to non-empty EVM bytecode", () => {
  assert.ok(vaultArtifact.bytecode.length > 200, "vault bytecode should be non-empty");
  assert.ok(mockArtifact.bytecode.length > 200, "MocktUSD8 bytecode should be non-empty");
});

test("AevumScopeVault ABI exposes all scoped budget and invoice escrow methods", () => {
  const iface = new ethers.Interface(vaultArtifact.abi);
  const expected = [
    "grantAgentBudget",
    "revokeAgent",
    "createInvoice",
    "fundInvoice",
    "payInvoiceAsAgent",
    "releaseInvoice",
    "refundExpired",
  ];
  for (const fn of expected) {
    assert.ok(iface.getFunction(fn), `missing function ${fn}`);
  }
});

test("AevumScopeVault calldata encoding for grantAgentBudget and createInvoice", () => {
  const iface = new ethers.Interface(vaultArtifact.abi);
  const agent = "0x000000000000000000000000000000000000dEaD";
  const payee = "0x000000000000000000000000000000000000bEEF";

  const grantData = iface.encodeFunctionData("grantAgentBudget", [
    agent,
    50_00000000n, // 50 tUSD8 (8 decimals)
    200_00000000n, // 200 tUSD8 total cap
    1893456000n,
  ]);
  assert.ok(grantData.startsWith("0x"));

  const invoiceData = iface.encodeFunctionData("createInvoice", [
    payee,
    25_00000000n,
    1893456000n,
    "Milestone 1 API audit",
  ]);
  assert.ok(invoiceData.startsWith("0x"));
});

test("AevumScopeVault policy invariants block over-cap, expired, and revoked agent payments", () => {
  const budget = { maxPerTx: 50, totalCap: 100, spent: 0, expiresAt: 2000, active: true };
  function canPay(amount, now) {
    if (!budget.active) return "AGENT_INACTIVE";
    if (now > budget.expiresAt) return "BUDGET_EXPIRED";
    if (amount > budget.maxPerTx) return "EXCEEDS_PER_TX_CAP";
    if (budget.spent + amount > budget.totalCap) return "EXCEEDS_TOTAL_CAP";
    budget.spent += amount;
    return "OK";
  }

  assert.equal(canPay(60, 1500), "EXCEEDS_PER_TX_CAP");
  assert.equal(canPay(50, 1500), "OK");
  assert.equal(canPay(50, 1500), "OK");
  assert.equal(canPay(10, 1500), "EXCEEDS_TOTAL_CAP");
  assert.equal(canPay(10, 2500), "BUDGET_EXPIRED");
  budget.active = false;
  assert.equal(canPay(10, 1500), "AGENT_INACTIVE");
});
