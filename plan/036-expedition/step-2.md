# 36.2 · Connect authored encounters and permanent waypoints

[36 · Dungeon population and campaign integration](index.md)

**Depends on** — [26.6](../026-dungeon-lifecycle/step-6.md), [27.3](../027-floor-generation/step-3.md), [30.3](../030-encounters/step-3.md), [36.1](step-1.md)

## Implementation

Demonstrate a finite sequence of generated floors with evolving surroundings, one individually named and modeled Unique per covered floor, and an authored Boss on an explicitly configured test floor. Keep encounter values authored and XP multipliers separate. Keep production length and cadence open. Give the campaign a terminal encounter marker for [36.5](step-5.md).

Require first victory at the gate. Allow a specially selected victory to unlock a permanent two-way waypoint to Ashwick. Use a test interaction until its appearance and destinations are settled. Keep other shortcuts permanent. Consume the same return operation as walking home.

## Acceptance checks

- Reuse the same local actor ID on two floors. Wound one and kill the other. Revisit after a cold restart. Use test data for 1, 10 and 100 reached floors, including lightly and heavily changed runs. Measure capture, write, validation, resume time and peak memory. Check that visiting more floors does not retain their live scenes.
- Validate the last configured campaign depth and a higher-level optional room. Check encounter definitions, valid drops for each promised category, permanent routes and an exit. Report missing content before allowing entry. Test a capped character against defenses and exposure at that depth. Keep the final campaign length open. Test escalating Endless pressure in [36.6](step-6.md).
- Try a fresh character, one with a shortcut and one with an earned waypoint across different layouts. Verify valid arrival and return, no skipped mandatory first encounter, safe regeneration and permanent access.
- Escape by scroll, then win in a fresh run. The failed cast retains the original boss. Successful escape ends the instance. Neither grants an unlock. The first victory pays once and autosaves.
- Use a waypoint to return and descend again. The same run persists. Count one homecoming. Ordinary altars still restore sanity independently. Verify each covered floor's Unique and the Boss have their own identities.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- dungeon_travel run_replacement region_stream expedition_autosave world_snapshot save_exit
```

## Documentation

Record supported test depths, unlocks, route evidence and open production choices. Update [dungeon.md](../../docs/dungeon.md), [monsters.md](../../docs/monsters.md), [world.md](../../docs/world.md), [world-plan.md](../../docs/world-plan.md).
