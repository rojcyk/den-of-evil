# The dungeon beneath Ashwick

**V1 design.** Ashwick is the only surface settlement. The player prepares in the village and enters the dungeon through the church. The goal is to get as deep as possible while managing light, sanity, supplies and the loot worth carrying.

The church descent is planned. The playable [storage cellar](ashwick.md#storage-cellar) has its own entrance in the western cottage.

## What changes with depth

The dungeon has a near-endless succession of floors. Each step down brings darker surroundings, higher-level monsters and higher-level loot. Maintaining sanity gets harder as the player descends.

- Each floor has its own [Unique monster](monsters.md#individual-encounters).
- A Boss appears every few floors. The exact interval is still open.
- The theme of the surroundings evolves with depth. A player should be able to recognize that they have gone deeper from the place itself, even without seeing a floor number.

For example, the light of a torch reveals a chest across a chamber. The player can keep the torch burning while they cross, switch to a longer-lasting lantern with less reach, or leave the chest and save their supplies for the next floor.

[Area level](item-generation.md#area-source-and-item-levels) drives the levels of monsters, chests and other loot sources. A deeper floor can yield stronger equipment without guaranteeing a magical drop.

## Madness and fear

**Madness builds with time in unprotected darkness.** The more madness the player accumulates, the more damage they take. Restoring sanity reduces accumulated madness.

[Willpower](attributes.md#primary-attributes) slows the buildup. **Fear** is a temporary [passive](combat.md#passives-and-effects) that accelerates it. An enemy or event can inflict fear. It needs no separate resource bar.

## Light sources

| Source | Effect on the player |
| --- | --- |
| Candle | Slows the buildup of madness. Madness still increases. |
| Torch | Prevents further buildup while lit. Reveals more of the surroundings than a lantern and burns out sooner. |
| Lantern | Prevents further buildup while lit. Reveals less of the surroundings than a torch and lasts longer. |
| Lit fireplace | Gradually restores sanity nearby. |
| Consecrated altar | Rapidly restores sanity nearby. |
| Daylight | Naturally restores sanity. |

For example, arriving at a candle with high madness buys time, but the player still needs a source of recovery. Finding and lighting a fireplace gives them a place to regain sanity before going farther.

### Simulation and presentation

Use the player's location, the floor's darkness and the state of nearby and carried light sources to determine protection. A fixture's [lit state](interactions.md#chairs-beds-candles-and-fireplaces) matters. Camera angle, flame flicker, graphics settings and the number of lights the renderer can draw must leave gameplay unchanged.

Advance exposure, fear, recovery and burn time on the [gameplay clock](settings-and-debug.md#player-controls-and-pause). Settings and Maps pause these timers. Searching a chest or sorting inventory leaves them running.

## Saving a descent

Give each floor a stable identity within its dungeon instance. A dungeon floor can contain several [walkable surfaces](world.md#height-and-connectivity). A bridge and the path under it can belong to the same dungeon floor.

[Save and Exit](world-plan.md#save-and-exit) must restore the same floor, position, way out, madness, remaining fear duration and remaining burn time alongside inventory and world changes. Keep changed fixtures, defeated monsters and collected loot tied to the floor where they changed. Unloading a floor releases its scenes without resetting progress.

**Check the result.** Save partway through a torch's burn while afraid. Resume on the same floor. The torch and fear should have the same time left, with no free recovery or extra exposure. Compare the same walk in darkness with shadows on and off. Madness and damage taken from the same hit should match.

## Quest TODO

- [ ] **The missing church bell.** Ashwick's church starts without its bell. Defeat a dungeon boss to recover it and bring it back to the church. Choose the boss and floor later. Keep the bell separate from random drops. Saving and returning after the fight or after restoring the bell must leave exactly one bell in the right place.

## Design TODO

- [ ] Choose the boss interval and decide how to create and vary floors and their unique monsters.
- [ ] Set light ranges, burn times and recovery rates. Define how overlapping light sources interact.
- [ ] Tune darkness by depth, the effects of Willpower and fear, and the extra damage taken as madness rises.
- [ ] Decide how players return to Ashwick, including whether the [Maps menu](world.md#choose-a-map) allows travel during a descent.
- [ ] Decide where a later descent begins and what happens on death or a dungeon reset.
