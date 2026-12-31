# 26 · Dungeon instances and floor travel

[Implementation plan](../index.md) · Status: planned

Separate the permanent church entrance from replaceable dungeon runs. Keep one active run through floor changes, village visits and restart.

## Steps

- [ ] [26.1 · Identify a run independently of its entrance](step-1.md)
- [ ] [26.2 · Travel between floors and come back through the church](step-2.md) — after [26.1](../026-dungeon-lifecycle/step-1.md)
- [ ] [26.3 · Replace a run without erasing permanent progress](step-3.md) — after [26.2](../026-dungeon-lifecycle/step-2.md)
- [ ] [26.4 · Return to Ashwick with a one-way scroll](step-4.md) — after [26.2](step-2.md), [24.3](../024-consumables/step-3.md), [21.2](../021-health-and-damage/step-2.md)
- [ ] [26.5 · Autosave a completed expedition transition](step-5.md) — after [26.3](step-3.md)

## Scope

Prove travel and saving with small fixed layouts before introducing random layouts. The current storage cellar and existing preview maps keep their own identities.

## Read first

[Shared implementation and verification rules](../index.md#shared-rules), [dungeon.md](../../docs/dungeon.md), [world.md](../../docs/world.md), [world-plan.md](../../docs/world-plan.md), [architecture.md](../../docs/architecture.md).

## Existing code

[dungeon_link.gd](../../game/world/dungeon_link.gd), [world_location.gd](../../game/world/world_location.gd), [world_manager.gd](../../game/world/world_manager.gd), [world_changes.gd](../../game/world/world_changes.gd), [world_snapshot.gd](../../game/world/world_snapshot.gd).
