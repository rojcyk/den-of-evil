# Interactions and doors

An object can offer zero, one or multiple actions. The available actions depend on the target and its current state. An object's footprint, its appearance and its actions are separate decisions.

Use the [primary input](controls-and-camera.md) for the default action and the context menu for alternatives. A ground movement command remains possible on a walkable tile with an item on it. If an NPC stands over a drop, the player should be able to distinguish the two targets when choosing an action.

## From selection to execution

1. Identify the target and chosen action. A new gameplay command replaces the pending command.
2. Determine valid positions for that action. An object can allow its own tile, an adjacent tile or several specific approaches. Positions rotate with the [footprint](grid-and-occupancy.md).
3. If necessary, [walk or run](navigation.md) to a reachable position automatically. Face the target when the action calls for it.
4. Check that the target, range and action are still valid on arrival. Execute the action only if it is still pending and valid.

For example, choosing **Open** on a distant chest starts the approach. Selecting a different destination on the way cancels the opening. The player does not need to issue a separate movement command before using the chest.

## Examples of object behavior

| Object | Movement | Example actions |
| --- | --- | --- |
| Ordinary rock | Blocks its tile | None |
| Large boulder | Blocks multiple tiles | Examine |
| Dropped item | Player can enter the tile | Take, Examine |
| Chair | Character can occupy the seat when sitting | Sit, Examine |
| Chest | Blocks its footprint and permits designated approaches | Open, Search, Examine |
| Altar | Can allow use from several sides | Pray, Offer, Examine |
| Door | Passage depends on state | Open, Close, Unlock |

These are examples of supported combinations. The action list is specific to each object.

## Doors on a route

| Door state | Result when the player selects a destination beyond it |
| --- | --- |
| Open | Pass through and continue. |
| Closed and unlocked | Open automatically and continue without an extra command. |
| Locked | Approach the door and stop on the near side. The player must unlock it before crossing. |

The same rules apply when approaching an object beyond the door. A player cannot open a chest through a locked door. A particular lock's requirements belong to the [world content](world.md).

### Test yard

Both doors start closed and unlocked. Click or tap the visible door to approach and open or close it from either side. To walk through, select the floor beyond it. Right-click or press and hold the door for available actions. In the yard, **Lock** and **Unlock** need no key.
