# 25.2 · Let villagers wander and return to work

[25 · NPCs and wandering](index.md)

**Depends on** — [25.1](../025-villagers/step-1.md)

## Implementation

Give the blacksmith, provisioner and priest a home area, a few reachable local destinations and intermittent idle and walk behavior. Use existing grid walking, fixed-step simulation, occupancy and normal collision. Integrate the rigs with actual idle and movement states. Keep entrances, the church aisle, stash and narrow routes usable.

Track each actor once even across region boundaries. Release reservations and registrations when retired. Save a valid position and enough local behavior state for a safe resume. A moving target must never trigger a stale action at its old tile.

## Acceptance checks

- Observe all three villagers walking and pausing. A blocked destination produces a safe wait or detour. The player can still reach critical approaches and pass through doors.
- Redirect an approach to a moving villager. Save during movement, reload, cross a stream boundary and return. Check for overlaps, duplicate villagers, blocked tiles and lost targets.
- Capture idle, walk, stop and reversal at play distance. Confirm the NPC previews still show their intended comparison poses.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim navigation_search region_navigation region_stream world_manager save_exit ashwick_journey previews
```

## Documentation

Record home areas, movement and the checks for interacting with a moving NPC. Update [entities.md](../../docs/entities.md), [navigation.md](../../docs/navigation.md), [ashwick.md](../../docs/ashwick.md).
