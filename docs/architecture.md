# Architecture

Den of Evil uses Godot 4 and ships its own modules with defined interfaces. Plugins are internal initially. Community modding, downloadable code and a public plugin API are outside the initial scope.

## Project layout

Open `project.godot` at the repository root. The game starts in `game/main.tscn`. Organize runtime files by feature under `game/`, keeping each feature's scenes, scripts and assets together. Keep [editable Blender sources](graphics.md#blender-to-godot) in `art/blender/` and automated tests in `tests/`.

### Automated tests

Run the [test runner](../tests/run.gd) from the repository root with Godot 4.8. The first command runs all suites. The second selects suites by filename without `_test.gd`.

```sh
godot --headless --script res://tests/run.gd
godot --headless --script res://tests/run.gd -- terrain inventory
```

The runner imports assets once, then runs each suite in a separate process. An import failure stops the run. If Godot still marks a corrected asset invalid, select it in the editor and click **Reimport**. The import and each suite have a 120-second timeout.

The runner prints diagnostics for failed suites, continues with the remaining suites and reports totals. It exits with `0` on success or `1` for unknown suites, import failures, timeouts, Godot errors, failed or skipped checks, empty runs or inconsistent reports.

To add a suite, place a `SceneTree` script named `<name>_test.gd` directly in `tests/`. Print one `PASS` or `FAIL` line per check with a description, then exactly one matching summary such as `Inventory tests: 3 passed, 0 failed`. Call `quit(1)` on failure and `quit(0)` on success.

Automation uses `--fixed-fps 60`. Elapsed times measure the test run only. For real-time debugging after import, run a suite directly with `godot --headless --script res://tests/terrain_test.gd`.

## Where a feature belongs

- **Core** owns the rules the game relies on. Navigation and combat are core systems even when their implementation is split into modules.
- **Extensible content** uses those rules to add variety. A skill can supply a radius and a cooldown when combat already understands both.
- **Optional features** can be disabled while the game remains playable. Disabling an effect must leave the underlying action and its consequences intact.

| System | Core | Extensible content or behavior | Optional features |
| --- | --- | --- | --- |
| [Grid](grid-and-occupancy.md) | Coordinates, occupancy, elevation | Tile properties | Grid overlay |
| [Navigation](navigation.md) | Pathfinding, movement, collision | Movement modifiers | — |
| [Interactions](interactions.md) | Action execution, range, interruption | New action types | — |
| [Combat](combat.md) | Targeting, damage resolution, attack execution | Skills, abilities, status effects | — |
| [Inventory](items-and-loot.md) | Storage, capacity, transfers, stacking | Item types, special containers | — |
| [Equipment](items-and-loot.md) | Equipping, validation, stat application | Weapons, armor, modifiers | — |
| [Loot](items-and-loot.md) | Dropping, spawning, placement | Loot tables, rarity distributions | — |
| Characters | Entity lifecycle, attributes, movement | Enemies, NPCs, character classes | — |
| [World](world.md) | Region streaming, instance lifetime, transitions, persistence | Surface regions, dungeons, locations | Procedural generation |
| [Game saves](world-plan.md#save-and-exit) | Consistent player and world snapshots, storage and recovery | State owned by each gameplay system | — |
| [Rendering](graphics.md) | Base rendering and visual representation | Materials, shaders, visual effects | Enhanced graphics |
| [Camera](controls-and-camera.md) | Following, rotation, zoom | Camera behaviors | Camera shake |
| [Audio](audio.md) | Playback infrastructure | Sounds, music, ambience | Advanced audio effects |
| [Settings](settings-and-debug.md) | Configuration and persistence | Module preferences | Debug tools |
| [UI](platforms-and-ui.md) | Input handling, responsive layout | Panels and components | Additional overlays |

Optional entries describe where these features belong if added. They do not commit the first prototype to delivering them.

## How the parts communicate

1. **Input and UI** turn a mouse or touch gesture into a gameplay command, such as taking an item. Both devices use the same command rules.
2. **Simulation** owns the world state. It validates targets, routes the player, executes actions and resolves their consequences. It can run without drawing a scene or playing sound.
3. **Presentation** reads state and responds to events. Rendering, animation, audio and UI can show a successful pickup only once the simulation has accepted the transfer.
4. **Infrastructure** handles saves, settings and debug tools. A debug override affects the rule it names. For example, disabling character collision leaves terrain collision intact.

## Map data and live state

The [map catalog](../game/world/maps.tres) holds stable IDs, file paths and [dungeon links](world.md#link-a-dungeon). [MapInstance](../game/world/map_instance.gd) resolves the requested ID, loads the [authored definition](world.md#author-a-map) synchronously and verifies its ID. A dungeon also reads its origin's definition to check the return. Unknown or duplicate map IDs stop startup.

The project has no export preset yet. For selective exports, explicitly include each map definition (`.tres`), its terrain files and the prop scenes loaded by string paths. Include `watch_vault.tres`, `watch_vault.glb` and both `obstacles/vault_west.glb` and `obstacles/vault_east.glb` under `game/world/`.

The main game builds the region index and groups placements and model paths by owner before [loading nearby content](#world-streaming). Each instance has independent doors, chests and inventories. Treat the shared definition as read-only. Standalone maps such as the [yard scene](../game/world/test_yard.tscn) load all regions up front. Views appear in `_ready()`. A manager can use an existing `MapInstance` child named `Map` as its starting layout. A resumed checkpoint takes precedence.

Pair `definition.map_id` with a local placement ID to identify authored content across edits. Use `placements[id]` for its definition, `entrances[id]` for an arrival tile, `targets_by_id[id]` for a live door, chest or stair and `ids_by_target[target]` for the reverse lookup. [Removing a target](#removing-objects) clears both live lookups and leaves the authored placement intact.

### Surface regions

[MapGround](../game/world/map_ground.gd) owns each region's base terrain and its [raised pieces](graphics.md#raised-terrain). `ground.height_at(point, layer)` interpolates the baked triangle at world X/Z on that floor. Omitting the layer selects the base. The player and route line follow each surface, while props and interaction hints use base heights.

Use `map.create_simulation()` to pass the same [region index](../game/world/map_region.gd) to navigation and object registration. `ground.bounds` encloses all regions and can include gaps. Check `world.grid.contains(tile)` for base coverage, `world.grid.is_loaded(tile, layer)` for attached navigation and `world.grid.has_floor(tile, layer)` for available floor. The [tile state table](#regional-navigation) describes the base.

The [tollhouse](world.md#walk-the-east-road) has one placement across two regions. Each wall segment belongs to the region containing its interior tile. The doors keep the map-wide IDs `tollhouse_west` and `tollhouse_east`. Region IDs stay out of location and save keys, so a change in region order preserves object state and existing saves.

### Regional navigation

The main game's [WorldSimulation](../game/world/world_simulation.gd) starts with navigation for the visible arrival area. Query `world.grid.is_region_loaded(id)` before using a region. A ground node or registered target can exist while an area is still loading or leaving play.

To change navigation alone, call `world.detach_region(id)` or `world.attach_region(id)` between ticks. Both leave terrain, views and registered targets in memory. Attachment requires resident content. Unknown IDs, repeated requests, nested changes and calls during a tick, a streamed graph update or after shutdown return `false`. [Try it in the yard](world.md#try-regional-navigation).

| `world.grid.tile_state(tile)` | Meaning | Example |
| --- | --- | --- |
| `GridGraph.TileState.OUTSIDE` | No authored region covers this tile | (33, 1) |
| `UNLOADED` | Authored but navigation is detached | (33, 2) with `toll_approach` detached |
| `BLOCKED` | Attached with a fixed obstacle or solid object | The rock at (4, 0) |
| `OPEN` | Attached with floor | A tile beside a locked edge door |

Actors, reservations and remaining routes pin the regions they use, including both flanks of a diagonal even with actor collision disabled. A pending action or held container pins the target footprint until the command or access ends. Detachment returns `false` while a region is pinned. After success, `region_detached(rect)` dismisses affected menus and held gestures.

The [grid](../game/world/grid_graph.gd) assigns separate Godot `AStar2D` point IDs to stacked tiles at the same X/Z. Only [authored joins](world.md#add-a-raised-surface) connect floors. Attaching or detaching a region adds or removes all its floors and repairs seam links, including diagonals that lose a flank. Other points keep their IDs. The grid recycles released IDs. Reattachment uses current blockers, locks and door poses. Each operation clears cached reachability results and records one rectangle for [route checks](#changes-during-a-walk).

### Player session and map replacement

The [world manager](../game/world/world_manager.gd) owns one active map and its `WorldSimulation`. Its [PlayerSession](../game/world/player_session.gd) keeps the same `ItemSession` and bag across [map replacements](world.md#try-the-second-layout). Subscribe to `manager.session.resolved` once for player action results. Read `manager.session.actor` for the current controller.

Startup, restoration and direct `replace_map()` calls synchronously prepare every region within view of the saved tile or `entrance_location(id)`. Resuming far away skips the default starting area. [Stair travel](#dungeon-travel) prepares the same area over multiple frames. The manager validates the destination and registers the player with `world.add_actor_at(location)` before replacing the active map. An invalid starting layout reports the full error to Godot and offers **Retry**.

On success the manager shuts down the old simulation, removes its map subtree and queues it for deletion. Shutdown also runs when the manager exits the tree. It cancels pending commands, releases reservations, ends container access and detaches actors and targets.

After attaching the new controller, the manager emits `map_changed`. [The game](../game/main.gd) keeps the HUD and camera, cancels held input and drags, clears the menu, notice and old route, reapplies preferences and resets player interpolation at the entrance. The new logical location is available immediately. Wait for physics to sync before picking the new terrain with a ray.

### Dungeon travel

[Passage](../game/world/passage.gd) supplies the [stair action](interactions.md#vault-stairs) and its single approach tile. **Enter** uses the link key as the dungeon instance ID and the dungeon spawn as the destination. **Exit** uses the same link's surface map and named return entrance.

1. **Prepare.** Once the controller accepts a stair action, `manager.stream()` starts [loading the destination](#world-streaming) outside the scene tree. The current map remains playable. Walking past a stair loads no dungeon. Repeating the same action reuses the pending trip.
2. **Wait for both sides.** At the approach tile, the player's `request_travel` callback checks that the active map owns the stairs. The controller keeps its target and pins its region until the destination is ready. A different local command cancels the trip even if it fails or leaves the player in place. Stale and foreign picks have no effect.
3. **Activate.** After all actors advance on an unpaused fixed tick, `manager.advance()` checks the pending action, reach, visible regions, navigation and arrival tile. The departing controller emits one successful `resolved` result. The manager then installs the prepared map, graph and views together and emits `map_changed`. Rendering alone cannot switch maps.

If preparation fails, the current world stays active. At the stairs the manager logs the destination ID and reason and reports **Travel unavailable** once. Selecting the stairs again starts a fresh attempt. Cancellation, player removal, successful direct replacement or shutdown releases the pending destination. Outstanding reads drain without installing their results.

Run `godot --headless --script res://tests/run.gd -- dungeon_preparation dungeon_travel` for [cancellation, pause, staged removals and route parity](../tests/dungeon_preparation_test.gd) and [round trips, restart and recovery](../tests/dungeon_travel_test.gd). In a manual simulation fixture, call both `manager.stream()` and `manager.advance(delta)` until the action resolves.

### World changes

Each world manager owns a [WorldChanges](../game/world/world_changes.gd) store in memory. It keeps one record per changed placement under `[map_id, instance_id]`. Surface changes use an empty instance ID across visits. A dungeon uses its permanent link key. For example, `vault_chest` under `[&"watch_vault", &"west_vault"]` and the same placement under `[&"watch_vault", &"east_vault"]` keep independent slots and locks. Records contain values only, so unloading can release the scene, targets, inventories and assets.

The map listens for `state_changed` on authored objects and records [removals](#removing-objects) separately. A chest records its lock and exact inventory slots. Both ends of a transfer emit `committed` before either emits `changed`, so even a deposit followed by immediate travel retains the items. A door records its lock and whether it is open. Retired objects stop writing to the store before teardown.

The manager passes `manager.changes` to each replacement. To rebuild an instance directly, use `MapInstance.new(definition, instance_id, &"", manager.changes)`. Construction applies changes before creating navigation and views. A removed door leaves its original opening. A surviving door starts in its final pose, even if it was moving on departure. Chest lids start closed and the player must reopen the chest to transfer items. See the [round-trip checks](../tests/world_changes_test.gd).

### World locations

A [WorldLocation](../game/world/world_location.gd) identifies a tile by map ID, instance ID, walkable surface ID and integer X/Z coordinates. Each simulation owns all floors of one instance. Use `world.surface` for the base or `world.surfaces.get_surface(&"bridge")` for the yard bridge. Call `.at(Vector2i(58, 9))` on either to get a location for `world.pick_at(location)`, `world.add_actor_at(location)` or `actor.move_to_location(location)`. Read `actor.location` for the logical tile and `actor.destination` for the planned stop.

Within the simulation, [navigation cells](../game/world/nav_cell.gd) store `Vector3i(x, z, layer)`. Layer zero is the base. Higher indices are local to the loaded definition and can change with authoring order. Persist the surface ID. Use `grid.path_cells()` and `walk.remaining_cells()` when floor identity matters. Their planar counterparts project routes onto X/Z.

Use `key()` for value comparisons and dictionary lookups. Its read-only array can outlive the scene. Two separately constructed location objects can refer to the same tile.

```gdscript
var road := WorldLocation.Surface.new(&"toll_fork", &"visit_17", &"ground")
var arrivals: Dictionary[Array, bool] = {}
arrivals[road.at(Vector2i(1, -4)).key()] = true
var same_road := WorldLocation.Surface.new(&"toll_fork", &"visit_17", &"ground")
assert(arrivals.has(same_road.at(Vector2i(1, -4)).key()))
```

`MapInstance.new(definition)` generates a fresh ID for a surface visit. To recreate a visit or select a linked dungeon, pass the original visit ID or dungeon link key to `MapInstance.new(definition, instance_id)`. Reusing an ID alone recreates the starting contents. A snapshot restores both the address and the instance's changes. A gesture belongs to the loaded surface that produced the pick, so an old tap cannot trigger an action after reloading the same address.

### Player and world snapshots

The [version 2 snapshot](../game/world/world_snapshot.gd) contains `version`, the full `location`, exact `bag` slots, [changes](#world-changes) for loaded and unloaded maps and a `return_point`. Each slot is empty or holds an item ID and quantity. A restore keeps the same session and bag, replaces their gameplay state and leaves [preferences](settings-and-debug.md) alone. Loading twice restores the same quantities. Pending commands, container access and animation progress expire.

On the surface, `return_point` is `[]`. Inside a dungeon it must match the instance's `[surface_map, return_id]`, for example `[&"test_yard", &"west_return"]`. Publication and restore check the [authored pair](world.md#link-a-dungeon) against the surface definition without loading its scenes. The game checks the actual surface terrain and models when preparing an exit.

During [stair travel](#dungeon-travel), a snapshot captures the departure map even if the destination is ready and the player is waiting at the stairs. During activation the manager rejects nested replacements and snapshots. Read the new controller in `map_changed` and capture the arrival after the tick. Restarting discards any pending trip.

The current game tracks authored doors and chests, including removals. Dynamic spawns and character progression will need their own saved state when introduced. There is one game per save directory, with no automatic dungeon reset, periodic autosave or player-selectable slots.

Call the [world manager](../game/world/world_manager.gd) between simulation ticks, outside map changes. During a step the snapshot uses the last committed tile center. The write and restore methods return an empty string on success or an error message on failure.

| Call | Behavior |
| --- | --- |
| `manager.snapshot()` | Copy the state into a dictionary. An empty dictionary means the world is busy or lacks a valid player location. |
| `manager.restore(data)` | Validate the dictionary and replace the live state only after the new map and player are ready. |
| `manager.write_snapshot(path)` | Write to an unused file path in an existing directory, close it and compare the reread data with the captured values. Existing files are left untouched. |
| `manager.load_snapshot(path)` | Read, validate and restore the checkpoint. Pass `true` as the second argument to either restore method for a `check_only` run that leaves the game unchanged. |

The file reader checks the header, payload size (up to 64 MiB) and SHA-256 digest before decoding Godot values with object decoding disabled. Unsupported versions, incompatible content IDs, invalid slots and blocked or out-of-bounds arrival tiles fail validation. Each decode indexes placement IDs and kinds once per changed layout, even across many instances. Region metadata stores terrain paths so this check leaves inactive meshes and collision data unloaded.

**Version 1 compatibility.** The reader upgrades a copy of the four-field snapshot by adding an empty return point. The input and original file remain unchanged. Valid surface saves, including Toll Fork previews and positions above or below the bridge, retain their original location. Midway through a join, the previous tile center determines the floor. Version 1 had no dungeon return data.

A missing floor, an unknown instance, a mismatched return or a ground position now occupied by a [bridge support](world.md#add-a-raised-surface) or either [vault stair](world.md#visit-the-watch-vaults) triggers [checkpoint recovery](#checkpoint-storage-and-recovery) on launch. The game preserves the incompatible file and never silently relocates the player.

Run `godot --headless --script res://tests/run.gd -- world_snapshot layered_world dungeon_travel` for [cross-process and rejection checks](../tests/world_snapshot_test.gd), [restoring both heights at the same X/Z](../tests/layered_world_test.gd) and [dungeon restart, migration and recovery](../tests/dungeon_travel_test.gd).

### Checkpoint storage and recovery

The [main scene](../game/main.gd) calls `game.request_save_and_exit()` from [Settings or desktop window close](settings-and-debug.md#save-and-exit). It accepts one request, pauses input and simulation and lets the current callback finish. The progress panel appears before synchronous file I/O. There is no periodic autosave. A failed write keeps the session open for retry or continued play.

The [checkpoint store](../game/world/checkpoint_store.gd) keeps one game in `user://saves`. A [map preview](world.md#try-the-second-layout) uses `user://previews/<SHA-256 of map ID>`. Display preferences use `user://settings.cfg`. For tests, set `game.saves.directory` and the HUD's `settings_path` to isolated paths before adding the scene to the tree. A custom settings path defaults to a separate directory with `.saves` appended.

1. **Write.** `game.saves.commit(manager)` writes a new numbered `.pending` file. It verifies the bytes, gameplay data and standing tile before renaming it to `.save` in the same directory. If visible terrain is still loading or unavailable, it checks that arrival's terrain and models synchronously. An unusable arrival prevents publication. Saving during a region change still captures the last committed player tile.
2. **Retain.** Normally two verified generations remain. Cleanup rechecks the backup's data, location, region bounds, asset paths and modification times against the last successful load or save. It keeps older files when that check fails. It checks older snapshots without loading distant scenes. Before publishing after recovery or a fresh start, the store marks skipped files with empty `.save.keep` or `.pending.keep` files. These markers protect the originals from future cleanup and never count as saves. Keep each marker beside its checkpoint.
3. **Resume.** `game.saves.resume(manager)` restores the newest file automatically if it is a usable published save. An interrupted or unusable file pauses play. Recovery tries published saves before pending files. Each candidate must pass a `check_only` restore with actual nearby terrain, collision, objects, navigation and player placement. On confirmation, `game.saves.recover(manager)` checks again. A failed recheck requires another scan. With no usable file, starting fresh requires explicit consent. Folder and read failures offer a retry.

The store detects changes to the list of checkpoint names between loading and saving. Use one game process per directory because there is no cross-process lock.

Run `godot --headless --script res://tests/run.gd -- save_exit` for [restart, interrupted writes, storage failure, recovery and responsive UI checks](../tests/save_exit_test.gd). The suite simulates storage exhaustion and the iOS restriction on quitting. Physical device checks remain separate.

### World streaming

The game calls `manager.stream()` once per rendered frame during play. The active map's [RegionStream](../game/world/region_stream.gd) keeps terrain, models, interactive objects and navigation points near the player. The map retains its definition, placement data and fixed blockers. [World changes](#world-changes) survive these releases independently of [Save and Exit](#checkpoint-storage-and-recovery).

On each tile change the stream queries the region index. It handles one region at a time, loading the nearest missing region first. The distances below expand each region's rectangle on all sides. A wider release margin avoids repeatedly loading a region as the player turns back.

| Region contents | Begin loading within | Release beyond, if unused |
| --- | ---: | ---: |
| Up to 128 objects, props and raised scenes combined and up to 6,144 tiles across floors | 32 tiles | 36 tiles |
| Above either limit | 38 tiles | 40 tiles |

Godot's `ResourceLoader` reads terrain and model scenes on background threads. During play the manager polls requests and collects completed results. The main thread builds hidden views with collision disabled and prepares disconnected navigation points. The region becomes visible, pickable and connected at the same handoff. On departure, [active users](#regional-navigation) delay release. The stream cuts border links, hides the region and disables its collision before clearing the interior and [removing views](#removing-objects).

For [stair travel](#dungeon-travel), a second stream requests the unique terrain and model paths for the visible arrival regions together. It builds views, picking shapes and a separate `AStar2D` graph in batches. The 4,450 µs soft allowance starts at the beginning of `manager.stream()`, so active-map work counts toward it. Several batches can fit in one frame. A single operation can overrun the allowance. Reading map definitions and attaching the finished scene still take main-thread time.

Reversing beyond the release margin discards unwanted reads or rolls back partial construction. A failed request logs a warning and can retry after two seconds while nearby. Replacing the map drops references to its scenes and consumes outstanding loader results without installing them. Final shutdown can wait for reads to finish. Use model paths in content data and release temporary `PackedScene` references after instantiation. An asset shared with another region stays in use.

Run `godot --headless --script res://tests/run.gd -- region_stream region_navigation surface_regions terrain layered_world` for [travel, reversal, save, recovery and release checks](../tests/region_stream_test.gd), including [staged bridge cancellation and retirement](../tests/layered_world_test.gd).

### Measuring repeated journeys

For [vault travel](world.md#visit-the-watch-vaults), time both entrances in a rendered game. Start at (40, 10) or (71, 10), two tiles south of the approach. Exit from the chest front at (0, −2). Repeat from the surface return tile and the interior landing at (0, 3) to measure travel without walking. Record the delay from input to `map_changed`, time waiting at the stairs and frame intervals through the next 200 ms. Compare with the [frame targets](graphics.md#frame-rate-targets) and check that departed scenes and unshared assets leave memory.

For surface journeys, run the [opt-in benchmark](../tests/measure_journeys.gd) from the repository root after importing assets. The first command measures rendered play. The second accelerates loading, cleanup and save checks. Its frame intervals cannot establish FPS.

```sh
godot --rendering-method mobile --resolution 1280x720 --script res://tests/measure_journeys.gd -- 3
godot --headless --fixed-fps 60 --script res://tests/measure_journeys.gd -- 25
```

The last argument counts measured round trips (default 3). The script creates a disposable `user://journeys-…` folder for settings and saves and removes it on completion. It takes all 100 coins, locks the empty chest and walks the [east road](world.md#walk-the-east-road) between (−5, 9) and (75, 9). It saves at both ends, then repeatedly mounts the main scene from each of the last two checkpoints.

Read the `JOURNEY` JSON lines by stage. Exclude lap 0 from timings. It includes the warm-up and terrain request audits. Compare memory and live counts at the same endpoint across laps and after each teardown. Walk intervals include waiting between frames. Godot's sampled process and physics peaks are separate observations and can overlap. Check [frame deadlines](graphics.md#frame-rate-targets) separately from checkpoint publication and full scene mounting. A nonzero exit indicates a failed check or invalid argument. Inspect the measurements for growth and missed deadlines even when the script succeeds.

The untimed terrain audit includes every raised scene. Settled commits should request no terrain. A west resume requests only the yard. An east resume requests the three road pieces and `bridge.glb`. At the west endpoint the bridge must leave Godot's resource cache.

#### Windows reference run

These are historical #16.8 timings and counts from before the bridge, vaults and version 2 checkpoints. They cover surface journeys only. Measure [dungeon travel](#dungeon-travel) separately.

Godot 4.8 Mobile Vulkan, Ryzen 7 9800X3D, RTX 5070 Ti, 1280 × 720, 160 Hz display and 60 Hz physics. The ranges below compare individual legs.

| Mode | Trips | Frames | p99 | Worst frame | Missed 60 / 120 FPS deadlines |
| --- | ---: | ---: | ---: | ---: | ---: |
| VSync | 3 | 14,226 | 10.397–16.982 ms | 21.790 ms | 143 / 7,500 |
| Uncapped, VSync off | 1 | 40,273 | 2.344–2.581 ms | 7.321 ms | 0 / 0 |

VSync missed both stability targets. A shorter control run also missed both, and the cause remains unknown. The uncapped sample cleared both interval targets. Display pacing on macOS and iPhone remains unverified.

Across three VSync trips and 25 accelerated trips, Godot allocator usage varied by less than 3 KiB at each endpoint. Scene nodes held at 297 west, 188 east and one after teardown, with zero orphans. For 1,000-byte checkpoints the VSync median commit and mount times were 8.657 and 45.973 ms west, 8.189 and 25.438 ms east. Settled saves requested no terrain. Resume requested only the yard west or the three road regions east.

**Before expanding the world**, profile authored placement validation again. In a separate instrumented headless run, adding 1,024 unseen yard chests raised east commit times from 6.2–9.6 ms to 15.1–21.9 ms. No distant chest or yard scene was instantiated during those saves or east resumes. Processing distant metadata still costs time.

## Shared interactions

The [yard interactions](interactions.md#test-yard) use one `WorldSimulation` for the target registry, shared `GridGraph` and fixed-step clock. Each actor has an `InteractionController` for its pending command and a `GridWalk` for route progress. Advance the world once per physics tick so adding another actor leaves door and lid timing unchanged.

A `WorldPick` retains the location, primary target and context candidates for a gesture. The menu rechecks available actions and keeps the original location for **Walk here**. For an object action, pass the target and location from the same pick to `actor.interact(target, action, pick.location)`. The controller rechecks target identity, action and approach on arrival and reports the result through `resolved`.

Movement accepts a pick on any loaded floor in the current instance. Object actions require a base-floor target and approach. An actor on the bridge can select a ground object and walk down to it. Sharing X/Z grants no access. A stale or foreign pick leaves the pending command intact. A local tap whose target disappeared before release replaces the old command and reports **Action unavailable** once. Direct calls without a location require a registered target. See the [location tests](../tests/world_location_test.gd).

While approaching, the controller listens for `actions_changed` on its pending target. If the chosen action disappears even briefly between simulation ticks, the controller rejects it on the next tick. Locking and immediately unlocking a chest cancels a pending **Open**. A pending **Examine** stays valid because the chest offers it in both states.

To add an interactive object, extend [Interactable](../game/world/interactable.gd) or its [ItemContainer subclass](#external-containers) for objects with inventory. Supply `actions()`, `action_cells()` and `perform()`, which returns a result with success and an optional message. The first action is the default unless overridden. Emit `actions_changed` when choices change and `changed` to update the view. Register the object with the world and place its [view](graphics.md#interactive-models) in the scene. Only objects that control passage need gate logic.

### Object footprints

An omitted or empty footprint uses one tile. Set `solid = true` before registration to block it. For an [irregular footprint](grid-and-occupancy.md#irregular-footprints), pass a dictionary of local offsets to `super()`. Use `true` for a blocker and `false` for a passable tile. Omitted offsets are holes. For example, an arch with an **Examine** action can offer an approach in front of either pillar.

```gdscript
const ARCH: Dictionary[Vector2i, bool] = {
    Vector2i(-2, 0): true, Vector2i(-1, 0): false, Vector2i.ZERO: false,
    Vector2i(1, 0): false, Vector2i(2, 0): true,
}

func _init(anchor: Vector2i, axis: Vector2i) -> void:
    super(anchor, axis, "Arch", ARCH)

func action_cells(_action: StringName) -> Array[Vector2i]:
    return world_cells([Vector2i(-2, 1), Vector2i(2, 1)])
```

Local `Vector2i.DOWN` faces forward. Use `world_cell()` or `world_cells()` to rotate approach offsets with the shape. The anchor and every covered tile must be inside the map. A noncardinal facing or out-of-bounds placement sets `world.placement_error` and leaves the entire object unregistered. An off-map approach still allows another reachable approach.

Placements are fixed for the object's lifetime. The world indexes one target across all its tiles and retains the original cells for [removal](#removing-objects). Override `extra_context_cells()` to offer actions on additional world tiles without occupying them, as the house door does. Actor occupancy is separate.

### Actor lifetime

The world owns each controller returned by `world.add_actor(start)`. Call `world.remove_actor(actor)` when the actor leaves. Dropping a local reference leaves the actor registered. Use `world.has_actor(actor)` to check membership.

Removal immediately releases the actor's tile and any step in progress, cancels pending commands without a result and emits `removed` once. Chest access ends without closing the lid or changing either inventory. A removed controller rejects new commands. Repeated removal and removal from the wrong world have no effect.

Actors advance in registration order. During a tick, callbacks can remove actors before their turn. New actors start on the next tick.

### Actor occupancy

Each world has an [occupancy index](../game/world/actor_occupancy.gd) for [actors and their reserved steps](grid-and-occupancy.md#actors-sharing-a-map). `world.add_actor(start)` returns `null` if an actor already holds that tile. Use `world.add_actor(start, true)` only for intentional overlap. The index counts each occupant so one actor leaving cannot clear another's reservation.

Door clearance reads the tile count directly. Each walker excludes its own footprint from route searches and checks the next step before moving. Setting `actor.walk.block_actors = false` bypasses actor blocking for that walker alone. Movement leaves the shared navigation graph and its cached terrain regions intact.

### Route searches

The [navigation graph](../game/world/grid_graph.gd) checks Godot's shortest path against the current restrictions. A lock or door leaf off that path costs no per-neighbor filtering. When the path crosses a blocked link, a search from both sides can find a detour or identify a disconnected region. Walkers share complete regions and confirmed detours across blocked links. Routes that approach a lock use separate reachability results. A projected door swing or the position needed to operate a door applies only to the current query. Changes to locks, leaves or occupied floor invalidate these results.

For a [blocked destination](navigation.md#destinations-and-actions), the walker probes nearby tiles on the requested floor first. If necessary it maps reachable cells once, accounting for reservations and projected edge-door swings even for a lone walker. These temporary results stay local to the command. The same search supplies candidates on other floors if the requested floor is unreachable. Ties use legal walking distance, including any part of a step already taken. These fallback routes keep avoiding locks when they change.

### Changes during a walk

Setting `door.locked` uses the same checks as **Lock** and **Unlock**. A successful change updates navigation, available actions and the view once each. Repeated or rejected assignments leave the door unchanged. Use `door.perform(&"Lock")` or `door.perform(&"Unlock")` when the caller needs the result.

Opening or closing an unlocked stone door leaves routes intact. Walkers still check each step and wait for the swing to finish. Locks, swinging house doors and obstacle removals can block a route or reveal a shortcut.

At the next tile center, each walker checks whether a route through a changed tile or region to any of its current goals could fit within the remaining walk. It uses the shortest eight-direction distance to the changed area without obstacles, allowing for a diagonal that cuts the changed corner. This conservative check can trigger an extra search nearby. Distant changes outside that distance require no search. The graph remembers the last 64 changes. A walker that missed more than 64 replans once at the next center.

An actor blocking the unlocked route cannot redirect a command to an unrelated lock. If a door swing forces a new route while a distant destination is occupied, the walker can keep approaching along a valid terrain route. It still checks each step for other actors before moving.

### Route line

The [Route line setting](settings-and-debug.md#display-switches) shows the remaining walk. Hiding it preserves the destination marker and the cached mesh. Both indicators disappear on arrival.

[`GridWalk`](../game/world/grid_walk.gd) increments `route_revision` when it replaces, shortens or clears a plan. Ordinary steps only advance the cursor. The [route view](../game/world/route_line.gd) checks the walker and ground instance IDs alongside the revision. It rebuilds the ribbon from [terrain heights](graphics.md#yard-terrain) when the ground or planned steps change.

During movement, the view updates the leading edge at the player's interpolated position. The [vertex shader](../game/world/route_line.gdshader) collapses completed sections onto that edge. CPU work per movement update stays constant. Building the mesh and processing its vertices still scale with route length.

### Removing objects

Use `world.remove_target(target)` for permanent removal. The world drops empty tile entries and the map releases its references to the object. A pending action reports the removal on the next tick and the actor finishes any step underway. For an authored chest or door, `manager.changes.remove(scope, id)` also works while unloaded. Get the scope from `WorldChanges.scope(definition, instance_id)`. During [dungeon travel](#dungeon-travel), the staged map tracks removals through activation. Removing a chest clears its target, view and blocker even before it enters the scene tree. Canceling the trip preserves that removal.

Vault stairs set `removable = false`. Both public removal methods preserve them, even if a caller supplies another placement kind. They still unload with their region and return with the same link when it loads again.

Region unloading disconnects the permanent removal handler before unregistering each target. Real lock and contents changes during construction still reach the store. Once retirement starts, edits through old references no longer change saved state.

Walkers release their route and its door reference on arrival, including when the actor starts in range. During a [stop at a lock](navigation.md#doorways), the walker listens for the door's `removed` signal until arrival or a new command. Removing the door clears the feedback reference immediately and leaves the planned stop in place.

The [navigation graph](../game/world/grid_graph.gd) omits fixed obstacles and disables the AStar2D points under removable solids. [WorldSimulation](../game/world/world_simulation.gd) counts overlapping solids. Removing the last one restores the floor and any legal diagonals. Removing a door restores local connections while respecting walls and other gates. Walkers keep the same graph and recheck a changed route at a tile center.

The [active map's stream](#world-streaming) adds up to 16 objects, props or raised scenes per frame. Each of up to 32 release iterations retires one raised scene or up to one target and one view. Both loops check a 1.25 ms budget between iterations. Navigation shares one budget across all floors, up to 192 tiles per frame on entry or 384 on release. Border links and the native visibility and collision changes still happen together. The destination stream uses the same construction code in batches of up to 16 objects or 96 tiles within its shared allowance.

Keep the same batching approach when adding dynamic spawning. Repeat the 1,024-chest stress test while the player moves and measure creation and removal separately.

In the Windows 160 Hz VSync trial at 1280 × 720, loading took 89 frames and release took 45. The longest frame during either operation was 7.79 ms. With a 60 FPS cap, the yard was ready at least 31.67 tiles away, though some frames exceeded 16.67 ms. Uncapped trials also had slow frames outside streaming, including one 64.1 ms interval of unknown cause. Mac and iPhone performance remain unverified.

## Item storage

To add an item, create an [item definition](../game/items/item_definition.gd) resource like [coins.tres](../game/items/coins.tres) and register it in the [catalog](../game/items/catalog.gd) under its unique, stable ID. The resource holds the name, description, icon texture and stack limit. A limit of one gives each item its own slot.

The player bag and external containers share definitions. Each [Inventory](../game/items/inventory.gd) owns its capacity and stores item IDs and quantities per stack. Transfers report the quantity moved and notify observers after both sides agree.

**Take All** processes every stack in the active container and moves as much as fits in the bag before notifying listeners. Each affected inventory emits `changed` once before the command returns. If nothing moves, neither inventory emits a signal.

Lowering a stack limit preserves existing quantities. A stack at or above the new limit can still supply items but accepts no more. Automatic placement skips it and uses other available slots. Only chests without a saved record need to fit their starting stock. Saved slots, including an empty chest, and permanent removals take precedence.

### External containers

Extend [ItemContainer](../game/world/item_container.gd) and pass the tile, facing, title, slot count and access action to `super()`. Each instance owns its `contents` inventory. Supply an optional close action if dismissing the window should also operate the object. An optional [footprint](#object-footprints) follows the close action. Pass `&""` for a container without a close action.

By default, a successful access action starts a session. Override `grants_access(action)` to accept additional actions. The [chest](../game/world/chest.gd) uses **Search** for continued access, also accepts **Open** and shuts its lid on **Close**. The [yard layout](../game/world/test_yard_layout.tres) sets the starting coin count.

[ItemSession](../game/items/item_session.gd) checks that the container is registered and its access action is available and in reach before granting access and before each transfer. Emit `actions_changed` to trigger an immediate recheck. Removing the actor or container ends access.

When the active container changes, the session emits `container_changed`. The [inventory UI](../game/ui/inventory_view.gd) reuses one panel for the current container's `title` and `contents`, cancels unfinished gestures and submits transfers through the session. All containers share one [saved window position](settings-and-debug.md#window-positions).

## Integrating an internal module

Give each module the information and Godot facilities it needs. Graphics can configure the viewport and environment directly, share resources and budget lights across the scene. Gameplay code should not check which graphics options are active.

Use the smallest interface that preserves ownership. For example, a loot table chooses the contents of a bag, the loot system places it, and inventory validates transfers from it. A new loot table should require no changes to inventory or pathfinding.
