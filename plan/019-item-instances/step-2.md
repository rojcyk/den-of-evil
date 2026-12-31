# 19.2 · Keep the same item through transfers and restart

[19 · Individual items and persistence](index.md)

**Depends on** — [19.1](../019-item-instances/step-1.md)

## Implementation

Carry individual values through drag, automatic transfers, Take All, single drops, bags, world changes and player snapshots. Preserve existing nearest-free drop rules. Validate ownership across active and unloaded storage when restoring. Introduce the save migration before gameplay can create these items. Derive views from definitions without holding a model in saved state.

Make one fixed example available in a controlled in-game test scene. Show known details in Inventory and hide unidentified rolls in every presentation, including world labels. No random equipment generation is needed.

## Acceptance checks

- Carry two different copies through bag → chest → inventory → ground → pickup. Leave one behind, change maps and restart. Compare IDs, values, discovery state and ownership.
- With a full destination or no legal drop tile, the original owner retains the exact item. Repeated notifications and saves cannot duplicate it.
- A deliberately duplicated ID in a distant chest causes a clean restore failure. An old save made before individual items still loads.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory inventory_view chest ground_items ground_item_labels ground_item_view world_changes world_snapshot save_exit
```

## Documentation

Explain individual transfers, unidentified display and the new save behavior. Update [items-and-loot.md](../../docs/items-and-loot.md), [item-generation.md](../../docs/item-generation.md), [architecture.md](../../docs/architecture.md).
