# Section 14 · NPC relationships, trading and quests

**Agreed V1 rules.** See [entities](entities.md#npcs-and-relationships), [the economy](economy.md#1314-merchants), [learning abilities](progression.md#125-learning-abilities) and the [implementation handoff](../plan/section-14.md). The named quests and example prices remain design material for later.

## 14.1 Relationships and services

Each character has a separate relationship with each NPC. An ally, a neutral villager and an enemy use the same underlying NPC rules. Anyone can have a trade, lesson or quest capability. Decide whether to offer each action when choosing it and again when it resolves.

| Relationship | Behavior |
| --- | --- |
| Ally | Friendly. May offer help, trading, a quest or a lesson. |
| Neutral | Goes about ordinary activities until provoked. An eligible service can already be available. |
| Enemy | Uses hostile detection and attack behavior. Ordinary social actions close. |

Keep a **hidden reputation score per NPC**. Communicate trust through dialogue and available actions. Never display the score, thresholds, numerical changes or a progress bar revealing the exact value.

A reward can unlock through reputation **or** a specific condition. Author either route independently. If both are offered as alternatives, satisfying either is sufficient. These examples illustrate eligibility.

| Rule | Example |
| --- | --- |
| Reputation | A smith who trusts the character offers a lesson. |
| Condition | The smith teaches a technique to whoever returned a lost tool, regardless of score. A high score alone cannot replace this deed. |
| Either | A lesson becomes available through trust or proof of service. Qualifying both ways still grants one lesson. |

Apply a reputation change once for a committed deed. Reopening dialogue cannot repeat it. Check life, hostility, reach and unclaimed rewards separately. A high score or a past deed never overrides death or permanent hostility. Keep score tuning, dialogue and individual rewards in authored content.

## 14.2 Provocation and hostility

Select **Attack** from the interaction menu, then select the non-hostile villager. Their normal list offers social actions and Examine, without Attack. Selecting a hostile NPC starts the ordinary repeated attack. Cancelling targeting or approach has no consequence.

A committed deliberate attack provokes the victim. Any player-caused damage, even an accidental projectile or area hit, makes a surviving victim hostile immediately. There is no warning or apology stage. An accidental miss or fully mitigated collateral hit that removes no HP provokes nobody. Attribute damage to its real source. A monster hitting a shopkeeper does not implicate the player.

Each affected NPC reacts independently. An untouched witness does nothing in V1. A burning effect cannot repeat a hostility transition. Close services immediately. Hostility persists across unloading, dungeon returns, the player's death, a fresh dungeon and restart. Revisit witnesses later.

## 14.3 Permanent death

Named villagers stay dead for that character. Resolve death once, close services, invalidate pending actions, apply [quest failure](#149-death-of-a-quest-npc) and preserve any drops. No replacement NPC appears when the dungeon changes.

**A merchant drops all remaining finite merchandise, every unexpired buyback copy and a small fixed amount of basic supplies.** Transfer the actual remaining copies. Preserve their identity, rolls and identification state. Include unsold gambling offers as ordinary unidentified loot where applicable. Only a paid gamble grants free identification. Anything bought or bought back already belongs to its new owner. Expired buyback is gone.

The merchant's unlimited buying funds and unlimited supply listing are never physical loot. Define the finite supply bundle separately. Selling valuables, killing the trader and recovering the items is allowed. Losing the merchant is permanent. Use multiple ordinary ground bags or retain pending drops if necessary. Neither placement failure nor a restart can truncate, duplicate or reroll stock. No future refresh can restock the dead NPC.

**The campaign continues if every merchant dies.** Rely on skills, stored supplies and dungeon finds. No guaranteed emergency handout, substitute shop or forced character restart. Keep the church entrance and personal storage usable. Reaching floor 50 without villagers is an [achievement idea](progression.md#1211-endgame-records), with exact criteria still open.

## 14.4 Talking to a moving NPC

Offer eligible actions directly. Trade opens the shop, Talk opens short topics, and Examine stays brief. A quest hand-in or lesson may appear directly when available. Selecting an action initiates an approach to the NPC's current position.

Once in reach, suspend the NPC's wandering during the interaction. The world clock keeps running. Moving away, combat against either participant, hostility or death ends access. Revalidate the chosen action before commitment. A cancelled interaction cannot spend money, consume a quest item, grant a reward or become an unintended attack.

## 14.5 Merchant inventories

Ordinary merchants buy any sellable item with unlimited funds. Specialization governs what they offer. NPCs have no personal equipment inventory. The following are the four Ashwick assortments.

| Merchant | Offered goods |
| --- | --- |
| Blacksmith | Weapons, armor and shields |
| Provisioner | Torches, lanterns, health and mana potions, identification scrolls and Scrolls of Escape |
| Scholar | Limited manuscripts, magical equipment and scrolls |
| Rarities dealer | Limited gambling offers |

Ordinary potions, torches, lanterns, identification scrolls and Scrolls of Escape are unlimited for gold. Equipment, including ordinary gear, magical and rarely excellent Rare items, manuscripts and gambling offers are limited. Offer stronger, more expensive tiers as the character progresses. The provisioner covers potions. There is no separate alchemist in V1.

### When stock changes

Generate opening stock once. **Refresh limited offers on return to Ashwick only if the character entered at least one previously unvisited floor in this dungeon instance during the trip.** Use actual visits, independent of character records or the highest depth ever reached. Generation or preview alone cannot count.

| Trip | Effect upon return |
| --- | --- |
| Enter floor 1 for the first time and walk home | One refresh |
| Revisit floor 1, walk upstairs and enter it again | No refresh |
| Discover floors 2 and 3, then use a Scroll of Escape | One refresh for the whole trip. Close the run. |
| Escape by scroll after revisits only | Close the run. No refresh or buyback expiry. |
| Die on a trip through visited floors only | No refresh |
| Die after visiting a new floor | One refresh before retiring the run. Grave arrival adds none. |
| Die in Ashwick or the cottage cellar | No return, refresh or buyback expiry. Preserve the dungeon. |
| Enter a new run after closure | No immediate refresh. A first visit qualifies the next return. |

A successful waypoint return uses the same rule. Capture first visits before retiring the run on escape or dungeon death. Consume the pending eligibility once when returning. Keep the visited floors for the rest of the instance. Save visit history, pending eligibility, stock and buyback with the character. Failed travel, a cancelled cast, opening the shop, leveling up, a floor change underground and a reload never reroll stock. An unlocked route does not count as a visit until arrival.

## 14.6 Buyback and gambling

**Buyback lasts until that merchant's next actual stock refresh.** Closing the window, saving, or returning without discovering a floor preserves it. Put the exact sold copy in that merchant's inventory at the amount the player received. Preserve identification state. If the merchant dies before refresh, [drop the copy](#143-permanent-death).

**Unpaid gambles look like basic items.** Use the base icon, ordinary styling, name, category, short description and a price independent of hidden rolls. Do not leak rarity through color, ordering, comparison, tooltip or accessible text. Ordinary unidentified finds still display their rarity. Resolve an offer when stocking it. Pay to receive that exact copy already identified without a scroll. If payment or delivery fails, preserve the same unrevealed offer and all balances.

## 14.7 Quest discovery and journal

An NPC, letter, item, examined object, location, kill or world event can introduce a quest. Ask for explicit acceptance when the character makes a commitment. Record a found clue without waiting for formal permission to explore.

Keep active, completed and failed journal entries. Show the known objective, discovered clues, relevant people and places, and known reward. Keep unknown quests hidden. Favor written clues over automatic routes, exact map pins or a checklist of undiscovered secrets. No Perception gate, discovery XP or active quest limit.

## 14.8 Objectives and early completion

| Objective | Evidence |
| --- | --- |
| Talk or learn | A completed dialogue choice or lesson |
| Find or examine | A recorded discovery |
| Collect | Possession of a qualifying item |
| Reach or operate | A visit or committed interaction |
| Defeat | A credited final outcome |
| Deliver | The actual item transferred once |
| Restore or rescue | A lasting change in the world |

Honor prior discoveries, named victories and lasting world changes when applicable. Ordinary kill counts begin at acceptance unless explicitly authored otherwise. An early victory cannot substitute for delivering a physical item. Count only committed outcomes, never loading, opening a panel or repeating a death notification.

## 14.9 Death of a quest NPC

Death of a required quest NPC causes permanent failure. Before the offer, the quest becomes permanently unavailable. If it was known and unfinished, record failure and explain why in the journal. Keep unknown quests hidden. Death during a hand-in cancels any uncommitted transaction. Already completed quests and earned rewards remain complete. No replacement giver, alternate hand-in or reset on a new descent.

Record which NPCs a quest requires. An unrelated witness dying has no effect. Keep mandatory dungeon traversal independent of killable villagers. A permanently failed quest cannot pay or generate replacement story items.

## 14.10 Quest items and loss

Physical quest objects use normal backpack space. Allow drops and deposits. Require a carried copy for hand-in. Dedicated story objects are unsellable by default. Ordinary equipment used for an objective can remain tradable. A stored item can be mentioned in the journal. Items in an opened chest, including deposits, risk destruction under the [ordinary chest rules](interactions.md#breaking-doors-and-chests).

A replacement requires an eligible unfinished quest, a later eligible source in a fresh instance and no accessible copy. Check every owner, including the character, stash, live world, unloaded areas, recoverable pending drops and eligible trade records. A stored or retrievable copy remains accessible even while its scene is unloaded. A retired dungeon, destroyed copy or expired offer cannot supply it. If access becomes permanently impossible, prevent the prior copy from resurfacing before issuing a replacement. Scroll escape retires dungeon copies. Carried and stored copies still block replacement. The escape itself grants no item.

## 14.11 Rewards and lasting consequences

Quests award no XP. A credited kill can still earn ordinary kill XP. Reward choices include gold, equipment, ability learning, a permanent passive, expanded storage, a merchant service, new stock and lasting changes to Ashwick.

A lesson and a manuscript can teach the same ability. A direct lesson applies immediately. A manuscript is a physical item the player can read later, store, sell or lose. Giving the book alone teaches nothing. Reading applies the [normal rank rules](progression.md#126-ability-ranks) once. A reward never silently grants both.

Commit delivery, completion, reward and world changes together. If a mandatory item reward cannot fit, keep the objective pending and the player's item intact. Use one-time authored quests initially. Repeatable quests remain an open idea without a current example.

## 14.12 Quest design deferred

Use a generic test quest for the first implementation. Verify an early discovery, permanent loss of a required NPC, a carried hand-in, a full backpack and a one-time reward. [The Missing Bell](dungeon.md#quest-todo) remains a separate quest idea for later. Leave its required NPCs, objectives, failure conditions, boss, floor and rewards undecided.
