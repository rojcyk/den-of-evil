# 20 · Character attributes and statistics

[Implementation plan](../index.md) · Status: in progress

Make the five attributes, derived values and equipment requirements inspectable and testable for player and NPC definitions.

## Steps

- [x] [20.1 · Compute character statistics from their sources](step-1.md) — after [17.1](../017-entities/step-1.md)
- [x] [20.2 · Show the player their character values](step-2.md) — after [20.1](../020-attributes/step-1.md)

- [ ] [20.3 · Apply identified gear properties through character statistics](step-3.md) — after [19.4](../019-item-instances/step-4.md), [20.2](step-2.md), [29.1](../029-combat/step-1.md)

## Scope

A permanent bonus, an equipment contribution and a temporary effect can change the same statistic. Only qualifying sources count toward requirements. Keep formulas and presentation separate.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [attributes.md](../../docs/attributes.md), [entities.md](../../docs/entities.md), [combat.md](../../docs/combat.md).

## Existing code

[player_session.gd](../../game/world/player_session.gd), [hud.tscn](../../game/ui/hud.tscn), [default_theme.tres](../../game/ui/theme/default_theme.tres).
