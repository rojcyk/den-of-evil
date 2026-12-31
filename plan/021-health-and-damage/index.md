# 21 · Health, mana and damage

[Implementation plan](../index.md) · Status: planned

Resolve a supplied hit against a character or breakable object and preserve the resulting state. No combat controls are needed.

## Steps

- [ ] [21.1 · Track health, healing and mana](step-1.md) — after [20.1](../020-attributes/step-1.md)
- [ ] [21.2 · Resolve the agreed part of a mixed hit](step-2.md) — after [21.1](../021-health-and-damage/step-1.md)

## Scope

This is the agreed part of damage resolution. The caller supplies the hit. How attacks connect, critically strike or penetrate defenses remains open.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [combat.md](../../docs/combat.md), [attributes.md](../../docs/attributes.md), [entities.md](../../docs/entities.md).

## Existing code

[player_session.gd](../../game/world/player_session.gd), [world_simulation.gd](../../game/world/world_simulation.gd), [world_changes.gd](../../game/world/world_changes.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd).
