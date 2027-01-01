# 19.3 · Hide item level in the existing sword preview

[19 · Individual items and persistence](index.md)

**Depends on** — [19.2](step-2.md), [23.1](../023-personal-stash/step-1.md)

## Implementation

Correct [ItemDefinition.inventory_text](../../game/items/item_definition.gd) and the existing [sword assertion](../../tests/sword_persistence_test.gd) together. Use a shared public description in the backpack, stash, chest and loot bag. Keep the saved level, ID and properties unchanged.

Follow [identification](../../docs/item-generation.md#names-and-identification). Give unknown details a base name, category, short description, rarity color and Unidentified text. Keep brief ground names and Examine. Use the existing Theme. Leave scroll consumption to [24.2](../024-consumables/step-2.md).

## Acceptance checks

- Inspect both fixed swords with mouse and touch. The known Iron sword shows +2 Strength. The unknown one conceals Oathkeeper, +4 Strength and +1 Dexterity. Neither shows a level.
- Move both through the stash, chest, ground and a restart. Public labels, tooltips and details reveal no hidden values. Inspect saved data separately and assert levels 3 and 7 and all original rolls.
- Compare an unknown Unique with an ordinary unknown copy. Rarity may differ, but the Unique name stays hidden. Keys and ordinary stacks retain their quantities and descriptions.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- sword_persistence inventory_view ground_item_labels personal_stash item_instances ui_theme
```

## Documentation

Replace the old preview walkthrough and remove its current-gap warning once verified. Update [items-and-loot.md](../../docs/items-and-loot.md), [item-generation.md](../../docs/item-generation.md).
