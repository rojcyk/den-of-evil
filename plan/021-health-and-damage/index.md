# 21 · Health, mana and damage

[Implementation plan](../index.md) · Status: built

Resolve a supplied hit against a character or breakable object and preserve the resulting state. No combat controls are needed.

## Steps

- [x] [21.1 · Track health, healing and mana](step-1.md) — after [20.1](../020-attributes/step-1.md)
- [x] [21.2 · Resolve the agreed part of a mixed hit](step-2.md) — after [21.1](../021-health-and-damage/step-1.md)

## Scope

Build the resource and mitigation stages of the [Section 11 handoff](../section-11.md). The caller supplies a connected hit. [29.2](../029-combat/step-2.md) extends this same calculation with rolls and penetration.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [combat.md](../../docs/combat.md), [attributes.md](../../docs/attributes.md), [entities.md](../../docs/entities.md).

## Existing code

[player_session.gd](../../game/world/player_session.gd), [world_simulation.gd](../../game/world/world_simulation.gd), [world_changes.gd](../../game/world/world_changes.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd).
