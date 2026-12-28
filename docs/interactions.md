# Interactions and doors

An object can offer zero, one or multiple actions. The available actions depend on the target and its current state. An object's footprint, its appearance and its actions are separate decisions.

Use the [primary input](controls-and-camera.md) for the default action and the context menu for alternatives. A ground movement command remains possible on a walkable tile with an item on it. If an NPC stands over a drop, the player should be able to distinguish the two targets when choosing an action.

## From selection to execution

1. Identify the target and chosen action. A new gameplay command replaces the pending command.
2. Determine valid positions for that action. An object can allow its own tile, an adjacent tile or several specific approaches. Positions rotate with the [footprint](grid-and-occupancy.md).
3. If necessary, [walk or run](navigation.md) to a reachable position automatically. Face the target when the action calls for it.
4. Check that the target, range and action are still valid on arrival. Execute a valid pending action once.

Selecting a different destination or action on the way cancels the old action, even if the new approach fails. If the object disappears, the action becomes unavailable or no valid approach remains, the player stops safely. A brief result message takes priority over hover text.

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

These are design examples. The [test yard](#test-yard) has its own set of available actions.

## Doors on a route

| Door state | Result when the player selects a destination beyond it |
| --- | --- |
| Open | Pass through and continue. |
| Closed and unlocked | Open automatically and continue without an extra command. |
| Locked | Approach the door and stop on the near side. The player must unlock it before crossing. |

The same rules apply when approaching an object beyond the door. A player cannot open a chest through a locked door. A particular lock's requirements belong to the [world content](world.md).

### Test yard

From the starting position, click or tap the chest inside the thick stone walls. The player walks through the unlocked door, faces the chest and opens it. The [chest contents and inventory](items-and-loot.md#inventory-and-chest-contents) appear together. The chest starts with 100 coins.

Walking away ends access and dismisses both panels, leaving the lid open. Right-click or press and hold the open chest and choose **Search** to return and resume transfers. Clicking or tapping the open chest directly closes it.

The chest always blocks `(0, -6)`. **Open**, **Search**, **Close**, **Lock** and **Unlock** use the front tile `(0, -5)`. **Examine** also works from the right tile `(1, -6)`. It describes a closed chest or reports whether an open chest contains items without moving the lid or granting access.

The chest starts closed and unlocked. Right-click or press and hold the closed chest and choose **Lock**. A click or tap on a locked chest now performs **Examine** and reports the lock. Choose **Unlock** from the menu, then **Open** separately to regain access. Neither lock action requires a key or changes the contents.

Right-click or press and hold a target to see its current actions. When targets overlap, the menu identifies each object's actions. **Walk here** selects the floor where available. Opening the menu leaves the world running. [Settings](settings-and-debug.md#player-controls-and-pause) pauses both movement and object animations.

Both doors start closed and unlocked. Click or tap a door to open or close it from either side. Select the floor beyond it to walk through. From outside the courtyard, choose **Lock** on the closed stone door, then select the chest. The player stops at the door. Choose **Unlock** and select the chest again. Neither lock requires a key in the yard.
