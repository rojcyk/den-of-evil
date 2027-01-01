# 32 · Player death and expedition integration

[Implementation plan](../index.md) · [Section 11 handoff](../section-11.md) · Status: planned

Resolve final player death anywhere in a single recoverable save operation. Give the player control again at the grave in Ashwick. Prove a dungeon fight from ordinary play through escape, victory and defeat.

## Steps

- [ ] [32.1 · Resolve death inside and outside the dungeon](step-1.md) — after [22.1](../022-equipment/step-1.md), [23.1](../023-personal-stash/step-1.md), [26.6](../026-dungeon-lifecycle/step-6.md), [29.6](../029-combat/step-6.md)
- [ ] [32.2 · Return control at a fresh grave in Ashwick](step-2.md) — after [32.1](step-1.md)
- [ ] [32.3 · Play and verify the full combat expedition](step-3.md) — after [22.2](../022-equipment/step-2.md), [28.3](../028-light-and-madness/step-3.md), [29.9](../029-combat/step-9.md), [30.3](../030-encounters/step-3.md), [32.2](step-2.md)

## Scope

The death transaction can start independently of the encounter roster. Feed it a confirmed final death until real encounters are wired in 32.3. Test death inside the church dungeon, in Ashwick and in the cottage cellar. Only a death inside the dungeon retires that run. Keep Hardcore mode, the quest engine and generated rewards outside this pass.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [Section 11 handoff](../section-11.md), [combat.md](../../docs/combat.md), [dungeon.md](../../docs/dungeon.md), [world-plan.md](../../docs/world-plan.md), [architecture.md](../../docs/architecture.md), [items-and-loot.md](../../docs/items-and-loot.md), [settings-and-debug.md](../../docs/settings-and-debug.md).

## Existing code

[world_manager.gd](../../game/world/world_manager.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd), [checkpoint_store.gd](../../game/world/checkpoint_store.gd), [world_changes.gd](../../game/world/world_changes.gd), [player_session.gd](../../game/world/player_session.gd), [item_session.gd](../../game/items/item_session.gd), [map_instance.gd](../../game/world/map_instance.gd), [main.gd](../../game/main.gd).
