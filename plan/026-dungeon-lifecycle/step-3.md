# 26.3 · Replace a run without erasing permanent progress

[26 · Dungeon instances and floor travel](index.md)

**Depends on** — [26.2](../026-dungeon-lifecycle/step-2.md)

## Implementation

Partition lasting character and village changes from run-local records. Give permanent shortcuts and waypoint unlocks stable route IDs independent of scene coordinates. Implement closing and replacing a run through the world manager. Exercise it with an isolated test command. Leave the player-facing reset choice, death sequence and actual boss awards to later features.

On replacement, forget old floor contents, doors, discoveries and dropped items while preserving earned routes, village state and the character. Commit retirement and the new active state safely. A failed operation must keep a usable prior state.

## Acceptance checks

- Generate two runs at the same entrance. Identically numbered floors start clean. Old bag drops, removed items and open chest records never leak into the next run.
- Persist a route unlock and a village discovery, regenerate and restart. Both survive. If 23.1 is present, also verify stash ownership and exact item properties.
- Interrupt replacement and test a stale request from the old run. No mixed snapshot, duplicate actor, lost village change or lingering world asset remains.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- dungeon_travel world_changes world_snapshot world_manager save_exit region_stream
```

## Documentation

Explain the two lifetimes and how to verify replacement without enabling death gameplay. Update [architecture.md](../../docs/architecture.md), [dungeon.md](../../docs/dungeon.md), [world-plan.md](../../docs/world-plan.md).
