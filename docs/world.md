# World and traversal

## Playable test yard

The game starts in a [handcrafted yard](../game/world/test_yard.tscn) with one continuous surface. Its 65 × 65 tiles have centers at integer X and Z coordinates from −32 to +32. The outer edges lie at ±32.5 on both axes. Elevation ranges from about −2.707 to +2.935. The hills and hollows are always present. **Grid** controls the tile lines, and the **Elevation** readout follows the player.

Open [test_yard_layout.tres](../game/world/test_yard_layout.tres) in the Godot Inspector to edit placements. Each coordinate pair gives X and Z in that order. The player starts at (0, 0). The layout defines the stone wall runs, house footprint, both doorways, pillars, rocks, chest with 100 coins and rope with its offset within the tile.

Choose a clear floor tile for the spawn. If the spawn is blocked or outside the map, or the starting coins cannot fit in the chest, the game stops at startup and reports the layout error in Godot.

Place the stone door on a wall tile and the house door on an inside perimeter tile facing outward. Check that the player can approach each door from both sides and reach the front of the chest. To change the map dimensions or slopes, edit the [terrain in Blender](graphics.md#yard-terrain).

## Planned world

The broader design starts with a handcrafted open zone. Gated submaps, including dungeons, connect to it through entrances with access conditions. The world system owns loading, transitions and persistence. Map content defines the places, connections and conditions.

### Height and connectivity

The world is three-dimensional. Slopes, stairs, bridges and multiple floors must all work with tile-based movement. A bridge deck and a path beneath it can share horizontal coordinates while remaining distinct destinations.

- A slope or stairway connects the walkable positions along its route.
- A player standing under a bridge must reach the deck by a valid connection. Clicking the deck cannot move them directly upward.
- A gate can restrict travel even when the player can see the destination. [Door interactions](interactions.md) govern passage through a door. A submap entrance can also have its own access condition.

The [grid](grid-and-occupancy.md) distinguishes walkable surfaces. [Navigation](navigation.md) follows the connections between them. The map designer owns routes and clearances. The environment designer makes the route, entrance and current state recognizable.

### Authoring and future generation

Handcraft the initial maps, including dungeon layouts. Procedural generation is a possible later module. Its output should describe the same tiles, footprints, connections and gates that authored maps use. Combat, navigation and interactions should work unchanged with either source.

For a route review, follow a trip into a gated submap and back. Check the approach before access is granted, the transition after it is granted and the return to the correct surface. Include a destination visible from another floor.

See the [map designer](../.codex/agents/map_designer.toml) for route reviews and the [environment designer](../.codex/agents/environment_designer.toml) for scenery and visual cues.
