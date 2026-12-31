# 19 · Individual items and persistence

[Implementation plan](../index.md) · Status: built

Preserve the exact copy of a piece of gear through every existing transfer and save path. Keep coins and rope cheap to store.

## Steps

- [x] [19.1 · Distinguish a rolled item from an ordinary stack](step-1.md)
- [x] [19.2 · Keep the same item through transfers and restart](step-2.md) — after [19.1](../019-item-instances/step-1.md)

## Scope

The current slot is an item ID and quantity. Two swords of the same type can have different levels, properties and identification states. Use fixed samples until the loot rules are settled.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [items-and-loot.md](../../docs/items-and-loot.md), [item-generation.md](../../docs/item-generation.md), [architecture.md](../../docs/architecture.md).

## Existing code

[item_definition.gd](../../game/items/item_definition.gd), [catalog.gd](../../game/items/catalog.gd), [inventory.gd](../../game/items/inventory.gd), [item_session.gd](../../game/items/item_session.gd), [ground_item.gd](../../game/world/ground_item.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd).
