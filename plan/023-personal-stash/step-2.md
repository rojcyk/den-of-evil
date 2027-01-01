# 23.2 · Restore larger backpacks and stashes safely

[23 · Personal storage in Ashwick](index.md)

**Depends on** — [19.4](../019-item-instances/step-4.md), [23.1](step-1.md), [26.5](../026-dungeon-lifecycle/step-5.md)

## Implementation

Replace the fixed capacity assumption in [ItemSession](../../game/items/item_session.gd), [WorldManager](../../game/world/world_manager.gd), checkpoint verification and [WorldSnapshot](../../game/world/world_snapshot.gd). Use test bag slots and earned stash upgrades. Validate the entitlements before allocating or decoding the saved arrays. Never infer ownership or capacity from an arbitrary array length.

Start with 20 backpack slots and 16 stash slots before upgrades. Preserve the existing ownership check across equipped bags, contents, gear when present, external storage and unloaded floors. Keep the Asset Map display independent. Stage the complete replacement before publishing or notifying listeners.

## Acceptance checks

- Save and restore an unexpanded character. Preserve slot order, stack counts and item IDs. Store a sword in the last extended slot of each inventory and restart from a fresh default session twice.
- Reject unknown bags, bogus lengths, impossible upgrade counts and an ID repeated in a bag slot and storage. A failed restore leaves the live character unchanged.
- Exercise autosave, a backup from the same build and a failed checkpoint while capacities differ. Each recovered file uses its own entitlements. Restoring one character cannot change another's size.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- item_instances inventory personal_stash world_snapshot expedition_autosave save_exit
```

## Documentation

Describe capacity validation order, base capacities and safe fallback. Update [architecture.md](../../docs/architecture.md), [items-and-loot.md](../../docs/items-and-loot.md), [world-plan.md](../../docs/world-plan.md).
