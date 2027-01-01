# Architecture review across Sections 1–14

[Roadmap](index.md) · [Design overview](../docs/README.md) · [Changes to built systems](index.md#changes-to-built-systems)

**Equipment is playable.** [29.9](029-combat/step-9.md) can now connect active weapons to ordinary attacks. [24.1](024-consumables/step-1.md) starts the supply work for an expedition. The five entity categories, shared combat rules and one active dungeon per character fit together. The main risks remain record lifetimes, ownership and outcomes that can still happen after an actor dies or leaves a floor.

**Design review complete.** The decisions below are agreed across all 14 sections. The [roadmap](index.md) tracks implementation and verification separately.

## Findings by priority

### High · Generated floors need concrete identities

[MapCatalog](../game/world/map_catalog.gd) validates one parent stair per registered floor. [MapInstance](../game/world/map_instance.gd) checks a run floor against its registered layout. [WorldChanges](../game/world/world_changes.gd) keys changes by map and instance and resolves saved layouts by map ID. That works for the two fixed church floors. Using the same map ID for two copies of a template in one run would address the same changes. A new arbitrary ID alone would fail the catalog lookup on restart.

**Before [27.2](027-floor-generation/step-2.md)**, distinguish a reusable room or floor template from a reached floor. Let the active run resolve its concrete floors and their stair links from saved data. A unique map ID within the run can represent the floor. Keep the existing authored surface and cellar path. Key placements by that concrete scope. Resolve permanent shortcuts and waypoints against logical endpoints in each new layout.

**Proof.** Two floors share a template, local IDs and coordinates. Leave a wound on one and an empty chest on the other. Save in Ashwick, restart and visit in reverse order. Then replace the run. Only permanent routes should carry over from those floors. Measure the cost of restoring many changed floors in [36.2](036-expedition/step-2.md) before choosing a storage optimization.

### High · A committed attack can outlive its source

[WorldManager._commit_hits](../game/world/world_manager.gd) currently requires a living source and living targets on the active map. It advances the combat origin for each accepted batch. This protects immediate attacks. Reusing the entry point unchanged would reject a Volatile monster’s death explosion. Starting a fresh origin for each delayed reaction would also lose the history that prevents loops.

**In [29.4](029-combat/step-4.md)**, check the actor when starting an action. Preserve the committed cause, release values, scope, credit and root origin through delays and death. Give each delivery its own identity and check its recipient at impact. Resolve queued reactions after the batch in stable order. Preserve the [effect chain rules](../docs/combat.md#preventing-infinite-effect-chains) across restart. Keep the actor who caused the damage distinct from the character eligible for rewards. Only the player can deal Holy damage.

**Proof.** An arrow already released survives its shooter’s death. One Volatile death triggers another, then breaks a door. Save between reactions. No repeated hit, paid cost, hostility change or kill reward. A new occupant of a reused location cannot inherit an old effect.

### High · Equipment changes must apply the final loadout once

**Implemented in [20.3](020-attributes/step-3.md) and [22.1](022-equipment/step-1.md).** [Equipment commands](../docs/architecture.md#equipment-commands) evaluate the proposed loadout before committing it. Each copy belongs to one place. Independent permanent qualifications establish which equipment can support other pieces. Temporary bonuses, self-support and unsupported cycles cannot qualify gear. Inactive pieces keep their slots.

[CharacterStats](../game/characters/character_stats.gd) derives contributions from the equipped copies. [ResourcePools](../game/characters/resource_pools.gd) clamps current HP and mana once to the final limits. Preserve this order on restore. Reuse the same eligibility checks for shrine previews, refunds and ability availability.

**Regression checks.** The [equipment suite](../tests/equipment_test.gd) covers swaps and eligibility. Swapping two +20 maximum HP rings at 115/120 leaves 115/120. Removing one without a replacement leaves 100/100. Restarting with mutually dependent inactive items must leave both inactive regardless of slot order.

### High · Death must use the actual location

[30.2](030-encounters/step-2.md) will enable retaliation. [32.1](032-death/step-1.md) must handle final death inside and outside a church run before [32.3](032-death/step-3.md) exposes village combat. Ashwick and the cottage cellar can be visited while a living dungeon still exists. A player can also get home with a damaging effect still active. A location check such as “indoors” or “has active run” would close the wrong dungeon or repeat an already completed homecoming.

On death outside the church dungeon, lose backpack contents, retain the active run and send attackers back to their positions. Keep the grave clear. Test death one tick after a successful return. Preserve the original trip ID and merchant result.

### Medium · Rules shared by multiple systems

- **Item disclosure.** [19.3](019-item-instances/step-3.md) hides item level in the [sword tooltip](../game/items/item_definition.gd) and [tests](../tests/sword_persistence_test.gd) the saved value separately. [19.4](019-item-instances/step-4.md) separates inherent and magical rolls. Preserve both rules in [scroll identification](024-consumables/step-2.md) and [generated loot](031-loot/step-1.md).
- **Attribute consumers.** [20.3](020-attributes/step-3.md) applies Dexterity once to accuracy, evasion and critical chance for supplied hits and practice attacks. Strength remains a requirement only. [29.5](029-combat/step-5.md) will use Vitality for physical resilience, [29.6](029-combat/step-6.md) will use Vitality and Intelligence for regeneration, and [28.1](028-light-and-madness/step-1.md) will use Willpower for madness. Keep coefficients tunable.
- **Merchant death.** The expedition test previously depended on purchasing a gamble but could run before real merchant death. [36.4](036-expedition/step-4.md) now requires [35.5](035-trade/step-5.md). Test the same stock whether the merchant ever opened a shop window or died unseen.

## State and recovery

Keep the [current checkpoint boundary](../docs/world-plan.md#save-and-exit). Follow the lifetime of the record when deciding where a new field belongs.

| Lifetime | Authoritative records | What must never recreate them |
| --- | --- | --- |
| Shared access | Endless unlocked by a committed final campaign victory | Changing characters, loading an older save or replaying the ending |
| Character | Campaign completion, personal best, progression, stash, named villagers, quests, offers, buyback, permanent route IDs | Replacing a dungeon or switching to a different character |
| Carried by the player | Actual worn and carried copies, current pools, light, exposure, timed effects and actions | Equipping a model, redrawing a panel or entering a new scene |
| Dungeon instance | Mode, attempt depth, reached layouts, links and visited floors | Walking home, taking a waypoint, a save or a different trip in that instance |
| Concrete floor | Local actors, doors, remaining stock, pending drops, projectiles and effects | Reusing a room template, streaming a view or returning upstairs |
| Trip | New-floor eligibility and the one committed return consumed by merchants | Stairs within the dungeon, the grave animation or loading a checkpoint |

**Cross-system test.** A merchant is a required quest giver and owns a sold item. Kill them while a buyback is pending. Commit the winning transaction, invalidate stale actions and apply the final NPC outcome once. Check XP credit, quest failure, finite stock, pending ground placement and the owned copy together. Interrupt the save and resume twice. The recovered checkpoint must represent either the complete earlier state or the complete later state. Test this through [37.4](037-quests/step-4.md) using the existing generic quest.

## Decisions before integration

These decisions are agreed. Use the linked implementation steps to verify them.

| Decision and deadline | Agreed behavior | Why it matters |
| --- | --- | --- |
| [Equipment swaps](022-equipment/step-1.md) | Preserve current HP and mana. Clamp once to the final limits after a direct replacement. | Equivalent gear cannot cost HP and a higher limit cannot heal the player. |
| [Merchant refresh](035-trade/step-3.md) | Players may seek new offers by making qualifying trips in successive fresh runs. | The first visit is measured per instance, independently of personal depth records. |
| Ashwick and cottage cellar death before 32.3 | Use the grave, lose carried gold and backpack contents, retain equipment, XP and stash. Preserve any active church run. Keep the grave and exit clear. Attackers return to their positions and stay hostile. | Keeps the agreed underground loss meaningful and avoids a second return or a dungeon reset in town. |
| Inactive floors and shots before 29.4 | Freeze departed floors including wounds, regeneration, projectiles and timers. Let a released shot survive its shooter on a live floor. Player effects travel and tick during active play. Removing a view on the active floor changes nothing. Pause and offline time advance nothing. | Returning upstairs finds the same floor. Reload cannot clear poison or simulate hours of healing. |
| Scroll of Escape before 26.4 and 30.3 | A successful cast spends one scroll, secures carried loot and closes the run. Retire the entire old encounter. The next boss starts at full HP in the opening phase. | No old damage crosses runs. A failed cast preserves scroll and run. Walking home or using a waypoint keeps the encounter. |
| Mutual death before 32.3 | Resolve committed hits and death prevention first. Damage interrupts the portal. Keep a confirmed victory, XP and permanent routes once, then apply final player loss and close the run. Do not let a level gain revive a finally dead player. | No free escape, duplicate route or saved zero-HP traveller. Uncollected drops vanish with the run. Recheck quest replacement separately. |
| Buildup before 29.5 | Credit actual health lost proportionally to final components on mixed overkill. For 30 Fire + 10 Cold against 8 HP, credit 6 and 2. Keep unspent damage in points when maximum HP changes. Give eligible player and NPC targets explicit thresholds. Require explicit eligibility on objects. | Constrains overkill and preserves the after-mitigation rule. Validate authored thresholds against extreme hits and test phase changes. |
| Bag retention before 23.3 | Retain equipped bags and capacity. Empty every carried slot. | Capacity is unchanged on return. |
| Fresh runs and repeated bosses | Dungeon death and escape close the run. Repeat gate fights on foot. Earned campaign waypoints can bypass earlier fights. | Preserve campaign shortcuts separately from Endless. |
| [Campaign ending](036-expedition/step-5.md) | Only final-boss victory grants the ending and shared Endless access. A mutual final kill counts. | Losing a campaign attempt before victory permits another try with permanent progress. |
| [Endless](036-expedition/step-6.md) | New attempts start on Endless floor 1. Resuming keeps the current attempt. Track each character’s best separately. | Escalating danger eventually defeats a sustained push. Player power has limits. |

## Coverage across all 14 sections

Use this as a check when a new feature crosses two sections. Each row gives the boundary to preserve and a concrete way to break it in testing.

| Section | Ownership and integration check |
| --- | --- |
| 1 · [Entities](../docs/entities.md) | A category describes the entity. Enable each capability separately. Two identical chests can have different defenses. Scenery can block movement without becoming an attack target. |
| 2 · [Examine](../docs/interactions.md) | Recheck range and the actual target at execution. A full backpack leaves a discovery available. A revealed lever stays revealed without repeating a reward. |
| 3 · [Lifecycle and destruction](../docs/entities.md#health-and-lifecycle) | Distinguish zero HP, prevented death and final death. Destroy an opened chest with a deposit. Risk each remaining stack once and leave removed items alone. |
| 4 · [Damage types](../docs/combat.md#damage-types) | Keep one Physical type. Smited affects subsequent player Physical hits only. Compare a player and an NPC hitting the same target. True stays fixed in a mixed critical hit. |
| 5 · [Defenses](../docs/combat.md#immunities) | Separate the 30-point per-item elemental limit, ordinary 75% cap, 90% damage exception and 90% condition check. Penetration affects damage. Eligibility such as whether a skeleton can bleed is independent. |
| 6 · [Passives](../docs/combat.md#passives-and-effects) | Track owner, source copy, lifetime and reaction ancestry separately. Remove one of two identical rings, leave the other active and let an object react once. |
| 7 · [Classification](../docs/entities.md#identity-and-classification) | Family informs targeting and defenses. A variant supplies attacks. Rank, level, hostility and services vary independently. Visual equipment or a wooden model supplies no gameplay stats. |
| 8 · [Attributes](../docs/attributes.md) | Use the same totals in the panel and simulation. Separate sight, gameplay light and NPC detection. A sight bonus cannot reveal an Examine discovery or see through a wall. |
| 9 · [Monsters and items](../docs/monsters.md) | Separate level, rank, elite modifiers and individually authored encounters. An unarmed skeleton uses its own actions. Visible weapons give no inventory or drop guarantee. Section 13 supersedes base damage scaling. |
| 10 · [Dungeon](../docs/dungeon.md) | Character progress, active run, concrete floor and trip have different lifetimes. Visit two new floors, return once, revisit and return again. Expect one stock refresh and no respawns. |
| 11 · [Combat](section-11.md) | Keep actual HP removed separate from damage by type and final death. Test blocked collateral damage, deliberate provocation, interrupted portals and delayed hits through restart. |
| 12 · [Progression](sections-12-13.md) | A credited final kill grants XP once. A shrine refund may disable a weapon and its granted skill. Permanent learned ranks survive. A second character shares access to Endless only. |
| 13 · [Loot and economy](../docs/item-generation.md) | Area selects eligible bases. Source level informs hidden level and property rolls. Resolve a source once, transfer actual copies and never reroll them during identification, buyback, recovery or restart. |
| 14 · [NPCs and quests](section-14.md) | Recheck reputation or deeds and living service access at commit. A required death fails an unfinished quest once. Trace a tradable objective through buyback, hostility, merchant death, pending loot and expiry before allowing any replacement. |

## Economy and progression checks

Check these interactions in play, including the cost of supplies and the consequences of losing a merchant.

- **Stock selection.** A first visit in a fresh run can earn another selection when the player returns. A refresh pays no gold and grants no free item. Access to a desired offer may improve, but the player still pays for it. Keep the first-visit rule. A Scroll of Escape also costs a scroll and forfeits the old run.
- **Selling before murder is intended.** Sell a sword for 100 gold, kill the merchant, recover it and repeat with a second willing merchant. The player can finish with the same sword and 200 gold at the permanent cost of two shops. This is finite and allowed. Measure the effect on early purchasing power. A duplicate copy or repeated death payout is a defect.
- **Identification versus travel.** At the [reference rate](../docs/item-generation.md#example-for-testing-drop-frequency) after introductory levels, picking up every ordinary piece fills 20 empty slots in 10 minutes. Identifying all 120 pieces per hour at [sample prices](../docs/economy.md#1313-supplies-and-prices) costs 600 gold. A Scroll of Escape costs 250. Compare selective pickup, selling unidentified and identifying everything. Record net gold, useful upgrades, time spent returning, light and supplies consumed. These examples assume no bags or competing slots. They are not playtest results.
- **No shops and no handouts.** Test an empty stash, no carried supplies, no merchants and an already searched floor. Keep the church and stash reachable. Check whether a retained weapon or ability can still hurt the next mandatory enemy, whether the player can find light and identification scrolls, and what happens after every available source is exhausted. Distinguish a harsh run from an impossible route.
- **Infinite practice.** A repeatable target must not become an unlimited campaign source of healing, on-hit gains, objectives, XP or loot. Exercise it with actual recovery and progression enabled.
- **Loss of a key.** Validate the exit and mandatory route after a one-shot discovery is spent, a key is lost, a chest breaks or a villager dies. Allow an optional quest to fail permanently. A required route must not depend on that quest. Keep the bell story deferred.

## Build order and verification

The [roadmap](index.md) summarizes the milestone checklists and lists [every step with its prerequisites met](index.md#entry-points).

1. **Connect equipped weapons to combat.** [22.1](022-equipment/step-1.md) and [29.3](029-combat/step-3.md) are complete. [29.9](029-combat/step-9.md) can now use active weapon damage, timing and eligible bonuses in ordinary attacks. Keep Grave Watch and graveyard practice isolated. Test swapping and restarting mid-swing.
2. **Prove the return cost early.** For [28.3](028-light-and-madness/step-3.md), start [24.1](024-consumables/step-1.md) → 24.3 → 26.4, [27.1](027-floor-generation/step-1.md) → 27.2 → 27.3 and [28.1](028-light-and-madness/step-1.md). Combine 28.1 and 24.3 in 28.2. Compare walking with a one-way scroll on the same seed. This tests navigation, exposure and fuel before final prices or monster balance.
3. **Start independent work as needed.** [18.4](018-discoveries/step-4.md), [23.2](023-personal-stash/step-2.md), [25.1](025-villagers/step-1.md), [31.1](031-loot/step-1.md) and [33.1](033-progression/step-1.md) cover chest state, expanded storage saves, villager identity, equipment rolls and character isolation. Coordinate changes to the common checkpoint reader. Test same-build recovery. Migration of older development saves is unnecessary.
4. **Combine gradually.** [32.3](032-death/step-3.md) proves a fight, escape and death with fixed rewards. [31.5](031-loot/step-5.md) checks actual loot rates separately. [36.4](036-expedition/step-4.md) adds trade and progression. [36.5](036-expedition/step-5.md) proves the ending and [36.6](036-expedition/step-6.md) tests Endless. [37.4](037-quests/step-4.md) verifies social consequences. At irreversible outcomes compare continuous play, restart and interrupted writes. Verify identity, quantities, clocks, next random draws and one-time rewards.

**Verification at the Plan 22 merge (`9b4106f`).** The Godot headless run passed 61 suites and 5,187 checks, including `sword_persistence`, `equipment` and `equipment_view`. The remaining integration checks belong to their respective steps.

## Playable V1 and release scope

The first playable combat expedition is [32.3](032-death/step-3.md). The full systems test is [37.4](037-quests/step-4.md). V1 includes a finite campaign with an ending and a separate [Endless challenge](../docs/dungeon.md#campaign-and-endless).

Before calling V1 complete, require a fresh character to prepare in Ashwick, enter via the church, make resource choices, fight, find and identify an upgrade, return and trade, change a build, fail or finish an objective, defeat a gate boss, die, crawl out and re-enter with the correct permanent progress. Repeat with a second character and a cold restart. On a separate run with no surviving merchants, verify continued campaign access through retained skills, stored supplies and dungeon finds. Use normal controls on desktop and touch. Keep practice, preview and debug travel from bypassing the campaign.

**Campaign.** Require a route to the final boss even after every merchant is dead. An attempt can fail. The player can try again with permanent progress. Check the final victory, the ending and recovery of the shared unlock before selecting another character. Leave the starting kit, campaign length, final encounter design and ending presentation open.

**Endless.** Compare early, late and extreme attempts by a capped character. Record the depth reached, time in darkness, light used, build and actual cause of defeat. Difficulty can exceed the strongest build. Missing content, broken gates, arithmetic failures and invalid reward tables are defects. Defeat by an overwhelming encounter is intended. Verify personal records after death, escape, restart and switching characters. Measure deep-save cost and performance on target devices.
