# 20.3 · Apply identified gear properties through character statistics

[20 · Character attributes and statistics](index.md)

**Depends on** — [19.4](../019-item-instances/step-4.md), [20.2](step-2.md), [29.1](../029-combat/step-1.md)

## Implementation

Extend existing stat sources and the Character panel for [equipment properties](../../docs/item-generation.md#property-pools). Use fixed copies and source IDs until [22.1](../022-equipment/step-1.md) binds live slots. Share the same validated totals with movement, visibility and loot consumers. Support walking speed, sight distance, light modifiers, Magic Find, Gold Find and internal Item Quantity. Keep ability grants and family or attack-specific bonuses scoped to their consumers.

Use the current caps after combining valid sources. Preserve separate temporary, permanent and qualifying values. Keep Strength free of automatic secondary bonuses. Reconstruct contributions once from the owning records on restore.

## Acceptance checks

- Two distinct ring IDs granting +30 Fire each give +60. A third reaches the ordinary +75 cap. Removing a ring yields +60 again. Retain the NPC 90% exception and signed weaknesses. No player Holy stat appears.
- Test +HP, +mana and a single all-five-attributes property. A maximum change clamps the current amount only when required. Reapplying a source cannot heal or add its bonus twice.
- Give Dexterity a single calculation for precision, evasion and critical strikes. Feed those totals into a supplied hit with controlled rolls. Check that the practice weapon and later [equipped attacks](../029-combat/step-9.md) cannot add them twice. Record provisional coefficients separately from the rule. Keep Strength limited to requirements.
- Check speed with a timed walk over equal ground. Sight distance cannot bypass a wall or gate Examine. It does not change carried light radius. Test the visibility calculation separately if its view is pending.
- Remove, replace and restore a source. The UI agrees with simulation totals and never exposes Item Quantity, an item level or a dormant contribution.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats character_panel resource_pools combat_hit interaction_sim world_snapshot save_exit
```

## Documentation

List each unit, its owner and the consumers still pending. Update [attributes.md](../../docs/attributes.md), [architecture.md](../../docs/architecture.md), [item-generation.md](../../docs/item-generation.md).
