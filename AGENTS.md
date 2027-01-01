# Den of Evil

**Code ownership.** Codex is the sole owner of this codebase now and going forward. You must ensure the code scales as the game grows and remains easy to maintain, including when you delegate work.

**Use Godot's built-in features first.** Before building a custom system, check whether Godot already provides a node, resource or API that fits the task. Use it where it fits and keep custom code focused on any remaining game-specific behavior.

**World streaming.** Design world features for [one continuous surface world and smaller dungeon instances](docs/world.md#planned-world). Regions and their assets must be able to load and unload as the player travels. Keep gameplay state independent of loaded scenes and check [resource ownership and cleanup](docs/architecture.md#world-streaming) when adding world content or systems.

**Save and Exit.** For gameplay changes, identify what must survive unloading and restarting, how it is identified and how to restore it exactly once. Follow the [world and save plan](docs/world-plan.md#save-and-exit) when introducing persistent state. During development, breaking changes may require a fresh character. There is no requirement to migrate saves from previous builds. Test unloading, saving, recovery and restart within the current build.

**Prevent infinite combat triggers.** Follow the [effect chain rules](docs/combat.md#preventing-infinite-effect-chains) when adding attacks, conditions, passives or item effects. Allow finite reactions between distinct sources, including two Volatile monsters exploding once each. Check direct and indirect loops, including delayed effects. Periodic damage cannot trigger ordinary on-hit effects or add elemental buildup. Test that a chain terminates, that later independent hits still work and that saving or reloading cannot replay an effect or reward.

**UI styling.** Use the [project Theme](game/ui/theme/default_theme.tres) for shared styles, colors and typography. Reuse its type variations in scenes and read theme values in custom drawing code. Add new reusable styles to the Theme instead of copying overrides between controls.

**Translations.** Every feature, fix or merge that changes player-facing text must follow the [translation workflow](docs/translations.md#write-player-facing-text), even while English is the only supported language. Use English source text, Godot's automatic translation for scene controls and `tr()` or `tr_n()` before formatting whole messages with named placeholders. Keep commands, IDs, player-entered names and saved state independent of translated captions. [Regenerate and review](docs/translations.md#refresh-the-template) `game/locale/messages.pot` in the same change. Before finishing, [run](docs/translations.md#check-the-result) `localization`, `language_selection` and `localized_gameplay`.

Read the relevant designer's `developer_instructions` before designing, implementing or reviewing their part of the game.

| Designer | Work they own |
| --- | --- |
| [character_designer](.codex/agents/character_designer.toml) | Heroes, NPCs, enemies, wildlife, mounts, poses, animation, worn and carried equipment |
| [environment_designer](.codex/agents/environment_designer.toml) | Scenery, architecture, vegetation, placed props, lighting and visual landmarks |
| [map_designer](.codex/agents/map_designer.toml) | Layout, traversal, pathing, clearances, gates, shortcuts, wayfinding and return routes |
| [sound_designer](.codex/agents/sound_designer.toml) | Original music, ambience, sound effects, mixing and adaptive playback |

**Use Blender for 3D design work**, including blockouts, modeling, rigging and animation. Follow the [Blender to Godot workflow](docs/graphics.md#blender-to-godot) for editable sources, exports and in-game checks.

All four designers should apply [World Mood](skills/world-mood/SKILL.md) when shaping or reviewing the atmosphere of Den of Evil. Agree on what happened and what players notice first. Carry that through the people, places, approach, writing and sound relevant to the brief.

All designers working on visible game assets should apply [Visual Design](skills/visual-design/SKILL.md). Use realistically proportioned low-poly models with **Ashwick's Pixel finish** for new and revised 3D assets. Preserve shape, pixel scale and wear when an object moves between the world and a character's hands. Leave route planning, sound and other nonvisual work outside this skill.

**Crests.** Leave crests off game assets unless the user explicitly requests one.

**Keep the [Asset Map](game/world/asset_map.tres) current.** Whenever you add, replace or retire a reusable world object or variant, update its display in the same change. Give each asset type its own horizontal row. Keep variants of that type together. For equipment, give each slot and material combination its own row, such as cloth gloves, leather gloves and iron gloves. Never place two preview groups side by side on the same row. Leave at least two clear tiles between rows and between samples, allowing for branches and eaves. Use the same models, lighting and working interactions as in play. Keep terrain regions and test fixtures out of the display. Check the affected rows in **M → Asset Map** and run the `ashwick_journey` suite.

## Building a feature

Use [Build Feature](.agents/skills/build-feature/SKILL.md) when the user requests `$build-feature`. A description of the desired behavior is enough. An existing plan step is optional. Build the full feature by default. For `$build-feature prototype` or an explicit request to experiment, use the skill's short playable prototype workflow.

The coordinator automatically delegates design work to the relevant roles above. Choose by what changes for the player. A feature can need several designers or none. The user decides how the game feels in play.

Delegate gameplay and integration to [implementer](.codex/agents/implementer.toml) and tests to [test_writer](.codex/agents/test_writer.toml). For visible changes, [capture and inspect screenshots or a clip](.agents/skills/build-feature/references/visual-review.md) in both modes. Full builds include three independent read-only reviews in parallel by the [Codex reviewer](.codex/agents/reviewer.toml), Claude Opus and Claude Fable. Use only official Claude Code tooling for the two Claude reviews. Follow the [review instructions](.agents/skills/build-feature/references/review-brief.md), verify each resolved model and report any missing review.

## Game design

Start with the [game overview](docs/README.md) and read the areas relevant to the task. The documents distinguish agreed behavior from examples and future options.

- [Architecture](docs/architecture.md) covers core rules, extensions and optional internal modules.
- [Implementation plan](plan/index.md) tracks completed work, revisions to built systems and dependencies between upcoming steps.
- [Entities](docs/entities.md), [monsters](docs/monsters.md) and [the dungeon](docs/dungeon.md) cover relationships, encounters and expedition rules.
- [Attributes](docs/attributes.md) and [progression](docs/progression.md) cover eligibility, character creation, XP, abilities and tree choices.
- [Item generation](docs/item-generation.md) and [the economy](docs/economy.md) cover rolls, identification, storage, supplies and merchants.
- [NPCs and quests](docs/npcs-and-quests.md) covers private reputation, provocation, merchant death, restocking and permanent quest outcomes.
- [World and traversal](docs/world.md) covers the open surface world, streaming, dungeon instances and elevation.
- [Grid and occupancy](docs/grid-and-occupancy.md) covers tile positions, irregular footprints, rotation and collision.
- [Navigation and movement](docs/navigation.md) covers pathfinding, walking, running and interruption.
- [Interactions and doors](docs/interactions.md) covers actions, approach positions and locks.
- [Combat and abilities](docs/combat.md) covers automatic attacks, manual skills and shared combat rules.
- [Items, equipment and loot](docs/items-and-loot.md) covers inventory, equipment, bags and drop placement.
- [Controls and camera](docs/controls-and-camera.md) covers mouse and touch input, orbit, tilt and zoom.
- [Platforms and UI](docs/platforms-and-ui.md) covers window resizing, orientation and responsive layouts.
- [Translations](docs/translations.md) covers authoring, extracting and testing player-facing text and adding languages.
- [Settings and debug tools](docs/settings-and-debug.md) covers pause behavior, grid visibility and collision overrides.
- [Visual design and rendering](docs/graphics.md) covers the low-poly baseline, the Mobile renderer and optional enhancements.
- [Audio](docs/audio.md) covers playback, sound content and gameplay cues.
