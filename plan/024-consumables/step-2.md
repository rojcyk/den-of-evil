# 24.2 · Identify one existing item with a scroll

[24 · Consumables and timed effects](index.md)

**Depends on** — [19.4](../019-item-instances/step-4.md), [24.1](step-1.md)

## Implementation

Let the player use an identification scroll and choose a particular magical item in their backpack. Reveal its stored properties and any authored Unique name, then consume one scroll in the same committed change. Show only known details beforehand. Recheck both the scroll and item identity after input changes.

Use pre-rolled examples with [V1 rarity and identification](../../docs/item-generation.md#names-and-identification). Show category, base name, rarity color, short description and unidentified state before use. Retain the base name for ordinary Magic and Rare items. Keep item level in the saved data only. Reuse the shared [item disclosure rules](../019-item-instances/step-3.md) and the resolved values from 19.4. Leave the gambling merchant and random item generation out.

## Acceptance checks

- Choose between two identical-looking swords with different hidden rolls. Only the chosen copy changes. Exactly one scroll disappears.
- Cancel, move the target, remove the scroll or select an already identified item. No scroll or item is lost and no hidden values leak.
- Drop, pick up, store and reload an identified piece. Its ID, values and revealed state match the original. Check the stash too when available.
- Check the same copy in Inventory, ground labels, containers and the preview. Neither identification nor comparison reveals item level. A Unique name and known rolls appear only after identification. If [22.1](../022-equipment/step-1.md) is present, also verify that an unidentified copy cannot be equipped.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory inventory_view sword_persistence ground_items world_snapshot save_exit
```

## Documentation

Describe scroll targeting, visible details and the absence of rerolls. Update [item-generation.md](../../docs/item-generation.md), [items-and-loot.md](../../docs/items-and-loot.md).
