# 21.2 · Resolve the agreed part of a mixed hit

[21 · Health, mana and damage](index.md)

**Depends on** — [21.1](../021-health-and-damage/step-1.md)

## Implementation

Accept an already connected hit with typed damage amounts. Support Physical, Fire, Cold, Lightning, Poison, Corruption, Holy and True. Apply explicit eligibility and immunities, flat armor to the total Physical portion down to zero, and signed resistances with a 75% upper cap after addition. True bypasses armor and resistances. Keep condition immunity independent.

Return each resolved contribution and the actual HP change. Use a character and a destructible door as controlled targets. Keep accuracy, evasion, critical hits, penetration, block, leech, attack commands and destruction loot out of this calculation.

## Acceptance checks

- 40 Physical plus 20 Fire against 10 armor and 25% Fire resistance removes 45 HP. An 8 Physical hit against 10 armor removes zero.
- For 100 Fire, −25% yields 125, +100% yields 25 and +100% minus 40 points yields 40. Explicit Fire immunity yields zero Fire.
- True bypasses defenses on a damageable target. A mixed hit preserves eligible components when another is immune. Reloading never reapplies a hit.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim door world_changes world_snapshot
```

## Documentation

Record the agreed calculation examples and the unresolved parts of Section 11. Update [combat.md](../../docs/combat.md), [architecture.md](../../docs/architecture.md).
