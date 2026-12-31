# 23.1 · Deposit and withdraw valuables in Ashwick

[23 · Personal storage in Ashwick](index.md)

**Depends on** — [19.2](../019-item-instances/step-2.md)

## Implementation

Add one clearly recognizable stash access point in Ashwick. Reuse the container interaction and inventory panels. Give the character a persistent stash independent of the loaded object, separate from the backpack, ordinary chests and dungeon changes. Recheck access after approach and on each transfer. Start with configurable capacity and choose a reachable site that preserves existing routes.

Store coins as the existing currency item. Preserve exact copies and identification state. Validate cross-container ownership and commit both sides together. No storage upgrades, fees, trading or remote access.

## Acceptance checks

- Deposit coins, rope and one of two identically named weapons. Withdraw selected quantities where supported. The correct ID and rolls travel each way.
- Fill either side, cancel a drag, walk away or travel mid-interaction. No items vanish or appear twice. The nearby cellar chest keeps its own state.
- Unload Ashwick, return and restart twice. Deposits remain available. Once 26.3 exists, also check a run replacement with the same stash.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory inventory_view chest ground_items ashwick_journey world_snapshot save_exit
```

## Documentation

Document the access point, capacity, transfers and character ownership. Update [items-and-loot.md](../../docs/items-and-loot.md), [ashwick.md](../../docs/ashwick.md), [architecture.md](../../docs/architecture.md).
