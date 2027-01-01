# The dungeon beneath Ashwick

**V1 design.** Ashwick is the only surface settlement. The player prepares in the village and enters the dungeon through the church. Manage light, sanity, supplies and loot to defeat the final boss. In Endless, compete for the greatest depth reached.

**Playable now.** The [church hatch](ashwick.md#church-hatch) leads to two fixed floors, the archive and the burial vault. [Follow the stairs](world.md#descend-through-the-church) in either direction. A trip back to town or [Save and Exit](settings-and-debug.md#save-and-exit) preserves the same run, including the archive door, both chests and loose items. The [storage cellar](ashwick.md#storage-cellar) in the western cottage stays separate.

**Available in tests.** [Replacing a run](world-plan.md#checking-run-replacement) in Ashwick restores both fixed floors to their starting state. Anything left in a dungeon chest or on the floor is lost. Items carried home, the personal stash, village discoveries and earned route IDs survive. Only the test supplies shortcut and waypoint unlocks. There is no reset button or death sequence in play.

The sections below describe the wider V1 design. Floor generation, replacing a run after death and waypoints are still planned.

## Campaign and Endless

**Campaign.** The first descent has a finite destination. Defeating the final boss earns the ending and unlocks Endless for every existing and future character. Dungeon death or scroll escape before that victory closes the attempt. Retry the campaign with permanent progress intact. Reaching the final room, skipping an earlier boss or starting a new instance cannot unlock Endless. A confirmed final-boss kill still counts if the player also dies. Preserve the ending and unlock through the grave return without replaying rewards.

**Endless.** The goal is the deepest floor reached before defeat. Difficulty keeps increasing while character growth is bounded. An attempt that keeps pushing is meant to end in defeat eventually. There is no expectation that every depth will be beatable. A Scroll of Escape can end an attempt early. Keep the [best depth separately for each character](progression.md#1211-endgame-records).

Every new Endless attempt starts on **Endless floor 1**. A stair or waypoint trip to Ashwick preserves the same attempt. Save and Exit resumes it at the saved position. A closed attempt cannot supply a starting skip to the next one. Campaign routes remain permanent and separate. Unlocking the mode never silently replaces another character’s active dungeon.

## One active dungeon

A **dungeon instance** is one generated version of the entire dungeon for one character. It belongs to one mode, Campaign or Endless. A **floor** is one depth within it. A **trip** starts when the player enters the church dungeon from Ashwick and ends when they return. One instance can last many trips, play sessions and visits to the same floor.

Walk back through the church or use an unlocked waypoint to put valuables in [personal storage](items-and-loot.md#personal-storage), trade and replenish supplies before resuming the same dungeon. Saving, quitting and unloading a scene also preserve the instance. A successful [Scroll of Escape](#getting-back-to-ashwick) or [death in the church dungeon](#death-and-the-grave) closes it.

| What the player earned or changed | Where it belongs |
| --- | --- |
| Access to Endless after a final campaign victory | Shared across all characters |
| Quest progress, changes to Ashwick, stored belongings, campaign routes and personal best depth | The character's world, across dungeon instances |
| Mode, generated layout, explored rooms, ordinary door and puzzle states, monsters, chest contents and ground loot | The current instance and floor |
| Carried loot, gold, supplies, active light and madness | The player, including the risk of [death](#death-and-the-grave) |

Keep the character, run, concrete floor, reusable template, local placement and individual item identities distinct. Two floors may reuse a room, coordinates and chest ID. Each chest belongs to its own floor in that run. An item taken from it keeps its identity wherever it goes.

**Inactive floors freeze.** Leaving a floor suspends its actors, regeneration, effects, projectiles and timers until return. No elapsed time is applied on re-entry. The player’s effects travel with them and keep ticking during active play, subject to their own expiry rules. Unloading a region view on the active floor changes no simulation rules.

## Generating a floor

Design rooms, corridors, encounters, landmarks and architectural pieces by hand. Assemble them procedurally for each instance. A generated floor uses the same [tiles, footprints, connections and gates](world.md#authoring-and-future-generation) as an authored map. Floor layouts can change between instances. Increasing layout complexity with depth is optional.

Check the actual walkable layout with the gates and interactions in place.

- Provide a route between the entrance and exit with all required objectives achievable. A key must be reachable before the lock that requires it.
- Keep required routes physically traversable for every build. Difficulty may defeat a character in combat. Leave enough room to fight, turn and retreat in ordinary corridors. Prevent permanent traps.
- Make exploration worthwhile without requiring a sweep of every room. Keep secrets optional, with no Perception check.
- Check the route in both directions, including after a missed turn, an opened shortcut and a return from a detour.
- Honor [earned campaign routes](#permanent-shortcuts-and-waypoints) in the campaign and enforce required boss gates on foot. Keep new Endless starts independent. Reject a layout that cannot satisfy both.

## Getting back to Ashwick

Travel between connected floors works in both directions. **When the player climbs back up from floor 5, floor 4 is exactly as they left it.** The player can walk back to the church or reach an unlocked waypoint. The [Maps menu](world.md#choose-a-map) used for development would bypass the cost of retreat if offered as free travel during a descent.

| How the trip ends | Active dungeon | Backpack and carried gold |
| --- | --- | --- |
| Walk out through the church or take a waypoint | Preserve it, including any items left behind | Keep everything |
| Use a Scroll of Escape | Close it. Next descent starts a fresh instance | Keep everything except the spent scroll |
| Die in the church dungeon | Close it. Next descent starts a fresh instance | Lose all contents |

**Scroll of Escape.** An expensive single-use scroll takes the player to Ashwick one way. Show that it will end the run and forfeit anything left underground. The three-second cast is available even in a boss fight. Movement, damage or stun cancels it and resets progress. Spend one scroll and close the instance only on successful travel. A failed transfer preserves both. There is no return portal.

Suppose the player unlocked a waypoint after floor 5 and finds a valuable item on floor 8. Walking back to the waypoint costs time and light but leaves the explored route intact. Escaping by scroll secures the find immediately after casting. The waypoint stays unlocked, but the next trip from it leads into a fresh dungeon.

**Balance check.** Compare a trip that pushes on with one that returns after every chest. Measure scroll cost relative to typical sale proceeds, light spent and time retracing cleared ground. Restocking should require a decision even after a character can afford scrolls comfortably. If the main cost is a long walk through empty rooms, shorten the route. If a single ordinary chest routinely pays for the scroll and a full resupply, revisit prices.

## Permanent shortcuts and waypoints

**Every discovered campaign shortcut is permanent.** Shortcuts can save a detour within a floor or bypass earlier floors entirely. A waypoint is a rare place from which the player can travel to and from Ashwick. Defeating a boss can unlock a waypoint in special circumstances. Consecrated altars restore sanity. Waypoint appearance and interaction will be designed separately.

Give each shortcut a lasting identity and two recognizable destinations. The generator must provide that connection in every applicable layout. A gate's coordinates, the surrounding corridors and the position of its lever can change. Remember which route the player earned independently of the gate in the old scene.

For example, the player can see a barred passage from the stair landing on their first visit. A longer path through the burial vaults reaches a lever on the far side. Once discovered and opened, the passage connects the landing to the lower stairs in every later instance. The player never has to find that lever again. An ordinary unlocked door elsewhere can reset with its floor.

Test a fresh character, one with only that shortcut and one with a later waypoint. A new layout must let the first earn the passage, the second use it immediately and the third arrive safely beyond the cleared section. Check the return route as well.

## Resets and farming

Revisiting an instance preserves kills, wounds, opened chests, broken objects and abandoned loot. Monsters and chests do not refresh on a timer or because the player walked home or took a waypoint. A new instance can roll fresh layouts, monsters, modifiers and loot. Retire the old dungeon's dropped items and containers with it. Leave Ashwick and permanent progress intact.

Farming is allowed. A repeated boss kill can roll its loot table again. Completed quests and one-time rewards stay completed. A successful scroll escape or dungeon death ends the old instance. Enter a fresh campaign run through the church or a previously earned campaign waypoint. A new Endless attempt always begins at its first floor. The existing replacement command is for testing.

A return to Ashwick refreshes [limited merchant stock](npcs-and-quests.md#when-stock-changes) only after visiting a floor for the first time in this instance. One trip can earn at most one refresh, including on death. Evaluate the trip before retiring the instance. Death outside the dungeon never counts as a return. A [lost quest item](npcs-and-quests.md#1410-quest-items-and-loss) can be replaced only on a later eligible victory in a fresh instance, with no accessible copy and the quest still available. Closing the run never grants a replacement by itself.

## Death and the grave

**Every final player death** permanently loses all backpack contents, including carried gold, items in extra bag slots and quick-slot supplies. There is no corpse recovery. Keep equipped items, equipped bags and their capacity, XP, [character progression](progression.md#1212-character-creation-and-saves) and personal storage. An unread manuscript in the backpack is lost. A learned ability and its ranks survive.

- **Inside the church dungeon**, retire the run and process one return to Ashwick. Preserve permanent routes.
- **Everywhere else**, including Ashwick and the cottage cellar, leave the world and any active church dungeon intact. No merchant refresh, buyback expiry or additional trip home. Surviving attackers stop pursuing and return to their positions with their existing wounds and hostility.

The player lies in a freshly dug grave in Ashwick and crawls out. Keep the grave and exit clear of occupants, attackers and obstacles. Never target the new arrival with an attack directed at the previous life. Death never resurrects villagers, clears hostility or reopens failed quests.

## Boss encounters

The player must defeat the boss to pass its floor for the first time. A defeated boss stays dead in the same instance.

**Escaping a boss by scroll closes the whole run.** Clear the old attempt’s pending attacks and damage in both directions. The next instance starts the boss at full HP in its opening phase. Escape grants no victory, waypoint or passage. Effects already applied to the player follow their own lifetimes. An interrupted or failed escape leaves the wounded boss and fight intact. Saving, taking stairs or using an available waypoint preserves that encounter.

**Simultaneous deaths.** Resolve committed hits, death prevention and phase changes before deciding final outcomes. Damage interrupts an escape even on the last tick. If both deaths are final, award the confirmed victory, XP and permanent unlocks once, then apply player loss and close the run. A level gain cannot revive the player. Uncollected drops vanish with the run. An interrupted scroll is lost with the backpack, never charged as a successful escape.

**Repeat encounters.** In a new instance, anyone approaching the gate on foot fights the boss again. An already unlocked campaign waypoint beyond it lets the player skip earlier floors. Only the final boss’s actual defeat grants the campaign ending.

## What changes with depth

The campaign grows harder down to the final boss. Deeper areas can bring stronger equipment. In Endless, threat and darkness can continue to rise after the best gear is available. Willpower still buys time. Aim for defeat through combat and dwindling resources. Leave the depth of defeat up to the player’s build and decisions.

- Each campaign floor has its own [Unique monster](monsters.md#individual-encounters).
- Bosses appear at intervals, with a final campaign encounter. Frequency, campaign length and the Endless encounter rotation remain open.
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

Light also makes the player easier for enemies to [detect](monsters.md#detection-and-pursuit). Extinguishing a torch can help the player slip past an enemy at the cost of exposure to darkness. Test the same approach in darkness and with each light source. Walls and closed doors still block sight.

### Simulation and presentation

Use the player's location, the floor's darkness and the state of nearby and carried light sources to determine protection. A fixture's [lit state](interactions.md#chairs-beds-candles-and-fireplaces) matters. Camera angle, flame flicker, graphics settings and the number of lights the renderer can draw must leave gameplay unchanged.

Advance exposure, fear, recovery and burn time on the [gameplay clock](settings-and-debug.md#player-controls-and-pause). Settings and Maps pause these timers. Searching a chest or sorting inventory leaves them running.

## Saving a descent

Give each floor a stable identity within its dungeon instance. A dungeon floor can contain several [walkable surfaces](world.md#height-and-connectivity). A bridge and the path under it can belong to the same dungeon floor. Keep the generated layout or enough versioned information to reconstruct it exactly. A new instance must never inherit an old floor's local changes solely because both floors have the same number.

[Save and Exit](world-plan.md#save-and-exit) must restore the same floor, position, way out, madness, remaining fear duration and remaining burn time alongside inventory and world changes. Keep changed fixtures, defeated monsters and collected loot tied to the floor where they changed. Unloading a floor releases its scenes without resetting progress.

Each character has **one active save timeline** with recovery backups. [Autosaves](settings-and-debug.md#autosaves) capture the arrival after each church stair crossing and run every 120 seconds of play. The [tested replacement operation](world-plan.md#checking-expedition-autosaves) also saves the new run in Ashwick. **Save and Exit** uses the same timeline.

Add triggers for waypoint activation, Unique or Boss defeat, campaign completion, quest completion, death and scroll escape as those features become playable. Offline time should consume no fuel and grant no recovery.

Save the return method, first-visit eligibility, applicable costs, run disposition and resulting player state together. Include the pending grave arrival on death. A restart cannot reopen a retired run, charge the player again or repeat a merchant refresh. Keep arrival state separate from animation playback.

**Check the result.** Save partway through a torch's burn while afraid. Resume on the same floor. The torch and fear should have the same time left, with no free recovery or extra exposure. Compare the same walk in darkness with shadows on and off. Madness and damage taken from the same hit should match.

## Quest TODO

[Section 14](npcs-and-quests.md) governs general quest rules. These individual stories remain ideas for later design.

- [ ] **The missing church bell.** The church starts without a bell. Explore recovering it from a dungeon boss as a separate quest reward. Leave the actual quest design, including the priest’s involvement, for later.

Use the [quest item rules](npcs-and-quests.md#1410-quest-items-and-loss) for future stories. Keep the original copy while it remains accessible, including when stored or in an unloaded area. A permanent failure ends eligibility.

The following are ideas to explore later. Any changes earned in Ashwick should survive dungeon regeneration. Account for the fact that [every NPC is killable](entities.md#npcs-and-relationships).

- [ ] Rescue an imprisoned merchant who can set up shop in Ashwick.
- [ ] Recover the blacksmith's tools to expand the equipment for sale.
- [ ] Restore a desecrated shrine to unlock [paid redistribution](attributes.md#allocation-and-redistribution).
- [ ] Recover an ancient manuscript to learn an ability.
- [ ] Consider an expanded potion selection for the provisioner.
- [ ] Clear the source of the corruption so the village well can be used again.

## Design TODO

- [ ] Set the campaign length, final boss and ending presentation. Decide how the player selects a mode when a run is open. Specify Endless encounter variety, escalating danger, gear ceiling and presentation of personal depth records.

- [ ] Choose the boss interval and waypoint locations. Plan the [individual encounters](monsters.md#individual-encounters) for each mode.
- [ ] Decide whether to increase layout complexity with depth. Test permanent routes across generated layouts, including the cost of restocking.
- [ ] Test [Scroll of Escape pricing](economy.md#1313-supplies-and-prices) and availability against walking back and preserving a run.
- [ ] Test [recovery after losing all supplies](economy.md#recovery-todo) after the last merchant dies. Specify replacement sources for each required quest item.
- [ ] Set light ranges, burn times and recovery rates. Define how overlapping light sources interact.
- [ ] Tune darkness by depth, the effects of Willpower and fear, and the extra damage taken as madness rises.
- [ ] Explore an optional Hardcore mode with permanent character death in a later update.
