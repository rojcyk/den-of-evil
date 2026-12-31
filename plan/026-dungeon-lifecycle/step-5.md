# 26.5 · Autosave a completed expedition transition

[26 · Dungeon instances and floor travel](index.md)

**Depends on** — [26.3](../026-dungeon-lifecycle/step-3.md)

## Implementation

Reuse the existing checkpoint writer, validation and recovery path. Add non-exiting saves at committed floor entry, return to Ashwick and run replacement. Support configurable periodic saves on the gameplay clock. Cover the active character's current timeline. Keep development previews isolated. Leave new character selection and triggers for unbuilt features outside this step.

Serialize writes with manual Save and Exit. If requests overlap, make sure the latest complete state wins. Report failures without destroying the session or the last verified file. Measure the effect of saving during repeated travel before choosing the interval.

## Acceptance checks

- On an isolated profile, restart after each transition without using Save and Exit. Restore the exact position, active run, container contents and way out.
- Interrupt a write and exercise a corrupt newest checkpoint. Verify recovery from a known good file. A subsequent manual save cannot be overwritten by a delayed autosave.
- Pause, cancel travel and resume. No partial transition becomes a checkpoint. Include a portal return when 26.4 exists.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- save_exit world_snapshot world_manager dungeon_preparation dungeon_travel
```

## Documentation

List actual autosave triggers, recovery behavior and later additions separately. Update [world-plan.md](../../docs/world-plan.md), [settings-and-debug.md](../../docs/settings-and-debug.md), [architecture.md](../../docs/architecture.md), [dungeon.md](../../docs/dungeon.md).
