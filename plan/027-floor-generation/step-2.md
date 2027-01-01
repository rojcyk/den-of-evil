# 27.2 · Generate and validate reproducible floor layouts

[27 · Procedural dungeon floors](index.md)

**Depends on** — [27.1](../027-floor-generation/step-1.md), [26.2](../026-dungeon-lifecycle/step-2.md)

## Implementation

Build a required path and optional branches from compatible pieces using a local seeded Godot random generator. Keep layout choices independent of loot and combat draws. Populate stable floor-local placement IDs, keys, gates, treasure and encounter markers. Allow an optional room to have a distinct area level. Keep the local area level and source identity on each relevant marker for [loot](../031-loot/index.md) and [monster population](../036-expedition/step-1.md). Markers do not require enemies or loot rolls.

Keep the authored template separate from a concrete floor. Distinguish the dungeon mode from the run ID and depth. Start with campaign layouts and keep permanent campaign routes separate from later Endless attempts. Resolve a reached floor by run and floor ID before validating its links, placements, pool owners and changes, including during cold restore. Extend the [map catalog](../../game/world/map_catalog.gd) and [change reader](../../game/world/world_changes.gd) without requiring a file per depth. Preserve authored surface and cellar travel. Keep permanent route IDs independent of a layout seed.

Validate walkability using real occupancy, approaches, doors and key acquisition. Bound retries, record failing seeds and supply a known valid fallback. Store the resolved layout or deterministic reconstruction data for this build. Generate only the floors reached.

## Acceptance checks

- A repeatable batch of at least 100 test seeds produces legal paths in both directions. Report fallback frequency and retain representative short, long and rejected layouts for regression.
- Reject a key behind its own lock, an inaccessible lever, a blocked diagonal, an unavoidable optional room or a one-way trap. A failed build never strands the player.
- Repeat a template, local placement IDs and coordinates on two floors in one run. Empty a chest on one and change a door on the other. Restart away from both and verify isolation on return. Reject a change belonging to a different run. Repeat with wounded actors in [36.2](../036-expedition/step-2.md).
- Lose a local key after a one-time discovery. Verify the player can still get out and that mandatory progression has an authored way forward or a documented way to retry. Check permanent routes with [27.3](step-3.md).
- Traverse multiple seeds with real movement. Save mid-floor, return from Ashwick and restart. Layout, doors and remaining contents are identical. A changed seed can produce a different legal route.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- map_definition navigation_search region_navigation dungeon_travel world_changes world_snapshot
```

## Documentation

Record generator inputs, failure reporting, fallback, reproducibility and current-build layout restoration. Update [dungeon.md](../../docs/dungeon.md), [world.md](../../docs/world.md), [architecture.md](../../docs/architecture.md).
