# 22 · Gameplay equipment

[Implementation plan](../index.md) · Status: built

**Bag** holds carried items. **Inventory** shows the ten equipment slots with silhouettes for empty slots. Choose **Equip** from a piece’s context menu or drag it to a matching slot. Each copy occupies one place. A successful change updates bonuses and the traveller’s appearance together.

## Steps

- [x] [22.1 · Equip, swap and remove individual items](step-1.md) — after [19.4](../019-item-instances/step-4.md), [20.3](../020-attributes/step-3.md)
- [x] [22.2 · Equip gear in play and see it on the traveller](step-2.md) — after [22.1](../022-equipment/step-1.md), [20.2](../020-attributes/step-2.md)

## Scope

The [smithy gear](../../docs/items-and-loot.md#smithy-gear) provides fixed pieces for the [equipment slots](../../docs/items-and-loot.md#equipment-slots). The anvil remains an isolated fitting preview. One weapon set supports a shield, book, talisman, magical focus or other valid off-hand where appropriate. Dual wielding and weapon-set swapping are deferred. [29.9](../029-combat/step-9.md) will use active weapon values in ordinary attacks.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [items-and-loot.md](../../docs/items-and-loot.md), [attributes.md](../../docs/attributes.md), [ashwick.md](../../docs/ashwick.md).

## Existing code

[traveller_equipment.gd](../../game/characters/traveller_equipment.gd), [equipment_grid.gd](../../game/ui/equipment_grid.gd), [inventory_view.gd](../../game/ui/inventory_view.gd), [player_figure.gd](../../game/characters/player_figure.gd), [fitting_figure.gd](../../game/characters/fitting_figure.gd), [equipment_catalog.gd](../../game/world/previews/equipment_catalog.gd), [equipment_preview.gd](../../game/ui/equipment_preview.gd).
