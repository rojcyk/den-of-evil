# 30 · NPCs, destruction and encounters

[Implementation plan](../index.md) · [Section 11 handoff](../section-11.md) · Status: planned

Let real actors and placements take part in combat. Use one controlled encounter to test how players, allies, bystanders, enemies, doors and chests share the same rules.

## Steps

- [ ] [30.1 · Resolve NPC deaths and broken doors and chests](step-1.md) — after [18.4](../018-discoveries/step-4.md), [25.4](../025-villagers/step-4.md), [29.6](../029-combat/step-6.md)
- [ ] [30.2 · Detect, pursue and fight with shared NPC actions](step-2.md) — after [25.2](../025-villagers/step-2.md), [28.2](../028-light-and-madness/step-2.md), [29.8](../029-combat/step-8.md), [30.1](step-1.md)
- [ ] [30.3 · Bind a gated encounter to a floor and a portal escape](step-3.md) — after [26.4](../026-dungeon-lifecycle/step-4.md), [26.5](../026-dungeon-lifecycle/step-5.md), [27.3](../027-floor-generation/step-3.md), [30.2](step-2.md)

## Scope

Use stable encounter and placement IDs on an isolated test floor until [32.3](../032-death/step-3.md). Exercise the normal simulation and save path. A fixed reward proves ownership and allows integration without waiting for milestone 31. Leave trading, quest implementation, procedural monster modifiers, production boss cadence and population of every floor for later.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [Section 11 handoff](../section-11.md), [combat.md](../../docs/combat.md), [monsters.md](../../docs/monsters.md), [entities.md](../../docs/entities.md), [interactions.md](../../docs/interactions.md), [dungeon.md](../../docs/dungeon.md), [item-generation.md](../../docs/item-generation.md).

## Existing code

[world_simulation.gd](../../game/world/world_simulation.gd), [world_changes.gd](../../game/world/world_changes.gd), [world_manager.gd](../../game/world/world_manager.gd), [actor_occupancy.gd](../../game/world/actor_occupancy.gd), [door.gd](../../game/world/door.gd), [chest.gd](../../game/world/chest.gd), [church_floor.gd](../../game/world/church_floor.gd), [item_session.gd](../../game/items/item_session.gd).
