# Items, equipment and loot

One tile can hold **one ground object**. That object can be a single item or a bag containing multiple items. The contents of a bag do not consume additional ground slots.

## Responsibilities

| Area | Owns | Can vary with content |
| --- | --- | --- |
| [Interactions](interactions.md) | Selecting a target, approaching and requesting an action | Actions offered by each item or container |
| Inventory | Storage, capacity, stacking and transfers into or out of a container | Item types and special containers |
| Equipment | Validating what can be equipped and applying its stat changes | Weapons, armor and modifiers |
| Loot | Creating drops and finding valid ground positions | Loot tables and rarity distributions |

Inventory decides whether a transfer succeeds. A loot table decides what drops. Changing a table should have no effect on inventory capacity, stacking or where the bag can land.

## Placing enemy loot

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
