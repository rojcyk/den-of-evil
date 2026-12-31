# 28 · Light, darkness and madness

[Implementation plan](../index.md) · Status: planned

Make carrying light and deciding when to turn back meaningful on a playable descent.

## Steps

- [ ] [28.1 · Calculate darkness, exposure and recovery](step-1.md) — after [20.1](../020-attributes/step-1.md), [21.2](../021-health-and-damage/step-2.md)
- [ ] [28.2 · Carry a timed light and see its remaining protection](step-2.md) — after [28.1](../028-light-and-madness/step-1.md), [24.3](../024-consumables/step-3.md), [20.2](../020-attributes/step-2.md)
- [ ] [28.3 · Play a complete supply-limited descent](step-3.md) — after [27.3](../027-floor-generation/step-3.md), [28.2](../028-light-and-madness/step-2.md), [23.1](../023-personal-stash/step-1.md), [26.4](../026-dungeon-lifecycle/step-4.md), [26.5](../026-dungeon-lifecycle/step-5.md)

## Scope

Protection comes from the simulation. The renderer communicates it. Use replaceable tuning values for light durations, range, exposure, recovery and the extra damage taken.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [dungeon.md](../../docs/dungeon.md), [attributes.md](../../docs/attributes.md), [combat.md](../../docs/combat.md), [settings-and-debug.md](../../docs/settings-and-debug.md), [graphics.md](../../docs/graphics.md).

## Existing code

[light_fixture.gd](../../game/world/light_fixture.gd), [world_simulation.gd](../../game/world/world_simulation.gd), [player_session.gd](../../game/world/player_session.gd), [hud.tscn](../../game/ui/hud.tscn), [graphics.gd](../../game/graphics/graphics.gd).
