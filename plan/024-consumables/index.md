# 24 · Consumables and timed effects

[Implementation plan](../index.md) · Status: planned

Use supplies from inventory, identify existing magical gear and preserve timed effects across travel and saves.

## Steps

- [ ] [24.1 · Use a consumable exactly once](step-1.md) — after [19.2](../019-item-instances/step-2.md), [21.1](../021-health-and-damage/step-1.md)
- [ ] [24.2 · Identify one existing item with a scroll](step-2.md) — after [24.1](../024-consumables/step-1.md)
- [ ] [24.3 · Preserve a temporary effect on the gameplay clock](step-3.md) — after [24.1](../024-consumables/step-1.md)

## Scope

Prove successful and refused uses with real inventory transfers. Carry only the timed behavior needed by the first effects. Leave general combat passive stacking open.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [items-and-loot.md](../../docs/items-and-loot.md), [item-generation.md](../../docs/item-generation.md), [attributes.md](../../docs/attributes.md), [dungeon.md](../../docs/dungeon.md).

## Existing code

[item_session.gd](../../game/items/item_session.gd), [inventory.gd](../../game/items/inventory.gd), [inventory_view.gd](../../game/ui/inventory_view.gd), [world_manager.gd](../../game/world/world_manager.gd).
