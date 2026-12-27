# Den of Evil

For character, environment and audio work, read the relevant local designer's `developer_instructions` before designing, implementing or reviewing an asset.

- Use [character_designer.toml](character_designer.toml) for heroes, NPCs, enemies, wildlife, mounts and the equipment they wear or carry.
- Use [environment_designer.toml](environment_designer.toml) for scenery, architecture, vegetation and placed props.
- Use [sound_designer.toml](.codex/agents/sound_designer.toml) for original music, ambience, sound effects, mixing and adaptive audio implementation.

All designers working on visible game assets should apply [Visual Design](skills/visual-design/SKILL.md). Use the same shapes and level of detail when an object moves between the world and a character's hands. Leave route planning, sound and other nonvisual work outside this skill.

## Game design

Start with the [game overview](docs/README.md) and read the areas relevant to the task. The documents distinguish agreed behavior from examples and future options.

- [Architecture](docs/architecture.md) covers core rules, extensions and optional internal modules.
- [World and traversal](docs/world.md) covers handcrafted zones, gated submaps and elevation.
- [Grid and occupancy](docs/grid-and-occupancy.md) covers tile positions, irregular footprints, rotation and collision.
- [Navigation and movement](docs/navigation.md) covers pathfinding, walking, running and interruption.
- [Interactions and doors](docs/interactions.md) covers actions, approach positions and locks.
- [Combat and abilities](docs/combat.md) covers automatic attacks, manual skills and shared combat rules.
- [Items, equipment and loot](docs/items-and-loot.md) covers inventory, equipment, bags and drop placement.
- [Controls and camera](docs/controls-and-camera.md) covers mouse and touch input, orbit, tilt and zoom.
- [Platforms and UI](docs/platforms-and-ui.md) covers window resizing, orientation and responsive layouts.
- [Settings and debug tools](docs/settings-and-debug.md) covers pause behavior, grid visibility and collision overrides.
- [Visual design and rendering](docs/graphics.md) covers the low-poly baseline, the Mobile renderer and optional enhancements.
- [Audio](docs/audio.md) covers playback, sound content and gameplay cues.
