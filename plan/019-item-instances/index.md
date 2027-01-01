# 19 · Individual items and persistence

[Implementation plan](../index.md) · Status: built

Preserve the exact copy of a piece of gear through every existing transfer and save path. Keep coins and rope cheap to store. Hide the internal level and distinguish the resolved properties on each individual copy.

## Steps

- [x] [19.1 · Distinguish a rolled item from an ordinary stack](step-1.md)
- [x] [19.2 · Keep the same item through transfers and restart](step-2.md) — after [19.1](../019-item-instances/step-1.md)

- [x] [19.3 · Hide item level in the existing sword preview](step-3.md) — after [19.2](step-2.md), [23.1](../023-personal-stash/step-1.md)
- [x] [19.4 · Separate inherent and magical rolls on each copy](step-4.md) — after [19.3](step-3.md)

## Scope

An ordinary stack stores an item ID and quantity. Each piece of gear also has its own identity, hidden level, identification state and separate inherent and magical rolls. The [two swords](../../docs/items-and-loot.md#try-the-two-swords) and [smithy gear](../../docs/items-and-loot.md#smithy-gear) use fixed copies. [Milestone 31](../031-loot/index.md) will generate copies in the same format.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [items-and-loot.md](../../docs/items-and-loot.md), [item-generation.md](../../docs/item-generation.md), [architecture.md](../../docs/architecture.md).

## Existing code

[item_definition.gd](../../game/items/item_definition.gd), [catalog.gd](../../game/items/catalog.gd), [inventory.gd](../../game/items/inventory.gd), [item_session.gd](../../game/items/item_session.gd), [ground_item.gd](../../game/world/ground_item.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd).
