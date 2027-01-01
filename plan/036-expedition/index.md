# 36 · Dungeon population and campaign integration

[Implementation plan](../index.md) · Status: planned

Bring the earlier systems together in a playable descent with persistent rewards and consequences.

## Steps

- [ ] [36.1 · Populate rooms with persistent variants and elite modifiers](step-1.md) — after [27.2](../027-floor-generation/step-2.md), [30.2](../030-encounters/step-2.md), [31.4](../031-loot/step-4.md), [33.2](../033-progression/step-2.md)
- [ ] [36.2 · Connect authored encounters and permanent waypoints](step-2.md) — after [26.6](../026-dungeon-lifecycle/step-6.md), [27.3](../027-floor-generation/step-3.md), [30.3](../030-encounters/step-3.md), [36.1](step-1.md)
- [ ] [36.3 · Retain expedition records across runs and characters](step-3.md) — after [32.1](../032-death/step-1.md), [34.2](../034-abilities/step-2.md), [36.2](step-2.md)
- [ ] [36.4 · Verify a complete expedition with merchants and progression](step-4.md) — after [28.3](../028-light-and-madness/step-3.md), [31.5](../031-loot/step-5.md), [32.3](../032-death/step-3.md), [33.4](../033-progression/step-4.md), [34.3](../034-abilities/step-3.md), [35.5](../035-trade/step-5.md), [36.3](step-3.md)
- [ ] [36.5 · Complete the campaign and unlock Endless](step-5.md) — after [32.3](../032-death/step-3.md), [36.3](step-3.md)
- [ ] [36.6 · Play Endless and keep personal depth records](step-6.md) — after [36.5](step-5.md), [31.5](../031-loot/step-5.md)

## Scope

Prove a finite campaign ending and an escalating Endless attempt using a small test roster. Extend the fixed expedition in 32.3 without requiring final production depth, a full quest engine or final tuning. Keep the bell and other story ideas in the quest backlog.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [monsters.md](../../docs/monsters.md), [dungeon.md](../../docs/dungeon.md), [progression.md](../../docs/progression.md), [item-generation.md](../../docs/item-generation.md), [economy.md](../../docs/economy.md), [world-plan.md](../../docs/world-plan.md).

## Existing code

[church_floor.gd](../../game/world/church_floor.gd), [map_instance.gd](../../game/world/map_instance.gd), [world_simulation.gd](../../game/world/world_simulation.gd), [world_manager.gd](../../game/world/world_manager.gd), [world_changes.gd](../../game/world/world_changes.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd).
