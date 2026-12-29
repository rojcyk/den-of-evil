# Den of Evil

Den of Evil is an offline, single-player 3D action RPG built in Godot 4. As corruption spreads through a gothic medieval world, the player fights demons, the undead and corrupted animals. The [planned world](world.md#planned-world) has one large, continuous handcrafted surface map and smaller instanced dungeons. The game loads nearby regions and releases distant content as the player travels.

The [world's mood](../skills/world-mood/SKILL.md) draws on Diablo II through IV and both Path of Exile games. Most people have lost hope, and the cost of survival shows in their clothes, tools and homes. The [art direction](../skills/visual-design/SKILL.md) pairs realistically proportioned low-poly models with the pixel art seen in [Ashwick's Pixel finish](ashwick.md#pixel-finish).

Old School RuneScape (OSRS) informs how the player points at a destination, inspects an object and chooses an action. Den of Evil keeps the square grid and uses continuous movement, automatic basic attacks and manually activated abilities.

These pages describe the agreed design. They do not imply that a feature is implemented. Examples illustrate the rules. Features marked as future options are outside the initial scope.

## Design areas

| Area | Decisions |
| --- | --- |
| [Architecture](architecture.md) | Core rules, extensible content, internal modules and optional features |
| [Ashwick](ashwick.md) | Village tour, storage cellar, Asset Map and editable world kit |
| [World](world.md) | Open surface world, streaming, dungeon instances, elevation and future generation |
| [World implementation plan](world-plan.md) | Steps for streaming, Save and Exit, recovery, multiple surfaces and dungeons |
| [Grid and occupancy](grid-and-occupancy.md) | Logical positions, irregular footprints, rotation and collision |
| [Navigation](navigation.md) | Continuous movement, eight directions, running and interruption |
| [Interactions](interactions.md) | Action menus, automatic approaches, seats and doors |
| [Combat](combat.md) | Basic attacks, manual abilities and the rules shared by skills |
| [Items and loot](items-and-loot.md) | Inventory, equipment, loot bags and drop placement |
| [Controls and camera](controls-and-camera.md) | Mouse, touch, orbit, tilt and zoom |
| [Platforms and UI](platforms-and-ui.md) | Desktop resizing, mobile orientation and responsive layouts |
| [Settings and debug tools](settings-and-debug.md) | Player preferences, pause behavior, grid and character collision |
| [Graphics](graphics.md) | Frame rate targets, low-poly art, the Mobile renderer and optional enhancements |
| [Audio](audio.md) | Playback, sound content and optional processing |

## A trip through the world

Consider a player selecting a chest on the far side of a door. The selected action determines where the player needs to stand. Navigation finds a route to that position. An unlocked door opens along the way. A locked door stops the player on the near side until they unlock it. A new destination cancels the pending chest action.

This sequence should work with a mouse in a narrow desktop window and with touch on a phone in either orientation. Enabling enhanced graphics must leave the route, available actions and outcome unchanged.
