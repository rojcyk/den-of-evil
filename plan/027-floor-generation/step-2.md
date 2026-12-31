# 27.2 · Generate and validate reproducible floor layouts

[27 · Procedural dungeon floors](index.md)

**Depends on** — [27.1](../027-floor-generation/step-1.md), [26.2](../026-dungeon-lifecycle/step-2.md)

## Implementation

Build a required path and optional branches from compatible pieces using a local seeded Godot random generator. Keep layout choices independent of loot and combat draws. Populate stable floor-local placement IDs, keys, gates, treasure and encounter markers. Allow an optional room to have a distinct area level. Markers do not require enemies or loot rolls.

Validate walkability using real occupancy, approaches, doors and key acquisition. Bound retries, record failing seeds and supply a known valid fallback. Store the resolved layout or versioned reconstruction data that can reproduce existing saves after content changes. Generate only the floors reached.

## Acceptance checks

- A repeatable batch of at least 100 test seeds produces legal paths in both directions. Report fallback frequency and retain representative short, long and rejected layouts for regression.
- Reject a key behind its own lock, an inaccessible lever, a blocked diagonal, an unavoidable optional room or a one-way trap. A failed build never strands the player.
- Traverse multiple seeds with real movement. Save mid-floor, return from Ashwick and restart. Layout, doors and remaining contents are identical. A changed seed can produce a different legal route.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- map_definition navigation_search region_navigation dungeon_travel world_changes world_snapshot
```

## Documentation

Record generator inputs, failure reporting, fallback, reproducibility and save compatibility. Update [dungeon.md](../../docs/dungeon.md), [world.md](../../docs/world.md), [architecture.md](../../docs/architecture.md).
