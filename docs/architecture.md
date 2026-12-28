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

The [map catalog](../game/world/maps.tres) holds stable IDs and file paths. The [map scene](../game/world/test_yard.tscn) resolves the default or requested ID, loads one [authored definition](world.md#author-a-map) synchronously and verifies its ID. Unknown or duplicate map IDs stop startup. When exporting selected resources only, explicitly include the map files and prop scenes loaded by string paths.

[MapInstance](../game/world/map_instance.gd) checks the packed terrain's root script before instantiating it. Construction creates the ground, grid material and live objects even in tests that call `MapInstance.new(definition)` directly. Prop and interaction views are added in `_ready()`. Each instance has independent doors, chests and inventories. Treat the shared definition as read-only.

Pair `definition.map_id` with a local placement ID to identify authored content across edits. Use `placements[id]` for its definition, `entrances[id]` for an arrival tile, `targets_by_id[id]` for a live door or chest and `ids_by_target[target]` for the reverse lookup. [Removing a target](#removing-objects) clears both live lookups and leaves the authored placement intact.

Picking and navigation use the same terrain bounds. Godot loads the [collision shape and heights baked at import](graphics.md#yard-terrain). `Ground.height_at()` interpolates the triangle under a point to place the player, props, route and interaction hints.

### Player session and map replacement

The [world manager](../game/world/world_manager.gd) owns one active map and its `WorldSimulation`. Its [PlayerSession](../game/world/player_session.gd) keeps the same `ItemSession` and bag across [map replacements](world.md#try-the-second-layout). Subscribe to `manager.session.resolved` once for player action results. Read `manager.session.actor` for the current controller.

Startup and replacement use the same checks. The manager builds the simulation for the map's surface, validates placements, resolves the entrance with `entrance_location(id)` and registers a new player controller with `world.add_actor_at(location)`. It prepares a replacement outside the scene tree so a failure leaves the current map, route and container access intact.

On success the manager shuts down the old simulation, removes its map subtree and queues it for deletion. Shutdown also runs when the manager exits the tree. It cancels pending commands, releases reservations, ends container access and detaches actors and targets.

After attaching the new controller, the manager emits `map_changed`. [The game](../game/main.gd) keeps the HUD and camera, cancels held input and drags, clears the menu, notice and old route, reapplies preferences and resets player interpolation at the entrance. The new logical location is available immediately. Wait for physics to sync before picking the new terrain with a ray.

### World locations

A [WorldLocation](../game/world/world_location.gd) identifies a tile by map ID, instance ID, walkable surface ID and integer X/Z coordinates. Each simulation owns one surface of one instance. Its navigation graph, occupancy and target indexes use local `Vector2i` tiles. Pass full locations across that boundary with `world.pick_at(location)` and `actor.move_to_location(location)`. Read `actor.location` for the logical tile and `actor.destination` for the planned stop.

Use `key()` for value comparisons and dictionary lookups. Its read-only array can outlive the scene. Two separately constructed location objects can refer to the same tile.

```gdscript
var road := WorldLocation.Surface.new(&"toll_fork", &"visit_17", &"ground")
var arrivals: Dictionary[Array, bool] = {}
arrivals[road.at(Vector2i(1, -4)).key()] = true
var same_road := WorldLocation.Surface.new(&"toll_fork", &"visit_17", &"ground")
assert(arrivals.has(same_road.at(Vector2i(1, -4)).key()))
```

`MapInstance.new(definition)` generates a fresh instance ID. To recreate the same logical instance, pass the original ID to `MapInstance.new(definition, instance_id)`. The [planned save](world-plan.md#save-and-exit) must preserve all four location fields and restore the instance's changes separately. Reusing an ID alone recreates the starting contents. Travel between surfaces, streaming and saves come later.

### World streaming

The [implementation plan for #16](world-plan.md) includes **Save and Exit**. Streaming and saving share the same gameplay state. Unloading frees resources during play. A successful save records a consistent point in the game that survives a restart. Player preferences remain separate.

Each map currently loads in full. Synchronous replacement can exceed the 16.7 ms frame budget at 60 FPS. Background loading is planned for #16.7. Design new systems for the [planned world](world.md#planned-world), where only a working set of surface regions or dungeon content needs to be in memory. Size active simulation and rendering work around nearby content so the cost of ordinary movement stays independent of the total authored map size.

- **Location and state.** Keep surface coordinates stable across region boundaries. Include the map or dungeon instance and walkable surface when identifying a location across maps or floors. Use stable IDs and compact state for changes that outlive a loaded scene, such as a chest's remaining contents. Two instances can share authored data while keeping their changes separate.
- **Loading.** Prepare upcoming regions in the background. Stage scene creation and navigation updates across frames. Make collision, navigation and picking agree before allowing entry. Keep the current area usable if a load fails or the player reverses course. Ignore stale load completions.
- **Unloading.** Keep content needed by an active crossing or interaction until it finishes or cancels safely. A multi-tile object spanning regions has one owner and remains available from either side. Unregister actors, objects and navigation data, remove views and release references to unused assets. Avoid global preloads or caches that keep every region's resources alive. Assets still used elsewhere can stay loaded.

When implementing streaming, repeat a route through several regions, enter a dungeon and return. Check state and collision on both sides of each boundary. Track frame times, live object counts and memory over repeated trips. After warm-up, unused regions and expired instances should be released and memory should stabilize. Apply the [batching guidance](#removing-objects) to region changes.

## Shared interactions

The [yard interactions](interactions.md#test-yard) use one `WorldSimulation` for the target registry, shared `GridGraph` and fixed-step clock. Each actor has an `InteractionController` for its pending command and a `GridWalk` for route progress. Advance the world once per physics tick so adding another actor leaves door and lid timing unchanged.

A `WorldPick` retains the location, primary target and context candidates for a gesture. The menu rechecks available actions and keeps the original location for **Walk here**. For an object action, pass the target and location from the same pick to `actor.interact(target, action, pick.location)`. The controller rechecks target identity, action and approach on arrival and reports the result through `resolved`.

A pick from another map, instance or surface leaves the pending command intact. A local tap whose target disappeared before release replaces the old command and reports **Action unavailable** once. Direct calls without a location require a registered target. See the [location tests](../tests/world_location_test.gd).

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

For a [blocked destination](navigation.md#destinations-and-actions), the walker compares nearby tiles in order of distance. If an actor blocks a large region and a filtered search exhausts the reachable floor, the walker maps that region once for the command and skips further local probes. Ties use legal walking distance, including any part of a step already taken. These fallback routes keep avoiding locks when they change.

### Changes during a walk

Setting `door.locked` uses the same checks as **Lock** and **Unlock**. A successful change updates navigation, available actions and the view once each. Repeated or rejected assignments leave the door unchanged. Use `door.perform(&"Lock")` or `door.perform(&"Unlock")` when the caller needs the result.

Opening or closing an unlocked stone door leaves routes intact. Walkers still check each step and wait for the swing to finish. Locks, swinging house doors and obstacle removals can block a route or reveal a shortcut.

At the next tile center, each walker checks whether a route through a changed tile to any of its current goals could fit within the remaining walk. It uses the shortest eight-direction distance without obstacles, allowing for a diagonal that cuts the changed corner. This conservative check can trigger an extra search nearby. Distant changes outside that distance require no search. The graph remembers the last 64 changes. A walker that missed more than 64 replans once at the next center.

An actor blocking the unlocked route cannot redirect a command to an unrelated lock. If a door swing forces a new route while a distant destination is occupied, the walker can keep approaching along a valid terrain route. It still checks each step for other actors before moving.

### Route line

The [Route line setting](settings-and-debug.md#display-switches) shows the remaining walk. Hiding it preserves the destination marker and the cached mesh. Both indicators disappear on arrival.

[`GridWalk`](../game/world/grid_walk.gd) increments `route_revision` when it replaces, shortens or clears a plan. Ordinary steps only advance the cursor. The [route view](../game/world/route_line.gd) checks the walker and ground instance IDs alongside the revision. It rebuilds the ribbon from [terrain heights](graphics.md#yard-terrain) when the ground or planned steps change.

During movement, the view updates the leading edge at the player's interpolated position. The [vertex shader](../game/world/route_line.gdshader) collapses completed sections onto that edge. CPU work per movement update stays constant. Building the mesh and processing its vertices still scale with route length.

### Removing objects

Use `WorldSimulation.remove_target()` to unregister an object. The world drops empty tile entries and the map instance releases its references to the live object. A pending action reports the removal on the next tick and the actor finishes any step already underway.

Walkers release their route and its door reference on arrival, including when the actor starts in range. During a [stop at a lock](navigation.md#doorways), the walker listens for the door's `removed` signal until arrival or a new command. Removing the door clears the feedback reference immediately and leaves the planned stop in place.

The [navigation graph](../game/world/grid_graph.gd) omits fixed obstacles and disables the AStar2D points under removable solids. [WorldSimulation](../game/world/world_simulation.gd) counts overlapping solids. Removing the last one restores the floor and any legal diagonals. Removing a door restores local connections while respecting walls and other gates. Walkers keep the same graph and recheck a changed route at a tile center.

When adding dynamic spawning, batch occupancy changes and spread large batches of 3D view creation and removal across frames. Repeat the 1,024-chest stress test while the player moves. Measure frame times during both spawning and removal against the [frame rate targets](graphics.md#frame-rate-targets).

## Item storage

To add an item, create an [item definition](../game/items/item_definition.gd) resource like [coins.tres](../game/items/coins.tres) and register it in the [catalog](../game/items/catalog.gd) under its unique, stable ID. The resource holds the name, description, icon texture and stack limit. A limit of one gives each item its own slot.

The player bag and external containers share definitions. Each [Inventory](../game/items/inventory.gd) owns its capacity and stores item IDs and quantities per stack. Transfers report the quantity moved and notify observers after both sides agree.

**Take All** processes every stack in the active container and moves as much as fits in the bag before notifying listeners. Each affected inventory emits `changed` once before the command returns. If nothing moves, neither inventory emits a signal.

Lowering a stack limit preserves existing quantities. A stack at or above the new limit can still supply items but accepts no more. Automatic placement skips it and uses other available slots.

### External containers

Extend [ItemContainer](../game/world/item_container.gd) and pass the tile, facing, title, slot count and access action to `super()`. Each instance owns its `contents` inventory. Supply an optional close action if dismissing the window should also operate the object. An optional [footprint](#object-footprints) follows the close action. Pass `&""` for a container without a close action.

By default, a successful access action starts a session. Override `grants_access(action)` to accept additional actions. The [chest](../game/world/chest.gd) uses **Search** for continued access, also accepts **Open** and shuts its lid on **Close**. The [yard layout](../game/world/test_yard_layout.tres) sets the starting coin count.

[ItemSession](../game/items/item_session.gd) checks that the container is registered and its access action is available and in reach before granting access and before each transfer. Emit `actions_changed` to trigger an immediate recheck. Removing the actor or container ends access.

When the active container changes, the session emits `container_changed`. The [inventory UI](../game/ui/inventory_view.gd) reuses one panel for the current container's `title` and `contents`, cancels unfinished gestures and submits transfers through the session. All containers share one [saved window position](settings-and-debug.md#window-positions).

## Integrating an internal module

Give each module the information and Godot facilities it needs. Graphics can configure the viewport and environment directly, share resources and budget lights across the scene. Gameplay code should not check which graphics options are active.

Use the smallest interface that preserves ownership. For example, a loot table chooses the contents of a bag, the loot system places it, and inventory validates transfers from it. A new loot table should require no changes to inventory or pathfinding.
