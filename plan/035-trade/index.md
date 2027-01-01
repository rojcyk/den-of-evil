# 35 · Gold and merchants

[Implementation plan](../index.md) · Status: planned

Open a shop through a living NPC and trade the actual saved copies of items.

## Steps

- [ ] [35.1 · Pay from carried and stored coin stacks](step-1.md) — after [23.1](../023-personal-stash/step-1.md), [33.1](../033-progression/step-1.md)
- [ ] [35.2 · Buy, sell and recover the same item from a merchant](step-2.md) — after [19.4](../019-item-instances/step-4.md), [25.4](../025-villagers/step-4.md), [35.1](step-1.md)
- [ ] [35.3 · Refresh stock on returning from newly visited floors](step-3.md) — after [23.3](../023-personal-stash/step-3.md), [26.6](../026-dungeon-lifecycle/step-6.md), [31.2](../031-loot/step-2.md), [32.1](../032-death/step-1.md), [33.2](../033-progression/step-2.md), [34.2](../034-abilities/step-2.md), [35.2](step-2.md)
- [ ] [35.4 · Purchase an unidentified offer and reveal it once](step-4.md) — after [24.2](../024-consumables/step-2.md), [35.3](step-3.md)

- [ ] [35.5 · Drop the actual remaining merchandise on permanent death](step-5.md) — after [30.1](../030-encounters/step-1.md), [35.4](step-4.md)

## Scope

Use the [four merchant assortments](../../docs/npcs-and-quests.md#145-merchant-inventories). Unlimited purchasing funds and basic supplies stay separate from finite offers. A merchant death transfers real copies exactly once. NPCs have no equipped item inventory and provide no village identification service.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [economy.md](../../docs/economy.md), [entities.md](../../docs/entities.md), [interactions.md](../../docs/interactions.md), [item-generation.md](../../docs/item-generation.md), [dungeon.md](../../docs/dungeon.md).

## Existing code

[item_session.gd](../../game/items/item_session.gd), [inventory.gd](../../game/items/inventory.gd), [stash.gd](../../game/world/stash.gd), [world_manager.gd](../../game/world/world_manager.gd), [interaction_controller.gd](../../game/world/interaction_controller.gd), [inventory_view.gd](../../game/ui/inventory_view.gd).
