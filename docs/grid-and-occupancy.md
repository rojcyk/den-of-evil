# Grid and occupancy

The square grid is the source of truth for gameplay positions. Every character and ground item has a logical tile. A placed object anchors to the grid and can cover one or many tiles. A tile identifies a location within a map and on a particular walkable surface, so a bridge and the path under it have separate occupancy.

The character model moves smoothly between tile centers. This visual motion never creates a fractional destination, an extra place to drop an item or a shortcut through a blocked tile.

## What occupies a tile

Track each of these questions separately.

| Question | Example |
| --- | --- |
| Does the surface or an object allow entry? | A boulder blocks entry. The opening under an arch allows it. |
| Can the character cross the boundary? | A locked door blocks passage between two otherwise walkable tiles. |
| Is a character in the way? | An NPC or enemy blocks the player by default. |
| Is the ground item slot taken? | A sword or a loot bag uses the single slot. A character can stand over it. |
| What can the player do here? | A chest offers actions even if its own tiles block movement. |

Character collision has a [debug override](settings-and-debug.md). It does not change object collision, the number of ground items allowed or door state. [Loot placement](items-and-loot.md) uses the ground slot independently of character occupancy.

## Actors sharing a map

An actor holds its current tile. Starting a step also reserves the destination and, for a diagonal, both tiles beside the crossing. These reservations stay in place through a reversal or cancellation until the actor reaches a tile center. Removing the actor releases them immediately.

Actors take turns in registration order within each simulation tick. If two actors try to enter the same free tile, the first to start the step claims it. The other actor tries a detour or stops safely. Actors cannot swap places through each other or cut a corner through a moving character. A blocked interaction needs a valid approach before it can run.

The [collision override](settings-and-debug.md#debug-collision-override) lets the player ignore other actors while planning and stepping. Doors still check everyone's reservations. Restoring collision honors a step already underway and permits leaving a shared tile.

## Walls in the test yard

Each thick stone wall block occupies a tile. The [door](interactions.md#test-yard) replaces one block, and its threshold and full swing fit within that tile.

Each thin house wall anchors to an interior tile and blocks crossing one edge. The tile stays walkable and keeps its ground item slot. The player can stand beside the coil of rope on the same tile as the wall.

The house door swings inward. From inside, the player steps clear of the swing before opening or closing it. While the door is open, routes go around the leaf and all 16 floor tiles remain usable.

## Irregular footprints

A footprint describes the tiles that belong to an object, with individual collision and walkability rules. It can have any size or shape. A model's visible extent and its rectangular bounds do not determine the footprint.

For example, an L-shaped ruin occupies five tiles inside a three-by-three area. The other four remain available to the rest of the map.

| Row | Left | Middle | Right |
| --- | --- | --- | --- |
| Back | Wall | Free | Free |
| Center | Wall | Free | Free |
| Front | Wall | Wall | Wall |

An arch is a different case. All five tiles can belong to the same object. Its two pillars block movement while its three passage tiles allow it. A seat can allow entry only as part of sitting.

Rotate the footprint, per-tile rules and any designated [interaction positions](interactions.md) with the object. If a chest opens only from the front, rotating the chest also moves the valid approach. A wide object may allow more than one approach.

**Check the result.** Walk into the inside corner of the ruin, rotate the example and repeat. Cross the arch through each passage. Both navigation and actual movement must reject the pillars and respect the free tiles.
