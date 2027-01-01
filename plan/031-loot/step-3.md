# 31.3 · Resolve container loot once and preserve destruction losses

[31 · Random loot and source tables](index.md)

**Depends on** — [18.4](../018-discoveries/step-4.md), [27.2](../027-floor-generation/step-2.md), [30.1](../030-encounters/step-1.md), [31.2](step-2.md)

## Implementation

Connect deferred stock to successful Open, Search when it actually exposes contents, or destruction. Configure mixed chests, often-empty barrels and crates, and themed sources such as bookshelves and racks. Provide a path to eligible Uniques for every loot-bearing container. Give hidden, dangerous or locked reward areas a worthwhile outcome. Keep authored discoveries and ordinary deposits intact.

Commit the result under the placement, map, run and floor. Destruction resolves unopened stock first and uses actual remaining slots otherwise. Use the same loss and retry path as 30.1.

## Acceptance checks

- Compare opening and breaking identical seeded unopened chests before losses. Validate, unlock, stream and reload without drawing. Reopening an empty source or changing Magic Find gives no second draw.
- Withdraw the sword, deposit a quest item and leave a coin stack. Force exactly two loss rolls. Keep the removed sword safe. Save during failed survivor placement, retry and restore twice with no duplicate ID.
- Force empty, armor, weapon and eligible Unique results from a barrel and a crate. Inspect one optional room's guarantee across floor regeneration. The same run never replenishes it.
- Save a fixed populated chest and an emptied one beside a deferred source. Restoring them never selects a random table for either fixed chest.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- chest church_discovery keys ground_items item_instances world_changes dungeon_travel save_exit
```

## Documentation

Record sample locations, source identity and surviving ownership. Update [items-and-loot.md](../../docs/items-and-loot.md), [interactions.md](../../docs/interactions.md), [item-generation.md](../../docs/item-generation.md), [world-plan.md](../../docs/world-plan.md).
