# 27.1 · Assemble the first floor from authored pieces

[27 · Procedural dungeon floors](index.md)

**Depends on** — [26.1](../026-dungeon-lifecycle/step-1.md)

## Implementation

Define reusable room, corridor and connector data using the existing church basement kit. Author a compact set supporting an entrance, exit, junction, optional room and return loop. Record footprint, orientation, usable openings, blocked edges, stable local IDs, placement sockets and walkable surfaces. Inspect existing map validation and terrain import constraints first.

Build one fixed assembly through normal MapDefinition, region, placement and navigation loading. Start on compatible authored floor terrain. Keep the existing undercroft preview available as a reference. Use ordinary paths for regional assets so an inactive floor owns no live mesh.

## Acceptance checks

- Walk from entrance to exit and back, take a detour and change direction at a junction. Verify actual actor clearance, doors, roof cutaway, collision and picking in rotated pieces.
- Reject mismatched elevations, overlapping solids, duplicate placements and unconnected required openings. Optional decoration cannot block a mandatory path.
- Unload the floor and verify view cleanup. Compare its kit with the existing preview and Asset Map at gameplay distance.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- map_definition footprint navigation_search layered_world terrain previews ashwick_journey
```

## Documentation

Document connector conventions, terrain constraints, an authored example and how to inspect it. Update [world.md](../../docs/world.md), [dungeon.md](../../docs/dungeon.md), [ashwick.md](../../docs/ashwick.md).
