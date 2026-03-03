# NiftyPass

NiftyPass is an on-chain rules engine that uses ERC721 ownership checks to gate access.
Each ruleset is represented by a NiftyPass NFT, and the holder of that NFT is the admin of that ruleset.

## What it does

- Create rulesets (`createRuleset`) and mint an admin NFT per ruleset.
- Add/remove rules in each ruleset.
- Evaluate whether a user passes all rules in a ruleset (`checkRuleset`).
- Transfer ruleset control by transferring the ruleset NFT.

## Rule types

`RuleType` enum in `NiftyPass.sol`:

- `OwnsCount (0)`: user must own at least `params[0]` tokens from the target ERC721 collection.
- `OwnsCountOf (1)`: `params[0]` is required count, remaining params are token IDs to check.
- `OwnsId (2)`: user must own token ID `params[0]`.

## Contract

Main contract: `src/NiftyPass.sol`

Key methods:

- `createRuleset() returns (uint256)`
- `removeRuleset(uint256 rulesetId)`
- `addRule(uint256 rulesetId, RuleType ruleType, address erc721Contract, uint256[] params)`
- `removeRule(uint256 rulesetId, uint256 ruleIndex)`
- `checkRuleset(uint256 rulesetId, address user) returns (bool)`
- `getRulesetCount() returns (uint256)`
- `getRulesetRules(uint256 rulesetId) returns (Rule[] memory)`

Events:

- `RulesetCreated`
- `RulesetRemoved`
- `RuleAdded`
- `RuleRemoved`

## Project structure

- `src/NiftyPass.sol` - core contract
- `test/NiftyPass.t.sol` - Foundry test suite
- `script/NiftyPass.s.sol` - deployment script
- `frontend/` - browser dashboard (`index.html`, `styles.css`, `app.js`)

## Requirements

- [Foundry](https://book.getfoundry.sh/getting-started/installation)
- An injected wallet for frontend use (MetaMask / Rabby)

## Setup

```bash
forge install
forge build
```

## Test

```bash
forge test
```

## Deploy

Deployment script: `script/NiftyPass.s.sol:NiftyPassScript`

Environment variable required:

- `PRIVATE_KEY`

Example:

```bash
export PRIVATE_KEY=0x...
forge script script/NiftyPass.s.sol:NiftyPassScript \
  --rpc-url <RPC_URL> \
  --broadcast
```

The contract constructor takes `initialOwner`; the script sets this to `vm.addr(PRIVATE_KEY)`.

## Frontend dashboard

The dashboard is a static app in `frontend/` titled **On-Chain Rules Engine Panel**.

Features:

- Wallet connect and chain detection
- Contract address validation with inline errors
- Read actions:
  - `getRulesetCount`
  - `getRulesetRules`
  - `checkRuleset`
- Write actions:
  - `createRuleset`
  - `removeRuleset`
  - `addRule`
  - `removeRule`
- Gas estimation preview before writes
- Transaction progress and status badges
- Success/failure output feedback

Run locally:

```bash
cd frontend
python3 -m http.server 4173
```

Open `http://localhost:4173` and:

1. Connect wallet.
2. Paste deployed NiftyPass address.
3. Load contract.
4. Use read/write panels.

## Notes

- `removeRuleset` marks rulesets inactive (it does not burn the NFT).
- `checkRuleset` requires all rules in a ruleset to pass.
- If `OwnsCountOf` params are malformed (`length <= 1`), check reverts with `Invalid params for OwnsCountOf`.
