# 25 · NPCs and wandering

[Implementation plan](../index.md) · Status: planned

Start with the blacksmith, provisioner and priest as wandering villagers. Add reputation, deeds, direct actions and dialogue. [35](../035-trade/index.md) covers the four merchant assortments.

## Steps

- [ ] [25.1 · Give a villager a persistent identity](step-1.md) — after [18.1](../018-discoveries/step-1.md), [21.1](../021-health-and-damage/step-1.md)
- [ ] [25.2 · Let villagers wander and return to work](step-2.md) — after [25.1](../025-villagers/step-1.md)

- [ ] [25.3 · Gate NPC services by hidden reputation or deeds](step-3.md) — after [25.1](step-1.md)
- [ ] [25.4 · Approach a villager and open a service directly](step-4.md) — after [25.2](step-2.md), [25.3](step-3.md)

## Scope

Player and NPCs share movement and character rules. NPCs have authored values and a relationship to the player. Their visible kit never becomes an inventory.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [entities.md](../../docs/entities.md), [navigation.md](../../docs/navigation.md), [monsters.md](../../docs/monsters.md), [ashwick.md](../../docs/ashwick.md).

## Existing code

[world_simulation.gd](../../game/world/world_simulation.gd), [actor_occupancy.gd](../../game/world/actor_occupancy.gd), [grid_walk.gd](../../game/world/grid_walk.gd), [interaction_controller.gd](../../game/world/interaction_controller.gd), [npcs.gd](../../game/world/previews/npcs.gd).
