# 20.1 · Compute character statistics from their sources

[20 · Character attributes and statistics](index.md)

**Depends on** — [17.1](../017-entities/step-1.md)

## Implementation

Define Strength, Dexterity, Vitality, Intelligence and Willpower for the player and authored NPCs. Track base values, permanent changes, equipment contributions and temporary effects separately. Provide the effective total and a requirements check that excludes temporary effects and the item being tested. Start with the secondary values used by health, mana and defenses.

Own the player's lasting values in PlayerSession. Recompute totals from sources after attaching a character. Keep formula choices configurable and outside saved totals. No class selection, level awards, weapon scaling, skill scaling or passive tree.

## Acceptance checks

- Base Strength 40 plus a qualifying ring worth 10 meets a requirement of 50. A temporary 10 or the candidate's own 10 fails. Removing a source restores the prior result.
- Two NPCs sharing an authored definition can have different current values. Neither needs an inventory.
- Save, switch maps and restore twice. The same source contributes once and an older save gains documented defaults.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- world_manager world_snapshot save_exit
```

## Documentation

Describe stat ownership, eligible sources and how to add a modifier. Update [attributes.md](../../docs/attributes.md), [architecture.md](../../docs/architecture.md).
