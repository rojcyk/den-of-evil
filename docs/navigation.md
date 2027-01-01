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

In [Grave Watch](combat.md#play-grave-watch), each physics tick advances the walkers before checking mobile interactions and melee contact. A target that just stepped out of reach can avoid a strike. Both figures interpolate between simulation positions for display. Settings pauses the walkers and the attack clock together.

## Destinations and actions

Walk to the selected tile on the selected floor if reachable. If an actor, solid object or wall blocks it, choose the closest reachable tile on that floor by straight-line X/Z distance. Only consider other floors if the requested floor is unreachable. Break ties with the shortest legal walk. When redirecting between centers, include the distance to finish or retrace the current step. Stay put if already at the closest tile.

The [yard bridge](world.md#cross-the-bridge) connects to ground only at its two ramp ends. Each crossing is a cardinal step. Matching X/Z coordinates never allow a vertical shortcut. If both landings are occupied, selecting the deck from below can take the player only as far as the road underneath. Select the deck again when a landing clears.

The destination marker shows where the player will stop. The optional [route line](settings-and-debug.md) traces the remaining steps to that tile. Both disappear on arrival. The game shows no warning when it selects the closest reachable tile. Clicking the sky or beyond the map leaves the current route intact.

On the [east road](world.md#walk-the-east-road), a boundary between loaded regions behaves like any other tile edge. At the road's northwest corner, (32, 2) connects to (33, 2). A diagonal from (32, 1) to (33, 2) would cut across missing terrain at (33, 1), so the player must turn first.

Clicking past the [visible horizon](graphics.md#streaming-horizon), on a tile with [detached navigation](architecture.md#regional-navigation) or on a wholly unavailable target leaves the current command intact. If the destination itself is loaded but a missing region cuts off the route, a ground command still chooses the closest reachable floor. Routes never cross a missing tile or cut its corner. Select the destination again after the region loads.

For an [interaction](interactions.md), route to a position from which the action is valid. A player can stand on a dropped item but may need to stand beside a solid chest.

If the route changes while the player is moving, use a legal alternative or stop safely. Never execute an action from an invalid position.

Routes avoid other actors' occupied and reserved tiles, including the two corners beside a diagonal step. If another actor claims the next step, the walker checks for a detour at the tile center. An interaction still requires a valid approach. For example, if someone blocks the space needed to open an inward-swinging door, the walker can use a second exit to reach the chest.

The [Ashwick zombie](ashwick.md#graveyard-sword-practice) holds its tile even at zero HP. Walkers route around it. A character loading an older save on that tile can walk out normally. The debug collision switch works as it does for other NPCs.

### Following a melee target

**Attack** routes to a legal striking position on the target's layer. Test all eight neighbors of occupied footprint cells, including the edges of a large object. A solid target can occupy the far end of a strike. Both flanks of a diagonal must still be clear. A closed gate blocks contact through it even when unlocked. A damageable door itself can be struck from either operating side.

The route follows the original target when it changes tiles. **Examine** also updates its approach to a moving actor. If no valid striking position is reachable, the attack stops. It never substitutes a nearby ground tile, moves up to a lock for feedback or chooses another victim. A replacement command can redirect the walk between centers while preserving the [next legal attack time](combat.md#attack-timing).

### Doorways

Plan for each [door](interactions.md#doors-on-a-route) along the route, including the edges and diagonals its open leaf will block. Check the next step at each tile center. Keep an already started step clear of the swing. A door cannot close on someone standing in or crossing its doorway.

To leave through a closed inward-swinging door, the player needs room to stand one tile back and a clear step to the threshold. If that approach is blocked, try another route to the selected destination or action. The same door can still open from outside.

If a lock blocks every route to the goal, stop on the near side of the first blocking door. Even if someone unlocks or removes it during the approach, the player must issue a new command to continue. Show **Door locked** only if the same door is still locked on arrival.

## Movement checks

Try a tight turn, a blocked diagonal, a stairway onto a bridge and a doorway at both speeds. Redirect the player halfway to a target. Check that the old action never fires. Repeat with an NPC moving into the route, then disable character collision and verify that the walls still block movement.
