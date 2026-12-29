# Grid and occupancy

The square grid is the source of truth for gameplay positions. Every character and ground item has a logical tile. A placed object anchors to the grid and can cover one or many tiles.

A [world location](architecture.md#world-locations) combines the map, instance, walkable surface and tile. Occupancy and step reservations apply only on that surface in that instance. A bridge and the path under it can share X/Z coordinates independently, as can two copies of a dungeon. Walking up a slope changes elevation while keeping the same surface.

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

An actor holds its current tile. Starting a step also reserves the destination and, for a diagonal, both tiles beside the crossing. A step onto a [bridge ramp](world.md#cross-the-bridge) reserves the ground landing and the ramp tile on their respective floors. These reservations stay in place through a reversal or cancellation until the actor reaches a tile center. Removing the actor releases them immediately.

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

An arch can own five tiles in a row. Its two pillars block movement while its three passage tiles allow it. Each passage offers the arch's actions and **Walk here** on that tile. If objects overlap, the menu lists each object's available actions once. Removing one object leaves other blockers and fixed obstacles in place.

[Author the footprint](architecture.md#object-footprints) and designated [interaction positions](interactions.md) in local coordinates. Placing the object facing any cardinal direction rotates both around its anchor. A chest opens from the front. A wide object can allow several approaches.

Hover feedback follows the selected tile. Selecting a part of the model that overhangs its footprint uses the nearest covered tile. By default, the actor faces the nearest part of the object on arrival and action feedback appears there.

A target spanning [regions](architecture.md#regional-navigation) remains usable from either loaded side. Resolve an overhanging hit to its nearest covered tile first, then require that tile to be loaded. A hole at an object's anchor does not count toward its footprint. The actor must also reach a loaded approach before the action can run.

The current footprint rules support blocked and passable tiles. A seat that allows entry only while sitting would need an additional rule.

**Check the result.** The [footprint tests](../tests/footprint_test.gd) use the ruin and arch as examples outside the playable yard. Walk into the inside corner of the ruin and cross the arch through each passage. Both navigation and actual movement must reject the pillars and respect the free tiles.
