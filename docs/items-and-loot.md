# Items, equipment and loot

## Inventory and chest contents

Select the backpack at the top of the left menu to open **Inventory**. The starter bag has 20 slots in four columns and five rows. It starts empty. Open the [chest in the test yard](interactions.md#test-yard) to see both panels. Its eight slots start with one stack of 100 coins.

| Action | How to use it |
| --- | --- |
| Inspect | Hover, right-click or press and hold a stack to see its name, quantity and description. With only Inventory open, a click or tap also inspects. |
| Take or deposit | With both panels open, click or tap a stack to move it to the other panel. |
| Choose a slot | Drag a stack with the mouse or one finger to a visible slot in the same panel or the other panel. A window covering a slot blocks drops onto it. |
| Take All | Move as much as fits from the chest into Inventory. The button disables when the chest is empty. |
| Close Chest | Select × on Chest to shut the lid and leave Inventory open. |
| Close Inventory | Select × on Inventory or the backpack, or press Escape on desktop. This also closes any open chest and its lid. |

Coins stack to **9,999 per slot**. Stacks of two or more show their quantity in the slot. Automatic transfers fill matching stacks before empty slots. A drag targets only the chosen slot. Anything that cannot fit stays at the source. Dropping outside the slots cancels the drag.

Only the finger that pressed a stack can drag or drop it. Moving another finger already on the screen leaves the gesture intact. Putting another finger down during the gesture cancels it without moving any items.

Drag either title bar to [move Inventory or Chest](settings-and-debug.md#window-positions). Managing items leaves the world running. Opening Settings, resizing the window or losing focus cancels an unfinished drag.

**Keeping loot.** [Replacing the map](world.md#try-the-second-layout) or restarting after [Save and Exit](settings-and-debug.md#save-and-exit) closes the lid and ends access. The bag and chest keep their exact slots together, even for stacks above a newly reduced stack limit. To check, use **Take All** on the fresh yard chest, close and lock it, then save and restart. The bag should hold 100 coins and the chest should still be locked. Unlock and open it to confirm that it stayed empty.

The [west and east vaults](world.md#visit-the-watch-vaults) each start with 61 coins. Both use the same player bag. Deposits, withdrawals and locks affect only the chest you used. Returning to an empty vault chest leaves it empty.

Coins are the only playable item. Purchasing extra bags to expand capacity is a future option. Ground pickups, drops and equipment are outside the current yard.

## Responsibilities

| Area | Owns | Can vary with content |
| --- | --- | --- |
| [Interactions](interactions.md) | Selecting a target, approaching and requesting an action | Actions offered by each item or container |
| Inventory | Storage, capacity, stacking and transfers into or out of a container | Item types and special containers |
| Equipment | Validating what can be equipped and applying its stat changes | Weapons, armor and modifiers |
| Loot | Creating drops and finding valid ground positions | Loot tables and rarity distributions |

Inventory decides whether a transfer succeeds. A loot table decides what drops. Changing a table should have no effect on inventory capacity, stacking or where the bag can land.

## Placing enemy loot

One tile can hold **one ground object**. That object can be a single item or a bag containing multiple items. The contents of a bag do not consume additional ground slots.

1. If an enemy leaves loot, put the items together in a single bag.
2. Try the enemy's tile first. Check that the surface can hold a drop and that its ground slot is free.
3. If the tile is unavailable, place the bag on the nearest available tile. Preserve any object already on the ground.

A character standing over a tile does not consume its ground slot. The player or an NPC can stand above an item or bag. An NPC can still block the player's approach under the normal [collision rules](grid-and-occupancy.md).

| Situation | Expected outcome |
| --- | --- |
| Three items drop on a free tile | One bag holds all three items. |
| A sword is already on the death tile | The sword stays. The new bag goes to the nearest available tile. |
| A second enemy drops loot on a tile with a bag | The existing bag stays. The second bag needs its own tile. |
| An NPC stands over a bag | The bag remains present and takes up the tile's only ground slot. |

The placement rule specifies the nearest available tile. It leaves equally near candidates and the case where no valid tile exists to the implementation. Neither case permits stacking ground objects or overwriting a drop.
