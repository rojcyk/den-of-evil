# World and traversal

## Playable test yard

The game starts in a [handcrafted yard](../game/world/test_yard.tscn) with one continuous surface. Its 65 × 65 tiles have centers at integer X and Z coordinates from −32 to +32. The outer edges lie at ±32.5 on both axes. Elevation ranges from about −2.707 to +2.935. The hills and hollows are always present. **Grid** controls the tile lines, and the **Elevation** readout follows the player.

Run `godot --path .` from the repository root for the default [test yard](../game/world/test_yard_layout.tres). The player starts at `crossroads` (0, 0). The chest inside the stone courtyard contains 100 coins. Coordinates give X and Z in that order.

### Try the second layout

Run `godot --path . -- --map=toll_fork` to play [Toll Fork](../game/world/toll_fork.tres) on the same terrain. From `south_road` (1, 2), the nearer chest on the left is `road_box` at (−1, 1). It holds 17 coins. The farther chest on the right is `toll_box` at (0, −2). It holds 43 coins. The clear lane along X = 1 leads to `north_road` (1, −4).

To switch maps in a running game, call the [world manager](architecture.md#player-session-and-map-replacement) from code with `game` pointing to the ready main scene. There are no in-game travel controls yet.

- Use `game.manager.replace_map(&"toll_fork", &"north_road")` to arrive at the north entrance.
- Use `game.manager.replace_map(&"test_yard")` to return to the yard. Omitting the entrance uses the map's `spawn_id`, which is `crossroads` in the yard and `south_road` in Toll Fork.

Call `replace_map` between simulation ticks. It returns an empty string on success or an error message with the current world unchanged. In a `resolved` or `map_changed` callback, wait for the next frame before calling it. The manager rejects nested requests.

Every visit creates a fresh instance, even when reloading the same map. The bag travels with the player. Chests refill and locks return to their authored state until [#16.4a](world-plan.md) adds persistent world changes. Run `godot --headless --script res://tests/run.gd -- world_manager` from the repository root to verify replacement and recovery from failed requests.

### Author a map

1. In the Godot Inspector, create a [MapDefinition](../game/world/map_definition.gd) resource. Set a stable `map_id` and choose surface or dungeon. Each layout currently describes one walkable surface. Give it a stable, nonblank `surface_id`. Both playable layouts use the default `ground`, including on slopes. Each new copy gets its own [instance ID](architecture.md#world-locations) at runtime.
2. Assign the [imported terrain](graphics.md#yard-terrain) directly. Its root must use the `Ground` script. The terrain supplies the bounds, collision and heights.
3. Add [MapPlacement](../game/world/map_placement.gd) resources to `placements`. Give every placement a nonblank ID unique within this map, including each entrance. Keep IDs when moving or reordering objects. Set `spawn_id` to the ID of an entrance and keep all arrival tiles clear.
4. Keep footprints inside the map. Wall and house sizes extend from their tile toward positive X and Z. A stone door replaces a wall tile. An edge door sits on an interior perimeter tile facing out of a house. Give each chest a facing and a starting coin count that fits.
5. Save the definition as a `.tres`. In [maps.tres](../game/world/maps.tres), add a [MapFile](../game/world/map_file.gd) with the same `map_id` and the definition's path. Map IDs must be unique across the catalog. Set `default_id` to change the startup map or launch with `-- --map=<map_id>` to try it once.

Startup reports invalid IDs, blocked entrances and conflicting placements in Godot. After loading, walk from the spawn to each entrance, try each door from both sides and open each chest from the front. These checks catch unreachable approaches that placement validation alone cannot detect.

## Planned world

The player explores one large, continuous handcrafted surface map. The game [streams regions](architecture.md#world-streaming) as the player travels, loading nearby terrain, objects and assets ahead of the player and releasing distant content from memory. Crossing a region boundary is ordinary travel. A route can cross it, a building can straddle it and the player can turn back without using a portal or seeing a loading screen.

Entrances connect the surface to smaller, separate dungeon instances. Each instance has its own live actors, objects and navigation. The same tile coordinates can refer to different places in two instances. Map authors define the entrances, access conditions and return points. On exit, the world system prepares the destination region and returns the player to the corresponding surface location.

Unloading an area does not decide when its contents reset. For example, walking far enough away to unload a looted chest must not refill it. Dungeon reset rules are a separate gameplay decision.

**[Save and Exit](world-plan.md#save-and-exit)** preserves the player and the world together, including changes in regions already unloaded. Continuing a game should restore the correct map, instance, walkable surface and location, including the way back out of a dungeon.

### Height and connectivity

The world is three-dimensional. Slopes, stairs, bridges and multiple floors must all work with tile-based movement. A bridge deck and a path beneath it can share horizontal coordinates while remaining distinct destinations.

- A slope or stairway connects the walkable positions along its route.
- A player standing under a bridge must reach the deck by a valid connection. Clicking the deck cannot move them directly upward.
- A gate can restrict travel even when the player can see the destination. [Door interactions](interactions.md) govern passage through a door. A dungeon entrance can also have its own access condition.

The [grid](grid-and-occupancy.md) distinguishes walkable surfaces. [Navigation](navigation.md) follows the connections between them. The map designer owns routes and clearances. The environment designer makes the route, entrance and current state recognizable.

### Authoring and future generation

Handcraft the initial maps, including dungeon layouts. Procedural generation is a possible later module. Its output should describe the same tiles, footprints, connections and gates that authored maps use. Combat, navigation and interactions should work unchanged with either source.

For a route review, cross a region boundary, turn back and cross again. Follow a trip into a gated dungeon and back. Check the approach before access is granted, the transition after it is granted and the return to the correct surface even if the entrance region unloaded. Include a destination visible from another floor.

See the [map designer](../.codex/agents/map_designer.toml) for route reviews and the [environment designer](../.codex/agents/environment_designer.toml) for scenery and visual cues.
