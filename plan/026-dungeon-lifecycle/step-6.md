# 26.6 · Distinguish a trip home from a floor transition

[26 · Dungeon instances and floor travel](index.md)

**Depends on** — [26.4](step-4.md), [26.5](step-5.md)

## Implementation

Update the existing [travel and autosave path](../../docs/architecture.md#expedition-autosaves). Record the departure run ID and method. Stairs and waypoints preserve the run. Successful scroll escape and dungeon death retire it. A death outside the church dungeon produces no return. Give each successful return from the church dungeon to Ashwick an identity scoped to the character and trip. Multiple trips can share one dungeon run. Keep ordinary transition autosaves intact. A listener on every expedition_committed signal would count stairs and run replacement as shopping trips.

Keep the set of actually visited floor IDs per instance and whether this trip included a first visit. Mark only successful arrivals, including waypoints. Capture this fact with the return before clearing the trip or retiring the run. A new floor makes the next return eligible for [restock](../../docs/npcs-and-quests.md#when-stock-changes). Multiple discoveries never bank extra refreshes. Record the return in the committed state before autosave. Let consumers process it exactly once. Use a test consumer now, then integrate death in [32.1](../032-death/step-1.md), merchants in [35.3](../035-trade/step-3.md) and waypoint travel when available. Loading a checkpoint is never a new arrival.

## Acceptance checks

- Descend, climb between floors, walk home, descend into the same run and escape by scroll. Observe two different return IDs. The first preserves the dungeon, the second closes it. A re-entry creates fresh visit history.
- Repeat an all-revisit trip. Observe another return ID with no restock eligibility. A new instance allows first visits again. Generating floors in advance, previewing them or resuming on the same floor never counts.
- Try a failed portal, interrupted cast, run replacement in town, cellar visit, preview travel and reload. No additional return. A duplicate completion for the same trip is harmless.
- Interrupt a checkpoint write. A recovered state contains either the prior trip or the whole return with its consumer result. Restoring twice cannot replay it.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- dungeon_travel church_descent run_replacement expedition_autosave world_snapshot save_exit
```

## Documentation

List qualifying returns and the order relative to autosaves. Update [dungeon.md](../../docs/dungeon.md), [world-plan.md](../../docs/world-plan.md), [architecture.md](../../docs/architecture.md).
