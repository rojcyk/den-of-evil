# Architecture

Den of Evil uses Godot 4 and ships its own modules with defined interfaces. Plugins are internal initially. Community modding, downloadable code and a public plugin API are outside the initial scope.

## Project layout

Open `project.godot` at the repository root. The game starts in `game/main.tscn`. Organize runtime files by feature under `game/`, keeping each feature's scenes, scripts and assets together. Keep [editable Blender sources](graphics.md#blender-to-godot) in `art/blender/` and automated tests in `tests/`.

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
| [World](world.md) | Loading, transitions, persistence | Maps, dungeons, locations | Procedural generation |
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

## Shared interactions

The [yard interactions](interactions.md#test-yard) use one `WorldSimulation` for the target registry, shared `GridGraph` and fixed-step clock. Each actor has an `InteractionController` for its pending command and a `GridWalk` for route progress. Advance the world once per physics tick so adding another actor leaves door and lid timing unchanged.

A `WorldPick` retains the tile, primary target and context candidates for a gesture. The menu uses the available actions when the gesture resolves. The controller checks target identity, action and approach again on arrival and reports the result through `resolved`.

While approaching, the controller listens for `actions_changed` on its pending target. If the chosen action disappears even briefly between simulation ticks, the controller rejects it on the next tick. Locking and immediately unlocking a chest cancels a pending **Open**. A pending **Examine** stays valid because the chest offers it in both states.

To add another object like the chest, extend [Interactable](../game/world/interactable.gd). Supply `actions()`, `action_cells()` and `perform()`, which returns a result with success and an optional message. The first action is the default unless overridden. Set `solid` for a blocking footprint. Emit `actions_changed` when choices change and `changed` to update the view. Register the object with the world and place its [view](graphics.md#interactive-models) in the scene. Only objects that control passage need gate logic.

### Route searches

The [navigation graph](../game/world/grid_graph.gd) checks Godot's shortest path against the current restrictions. A lock or door leaf off that path costs no per-neighbor filtering. When the path crosses a blocked link, a search from both sides can find a detour or identify a disconnected region. Walkers share complete regions and confirmed detours across blocked links. Routes that approach a lock use separate reachability results. A projected door swing or the position needed to operate a door applies only to the current query. Changes to locks, leaves or occupied floor invalidate these results.

For a [blocked destination](navigation.md#destinations-and-actions), the walker first compares all four neighboring tiles together. If none works, it uses the reachable region to find the nearest floor. The walker still compares legal walking distances, including any part of a step already taken.

### Removing objects

The [navigation graph](../game/world/grid_graph.gd) omits fixed obstacles and disables the AStar2D points under removable solids. [WorldSimulation](../game/world/world_simulation.gd) counts overlapping solids. Removing the last one restores the floor and any legal diagonals. Removing a door restores local connections while respecting walls and other gates. Walkers keep the same graph and recheck a changed route at a tile center.

When adding dynamic spawning, batch occupancy changes and spread large batches of 3D view creation and removal across frames. Repeat the 1,024-chest stress test while the player moves. Measure frame times during both spawning and removal against the [frame rate targets](graphics.md#frame-rate-targets).

## Item storage

To add an item, create an [item definition](../game/items/item_definition.gd) resource like [coins.tres](../game/items/coins.tres) and register it in the [catalog](../game/items/catalog.gd) under its unique, stable ID. The resource holds the name, description, icon texture and stack limit. A limit of one gives each item its own slot.

The player bag and chest share definitions. Each [Inventory](../game/items/inventory.gd) owns its capacity and stores item IDs and quantities per stack. Transfers report the quantity moved and notify observers after both sides agree.

[ItemSession](../game/items/item_session.gd) grants chest access after a successful **Open** or **Search**. It rechecks target registration, action availability and the actor's position before a transfer. The [inventory UI](../game/ui/inventory_view.gd) reuses one container panel, binds it to the active chest and submits transfers through that session. Each chest keeps its own contents and lock state. The [yard](../game/world/test_yard.gd) supplies the starting coins.

## Integrating an internal module

Give each module the information and Godot facilities it needs. Graphics can configure the viewport and environment directly, share resources and budget lights across the scene. Gameplay code should not check which graphics options are active.

Use the smallest interface that preserves ownership. For example, a loot table chooses the contents of a bag, the loot system places it, and inventory validates transfers from it. A new loot table should require no changes to inventory or pathfinding.
