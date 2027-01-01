# 36.1 · Populate rooms with persistent variants and elite modifiers

[36 · Dungeon population and campaign integration](index.md)

**Depends on** — [27.2](../027-floor-generation/step-2.md), [30.2](../030-encounters/step-2.md), [31.4](../031-loot/step-4.md), [33.2](../033-progression/step-2.md)

## Implementation

Resolve an encounter marker into a stable variant, level, rank and explicit modifiers using [the monster rules](../../docs/monsters.md#variants-levels-and-ranks). Local area level drives the source, independently of character level. Family supplies targeting and optional defense defaults once. An NPC has authored equipment appearance, a single armor value and no gear inventory. Use configured Normal, Magic and Rare fixtures first.

Keep the variant name and separate colored rank and modifier labels. Pick compatible modifiers with individual elemental defenses and one Terrifying effect. Preserve rolled magnitudes, wounds, condition buildup, consumed revivals, AI state and outcomes by instance. Keep the existing unarmed Skeleton unarmed.

## Acceptance checks

- Place the same variant at different levels and ranks. Compare equal levels in two areas. Changing the player's level, camera, model or returning from town never changes the chosen opponents.
- Roll a Rare with a compatible combination. Reject duplicates and wasted immunity bonuses. Check Terrifying against darkness and a working torch. Verify a family-specific bonus without altering behavior.
- Fight, leave and return after a one-time revival. Keep HP and spent effects. A final defeat issues its XP and loot exactly once. Restore after a chain of two Volatile deaths and compare both results.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- combat_hit melee_attack region_stream dungeon_travel world_changes world_snapshot save_exit
```

## Documentation

Record reproducible encounters, rank labels, provisional counts and saved fields. Update [monsters.md](../../docs/monsters.md), [combat.md](../../docs/combat.md), [dungeon.md](../../docs/dungeon.md).
