# 26.2 · Travel between floors and come back through the church

[26 · Dungeon instances and floor travel](index.md)

**Depends on** — [26.1](../026-dungeon-lifecycle/step-1.md)

## Implementation

Connect the church to a short descent with at least two fixed playable floors, using existing basement pieces. Keep the western cottage cellar separate. Support stairs in both directions, a valid return to the church and re-entry to the same living run. Keep stair preparation cancellable and activate the destination only after a legal arrival is ready.

Include an ordinary chest and door to exercise persistence. Reuse normal map loading and cleanup. Avoid a special map-menu route that bypasses the stairs. Preserve development previews and their isolated saves.

## Acceptance checks

- Enter, empty a chest, change a door, drop an item, descend and come back upstairs. Repeat through Ashwick and a process restart. The exact changes and available exits survive.
- Cancel the approach, interrupt destination preparation and simulate an invalid arrival. The original floor and bag remain usable. A retry resolves once.
- Travel repeatedly with streaming active. Verify released map views, targets and resources, including a save while crossing a boundary.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- dungeon_preparation dungeon_travel layered_world world_manager region_stream save_exit ashwick_journey
```

## Documentation

Describe the church route, fixed floors and the difference from the storage cellar. Update [world.md](../../docs/world.md), [dungeon.md](../../docs/dungeon.md), [ashwick.md](../../docs/ashwick.md).
