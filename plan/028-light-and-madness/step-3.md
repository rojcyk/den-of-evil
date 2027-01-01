# 28.3 · Play a complete supply-limited descent

[28 · Light, darkness and madness](index.md)

**Depends on** — [27.3](../027-floor-generation/step-3.md), [28.2](../028-light-and-madness/step-2.md), [23.1](../023-personal-stash/step-1.md), [26.4](../026-dungeon-lifecycle/step-4.md), [26.5](../026-dungeon-lifecycle/step-5.md)

## Implementation

Connect the Ashwick stash, fixed supplies, generated floors, darkness, a recovery location and a valuable optional find into one playable trip. Use a deeper side room with a visible warning, an opportunity to turn back and a choice between walking home and spending a portal scroll. Keep this route playable before combat and trading exist.

Preserve active fuel, exposure, earned routes and storage on both paths. Only walking home keeps the floor changes. Successful escape by scroll closes the run. Resolve integration defects and record light use, time spent retracing cleared ground and supply choices. Do not infer final economy or combat balance from this test.

## Acceptance checks

- Prepare in Ashwick, descend, find loot, take a detour, use a fireplace and save partway through a light. Restart in the same room and finish the return trip.
- Repeat once on foot and once using the scroll. Deposit the find and re-enter. Walking preserves the empty source. Escape retires it and the new run has independent sources. Both retain the deposited ID exactly once and the earned shortcut.
- Play a fresh seed and a previously explored one. Verify escape with no remaining supplies, crossing a floor boundary at expiry, and equivalent behavior on mouse and touch. Record the seed and reproducible sequence.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- ashwick_journey dungeon_travel region_stream inventory_view graphics world_changes world_snapshot save_exit
```

## Documentation

Publish the real walkthrough, reproducible seed, observed resource costs and remaining untested decisions. Update [ashwick.md](../../docs/ashwick.md), [dungeon.md](../../docs/dungeon.md), [world-plan.md](../../docs/world-plan.md).
