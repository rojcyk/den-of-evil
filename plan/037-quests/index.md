# 37 · Quests and the journal

[Implementation plan](../index.md) · Status: planned

Tie together clues, explicit acceptance, objective evidence, permanent failure, inventory ownership and one-time rewards.

## Steps

- [ ] [37.1 · Record discoveries and show known quests in the journal](step-1.md) — after [18.3](../018-discoveries/step-3.md), [25.4](../025-villagers/step-4.md), [33.1](../033-progression/step-1.md)
- [ ] [37.2 · Fail unfinished quests when a required NPC dies](step-2.md) — after [30.1](../030-encounters/step-1.md), [37.1](step-1.md)
- [ ] [37.3 · Transfer quest items and grant each reward once](step-3.md) — after [31.3](../031-loot/step-3.md), [31.4](../031-loot/step-4.md), [34.2](../034-abilities/step-2.md), [35.5](../035-trade/step-5.md), [37.2](step-2.md)
- [ ] [37.4 · Verify social consequences through a complete expedition](step-4.md) — after [36.4](../036-expedition/step-4.md), [36.6](../036-expedition/step-6.md), [37.3](step-3.md)

## Scope

Use generic test stories. Keep The Missing Bell, the floor 50 challenge and any repeatable quest design for later. The [Section 14 handoff](../section-14.md) links the NPC, combat and merchant changes that feed this milestone.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [npcs-and-quests.md](../../docs/npcs-and-quests.md), [entities.md](../../docs/entities.md), [interactions.md](../../docs/interactions.md), [economy.md](../../docs/economy.md), [progression.md](../../docs/progression.md), [dungeon.md](../../docs/dungeon.md), [world-plan.md](../../docs/world-plan.md).

## Existing code

[interaction_controller.gd](../../game/world/interaction_controller.gd), [world_changes.gd](../../game/world/world_changes.gd), [player_session.gd](../../game/world/player_session.gd), [item_session.gd](../../game/items/item_session.gd), [inventory.gd](../../game/items/inventory.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd), [hud.gd](../../game/ui/hud.gd).
