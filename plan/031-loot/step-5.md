# 31.5 · Verify equipment frequency and identification in play

[31 · Random loot and source tables](index.md)

**Depends on** — [22.2](../022-equipment/step-2.md), [24.2](../024-consumables/step-2.md), [31.3](step-3.md), [31.4](step-4.md)

## Implementation

Build reproducible distribution checks and a playable trip using both sources. Collect counts before pickup, separately for ordinary equipment, Uniques and guaranteed awards. Record drops per hour, useful upgrades, empty results, supplies, Magic Find, area and source levels. Keep test diagnostics outside the player UI. Use independent seeded samples and justified tolerances. Never adjust per-player odds from time since a drop.

Use [the reference distribution](../../docs/item-generation.md#example-for-testing-drop-frequency) to verify exact probabilities independently of random sampling. Report observed rates and the assumption behind each estimate.

## Acceptance checks

- With two eligible ordinary pieces per minute, weights 8, 4, 2 and 1 out of 240 give exact-count means of 15, 30, 60 and 120 minutes for three through six. A six-property result increments only its own row.
- Repeat at one and four pieces per minute, at early levels and with Magic Find. A two-hour sample without a six-property item is valid. Confirm no pity timer or hidden guarantee.
- Find unidentified gear, store it, return, identify underground and equip. Compare the same IDs and rolls after recovery. Keep levels hidden at every step and allow both copies of a Unique ring.
- Verify stairs and restart preserve emptied sources. Escape by scroll retires those sources and allows independent rolls in a fresh instance. Compare item supply with the intended scarcity of potions, rings and amulets.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory_view equipment equipment_view sword_persistence item_instances personal_stash dungeon_travel ground_items save_exit
```

## Documentation

Report measured rates alongside design targets and label any proposed tuning. Update [item-generation.md](../../docs/item-generation.md), [economy.md](../../docs/economy.md), [items-and-loot.md](../../docs/items-and-loot.md).
