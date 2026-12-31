# 22.2 · Equip gear in play and see it on the traveller

[22 · Gameplay equipment](index.md)

**Depends on** — [22.1](../022-equipment/step-1.md), [20.2](../020-attributes/step-2.md)

## Implementation

Add Equip, Unequip and explicit ring or hand choice where needed. Display known item values and the reason a requirement fails. Use the existing fitting assets to show at least one wearable, a sword, shield and two-handed option on the actual traveller. Make a small fixed selection obtainable in Ashwick without a random loot table.

Use the current character rig, fitted body visibility and shared Theme. Keep the fitting anvil's local preview isolated. Do not promote the preview belt to an eleventh gameplay slot. Full conversion of the visual catalog can follow later.

## Acceptance checks

- Equip and remove using mouse and touch. Slot, appearance, attribute panel and item ownership agree before and after a cellar trip and restart.
- Inspect idle, movement, sitting and sleeping with representative gear. Check hand grips, clipping, hidden body parts and restoration of the base outfit.
- Preview a different outfit at the anvil. Closing it leaves the player and inventory unchanged. A failed equip never changes the model.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory_view previews ashwick ashwick_journey furniture_hearth ui_theme save_exit
```

## Documentation

List the sample gear, how to find it, and how the preview differs from live equipment. Update [items-and-loot.md](../../docs/items-and-loot.md), [ashwick.md](../../docs/ashwick.md), [platforms-and-ui.md](../../docs/platforms-and-ui.md).
