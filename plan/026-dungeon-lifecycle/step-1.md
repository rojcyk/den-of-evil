# 26.1 · Identify a run independently of its entrance

[26 · Dungeon instances and floor travel](index.md)

**Depends on** — None. This step can start now.

## Implementation

Keep the current cellar link and authored destinations working. Introduce a stable run ID distinct from the permanent church entrance. Scope each dungeon location by run, floor, walkable surface and tile. Scope each lasting object change by its floor and stable placement or spawned identity. Record the active run even while the player is in Ashwick.

Use isolated fixed floor definitions to prove the new addresses. Preserve the current snapshot reader for older saves. Keep values separate from loaded regions and do not infer a floor from elevation or from a scene path.

## Acceptance checks

- Use the same placement name and tile on two floors and in two test runs. Opening one chest changes exactly one record. Two surfaces of the same floor remain distinguishable.
- Save in town with an active run and restore twice. The entrance finds the same run. Old storage cellar saves and preview saves still work.
- Reject foreign or missing run references before replacing live state. Reading an inactive floor's changes does not instantiate its views.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- dungeon_travel world_location world_changes world_snapshot world_manager save_exit
```

## Documentation

Describe the new address scope, compatibility, validation and lifetime. Update [architecture.md](../../docs/architecture.md), [world.md](../../docs/world.md), [world-plan.md](../../docs/world-plan.md).
