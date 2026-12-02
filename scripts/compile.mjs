import fs from "node:fs";
import path from "node:path";
import solc from "solc";

const sourcePath = path.resolve("contracts", "AevumScopeVault.sol");
const source = fs.readFileSync(sourcePath, "utf8");

const input = {
  language: "Solidity",
  sources: {
    "AevumScopeVault.sol": { content: source },
  },
  settings: {
    optimizer: { enabled: true, runs: 200 },
    outputSelection: {
      "*": {
        "*": ["abi", "evm.bytecode.object"],
      },
    },
  },
};

const output = JSON.parse(solc.compile(JSON.stringify(input)));
if (output.errors) {
  const fatal = output.errors.filter((e) => e.severity === "error");
  if (fatal.length) {
    console.error(fatal.map((e) => e.formattedMessage).join("\n"));
    process.exit(1);
  }
}

fs.mkdirSync("artifacts", { recursive: true });
for (const name of ["AevumScopeVault", "MocktUSD8"]) {
  const contract = output.contracts["AevumScopeVault.sol"][name];
  fs.writeFileSync(
    path.join("artifacts", `${name}.json`),
    JSON.stringify({ abi: contract.abi, bytecode: contract.evm.bytecode.object }, null, 2)
  );
}
console.log("Compiled AevumScopeVault and MocktUSD8 to artifacts/");
