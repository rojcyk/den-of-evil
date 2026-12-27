# World and traversal

Start with a handcrafted open zone. Gated submaps, including dungeons, connect to it through entrances with access conditions. The world system owns loading, transitions and persistence. Map content defines the places, connections and conditions.

## Height and connectivity

The world is three-dimensional. Slopes, stairs, bridges and multiple floors must all work with tile-based movement. A bridge deck and a path beneath it can share horizontal coordinates while remaining distinct destinations.

- A slope or stairway connects the walkable positions along its route.
- A player standing under a bridge must reach the deck by a valid connection. Clicking the deck cannot move them directly upward.
- A gate can restrict travel even when the player can see the destination. [Door interactions](interactions.md) govern passage through a door. A submap entrance can also have its own access condition.

The [grid](grid-and-occupancy.md) distinguishes walkable surfaces. [Navigation](navigation.md) follows the connections between them. The map designer owns routes and clearances. The environment designer makes the route, entrance and current state recognizable.

## Authoring and future generation

Handcraft the initial maps, including dungeon layouts. Procedural generation is a possible later module. Its output should describe the same tiles, footprints, connections and gates that authored maps use. Combat, navigation and interactions should work unchanged with either source.

For a route review, follow a trip into a gated submap and back. Check the approach before access is granted, the transition after it is granted and the return to the correct surface. Include a destination visible from another floor.

See the [map designer](../.codex/agents/map_designer.toml) for route reviews and the [environment designer](../.codex/agents/environment_designer.toml) for scenery and visual cues.
