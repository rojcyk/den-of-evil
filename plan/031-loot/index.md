# 31 · Random loot and source tables

[Implementation plan](../index.md) · Status: planned

Generate real rewards for chests and final kills without changing the combat, layout or save outcome on a retry.

## Steps

- [ ] [31.1 · Roll eligible bases and distinct equipment properties](step-1.md) — after [19.4](../019-item-instances/step-4.md), [20.3](../020-attributes/step-3.md)
- [ ] [31.2 · Resolve drop tables, loot bonuses and authored Uniques](step-2.md) — after [31.1](step-1.md)
- [ ] [31.3 · Resolve container loot once and preserve destruction losses](step-3.md) — after [18.4](../018-discoveries/step-4.md), [27.2](../027-floor-generation/step-2.md), [30.1](../030-encounters/step-1.md), [31.2](step-2.md)
- [ ] [31.4 · Pay a defeated monster once and place its drops](step-4.md) — after [30.3](../030-encounters/step-3.md), [31.2](step-2.md)
- [ ] [31.5 · Verify equipment frequency and identification in play](step-5.md) — after [22.2](../022-equipment/step-2.md), [24.2](../024-consumables/step-2.md), [31.3](step-3.md), [31.4](step-4.md)

## Scope

Keep fixed examples for early combat and regression tests. Bring random results into ordinary play per source. Merchant stock and quest progression have separate owners. Leave quality, sockets, sets, durability, crafting, filters and pity systems out.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [item-generation.md](../../docs/item-generation.md), [economy.md](../../docs/economy.md), [items-and-loot.md](../../docs/items-and-loot.md), [monsters.md](../../docs/monsters.md), [interactions.md](../../docs/interactions.md), [architecture.md](../../docs/architecture.md).

## Existing code

[item_definition.gd](../../game/items/item_definition.gd), [inventory.gd](../../game/items/inventory.gd), [chest.gd](../../game/world/chest.gd), [map_instance.gd](../../game/world/map_instance.gd), [world_changes.gd](../../game/world/world_changes.gd), [world_simulation.gd](../../game/world/world_simulation.gd), [ground_item.gd](../../game/world/ground_item.gd).
