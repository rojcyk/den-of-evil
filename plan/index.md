# Den of Evil · Implementation plan 17–28

**Start with [17.1 · Entity identity](017-entities/step-1.md).** The first playable goal is a small discovery in Ashwick's church. Examine a prayer book, find a key, open a chest, read the letter and return after a restart. The key must appear exactly once.

This plan continues the [completed world foundation, #16](../docs/world-plan.md). It covers 12 milestones and 30 build steps. All steps start unchecked. See the [game overview](../docs/README.md) for design intent. The proposed sequences, sample content and test values here are implementation choices.

## What can start now

| First step | Why it can start | First proof |
| --- | --- | --- |
| [17.1 · Entity identity](017-entities/step-1.md) | Existing placements, interactions and item definitions already have IDs. | Two objects share a definition and change independently. Continue through 17.2, 18.1 and 18.2 to play the church mystery. |
| [19.1 · Individual items](019-item-instances/step-1.md) | Existing stacks hold an item ID and quantity. Two fixed examples are enough to test distinct properties. | Two swords with the same base name keep their own IDs and rolls as they move. |
| [26.1 · Dungeon identity](026-dungeon-lifecycle/step-1.md) | The cellar already proves entry and return. A new run needs an identity distinct from its permanent entrance. | The same chest on separate floors and separate runs holds independent contents. |

These are independent starting points. Coordinate changes to the shared save reader, world changes and fixtures. Integrate one save migration at a time and base the next migration on the latest reader.

## Build order

Each milestone links to its checklist. The last column gives the prerequisites for **starting** that milestone. Individual step files list any later dependencies. Numbers are stable references, so work can proceed on separate branches of the plan.

| Milestone | Outcome | Start after |
| --- | --- | --- |
| [17 · Entities](017-entities/index.md) | Shared descriptions, distinct placements and optional actions | Ready |
| [18 · Discoveries](018-discoveries/index.md) | The church mystery and a hidden lever that changes a route | 17.2 |
| [19 · Individual items](019-item-instances/index.md) | Unique copies that survive transfers, drops and restarts | Ready |
| [20 · Attributes](020-attributes/index.md) | Character panel showing what contributes to each value and requirement | 17.1 |
| [21 · Health and damage](021-health-and-damage/index.md) | HP, mana, healing and a tested calculation for a supplied hit | 20.1 |
| [22 · Equipment](022-equipment/index.md) | Real gear changes slots, statistics and appearance | 19.2, 20.1 |
| [23 · Personal stash](023-personal-stash/index.md) | Secure storage in Ashwick that outlives a dungeon | 19.2 |
| [24 · Consumables](024-consumables/index.md) | Potions, scroll identification and timed effects | 19.2, 21.1 |
| [25 · Villagers](025-villagers/index.md) | Persistent, examinable NPCs who move around Ashwick | 18.1, 21.1 |
| [26 · Dungeon lifetime](026-dungeon-lifecycle/index.md) | Round trips, replacement runs, one-way scrolls and expedition saves | Ready |
| [27 · Floor generation](027-floor-generation/index.md) | Traversable, repeatable layouts with permanent earned routes | 26.1 |
| [28 · Light and madness](028-light-and-madness/index.md) | Timed light, sanity, darkness and a complete supply-limited trip | 20.1, 21.2 |

## Playable checkpoints

| Checkpoint | Play through | Evidence to keep |
| --- | --- | --- |
| [The church mystery](018-discoveries/step-2.md) | Try with a full bag, free a slot, find the key and read the letter. | Before and after a reload, check the text, single reward and chest state. |
| [A fitted traveller](022-equipment/step-2.md) and [safe storage](023-personal-stash/step-1.md) | Equip one item, deposit a similar one and change maps. | Compare exact item IDs, appearance and sources of bonuses after restart. |
| [A living village](025-villagers/step-2.md) | Approach a moving villager, leave the district and return. | Check path clearance, identity and actor count across streaming. |
| [The church descent](026-dungeon-lifecycle/step-2.md) | Empty a chest, descend, come back upstairs and visit Ashwick. | Resume in the same instance and verify the exit, drop and empty chest. |
| [A lasting shortcut](027-floor-generation/step-3.md) | Open a passage from the far side and regenerate the floor in a fresh run. | Reproduce the seeds and show that the earned connection survives the new layout. |
| [A complete expedition](028-light-and-madness/step-3.md) | Prepare supplies, take an optional detour, save in darkness, return and secure the loot. | Compare walking home with spending a scroll. Re-enter and verify resources, ownership and floor state. |

## Shared rules

Read [AGENTS.md](../AGENTS.md), the [architecture](../docs/architecture.md), the milestone index and the selected step. Follow the relevant designer instructions for work on characters, the environment, routes or sound. The existing code links in each index are starting points. Choose the smallest compatible interface and use Godot's built-in facilities where they fit.

1. **Keep the simulation authoritative.** Immutable definitions can be shared. Mutable state belongs to the player, world, floor or individual object. UI and scene nodes observe committed outcomes. Avoid runtime model references in saves and avoid loading remote assets to inspect saved values.
2. **Preserve progress.** For each persistent change, specify the owner, stable ID, lifetime and default for an old save. Follow [Save and Exit](../docs/world-plan.md#save-and-exit). Validate before replacing live state. Write both sides of transfers together. Test unloading, a fresh process, restoring twice, a failed operation and a compatible older save. Keep preview saves isolated.
3. **Keep content streamable.** Follow [world streaming](../docs/architecture.md#world-streaming). Release scene nodes, reservations, pending work, subscriptions and regional resources when content retires. Walk away and return. Check duplicate actors, duplicated effects and orphaned resources.
4. **Use the existing presentation.** Share the [project Theme](../game/ui/theme/default_theme.tres), observe [platform and UI rules](../docs/platforms-and-ui.md), and check visible changes by mouse and touch in both orientations where relevant. Follow [visual review](../.agents/skills/build-feature/references/visual-review.md) in both required modes. Record any missing device coverage.
5. **Maintain the kit.** Follow the [Blender workflow](../docs/graphics.md#blender-to-godot) for 3D work. For a reusable asset change, update [Asset Map](../game/world/asset_map.tres) in the same step. Give each type a separate horizontal row, keep variants together, and separate equipment by slot and material. Keep two clear tiles between rows and samples, accounting for overhangs. Inspect **M → Asset Map** and run `ashwick_journey`. Keep terrain and test fixtures out.
6. **Verify and record.** Add tests for the acceptance cases using [the project runner](../docs/architecture.md#automated-tests). Each step lists existing regression suites. Include any new suite in the run. Use the full suite at integration checkpoints. Update the listed documentation with actual playable behavior and keep future proposals distinct.

For example, start with `$build-feature plan/017-entities/step-1.md`. Track completion only in the adjacent milestone index. Tick a step after its acceptance checks, documentation and required reviews pass. Update the milestone status to `in progress` or `built` as appropriate.

## Boundaries and open choices

| Build now | Leave open |
| --- | --- |
| Attribute totals, resource pools and defense math on supplied hits | Character leveling, weapon and ability scaling, accuracy, blocking, critical strikes, penetration, crowd control, leech and passive stacking |
| Fixed property samples, equipment and identification | Loot weights, rarity rules, wearing unidentified gear, permanent policy for losing a requirement, all 117 preview designs as usable items |
| Discoveries, wandering, home storage and a letter about the bell | Trading, quest engine, boss rewards, enemy pursuit and the actual bell quest |
| Generated routes, a tested run replacement operation and waypoint destination data | Final reset control, waypoint art and placement, boss cadence, encounter execution and a complete death or grave sequence |
| Configurable light tests, an expensive one-way scroll modeled with a fixed supply, and save triggers for completed features | Final economy, exposure and overlap tuning, meaningful combat balance and autosave triggers for encounters that do not exist yet |

Carry the agreed [death and boss rules](../docs/dungeon.md#death-and-the-grave) into later work. Death closes the run, removes backpack contents and carried gold, and preserves experience, equipped items, storage and permanent routes. There is no corpse recovery. Successful portal escape heals the undefeated boss. The lost [church bell](../docs/dungeon.md#quest-todo) can return only while the quest is unfinished and no copy remains.

Milestones 29–32 remain outside this plan. Revisit full combat, enemy encounters, random loot and death integration when their dependencies are ready.
