# 34.2 · Read manuscripts and combine learned ranks with weapon grants

[34 · Learning abilities and using a loadout](index.md)

**Depends on** — [22.1](../022-equipment/step-1.md), [24.1](../024-consumables/step-1.md), [34.1](step-1.md)

## Implementation

Use inventory consumption and the learning operation together. Manuscripts carry no item level. A source may require a minimum level for a given book. Keep identification of manuscripts an open choice. Supply fixed readable copies until the drop and merchant tables are available. Reading grants one learned rank up to 10. Keep surplus copies sellable.

Bind temporary skills and bonus ranks to an active Unique weapon instance. Preserve permanent knowledge and distinguish ordinary skill modifiers from a grant of access. Recalculate on swap, lost requirements and reload.

## Acceptance checks

- Read one copy for rank 1, then a duplicate for rank 2. A teacher's prior lesson counts. Read while ineligible, save and restart. Exactly one book was consumed for each increase and no points were spent.
- At learned rank 9 use a +2 weapon for effective 11. Read one more for 10 and effective 12. Refuse another without consuming it. Remove the weapon and retain 10.
- Grant an otherwise unknown skill. Remove or disable its only granting item and lose access. Restore it without a permanent lesson or duplicated source. A learned skill survives death while an unread carried manuscript is lost.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory item_instances character_stats personal_stash world_snapshot save_exit
```

## Documentation

Describe the learned and effective ranks and the manuscript test sources. Update [progression.md](../../docs/progression.md), [economy.md](../../docs/economy.md), [items-and-loot.md](../../docs/items-and-loot.md).
