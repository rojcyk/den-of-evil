# Navigation and movement

Pathfinding, collision and movement are core gameplay systems. The player chooses a destination or an action with a [click or tap](controls-and-camera.md). The game finds a legal route across the [grid](grid-and-occupancy.md) and follows it automatically.

## Movement rules

- Allow eight directions. A diagonal step cannot cut through a blocked corner or bypass a closed boundary. For example, two rocks touching at a corner leave no diagonal passage.
- Follow valid connections across slopes, stairs, bridges and floors. Evaluate blockers on the relevant surface.
- NPCs and enemies block the player's route by default. A ground item alone does not. The [debug collision toggle](settings-and-debug.md) can allow the player to pass through characters.
- Walk or run according to the player's toggle. Both modes obey the same route and collision rules. Running cannot skip a blocked tile.
- Move smoothly from tile center to tile center. End movement on a legal tile. A new command immediately supersedes the pending route and action, including while the model is between centers.

## Timing

Use continuous, responsive movement with a fixed simulation step independent of rendering. The grid determines where a character can go. The simulation determines when a step completes. The renderer can interpolate between positions for smooth motion.

Commands do not wait for an OSRS-style 600 ms action cycle. Movement speed, attack speed and ability cooldowns can be tuned independently. The simulation frequency and travel speeds are tuning choices.

## Destinations and actions

For a ground command, walk to the selected tile if reachable. If a solid object blocks it or walls seal it off, choose the reachable tile closest to it by straight-line distance between tile centers. Break ties with the shortest legal walk. When redirecting between centers, include the distance to finish or retrace the current step. Stay put if already at the closest tile.

The destination marker shows where the player will stop. The optional [route line](settings-and-debug.md) traces the remaining steps to that tile. Both disappear on arrival. The game shows no warning when it selects the closest reachable tile. Clicking the sky or beyond the map leaves the current route intact.

For an [interaction](interactions.md), route to a position from which the action is valid. A player can stand on a dropped item but may need to stand beside a solid chest.

If the route changes while the player is moving, use a legal alternative or stop safely. Never execute an action from an invalid position. When a locked door blocks the requested passage, approach it and stop on the near side.

## Movement checks

Try a tight turn, a blocked diagonal, a stairway onto a bridge and a doorway at both speeds. Redirect the player halfway to a target. Check that the old action never fires. Repeat with an NPC moving into the route, then disable character collision and verify that the walls still block movement.
