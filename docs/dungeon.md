# The dungeon beneath Ashwick

**V1 design.** Ashwick is the only surface settlement. The player prepares in the village and enters the dungeon through the church. The goal is to get as deep as possible while managing light, sanity, supplies and the loot worth carrying.

The church descent is planned. The playable [storage cellar](ashwick.md#storage-cellar) has its own entrance in the western cottage.

## One active dungeon

A **dungeon instance** is one generated version of the entire dungeon for one character. A **floor** is one depth within it. A **trip** starts when the player leaves Ashwick and ends when they return. One instance can last many trips, play sessions and visits to the same floor.

The player can come home alive, put valuables in [personal storage](items-and-loot.md#personal-storage), trade, replenish supplies and go back into the same dungeon. Saving, quitting, travelling to Ashwick and unloading a scene all preserve the active instance. [Death](#death-and-the-grave) closes it.

| What the player earned or changed | Where it belongs |
| --- | --- |
| Quest progress, changes to Ashwick, stored belongings, discovered shortcuts and unlocked waypoints | The character's world, across dungeon instances |
| Generated layout, explored rooms, ordinary door and puzzle states, monsters, chest contents and ground loot | The current instance and floor |
| Carried loot, gold, supplies, active light and madness | The player, including the risk of [death](#death-and-the-grave) |

## Generating a floor

Design rooms, corridors, encounters, landmarks and architectural pieces by hand. Assemble them procedurally for each instance. A generated floor uses the same [tiles, footprints, connections and gates](world.md#authoring-and-future-generation) as an authored map. Floor layouts can change between instances. Increasing layout complexity with depth is optional.

Check the actual walkable layout with the gates and interactions in place.

- Provide a route between the entrance and exit with all required objectives achievable. A key must be reachable before the lock that requires it.
- Keep required routes possible for every build. Leave enough room to fight, turn and retreat in ordinary corridors. Prevent permanent traps.
- Make exploration worthwhile without requiring a sweep of every room. Keep secrets optional, with no Perception check.
- Check the route in both directions, including after a missed turn, an opened shortcut and a return from a detour.
- Honor [all earned shortcuts](#permanent-shortcuts-and-waypoints) and preserve any mandatory first boss fight. Reject a layout that cannot satisfy both.

## Getting back to Ashwick

Travel between connected floors works in both directions. **When the player climbs back up from floor 5, floor 4 is exactly as they left it.** The player can walk back to the church or reach an unlocked waypoint. The [Maps menu](world.md#choose-a-map) used for development would bypass the cost of retreat if offered as free travel during a descent.

**Preferred portal design.** An expensive, single-use town portal scroll takes the player to Ashwick, one way. It leaves no portal back to the casting location. Casting takes three uninterrupted seconds. Moving or taking damage cancels the cast, resets progress and leaves the scroll intact. Consume it once when travel succeeds. These rules also apply during a boss fight.

For example, the player has unlocked a waypoint after floor 5 and finds a valuable item on floor 8. Walking back costs light and time. A scroll protects the loot if the player can finish casting. In either case, after restocking they must travel from the church or an unlocked waypoint back to floor 8. They can use any shortcuts they earned along the way.

**Balance check.** Compare a trip that pushes on with one that returns after every chest. Measure scroll cost relative to typical sale proceeds, light spent and time retracing cleared ground. Restocking should require a decision even after a character can afford scrolls comfortably. If the main cost is a long walk through empty rooms, shorten the route. If a single ordinary chest routinely pays for the scroll and a full resupply, revisit prices.

## Permanent shortcuts and waypoints

**Every discovered shortcut is permanent.** Shortcuts can save a detour within a floor or bypass earlier floors entirely. A waypoint is a rare place from which the player can travel to and from Ashwick. Defeating a boss can unlock a waypoint in special circumstances. Consecrated altars restore sanity. Waypoint appearance and interaction will be designed separately.

Give each shortcut a lasting identity and two recognizable destinations. The generator must provide that connection in every applicable layout. A gate's coordinates, the surrounding corridors and the position of its lever can change. Remember which route the player earned independently of the gate in the old scene.

For example, the player can see a barred passage from the stair landing on their first visit. A longer path through the burial vaults reaches a lever on the far side. Once discovered and opened, the passage connects the landing to the lower stairs in every later instance. The player never has to find that lever again. An ordinary unlocked door elsewhere can reset with its floor.

Test a fresh character, one with only that shortcut and one with a later waypoint. A new layout must let the first earn the passage, the second use it immediately and the third arrive safely beyond the cleared section. Check the return route as well.

## Resets and farming

Revisiting an instance preserves kills, wounds, opened chests, broken objects and abandoned loot. Monsters and chests do not refresh on a timer or because the player returned to town. A new instance can roll fresh layouts, monsters, modifiers and loot. Retire the old dungeon's dropped items and containers with it. Leave Ashwick and permanent progress intact.

Farming is allowed. A repeated boss kill can roll its loot table again. Completed quests and one-time rewards stay completed. **Proposed control.** Let the player deliberately start a new instance in Ashwick, with a warning that anything left underground will be lost.

## Death and the grave

On death underground the player drops **all backpack contents and carried gold**. The dungeon closes and the dropped belongings are lost permanently. **There is no corpse recovery.** The player keeps all experience, equipped gear and everything deposited in personal storage.

Back in Ashwick, the player lies in a freshly dug grave and crawls out. The next descent uses a fresh instance with all permanent routes intact. If the [church bell](#quest-todo) was lost before delivery, the player can earn it again.

## Boss encounters

The player must defeat the boss to pass its floor for the first time. A defeated boss stays dead in the same instance.

**A successful portal escape restores the undefeated boss to full health.** The player earns no victory, waypoint or access beyond that encounter. An interrupted or failed cast leaves the fight in progress. Saving and resuming mid-fight preserves the boss's remaining health.

**Proposed repeat rule.** In a new instance, anyone approaching the gate on foot fights the boss again. An already unlocked waypoint beyond it lets the player skip the earlier floors.

## What changes with depth

The dungeon has a near-endless succession of floors. Each step down brings darker surroundings, higher-level monsters and higher-level loot. Maintaining sanity gets harder as the player descends.

- Each floor has its own [Unique monster](monsters.md#individual-encounters).
- A Boss appears every few floors. The exact interval is still open.
- The theme of the surroundings evolves with depth. A player should be able to recognize that they have gone deeper from the place itself, even without seeing a floor number.

For example, the light of a torch reveals a chest across a chamber. The player can keep the torch burning while they cross, switch to a longer-lasting lantern with less reach, or leave the chest and save their supplies for the next floor.

[Area level](item-generation.md#area-source-and-item-levels) drives the levels of monsters, chests and other loot sources. A deeper floor can yield stronger equipment without guaranteeing a magical drop. The player's level never scales the area up or down. Returning to the first floor at level 50 should feel easy.

Floor number and area level can differ. A sealed chamber on floor 8 might be area level 12. Give the player a chance to recognize the danger before entering. The chamber's monsters and chest draw their levels from that area. Players who survive the detour can earn its rewards early.

## Madness and fear

**Madness builds with time in unprotected darkness.** Use a 0–100 scale for initial tuning. The more madness the player accumulates, the more damage they take. Restoring sanity reduces accumulated madness. Distant whispers can warn the player as madness rises. Keep the danger readable with the sound off.

Deeper darkness increases exposure. [Willpower](attributes.md#primary-attributes) slows the buildup and must remain useful at depth. Test how much time a character gains to reach the next light on both early and deep floors. **Fear** is a temporary [passive](combat.md#passives-and-effects) that accelerates buildup. An enemy or event can inflict fear. It needs no separate resource bar.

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

**Preferred approach to carried light.** Use one consumable from inventory to start a timed light. A first test could give a torch 15 minutes of light and a lantern a longer duration with less reach. This keeps both hands available. Exact durations, switching lights and overlapping sources remain open.

### Simulation and presentation

Use the player's location, the floor's darkness and the state of nearby and carried light sources to determine protection. A fixture's [lit state](interactions.md#chairs-beds-candles-and-fireplaces) matters. Camera angle, flame flicker, graphics settings and the number of lights the renderer can draw must leave gameplay unchanged.

Advance exposure, fear, recovery and burn time on the [gameplay clock](settings-and-debug.md#player-controls-and-pause). Settings and Maps pause these timers. Searching a chest or sorting inventory leaves them running.

## Saving a descent

Give each floor a stable identity within its dungeon instance. A dungeon floor can contain several [walkable surfaces](world.md#height-and-connectivity). A bridge and the path under it can belong to the same dungeon floor. Keep the generated layout or enough versioned information to reconstruct it exactly. A new instance must never inherit an old floor's local changes solely because both floors have the same number.

[Save and Exit](world-plan.md#save-and-exit) must restore the same floor, position, way out, madness, remaining fear duration and remaining burn time alongside inventory and world changes. Keep changed fixtures, defeated monsters and collected loot tied to the floor where they changed. Unloading a floor releases its scenes without resetting progress.

Each character has **one active save timeline** with automatic recovery backups. Plan autosaves on floor entry, waypoint activation, Unique or Boss defeat, quest completion, death, return to Ashwick and dungeon regeneration, plus periodic saves. Offline time consumes no fuel and grants no recovery. The [current build](settings-and-debug.md#save-and-exit) still uses manual Save and Exit.

Record a successful portal trip, the spent scroll and any boss health reset together. Record death, inventory loss, dungeon closure and the return to the grave together. Resuming must neither reopen a closed run nor charge the player twice. Keep the grave's arrival state separate from animation playback so a restart can never leave the player trapped.

**Check the result.** Save partway through a torch's burn while afraid. Resume on the same floor. The torch and fear should have the same time left, with no free recovery or extra exposure. Compare the same walk in darkness with shadows on and off. Madness and damage taken from the same hit should match.

## Quest TODO

- [ ] **The missing church bell.** Ashwick's church starts without its bell. Defeat a dungeon boss to recover it and bring it back to the church. Choose the boss and floor later. Keep the bell separate from random drops.

If the bell is lost before delivery, defeating that boss in the next instance grants a replacement **only while the quest is unfinished and no copy exists**. Check the character, personal storage and the whole remaining world, including unloaded areas. A bell lost in a closed dungeon is gone. Save and restore the bell's location and quest progress together. Restoring the bell and granting the quest reward can happen only once.

The following are ideas to explore later. Any changes earned in Ashwick should survive dungeon regeneration. Account for the fact that [every NPC is killable](entities.md#npcs-and-relationships).

- [ ] Rescue an imprisoned merchant who can set up shop in Ashwick.
- [ ] Recover the blacksmith's tools to expand the equipment for sale.
- [ ] Restore a desecrated shrine to unlock [paid redistribution](attributes.md#allocation-and-redistribution).
- [ ] Recover an ancient manuscript to learn an ability.
- [ ] Rescue an alchemist who can supply additional consumables.
- [ ] Clear the source of the corruption so the village well can be used again.

## Design TODO

- [ ] Choose the boss interval, waypoint locations and repeat boss rules. Plan for [individual encounters](monsters.md#individual-encounters) at great depth later.
- [ ] Decide whether to increase layout complexity with depth. Test permanent routes across generated layouts, including the cost of restocking.
- [ ] Set the price and availability of one-way scrolls. Confirm how a player requests a fresh dungeon in Ashwick.
- [ ] Check the first trip after losing all supplies. Decide how other required quest items can be earned again if lost.
- [ ] Set light ranges, burn times and recovery rates. Define how overlapping light sources interact.
- [ ] Tune darkness by depth, the effects of Willpower and fear, and the extra damage taken as madness rises.
- [ ] Explore an optional Hardcore mode with permanent character death in a later update.
