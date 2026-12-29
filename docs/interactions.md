# Interactions and doors

An object can offer zero, one or multiple actions. The available actions depend on the target and its current state. An object's footprint, its appearance and its actions are separate decisions.

Use the [primary input](controls-and-camera.md) for the default action and the context menu for alternatives. A ground movement command remains possible on a walkable tile with an item on it. If an NPC stands over a drop, the player should be able to distinguish the two targets when choosing an action.

## From selection to execution

1. Identify the target and chosen action. A new gameplay command replaces the pending command.
2. Determine valid positions for that action. An object can allow its own tile, an adjacent tile or several specific approaches. Positions rotate with the [footprint](grid-and-occupancy.md).
3. If necessary, [walk or run](navigation.md) to a reachable position automatically. Face the target when the action calls for it.
4. Check that the target, range and action are still valid on arrival. Execute a valid pending action once.

Selecting a different destination or action on the way cancels the old action, even if the new approach fails. If the object disappears, the action becomes unavailable or no valid approach remains, the player stops safely. A brief result message takes priority over hover text.

## Examine and discoveries

**Examine** is the single world action for inspection. The character approaches a valid position and faces the target. Recheck the action on arrival. The required distance can vary by target. Show a short description of what the character observes. Detailed item statistics belong in Inventory.

The result can depend on the target's state, earlier discoveries, items the player carries or quest progress. Examination can grant an item, reveal a new action, advance a quest or change the world. The following examples illustrate the design.

| Target | First examination | Later visits |
| --- | --- | --- |
| Birch tree chosen for examination | “A birch tree.” | The same description can serve many trees. |
| Prayer book | A brass key falls from the pages. The player receives it. | The book describes the missing pages. It never gives a second key. |
| Extinguished fireplace | The player notices a lever behind the ashes. | **Pull lever** appears in the context menu when its conditions are met. The player chooses when to pull it. |

Record a discovery and any reward together. Rebuilding the [entity](entities.md#what-survives-a-return) after travel or **Save and Exit** restores the revealed action or the result of using it. Merely opening the context menu reveals nothing hidden.

## Examples of object behavior

| Object | Movement | Example actions |
| --- | --- | --- |
| Ordinary rock | Blocks its tile | None |
| Large boulder | Blocks multiple tiles | Examine |
| Dropped item | Player can enter the tile | Take, Examine |
| Chair | Blocks its tile and keeps the approach clear for standing up | Sit, Stand up |
| Chest | Blocks its footprint and permits designated approaches | Open, Search, Examine |
| Altar | Can allow use from several sides | Pray, Offer, Examine |
| Door | Passage depends on state | Open, Close, Unlock |

These are design examples. The [test yard](#test-yard) has its own set of available actions.

## Chairs, beds, candles and fireplaces

Enter an [Ashwick cottage](ashwick.md#walk-the-village) so the roof lifts and you can select the furnishings. Click or tap a chair to **Sit** or a bed to **Lie down**. You walk to a reachable tile along any side, with no wall between you and the furniture.

Select the same chair or bed to **Stand up**. Choosing another destination or interaction also gets you up. If you [save and exit](settings-and-debug.md#save-and-exit) while resting, you resume standing on the tile you approached from.

Click or tap a dining table to **Extinguish** its candle or **Light** it again. Inside the church, select either group of candles or the altar itself to put out or relight all six together. You approach a table or the altar from any clear side. A fireplace offers the same actions from either tile in front of the firebox.

In Ashwick a wisp of smoke rises from each extinguished wick. The altar makes one sound for all six candles. Putting out a fireplace stops the crackling and sends a wider puff of smoke up from the logs. Relighting either a candle or a fireplace clears any remaining smoke and briefly brightens the flame.

Candles and fireplaces start lit and need no fuel. Each table, altar and fireplace remembers its own state across travel and restart.

## Doors on a route

| Door state | Result when the player selects a destination beyond it |
| --- | --- |
| Open | Pass through and continue. |
| Closed and unlocked | Open automatically and continue without an extra command. |
| Locked | Use an open route around the door if available. Otherwise stop on the near side. The player must clear the obstruction and issue a new command. |

The same rules apply when approaching an object beyond the door. A player cannot open a chest through a locked door. A particular lock's requirements belong to the [world content](world.md).

In [Ashwick](ashwick.md#walk-the-village), opening a door by hand or on a route releases the latch once. Any lanterns on the frame dim briefly. Trying a locked door shakes the lock and sounds a rattle only when you reach it. Taking a detour or changing your destination before contact leaves the lock still.

### Keys and access

Click or tap a locked, keyed chest or door to **Unlock** it. The hover hint names the key. If you lack it, the player approaches the lock and a message names the missing key. Unlocking leaves the chest or door closed. Select it again to **Open**, or walk through an unlocked door to open it automatically.

To lock it again, close it, then right-click or hold and choose **Lock**. Both **Lock** and **Unlock** check for the matching key in your own Inventory when the action resolves. Dropping the key on the way, leaving it in a container or carrying a different key fails the check. You keep the key after use. Once unlocked, the object stays unlocked through closing, travel and restart until you lock it again.

Walking toward a locked door never uses a key or attacks the door. To use the key, choose **Unlock** and issue a new command to continue.

### Breaking doors and chests

Ordinary doors and chests are generally destructible. Their definitions determine whether the player can attack them and supply their HP, [armor, resistances](combat.md#armor-and-resistances) and immunities. A lightly built Ashwick door might have little health or armor. A dungeon door might withstand many blows. Lockpicking is outside the design.

The player can deliberately attack a destructible door or chest without its key. A destroyed door leaves its passage open. Breaking a chest risks destroying some of its contents. The surviving items become [ground loot](items-and-loot.md#ground-items-and-pickups). Unlocking and opening the chest avoids that risk.

Resolve the loss once. Record the chest's destruction, remaining ground loot and items taken by the player in the same [checkpoint](world-plan.md#save-and-exit). Returning to the area must never refill the chest or roll for losses again. The chance of loss and any protection for quest items remain open.

### Test yard

1. Take the round brass **Chest key** at (1, −1), outside the stone courtyard.
2. Select the chest inside the courtyard. The player walks through the unlocked stone door to **Unlock** the chest. Select it again to **Open** the [chest and Inventory](items-and-loot.md#inventory-and-chest-contents) together.
3. Use **Take All** for 100 coins and the pointed iron **House key**. Close Inventory. If the house is out of view, walk back toward the crossroads.
4. Select the house door on the east wall to **Unlock** it. Now select the rope inside to walk through the door and take it.

Walking away ends access and dismisses both panels, leaving the lid open. Right-click or press and hold the open chest and choose **Search** to return and resume transfers. Clicking or tapping the open chest directly closes it.

The chest always blocks `(0, -6)`. **Open**, **Search**, **Close**, **Lock** and **Unlock** use the front tile `(0, -5)`. **Examine** also works from the right tile `(1, -6)`. It describes a closed chest or reports whether an open chest contains items without moving the lid or granting access.

Right-click or press and hold a target to see its current actions. When targets overlap, the menu identifies each object's actions. **Walk here** selects the floor where available. Opening the menu leaves the world running. [Settings](settings-and-debug.md#player-controls-and-pause) pauses both movement and object animations.

Click or tap the [house rope](items-and-loot.md#ground-items-and-pickups) or its tile to **Take** it. A direct hit on a door operates the door. **Take**, **Examine** and **Open** on ground loot require stopping on the item's exact tile and floor. Choosing **Walk here** instead lets you stand over the item without taking it.

**Locks without keys.** The stone entrance, tollhouse and vault locks still work without keys. From outside the courtyard, choose **Lock** on the closed stone door, then select the chest. The player stops at the door. Choose **Unlock** from the door menu and select the chest again. On the [east road](world.md#walk-the-east-road), a locked tollhouse door leaves a route around the building. A click or tap on a locked, keyless chest performs **Examine**. Use its menu to unlock it.

## Vault stairs

The [vault arches](world.md#visit-the-watch-vaults) block one tile each. On the road their only action is **Enter**. Inside it is **Exit**. Click or tap to perform it, or right-click or hold to open the menu. Releasing a hold leaves the choice to you. Only the player can travel.

The destination starts loading as you approach the front of the stairs. If you reach them first, you wait there briefly. Repeated taps on the same stairs keep the trip in progress. You can still cancel by choosing another destination or action, even if the new action fails. Settings pauses the approach and prevents travel until you resume.

If the destination cannot load, **Travel unavailable** leaves you at the departure point with your bag. Select the stairs again to retry. Once you arrive, held touches, menus and commands from the previous map expire. Leaving requires another explicit action.
