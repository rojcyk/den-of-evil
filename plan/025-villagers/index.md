# 25 · NPCs and wandering

[Implementation plan](../index.md) · Status: planned

Bring the blacksmith, merchant and priest into the playable village as persistent, examinable characters who can walk locally.

## Steps

- [ ] [25.1 · Give a villager a persistent identity](step-1.md) — after [18.1](../018-discoveries/step-1.md), [21.1](../021-health-and-damage/step-1.md)
- [ ] [25.2 · Let villagers wander and return to work](step-2.md) — after [25.1](../025-villagers/step-1.md)

## Scope

Player and NPCs share movement and character rules. NPCs have authored values and a relationship to the player. Their visible kit never becomes an inventory.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [entities.md](../../docs/entities.md), [navigation.md](../../docs/navigation.md), [monsters.md](../../docs/monsters.md), [ashwick.md](../../docs/ashwick.md).

## Existing code

[world_simulation.gd](../../game/world/world_simulation.gd), [actor_occupancy.gd](../../game/world/actor_occupancy.gd), [grid_walk.gd](../../game/world/grid_walk.gd), [interaction_controller.gd](../../game/world/interaction_controller.gd), [npcs.gd](../../game/world/previews/npcs.gd).
