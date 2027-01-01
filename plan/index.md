# Den of Evil · Implementation plan

**24 of 81 steps complete · 57 open.** The 21 milestones below cover plans 17–37.

- **Built (5)** · [17 Entities](017-entities/index.md), [19 Items](019-item-instances/index.md), [20 Attributes](020-attributes/index.md), [21 Health and damage](021-health-and-damage/index.md), [22 Equipment](022-equipment/index.md)
- **In progress (4)** · [18 Discoveries](018-discoveries/index.md), [23 Personal stash](023-personal-stash/index.md), [26 Dungeon lifetime](026-dungeon-lifecycle/index.md), [29 Combat](029-combat/index.md)
- **Planned (12)** · 24–25, 27–28 and 30–37

Continue with [29.9 · Equipped attacks](029-combat/step-9.md) to use weapons outside practice, or [24.1 · Consumables](024-consumables/step-1.md) to start the expedition supply work. See [all ready steps](#entry-points) and use the [translation workflow](translations.md) for new labels and messages.

See the [parallel implementation plan](orchestration.md) for the three leads’ queues, shared files and integration checks. The [architecture review across Sections 1–14](architecture-review.md), [revision checklist](#changes-to-built-systems), [combat handoff](section-11.md), [progression and loot handoff](sections-12-13.md), [NPC and quest handoff](section-14.md) and [implementation review](section-13-review.md) cover the individual systems.

This plan continues the [completed world foundation, #16](../docs/world-plan.md). See the [game overview](../docs/README.md) for design intent. The proposed sequences, sample content and test values here are implementation choices. The milestone checklists record progress.

## Entry points

| First step | Why it can start | First proof |
| --- | --- | --- |
| [18.4 · Chest state](018-discoveries/step-4.md) | 18.2, 19.2 and 26.2 supply locks, ownership and floor identity. | Unlock, save and return before the first successful Open. |
| [23.2 · Expanded storage saves](023-personal-stash/step-2.md) | 19.4, 23.1 and 26.5 supply individual copies, storage and checkpoints. | Restore items in the last added backpack and stash slots from a fresh session. |
| [24.1 · Consumables](024-consumables/step-1.md) | 19.2 and 21.1 supply inventory and resource pools. | Overlapping potion doses expire independently across travel and restart. |
| [25.1 · Villager identity](025-villagers/step-1.md) | 18.1 and 21.1 supply interactions and health. | One villager retains their identity through unloading and restart. |
| [27.1 · Authored floor pieces](027-floor-generation/step-1.md) | 26.1 supplies a dungeon identity. | Prepare the layout branch for generated encounters without waiting for combat. |
| [28.1 · Darkness and recovery](028-light-and-madness/step-1.md) | 20.1 and 21.2 supply Willpower and damage resolution. | Willpower slows exposure and madness affects damage once. |
| [29.9 · Equipped attacks](029-combat/step-9.md) | 22.1 and 29.3 supply active equipment and repeating melee attacks. | Swap weapons and verify damage range and timing outside practice. |
| [31.1 · Equipment rolls](031-loot/step-1.md) | 19.4 and 20.3 supply separate rolls and stat sources. | Roll a valid base and distinct magical properties. A restart preserves the copy and the next draw. |
| [33.1 · Characters](033-progression/step-1.md) | 20.2 and 26.5 supply starting stats and checkpoints. | Save two characters in different places and resume either independently. |

These entry points have their prerequisites complete. Coordinate changes to the common checkpoint reader and fixtures. Follow the [development save policy](../docs/world-plan.md#save-and-exit).

## Changes to built systems

Completed steps remain the record of what shipped. The unchecked steps below extend or correct them. Track completion in the linked milestone checklists.

| Built behavior | Follow-up and required result |
| --- | --- |
| 17–18 · Interactions, discoveries and fixed chest stock | [18.4](018-discoveries/step-4.md) distinguishes unresolved and empty. [30.1](030-encounters/step-1.md) risks current contents. [31.3](031-loot/step-3.md) rolls only on first exposure or destruction. |
| 19, 20, 22 · Individual rolls, stat sources and equipped copies | [24.2](024-consumables/step-2.md) reveals existing rolls with a scroll. [31.1](031-loot/step-1.md) generates new copies using the same rules as fixed samples. |
| English UI and authored content | [Translation rollout](translations.md) tracks remaining messages, future feature checks and the first translated release. |
| 21 · Fractional pools and mitigation | [24.1](024-consumables/step-1.md) adds overlapping timed doses. [29.6](029-combat/step-6.md) checks final death. [33.2](033-progression/step-2.md) applies level gains once. |
| 23 · Fixed backpack and stash sizes | [23.2](023-personal-stash/step-2.md) validates earned capacity before slots. [23.3](023-personal-stash/step-3.md) adds bags and upgrades. [35.1](035-trade/step-1.md) handles stored gold. |
| 26 · Shared transition autosave | [26.6](026-dungeon-lifecycle/step-6.md) identifies a trip home. [26.4](026-dungeon-lifecycle/step-4.md) retires the run on escape. [32.1](032-death/step-1.md) counts only dungeon death as a return. [35.3](035-trade/step-3.md) refreshes stock on a qualifying trip once, before retirement. |
| 29 · Practice weapons and a repeatable zombie | [29.9](029-combat/step-9.md) uses real weapons outside practice. [30.1](030-encounters/step-1.md) excludes practice resets from all rewards. |
| Existing single traveller | [33.1](033-progression/step-1.md) isolates each character’s progress, village, storage and active run. [36.5](036-expedition/step-5.md) shares Endless access. [36.6](036-expedition/step-6.md) keeps personal records separate. |

## Build order

Each milestone links to its checklist. The last column gives the prerequisites for **starting** that milestone. Individual step files list any later dependencies. Numbers are stable references, so work can proceed on separate branches of the plan.

| Milestone | Outcome | Start after |
| --- | --- | --- |
| [17 · Entities](017-entities/index.md) | Shared descriptions, distinct placements and optional actions | None |
| [18 · Discoveries](018-discoveries/index.md) | The church mystery and a hidden lever that changes a route | 17.2 |
| [19 · Individual items](019-item-instances/index.md) | Unique copies that survive transfers, drops and restarts | None |
| [20 · Attributes](020-attributes/index.md) | Character panel showing what contributes to each value and requirement | 17.1 |
| [21 · Health and damage](021-health-and-damage/index.md) | HP, mana, healing and a tested calculation for a supplied hit | 20.1 |
| [22 · Equipment](022-equipment/index.md) | Real gear changes slots, statistics and appearance | 19.4, 20.3 |
| [23 · Personal stash](023-personal-stash/index.md) | Secure storage in Ashwick that outlives a dungeon | 19.2 |
| [24 · Consumables](024-consumables/index.md) | Potions, scroll identification and timed effects | 19.2, 21.1 |
| [25 · Villagers](025-villagers/index.md) | Mobile NPCs, hidden reputation, deed checks and direct services | 18.1, 21.1 |
| [26 · Dungeon lifetime](026-dungeon-lifecycle/index.md) | Round trips, replacement runs, one-way scrolls and expedition saves | None |
| [27 · Floor generation](027-floor-generation/index.md) | Traversable, repeatable layouts with permanent earned routes | 26.1 |
| [28 · Light and madness](028-light-and-madness/index.md) | Timed light, sanity, darkness and a complete supply-limited trip | 20.1, 21.2 |
| [29 · Combat](029-combat/index.md) | Repeat attacks, skills, conditions, recovery and projectiles | 20.2 |
| [30 · Encounters](030-encounters/index.md) | Mortal NPCs, breakable objects, pursuit and boss attempts | 18.4, 25.4, 29.6 |
| [31 · Loot](031-loot/index.md) | Weighted equipment, authored Uniques, once-only container and kill rewards, pacing checks | 19.4, 20.3 |
| [32 · Player death and integration](032-death/index.md) | Loss by place of death, safe grave return and playable combat in the expedition | 22.1, 23.1, 26.6, 29.6 |
| [33 · Progression](033-progression/index.md) | Separate characters, XP, shared passive tree and paid shrine refunds | 20.2, 26.5 |
| [34 · Abilities](034-abilities/index.md) | Lessons, manuscripts, weapon grants and real loadouts | 25.4, 29.7, 33.1 |
| [35 · Trade](035-trade/index.md) | Coin payments, buyback, qualified restocks, gambling and merchant death | 23.1, 33.1 |
| [36 · Expedition integration](036-expedition/index.md) | Elites, campaign ending, permanent routes, shared Endless unlock and personal depth records | 27.2, 30.2, 31.4, 33.2 |
| [37 · Quests and the journal](037-quests/index.md) | Quest discovery, permanent failure, one-time hand-ins and integration | 18.3, 25.4, 33.1 |

## Playable checkpoints

| Checkpoint | Play through | Evidence to keep |
| --- | --- | --- |
| [The church mystery](018-discoveries/step-2.md) | Try with a full bag, free a slot, find the key and read the letter. | Before and after a reload, check the text, single reward and chest state. |
| [A fitted traveller](022-equipment/step-2.md) and [safe storage](023-personal-stash/step-1.md) | Equip one item, deposit a similar one and change maps. | Compare exact item IDs, appearance and sources of bonuses after restart. |
| [A living village](025-villagers/step-2.md) | Approach a moving villager, leave the district and return. | Check path clearance, identity and actor count across streaming. |
| [The church descent](026-dungeon-lifecycle/step-2.md) | Empty a chest, descend, come back upstairs and visit Ashwick. | Resume in the same instance and verify the exit, drop and empty chest. |
| [A lasting shortcut](027-floor-generation/step-3.md) | Open a passage from the far side and regenerate the floor in a fresh run. | Reproduce the seeds and show that the earned connection survives the new layout. |
| [A complete expedition](028-light-and-madness/step-3.md) | Prepare supplies, take an optional detour, save in darkness, return and secure the loot. | Compare walking home with spending a scroll. Re-enter and verify resources, ownership and floor state. |
| [A first attack](029-combat/step-3.md) | Approach a moving target, swing, cancel and resume from a save. | Compare the attack start times and HP log through interruption and reload. |
| [A lethal expedition](032-death/step-3.md) | Escape a boss, return, die and descend again. Repeat with a victory. | Compare run and item IDs, HP, routes and rewards through both outcomes. |
| [Earned equipment](031-loot/step-5.md) | Loot a chest and a kill, identify and equip. | Record exact property counts, public details and ownership. |
| [A developed character](036-expedition/step-4.md) | Prepare, descend, level up, trade, refund a node, return and attempt another trip. | Compare survival, death, a restart and an independent character. |
| [Campaign ending](036-expedition/step-5.md) | Defeat the final boss and see the ending. Open a second character. | Confirm access to Endless without transferring victory, rewards or routes. |
| [Endless](036-expedition/step-6.md) | Start at 1, return by waypoint, resume, die and retry. | Keep the personal best. Each new attempt starts at 1, regardless of campaign routes. |
| [A village without merchants](037-quests/step-4.md) | Earn trust, trade, lose an NPC and return from the dungeon. | Verify private reputation, quest outcomes, surviving stock and continued play. |

## Shared rules

Read [AGENTS.md](../AGENTS.md), the [architecture](../docs/architecture.md), the milestone index and the selected step. Follow the relevant designer instructions for work on characters, the environment, routes or sound. The existing code links in each index are starting points. Choose the smallest compatible interface and use Godot's built-in facilities where they fit.

1. **Keep the simulation authoritative.** Immutable definitions can be shared. Mutable state belongs to the player, world, floor or individual object. UI and scene nodes observe committed outcomes. Avoid runtime model references in saves and avoid loading remote assets to inspect saved values.
2. **Preserve progress within the current build.** Specify the owner, stable ID and lifetime for each saved change. Follow [Save and Exit](../docs/world-plan.md#save-and-exit). Validate before replacing live state. Write both sides of transfers together. Test unloading, a fresh process, restoring twice, failed operations and recovery. Update current fixtures directly. In development a breaking change may require starting fresh. Historical steps describing conversions do not require new ones. Keep preview saves isolated.
3. **Keep content streamable.** Follow [world streaming](../docs/architecture.md#world-streaming). Release scene nodes, reservations, pending work, subscriptions and regional resources when content retires. Walk away and return. Check duplicate actors, duplicated effects and orphaned resources.
4. **Use the existing presentation.** Share the [project Theme](../game/ui/theme/default_theme.tres), observe [platform and UI rules](../docs/platforms-and-ui.md), and check visible changes by mouse and touch in both orientations where relevant. Follow [visual review](../.agents/skills/build-feature/references/visual-review.md) in both required modes. Record any missing device coverage.
5. **Maintain the kit.** Follow the [Blender workflow](../docs/graphics.md#blender-to-godot) for 3D work. For a reusable asset change, update [Asset Map](../game/world/asset_map.tres) in the same step. Give each type a separate horizontal row, keep variants together, and separate equipment by slot and material. Keep two clear tiles between rows and samples, accounting for overhangs. Inspect **M → Asset Map** and run `ashwick_journey`. Keep terrain and test fixtures out.
6. **Verify and record.** Add tests for the acceptance cases using [the project runner](../docs/architecture.md#automated-tests). Each step lists existing regression suites. Include any new suite in the run. Use the full suite at integration checkpoints. Update the listed documentation with actual playable behavior and keep future proposals distinct.
7. **Make new text translatable.** Follow the [authoring guide](../docs/translations.md#write-player-facing-text). Keep IDs separate from captions, translate complete messages before formatting and [refresh the template](../docs/translations.md#refresh-the-template) when text changes.

For example, run `$build-feature plan/029-combat/step-9.md`. Track completion only in the adjacent milestone index. Tick a step after its acceptance checks, documentation and required reviews pass. Update the milestone status to `in progress` or `built` as appropriate. Refresh the totals, [entry points](#entry-points) and affected handoffs when a step closes.

## Boundaries and open choices

| Planned work | Leave open |
| --- | --- |
| Character progression, combat, skills and passive effects | Final tree layout, advanced conditions and balance |
| Generated equipment and scroll identification using the existing item and equipment rules | Final [loot weights](../docs/item-generation.md), property catalog and all 117 preview designs as usable items |
| NPC services, merchant death, journal, quest failure and reward delivery | Individual stories including the bell, repeatable quests, witnesses and floor 50 achievement criteria |
| Generated routes, a gated encounter, dungeon closure and the grave return | Campaign length and ending presentation, mode selection, waypoint presentation, boss cadence and Endless difficulty and encounter rotation |
| Light, portal costs, supplies, gambling and restocking | Final prices and odds, supply bundle sizes, manuscript identification, exposure and overlap tuning |

The [dungeon rules](../docs/dungeon.md#death-and-the-grave) govern death and boss escape. Keep the [church bell](../docs/dungeon.md#quest-todo) separate from random drops when its quest is built.
