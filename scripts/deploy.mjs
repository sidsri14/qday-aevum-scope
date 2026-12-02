import fs from "node:fs";
import path from "node:path";
import { ethers } from "ethers";

const AEVUM_RPC = process.env.AEVUM_RPC_URL || "https://rpc-test.qday.info";
const AEVUM_CHAIN_ID = 44005;

async function main() {
  const privateKey = process.env.PRIVATE_KEY;
  if (!privateKey) {
    throw new Error("Set PRIVATE_KEY in environment to deploy to QDay Aevum Testnet (Chain ID 44005).");
  }

  const provider = new ethers.JsonRpcProvider(AEVUM_RPC, AEVUM_CHAIN_ID);
  const wallet = new ethers.Wallet(privateKey, provider);
  console.log("Deploying from:", wallet.address);

  let tokenAddress = process.env.TUSD8_ADDRESS;
  if (!tokenAddress) {
    const mockArtifact = JSON.parse(fs.readFileSync(path.resolve("artifacts", "MocktUSD8.json"), "utf8"));
    const mockFactory = new ethers.ContractFactory(mockArtifact.abi, mockArtifact.bytecode, wallet);
    const mockToken = await mockFactory.deploy();
    await mockToken.waitForDeployment();
    tokenAddress = await mockToken.getAddress();
    console.log("Deployed MocktUSD8:", tokenAddress);
  }

  const vaultArtifact = JSON.parse(fs.readFileSync(path.resolve("artifacts", "AevumScopeVault.json"), "utf8"));
  const vaultFactory = new ethers.ContractFactory(vaultArtifact.abi, vaultArtifact.bytecode, wallet);
  const vault = await vaultFactory.deploy(tokenAddress);
  await vault.waitForDeployment();

  const vaultAddress = await vault.getAddress();
  console.log("Deployed AevumScopeVault:", vaultAddress);
  console.log(`Explorer: https://explorer-test.qday.info/address/${vaultAddress}`);
}

main().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
