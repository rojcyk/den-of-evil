# 23.3 · Equip bags and expand personal storage

[23 · Personal storage in Ashwick](index.md)

**Depends on** — [22.1](../022-equipment/step-1.md), [23.2](step-2.md)

## Implementation

Give the player [bag slots](../../docs/economy.md#1312-carrying-capacity) separate from the ten combat slots. Equipping a bag expands the backpack. Provide a separate permanent stash upgrade through a fixed test award until merchants exist. Use configurable counts and sizes. Reuse the inventory views and all ordinary transfers. Keep weight out.

For the first test, refuse a shrink that cannot fit all displaced items, including the removed bag. Explain the missing space. Repack only when safe and commit ownership and capacity together. Shrink handling is provisional. Equipped bags survive every death with the same IDs and capacity. Every carried slot is emptied.

## Acceptance checks

- Equip, replace and remove a bag, including when its old slot can accept the returned bag. Repeat with a full Bag and check no silent overflow, duplicate, nested ownership or lost coins.
- Use the last slots by mouse and touch in both orientations. Drop, swap, Take All, stash, leave and restart. Preserve the identity of every moved item.
- An applied stash upgrade remains after run replacement. The cellar chest and [Asset Map display chests](../../docs/items-and-loot.md#personal-storage) retain their original sizes. Verify expanded contents are included in the carried-loss calculation when 32.1 is present.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory inventory_view item_instances personal_stash ground_items run_replacement world_snapshot save_exit
```

## Documentation

Record how to obtain the samples and the provisional sizing and shrink rules. Update [economy.md](../../docs/economy.md), [items-and-loot.md](../../docs/items-and-loot.md), [platforms-and-ui.md](../../docs/platforms-and-ui.md).
