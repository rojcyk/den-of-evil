# World and traversal

Two fixed floors lie beneath Ashwick's church. The concealed staircase in the western cottage leads to a separate [storage cellar](ashwick.md#storage-cellar). The [V1 plan](dungeon.md) extends the church route to greater depths.

## Playing Ashwick

Run `godot --path .` to start or resume. New games begin in [Ashwick](ashwick.md) at the village square (0, 0). The village and woods cover five adjoining regions. The game [loads nearby regions and releases distant ones](architecture.md#world-streaming) as you walk. Coordinates give X and Z in that order. **Grid** controls the tile lines and **Elevation** follows the player.

### Descend through the church

1. Walk north through the church door at (0, −7). Once the roof cuts away, look east of the aisle for the hatch at (3, −13). Click or tap it to **Enter** from (2, −13). You can also right-click or hold the hatch and choose the action. Walking past leaves you in church. Choose another destination before arrival to cancel.
2. In the **Church archive**, you arrive beside the west ladder at (−3, −3). Open the chest at (−4, 1) from the east. Try **Take All** for seven coins and a coil of rope, then [drop the rope](items-and-loot.md#ground-items-and-pickups) by the chest.
3. Cross the divider through the oak door at (0, −1). If you lock it, the open arch at (0, 3) still works both ways. If the wall hides a tile, [tilt the camera](controls-and-camera.md#camera-behavior) toward overhead with the Down arrow or a vertical swipe. Select the east hatch at (3, −4) to **Descend**.
4. In the **Burial vault**, you arrive at (3, −3). Walk around the tomb to the chest at (−4, 1). It holds thirteen coins even if you emptied the archive chest. This is the deepest playable floor.
5. Select the ladder at (3, −4) to **Ascend** beside the archive hatch. Cross back to the west ladder at (−3, −4) and **Exit** to (2, −13) in church.

Enter again to find the same door state, chest contents and dropped items. Chest lids close when the floor unloads. [Save and Exit](settings-and-debug.md#save-and-exit) underground or in town keeps the same run. During stair preparation the save still belongs to the departing map.

### Choose a map

Press **M** or select the folded map below the backpack. Choose **Ashwick** for the square, **[Asset Map](ashwick.md#asset-map)** for the complete gallery or a [preview](#map-previews) for one theme. Close Maps without choosing to resume your route. Reach the [storage cellar](ashwick.md#storage-cellar) by [pulling the lever in the western cottage](ashwick.md#western-cottage-lever) and entering the exposed staircase.

Choose [**Ashwick graveyard**](ashwick.md#graveyard-sword-practice) to arrive beside the zombie, even from elsewhere in Ashwick. This entrance shares the village's saved state. To travel again during practice, select open ground to stop attacking and let the swing cooldown expire.

Use the stairs to enter and leave the church floors. Maps cannot take you into or out of them, and neither floor accepts a direct `--map` launch. **Church Basement** and **Basement Massacre** are separate previews.

Your bag travels with you. Each map remembers its drops, chest contents, doors and which candles and fireplaces are lit. Switching maps leaves the save folder unchanged. If a destination fails to load, the current map stays intact. [Save and Exit](settings-and-debug.md#save-and-exit) keeps your progress and location across restarts.

### Map previews

In **M → Previews**, choose **Rows** to compare individual pieces by type. The four underground maps, Forest and Houses also have a **Scene** button. Use Maps to switch between the assembled scene and its separate display floor. NPCs and Loot open directly on their rows. Equipment has an **Anvil** shortcut for trying on gear. You can use these buttons again after walking away or loading a save.

| Theme | What to look for | Launch ID |
| --- | --- | --- |
| [Church Basement](ashwick.md#church-basement-kit) | Archive and stores, masonry, doors, lights and furnishings | `undercroft` |
| [Basement Massacre](ashwick.md#basement-massacre) | The same rooms after a monster attack, with damaged fittings, fallen workers and a new score | `massacre` |
| [Abandoned Crypt](ashwick.md#abandoned-crypt) | Processional hall, burial vaults, tombs and fittings | `abandoned_crypt` |
| [Dirty Cave](ashwick.md#dirty-cave) | Mine camp, rock faces, crossings and mining gear | `dirty_cave` |
| Forest | Two trails fork around a bare ash in dense woodland. The separate rows show seven tree variants, four bushes, a rock and eight grasses and rushes. | `forest` |
| Houses | Five furnished Ashwick homes face a worn lane. The separate rows include roofs, doors, furnishings, a forge and anvil, the cart, fence and wall panels. The cottage hatch is a display piece. | `houses` |
| NPCs | Three villagers, seven skeletons and three zombies stand in separate rows. The figures hold their poses without fighting. | `npcs` |
| Loot | Compare the two keys on one row and the rope, bag and coins on the other. You can walk over these samples without collecting them. | `loot` |
| [Equipment](items-and-loot.md#equipment-preview) | Try on gear at the anvil or compare [38 rows of fitted designs](ashwick.md#equipment-rows) by type and material. | `equipment` |

For an isolated save, run `godot --path . -- --map=forest`. Substitute any launch ID above, `ashwick`, `asset_map` or `ashwick_cellar`. Each ID selects a [separate save directory](architecture.md#checkpoint-storage-and-recovery). A fresh preview starts on that map. Launching it again resumes its checkpoint, even if you saved on another map. The cellar preview uses the same return ladder.

Run `godot --headless --script res://tests/run.gd -- previews ashwick_journey` to check [preview travel, coverage and fitting](../tests/previews_test.gd) alongside the [gallery, cellar and save migrations](../tests/ashwick_journey_test.gd).

## Historical test fixtures

The yard, Toll Fork and watch vaults remain available to regression suites through the [fixture catalog](../tests/fixtures/yard_catalog.tres). The production catalog omits them from Maps and fresh previews. The following walkthroughs describe fixture checks. In a separate test process, call [`YardCatalog.install()`](../tests/yard_catalog_fixture.gd) before creating the game, as in the [menu suite](../tests/map_menu_test.gd). Use isolated settings and saves.

The [test yard](../tests/fixtures/test_yard_layout.tres) starts at `crossroads` (0, 0). Find the [chest key](items-and-loot.md#yard-keys) at (1, −1). Unlock the chest at (0, −6) for 100 coins and the house key. Use it at the house door (−3, 4) to reach the rope at (−5, 2). The tollhouse and vaults require neither key.

### Walk the east road

Follow the pale track southeast past the rocks, then east along Z = 9. Click or tap visible ground ahead in stages. Cross the slope between (32, 9) and (33, 9), turn back, then continue east. Tile centers use the same coordinates throughout the walk.

| Region | X | Z |
| --- | --- | --- |
| `yard` | −32 to 32 | −32 to 32 |
| `toll_approach` | 33 to 48 | 2 to 18 |
| `toll_road` | 49 to 64 | 2 to 18 |
| `east_road` | 65 to 80 | 2 to 18 |

1. Walk from (45, 9) to (52, 9). Both unlocked doors swing inward on the seven-step crossing. The tollhouse spans the boundary between X = 48 and 49.
2. From the east, close and lock the east door. Select (45, 9) again. The 13-step bypass goes around the building via Z = 6 or 12. Unlock the door to reopen the shortcut.
3. Continue to (75, 9). The old yard unloads and the three road regions remain. Try [Save and Exit](settings-and-debug.md#save-and-exit) here, restart and walk back. If you emptied and locked the courtyard chest before leaving, it should still be locked and empty, with both keys and the coins in your bag.
4. Save again inside the tollhouse at (48, 9). All four regions are within view here. After restarting, check both halves of the building and each door's state before moving.

If a piece of the road fails to load, the current ground stays playable. Wait nearby for another attempt or turn back. Select the destination again after it appears.

Run `godot --headless --script res://tests/run.gd -- surface_regions region_stream` for [seam and routing checks](../tests/surface_regions_test.gd) and [round trips with saves during loading and release](../tests/region_stream_test.gd).

### Cross the bridge

1. Past the tollhouse, walk east from (54, 9) to (62, 9). The road passes straight under the span at elevation +1.50. With the camera tilted, click or tap the road beneath the deck at (58, 9). Try **Save and Exit**, then restart.
2. Select the timber deck directly above the same tile. The player walks around the stonework to the north landing at (58, 3), then climbs the ramp to (58, 9) at +4.00. This takes 13 steps. If another actor blocks the north landing, the south landing at (58, 17) gives a 17-step route.
3. Save and restart on the deck. Check that you resume above the road. Select the road below to walk back down, or select a tollhouse door to descend and operate it. Try walking from the north landing to the south one. The 14-step crossing goes over the bridge.

Look straight down while standing under the span. The deck stays opaque and the [player outline](graphics.md#player-outline) shows where you are by default. Selecting that spot targets the deck. To select the road, tilt or orbit until you can see it. Clicking a solid pier targets its blocked ground tile and stops you on the [nearest reachable floor](navigation.md#destinations-and-actions).

Run `godot --headless --script res://tests/run.gd -- layered_world navigation_search` for [surface, picking, save and streaming checks](../tests/layered_world_test.gd) and [route search checks](../tests/navigation_search_test.gd).

### Visit the watch vaults

Follow the [east road](#walk-the-east-road) along Z = 9. Look north of the track for stone arches with gold caps. Each leads to its own instance of the [watch vault](../tests/fixtures/watch_vault.tres). The exit inside carries the same caps.

| Vault | Landmark | Stairs | Approach and return |
| --- | --- | --- | --- |
| West | One cap, before the tollhouse | `west_vault` (40, 7) | `west_return` (40, 8) |
| East | Two caps, beyond the bridge | `east_vault` (71, 7) | `east_return` (71, 8) |

Click or tap the arch, including its cap, to **Enter**. Alternatively, right-click or press and hold, then choose **Enter**. The player walks to the front of the stairs. Walking past or standing on the approach alone leaves you on the surface. [Changing your destination](interactions.md#vault-stairs) cancels the trip.

**Try a restart inside the west vault.** Start with an empty bag and unvisited vaults.

1. Enter the west vault. From (0, 3), select the chest at (0, −3). The divider door at (0, 0) opens automatically on the five-step walk to the chest's front.
2. Use **Take All** for 61 coins. Close the chest and choose **Lock** from its menu. From the chest side of the divider, close and lock the door too.
3. Choose [Save and Exit](settings-and-debug.md#save-and-exit), close the game completely and launch it the same way. You should resume inside with 61 coins in the bag, both locks set and the chest empty.
4. Select the matching arch at (0, 4) to **Exit**. Orbit the camera if the near wall hides the steps. The route goes around the locked divider through (3, 0) to (0, 3). You return to (40, 8), even after the surface has left memory.
5. Continue east and enter the twin-capped vault. Its door and chest are unlocked. Collect its 61 coins for a total of 122 in the same bag. Exit to (71, 8). Revisit either vault to check its own locks and empty chest.

Run `godot --headless --script res://tests/run.gd -- dungeon_preparation dungeon_travel` for [loading, cancellation and pause checks](../tests/dungeon_preparation_test.gd) and [input, detours, independent loot, restart, recovery and return checks](../tests/dungeon_travel_test.gd). [Check travel timing](architecture.md#measuring-repeated-journeys) separately in a rendered game.

### Try regional navigation

To try [navigation changes without unloading assets](architecture.md#regional-navigation), use the ready main scene as `game`. Wait for `game.yard.streamer.busy()` to return `false` at the tollhouse and call these methods between simulation ticks.

1. Stop at (45, 9) with no pending action. Call `game.world.detach_region(&"toll_road")`. The road stays visible. Selecting (49, 9) now leaves the player in place, and the east door cannot be selected.
2. Call `game.world.attach_region(&"toll_road")`. Select (52, 9) to start a new walk. Try detaching the same region during the crossing. The request returns `false` and the walk continues.
3. Turn back and finish at (45, 9). Detachment can now succeed. Door states survive reattachment. Save and Exit stores the gameplay changes. The next launch rebuilds navigation for the visible area.

Run `godot --headless --script res://tests/run.gd -- region_navigation` for [crossing, reversal, lock, interaction and reattachment checks](../tests/region_navigation_test.gd).

### Try the second layout

The [Toll Fork fixture](../tests/fixtures/toll_fork.tres) uses the 65 × 65 yard region alone with the road hidden. Starting at `south_road` (1, 2), the left chest at (−1, 1) holds 17 coins. The right chest at (0, −2) holds 43 coins. The clear lane along X = 1 leads to `north_road` (1, −4).

With the fixture catalog installed, use the [world manager](architecture.md#player-session-and-map-replacement) on the ready main scene.

- Use `game.manager.replace_map(&"toll_fork", &"north_road")` to arrive at the north entrance.
- Use `game.manager.replace_map(&"test_yard")` to return to the yard. Omitting the entrance uses the map's `spawn_id`, which is `crossroads` in the yard and `south_road` in Toll Fork.

Call `replace_map` between simulation ticks. It returns an empty string on success or an error message with the current world unchanged. In a `resolved` or `map_changed` callback, wait for the next frame before calling it. The manager rejects nested requests. This method generates a fresh instance ID, so passing `watch_vault` cannot select a linked dungeon. Use `game.manager.visit_map(&"west_vault")` or `game.manager.visit_map(&"east_vault")` to choose a specific instance.

The bag travels with the player and [world changes](architecture.md#world-changes) survive a return visit. [Save and Exit](settings-and-debug.md#save-and-exit) keeps changes across all visited maps and instances together. For example, save while in Toll Fork after leaving the yard, then launch the game the same way. You should resume in Toll Fork and find the yard unchanged from when you left it.

**Check a round trip.** Collect the chest key, unlock the yard chest, open it and use **Take All**. Close and lock the chest, then leave the courtyard. Close and lock the stone door. Unlock the house door and leave it closed. Visit Toll Fork and return. The house door should open as you walk through, while the stone door still stops you outside. Unlock the stone door and the chest, then open the chest. Your bag should hold 100 coins and both keys. **Take All** should be disabled.

Run `godot --headless --script res://tests/run.gd -- world_changes` from the repository root to verify the round trip, removals and independent instances. Use `-- world_manager` to check replacement and recovery from failed requests.

## Author a map

1. In the Godot Inspector, create a [MapDefinition](../game/world/map_definition.gd) resource. Set a stable `map_id` and choose `SURFACE`, `DUNGEON` or `RUN_FLOOR`. Give the base floor a stable, nonblank `surface_id`. The current layouts use `ground`, including on slopes. For a dungeon or run floor, also [link its entrance and exit](#link-a-dungeon).
2. Add one [MapRegion](../game/world/map_region.gd) per terrain piece to `regions`. Give each a unique, stable `id`, a `terrain_path` to the [imported mesh](graphics.md#terrain) and matching `bounds` in world tiles. For example, `east_wood` uses `Rect2i(33, -32, 16, 81)`. Keep rectangles disjoint and match heights at shared edges and corners.
3. Add [MapPlacement](../game/world/map_placement.gd) resources to `placements`. Give every placement a nonblank ID unique within this map, including each entrance. Keep IDs when moving or reordering objects. Set `spawn_id` to the ID of an entrance and keep all arrival tiles clear.
4. Author each object once, even across a boundary. Every tile of its footprint must have terrain. Wall and house sizes extend from their tile toward positive X and Z. A stone door replaces a wall tile. An edge door sits on an interior perimeter tile facing out of a house. Give each chest a facing and starting contents that fit. Place [required keys](architecture.md#keys-and-locks) where players can reach them before the corresponding lock.
5. Save the definition as a `.tres`. In [maps.tres](../game/world/maps.tres), add a [MapFile](../game/world/map_file.gd) with the same `map_id` and the definition's path. Map IDs and dungeon link keys must be unique across the catalog. Set `default_id` to change the starting surface for new games or launch with `-- --map=<map_id>` to preview a surface.
6. To list a surface in [Maps](#choose-a-map), set its `MapFile.title`. Leave it blank to omit the surface. A linked dungeon appears under its `DungeonLink.title` when `listed` is enabled. Set `listed = false` for stair access only during play, as in Ashwick.

Startup reports invalid IDs, blocked entrances and conflicting placements in Godot. The game offers **Retry** if the starting map cannot load. Distant terrain and model files are checked as their regions load. Walk from the spawn to each entrance, cross every seam in both directions, try each door from both sides and open each chest from the front. These checks catch asset errors and unreachable approaches that placement validation alone cannot detect.

### Link a dungeon

The cottage cellar uses a single link.

1. On the surface, place a solid `STAIRS` facing a clear `ENTRANCE` marker one tile in front. For example, `cellar_steps` faces south toward `cellar_return`. This marker serves as both the action tile and the return point.
2. In [maps.tres](../game/world/maps.tres), add a [DungeonLink](../game/world/dungeon_link.gd) to `dungeons`. Its key is the surface stair ID and the permanent dungeon instance ID. Set `surface_map`, `return_id`, `dungeon_map`, the displayed `title` and the [stair model](graphics.md#interactive-models) in `model_path`. Give each link a unique key and a distinct return marker on its surface. Keep these IDs stable across edits.
3. On the dungeon map, place exactly one `STAIRS` exit. Face it toward the map's `spawn_id` entrance one tile away. In `ashwick_cellar`, `stairs` faces south toward `landing`. Set `preview_instance` to the link key for direct startup. A stair placement can override the link’s `model_path` to show a ladder below the hatch.

For a [run floor](#dungeon-run-identity), `surface_map` names the parent map, which can itself be a floor. The link key identifies the downward stair on that parent. Set `run_exit` to the upward stair on the destination, `listed = false` and leave `preview_instance` empty. Both [church floors](../game/world/church_floor.gd) use `stairs_up` facing `landing`.

| Parent map | Downward stair | Return marker | Destination |
| --- | --- | --- | --- |
| `ashwick` | `church_steps` | `church_return` | [`church_upper`](../game/world/church_upper.tres) |
| `church_upper` | `stairs_down` | `lower_return` | [`church_lower`](../game/world/church_lower.tres) |

Put each pair on covered base tiles with a clear edge between them. Keep blockers, bridge supports and other interactive objects off both tiles. A solid stair cannot occupy an entrance marker or the ground landing of a [raised surface join](#add-a-raised-surface). The clear approach marker can share a walkable landing. Check the return path after locking every door.

### Dungeon run identity

The church entrance has a permanent ID, `church_steps`. The [first successful descent](architecture.md#dungeon-travel) starts a run with its own ID. Both floors share that ID across visits to Ashwick and restarts. The cottage cellar and map previews keep their existing identities and saves.

Give each fixed floor its own [MapDefinition](../game/world/map_definition.gd) with kind `RUN_FLOOR` and a stable `map_id`. Its [location](architecture.md#world-locations) is `[floor_map_id, run_id, surface_id, tile]`. The bridge and the path beneath it can share a tile on one floor. Their different surface IDs keep drops separate. Another floor can reuse the same tile and chest name without sharing contents. Keep the floor ID stable when changing its elevation or file path.

### Add a raised surface

Add a [MapSurface](../game/world/map_surface.gd) resource to its owner's `MapRegion.surfaces`. Use the [test yard fixture](../tests/fixtures/test_yard_layout.tres) as an example.

| Field | Rule | Bridge in `toll_road` |
| --- | --- | --- |
| `id` | Stable, nonblank and unique across all floors in this map, including the base | `bridge` |
| `bounds` | A continuous, walkable rectangle inside one region, in world tiles | `Rect2i(58, 4, 1, 13)` |
| `terrain_path` | Separate [imported scene](graphics.md#raised-terrain) matching the rectangle | `res://game/world/bridge.glb` |
| `joins` | At least one edge tile mapped to an adjacent ground tile outside the rectangle but inside the same region | (58, 4) ↔ (58, 3) and (58, 16) ↔ (58, 17) |
| `supports` | Ground tiles blocked by the structure inside its footprint | X = 58, Z = 4–7 and 13–16. Leave 8–12 clear. |

Joins work both ways. Keep the ground landing free of blockers and objects, leave the shared edge open and match the heights at both ends and the midpoint of that edge. Shape ramps or stair approaches in the terrain. A change of height alone creates no connection.

Each raised rectangle joins the base directly. It cannot span regions, contain holes or link directly to another raised floor. Entrances, walls, doors, chests and other placements currently belong to the base. Check headroom beneath the span and verify both directions in play.

## Planned world

**V1.** The surface is limited to the small village of Ashwick and its immediate surroundings. The church is the entrance to [the dungeon](dungeon.md). The [campaign ends at a final boss](dungeon.md#campaign-and-endless). Endless unlocks after victory, with every new attempt starting on its own first floor.

**Later expansions.** Extend the surface into one large, continuous handcrafted world with entrances to separate dungeon instances. The game [streams regions](architecture.md#world-streaming) as the player travels, loading nearby terrain, objects and assets ahead of the player and releasing distant content from memory. Crossing a region boundary is ordinary travel. A route can cross it, a building can straddle it and the player can turn back without using a portal or seeing a loading screen.

Each dungeon instance has its own live actors, objects and navigation. The same tile coordinates can refer to different places in two instances. Map authors define the entrances, access conditions and return points. On exit, the world system prepares the destination region and returns the player to the corresponding surface location.

Unloading an area preserves its contents. For example, walking far enough away to unload a looted chest must not refill it. The [church dungeon](dungeon.md#one-active-dungeon) keeps the same generated floors after walking home or using a waypoint. [Dungeon death](dungeon.md#death-and-the-grave) and a successful [Scroll of Escape](dungeon.md#getting-back-to-ashwick) close it. Death elsewhere preserves it. A new one must honor permanent shortcuts, waypoints and quest progress.

**[Save and Exit](world-plan.md#save-and-exit)** preserves the player and the world together, including changes in regions already unloaded. Continuing a game should restore the correct map, instance, walkable surface and location, including the way back out of a dungeon.

### Height and connectivity

The world is three-dimensional. Slopes, stairs, bridges and multiple floors must all work with tile-based movement. A bridge deck and a path beneath it can share horizontal coordinates while remaining distinct destinations.

- A slope or stairway connects the walkable positions along its route.
- A player standing under a bridge must reach the deck by a valid connection. Clicking the deck cannot move them directly upward.
- A gate can restrict travel even when the player can see the destination. [Door interactions](interactions.md) govern passage through a door. A dungeon entrance can also have its own access condition.

The [grid](grid-and-occupancy.md) distinguishes walkable surfaces. [Navigation](navigation.md) follows the connections between them. The map designer owns routes and clearances. The environment designer makes the route, entrance and current state recognizable.

### Authoring and future generation

Ashwick, its storage cellar and both church floors are handcrafted. The planned [floor generator](dungeon.md#generating-a-floor) assembles handcrafted rooms, corridors, encounters and landmarks procedurally. Generated maps use the same tiles, footprints, connections and gates that authored maps use. Combat, navigation and interactions should work unchanged with either source.

For a route review, cross a region boundary, turn back and cross again. Follow a trip into a gated dungeon and back. Check the approach before access is granted, the transition after it is granted and the return to the correct surface even if the entrance region unloaded. Include a destination visible from another floor.

See the [map designer](../.codex/agents/map_designer.toml) for route reviews and the [environment designer](../.codex/agents/environment_designer.toml) for scenery and visual cues.
