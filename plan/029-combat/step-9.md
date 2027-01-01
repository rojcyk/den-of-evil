# 29.9 · Use equipped attacks without leaking the practice sword

[29 · Combat, skills and effects](index.md)

**Depends on** — [22.1](../022-equipment/step-1.md), [29.3](step-3.md)

## Implementation

Extend the existing melee path to obtain a normal attack's typed base range, attack period and eligible bonuses from the active weapon. Use the original attack timing and one-tile reach. Exercise a controlled combat map with real equipment. Keep [Ashwick practice](../../docs/combat.md#practice-in-ashwick) and Grave Watch distinct. A temporary practice presentation can never add an item, replace the player's saved loadout or survive outside its intended context.

Preserve a committed strike and next legal attack time when gear changes, a region unloads or the character resumes. Recheck eligibility before another swing. Prevent the repeatable zombie from producing final-death rewards.

## Acceptance checks

- Compare two identical bases at different internal levels, then swap to a different authored range and speed. Neither level nor extra Strength scales the base. Lose eligibility and verify benefits disappear.
- Exercise a family-specific bonus on matching and nonmatching targets. A single-target attack never takes a sweep bonus. Use a fixed test definition for the family when necessary.
- Enter the graveyard with existing gear. Deplete and reset the zombie twice, travel away, save and return. Keep the equipped IDs, no new sword, no XP or drops, and no practice attack in normal combat.
- Restore a mid-swing practice save and an equipped combat save before and after contact. Each hit resolves once and the next attack honors recovery.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- graveyard_practice melee_attack combat_hit character_stats item_instances equipment world_snapshot save_exit
```

## Documentation

Document attack selection, committed hit data and the limits of both practice scenarios. Update [combat.md](../../docs/combat.md), [items-and-loot.md](../../docs/items-and-loot.md), [architecture.md](../../docs/architecture.md).
