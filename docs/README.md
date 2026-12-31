# Den of Evil

Den of Evil is an offline, single-player 3D action RPG built in Godot 4. As corruption spreads through a gothic medieval world, the player fights demons, the undead and corrupted animals.

**V1 centers on Ashwick and the dungeon beneath its church.** Players prepare in the village and [descend as far as they can](dungeon.md). Deeper floors bring more dangerous monsters and better loot. Light runs out, madness builds and every extra room searched costs time. The larger [open surface world](world.md#planned-world) is planned for expansions.

Players [shape their character](attributes.md) through their choices in play. Everyone has access to mana. Willpower slows the buildup of madness, giving the player longer to explore in darkness.

The [world's mood](../skills/world-mood/SKILL.md) draws on Diablo II through IV and both Path of Exile games. Most people have lost hope, and the cost of survival shows in their clothes, tools and homes. The [art direction](../skills/visual-design/SKILL.md) pairs realistically proportioned low-poly models with the pixel art seen in [Ashwick's Pixel finish](ashwick.md#pixel-finish).

Old School RuneScape (OSRS) informs how the player points at a destination, inspects an object and chooses an action. Den of Evil keeps the square grid and uses continuous movement, automatic basic attacks and manually activated abilities.

These pages describe the agreed design. They do not imply that a feature is implemented. Examples illustrate the rules. Features marked as future options are outside the initial scope.

## Design areas

| Area | Decisions |
| --- | --- |
| [Architecture](architecture.md) | Core rules, extensible content, internal modules and optional features |
| [The dungeon beneath Ashwick](dungeon.md) | Generation, permanent shortcuts, trips to town, death, bosses, madness, light, saving and [quest ideas](dungeon.md#quest-todo) |
| [Entities and capabilities](entities.md) | Player, NPCs, world objects, scenery, items, relationships and lifecycle |
| [Character attributes and progression](attributes.md) | Classless development, five attributes, mana, requirements and [open design decisions](attributes.md#design-todo) |
| [Ashwick](ashwick.md) | Village tour, storage cellar, Asset Map and editable world kit |
| [World](world.md) | Playable maps, V1 and expansion plans, streaming, dungeon instances and elevation |
| [World implementation plan](world-plan.md) | Steps for streaming, Save and Exit, recovery, multiple surfaces and dungeons |
| [Grid and occupancy](grid-and-occupancy.md) | Logical positions, irregular footprints, rotation and collision |
| [Navigation](navigation.md) | Continuous movement, eight directions, running and interruption |
| [Interactions](interactions.md) | Approaches, examination, discoveries, locks and destruction |
| [Combat](combat.md) | Attacks, abilities, damage types, defenses, immunities and passives |
| [Monsters](monsters.md) | Creature families, skeleton variants, level, rank, elite modifiers and individual encounters |
| [Items and loot](items-and-loot.md) | Item functions, inventory, [personal storage](items-and-loot.md#personal-storage), equipment, loot bags and drop placement |
| [Item generation](item-generation.md) | Source levels, drop tables, rolled properties, names, identification and proposed drop rates |
| [Controls and camera](controls-and-camera.md) | Mouse, touch, orbit, tilt and zoom |
| [Platforms and UI](platforms-and-ui.md) | Desktop resizing, mobile orientation and responsive layouts |
| [Settings and debug tools](settings-and-debug.md) | Player preferences, pause behavior, grid and character collision |
| [Graphics](graphics.md) | Frame rate targets, low-poly art, the Mobile renderer and optional enhancements |
| [Audio](audio.md) | Playback, sound content and optional processing |

## A trip through the world

Consider a player selecting a chest on the far side of a door. The selected action determines where the player needs to stand. Navigation finds a route to that position. An unlocked door opens along the way. If a lock blocks every route, the player stops on the near side. They can choose to unlock the door or [break it down](interactions.md#breaking-doors-and-chests) if it is destructible, then select the chest again. A new destination cancels the pending chest action.

This sequence should work with a mouse in a narrow desktop window and with touch on a phone in either orientation. Enabling enhanced graphics must leave the route, available actions and outcome unchanged.
