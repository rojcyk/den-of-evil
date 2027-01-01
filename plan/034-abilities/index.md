# 34 · Learning abilities and using a loadout

[Implementation plan](../index.md) · Status: planned

Acquire and rank active abilities in several ways, then use them through the ordinary controls.

## Steps

- [ ] [34.1 · Learn skills independently of their requirements](step-1.md) — after [25.4](../025-villagers/step-4.md), [29.7](../029-combat/step-7.md), [33.1](../033-progression/step-1.md)
- [ ] [34.2 · Read manuscripts and combine learned ranks with weapon grants](step-2.md) — after [22.1](../022-equipment/step-1.md), [24.1](../024-consumables/step-1.md), [34.1](step-1.md)
- [ ] [34.3 · Bind learned skills and two quick consumables in play](step-3.md) — after [22.2](../022-equipment/step-2.md), [34.2](step-2.md)

## Scope

Use fixed books, teachers and grants first. Use [25.4](../025-villagers/step-4.md) for NPC access while keeping the learning operation independent of its view. Actual quest delivery is tested in [37.3](../037-quests/step-3.md).

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [progression.md](../../docs/progression.md), [economy.md](../../docs/economy.md), [combat.md](../../docs/combat.md), [controls-and-camera.md](../../docs/controls-and-camera.md), [entities.md](../../docs/entities.md).

## Existing code

[item_session.gd](../../game/items/item_session.gd), [inventory.gd](../../game/items/inventory.gd), [player_session.gd](../../game/world/player_session.gd), [interaction_controller.gd](../../game/world/interaction_controller.gd), [hud.gd](../../game/ui/hud.gd).
