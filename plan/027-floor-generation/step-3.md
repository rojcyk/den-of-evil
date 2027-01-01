# 27.3 · Preserve earned routes across regenerated floors

[27 · Procedural dungeon floors](index.md)

**Depends on** — [27.2](../027-floor-generation/step-2.md), [26.3](../026-dungeon-lifecycle/step-3.md), [18.3](../018-discoveries/step-3.md)

## Implementation

Implement a permanent passage with a visible near end and an unlock reached by a longer route. Record the route's stable endpoints once. Enforce those connections during generation and validation, even if the gate or lever moves. Include a test spanning earlier floors and a pre-earned waypoint destination. Keep actual waypoint presentation and boss encounters for their own builds.

Connect the generator to the church descent. Exercise ten successive floors as a test depth, with generation on demand. Retain the fixed floors as test fixtures. Never discard an earned passage on fallback or inadvertently bypass a required first encounter.

## Acceptance checks

- Walk the long route, open the far side and take the shortcut back. Visit town, save, then replace the run. The earned connection is immediately usable in the new layout.
- Compare characters with no unlocks, one shortcut and a later waypoint across seeds. Check both directions and valid arrival cells. Use a gated test map to require the boss on foot in every new run and allow an earned later waypoint to bypass it. A shortcut must respect that gate.
- Descend ten floors, revisit an earlier one and restart on it. Track active scenes and resource counts after warm-up. Old floors keep data while inactive render and collision resources release.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- dungeon_travel dungeon_preparation region_stream region_navigation world_changes world_snapshot save_exit ashwick_journey
```

## Documentation

Give the playable church route, shortcut proof, ten-floor test and any outstanding encounter gates. Update [dungeon.md](../../docs/dungeon.md), [world.md](../../docs/world.md), [world-plan.md](../../docs/world-plan.md).
