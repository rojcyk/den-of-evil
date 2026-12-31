# 24.2 · Identify one existing item with a scroll

[24 · Consumables and timed effects](index.md)

**Depends on** — [24.1](../024-consumables/step-1.md)

## Implementation

Let the player use an identification scroll and choose a particular magical item in their backpack. Reveal its stored properties and any authored Unique name, then consume one scroll in the same committed change. Show only known details beforehand. Recheck both the scroll and item identity after input changes.

Use pre-rolled examples to cover Magic, Rare and Unique gear without selecting final property counts or colors. Retain the base name for ordinary Magic and Rare items. Leave the village service and random item generation out.

## Acceptance checks

- Choose between two identical-looking swords with different hidden rolls. Only the chosen copy changes. Exactly one scroll disappears.
- Cancel, move the target, remove the scroll or select an already identified item. No scroll or item is lost and no hidden values leak.
- Drop, pick up, store and reload an identified piece. Its ID, values and revealed state match the original. Check the stash too when available.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory inventory_view ground_items world_snapshot save_exit
```

## Documentation

Describe scroll targeting, visible details and the absence of rerolls. Update [item-generation.md](../../docs/item-generation.md), [items-and-loot.md](../../docs/items-and-loot.md).
