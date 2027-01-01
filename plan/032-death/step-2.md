# 32.2 · Return control at a fresh grave in Ashwick

[32 · Player death and expedition integration](index.md)

**Depends on** — [32.1](step-1.md)

## Implementation

Give the committed destination a stable grave placement and valid connected exit in Ashwick. Integrate the grave, the traveller's crawl out and the transition back to normal control using the project character, environment, map and sound workflows. Test normal camera and input. Restore the traveller’s appearance from the [retained equipment](../../docs/items-and-loot.md#equipment-slots), including visible inactive pieces. Keep the grave and exit clear of occupants, attackers and obstacles. Reserve space through arrival and the first controllable step. Verify surviving attackers return to their positions without healing or losing hostility.

Separate the pending arrival and completion flags from view playback. Use the already committed 32.1 result to start the presentation. Reattaching the actor, interrupting a view or loading a save must lead to one controllable traveller on valid ground. Provide a safe completion path even if animation or sound is unavailable. Reuse normal streaming and checkpoint restoration. Leave death costs entirely in 32.1.

## Acceptance checks

- Trigger a final death in the dungeon, in Ashwick and in the cottage cellar. The traveller lies in the freshly dug grave, climbs out, regains control and can walk to storage and the church.
- Restart at committed arrival, during presentation and after control returns. No repeated loss, duplicate actor, permanent input lock, stuck path or later replay of a completed arrival.
- Obstruct the preferred exit and test a legal fallback. Walk away until the area unloads, return and save again. Verify actor count, occupancy and released presentation resources.
- Capture the return and first movement in both visual modes. Check muted play, mouse and touch. Follow the Asset Map rules for any reusable additions.

## Verification

Add grave arrival and blocked-exit coverage with restart at each boundary. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- ashwick_journey region_navigation region_stream world_rendering world_manager world_snapshot save_exit
```

## Documentation

Document the location, restart behavior, manual route and any new reusable assets. Update [ashwick.md](../../docs/ashwick.md), [dungeon.md](../../docs/dungeon.md), [world-plan.md](../../docs/world-plan.md), [graphics.md](../../docs/graphics.md).
