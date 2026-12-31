# 22 · Gameplay equipment

[Implementation plan](../index.md) · Status: planned

Move real items between inventory and the ten agreed equipment slots, update bonuses and show the result on the traveller.

## Steps

- [ ] [22.1 · Equip, swap and remove individual items](step-1.md) — after [19.2](../019-item-instances/step-2.md), [20.1](../020-attributes/step-1.md)
- [ ] [22.2 · Equip gear in play and see it on the traveller](step-2.md) — after [22.1](../022-equipment/step-1.md), [20.2](../020-attributes/step-2.md)

## Scope

The anvil is an isolated fitting preview. Reuse visual assets where compatible, keep its temporary selections isolated and start with a small wearable set.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [items-and-loot.md](../../docs/items-and-loot.md), [attributes.md](../../docs/attributes.md), [ashwick.md](../../docs/ashwick.md).

## Existing code

[player_figure.gd](../../game/characters/player_figure.gd), [fitting_figure.gd](../../game/characters/fitting_figure.gd), [equipment_catalog.gd](../../game/world/previews/equipment_catalog.gd), [equipment_preview.gd](../../game/ui/equipment_preview.gd), [inventory_view.gd](../../game/ui/inventory_view.gd).
