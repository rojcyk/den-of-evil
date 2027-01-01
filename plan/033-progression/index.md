# 33 · Characters, levels and the passive tree

[Implementation plan](../index.md) · Status: planned

Keep one world per character. Gain levels from eligible kills and specialize through a shared tree.

## Steps

- [ ] [33.1 · Create and resume independent characters](step-1.md) — after [20.2](../020-attributes/step-2.md), [26.5](../026-dungeon-lifecycle/step-5.md)
- [ ] [33.2 · Award kill XP and level gains exactly once](step-2.md) — after [30.1](../030-encounters/step-1.md), [33.1](step-1.md)
- [ ] [33.3 · Spend one point pool on a connected passive tree](step-3.md) — after [29.4](../029-combat/step-4.md), [33.2](step-2.md)
- [ ] [33.4 · Preview and pay for redistribution at a shrine](step-4.md) — after [33.3](step-3.md), [34.3](../034-abilities/step-3.md), [35.1](../035-trade/step-1.md)

## Scope

Use the existing source-based statistics and checkpoint writer. Use a small connected tree and configurable tuning. Character backgrounds, classes and automatic damage scaling are outside V1. The paid refund step also uses the later payment and ability steps.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [progression.md](../../docs/progression.md), [attributes.md](../../docs/attributes.md), [combat.md](../../docs/combat.md), [dungeon.md](../../docs/dungeon.md), [architecture.md](../../docs/architecture.md).

## Existing code

[character_stats.gd](../../game/characters/character_stats.gd), [resource_pools.gd](../../game/characters/resource_pools.gd), [player_session.gd](../../game/world/player_session.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd), [checkpoint_store.gd](../../game/world/checkpoint_store.gd), [character_panel.gd](../../game/ui/character_panel.gd).
