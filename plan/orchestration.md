# Coordinating the remaining builds

[Roadmap](index.md) · [Architecture review](architecture-review.md) · [Build Feature](../.agents/skills/build-feature/SKILL.md)

**Aim for a playable trip first.** Prove that the player can prepare in Ashwick, find something worth carrying home, save in darkness and choose between walking back and spending a scroll. Then play the same journey with combat and death. These two tests expose problems with travel, supplies and saves before the economy depends on them.

This is a proposed order after Plan 22. The [milestone checklists](index.md#build-order) and each step’s **Depends on** line govern readiness. Recheck both before starting. Keep completion marks in the milestone indexes.

## First assignments

Give each lead one full step. All three are independent in the dependency graph.

| Astra lead | Start | First evidence | Handoff |
| --- | --- | --- | --- |
| A · Supplies, character progress and trade | [24.1](024-consumables/step-1.md) | Two doses overlap, survive a restart and expire separately. | Reuse the gameplay clock in 24.3. That opens escape, light with 28.1, and combat passives. |
| B · Floors, villagers and encounters | [27.1](027-floor-generation/step-1.md) | A floor built from authored pieces has an entrance, exit, detour and return loop. | Give 27.2 validated connectors, footprints and placement sockets. |
| C · Combat, survival and abilities | [29.9](029-combat/step-9.md) | Two equipped weapons change ordinary attacks. A mid-swing restart produces one hit. Practice leaves the loadout intact. | Reuse committed attack data for later skills. Move to 28.1 as soon as possible. |

**Give 24.1 the first writing slot.** At this baseline, 38 other open steps depend on it directly or indirectly. Take 24.3 before 24.2 so the three branches can start. Move 28.1 ahead of 29.9 if the trip is waiting on darkness.

**Six more steps are ready now.** Pull [25.1](025-villagers/step-1.md) forward for a persistent blacksmith, [28.1](028-light-and-madness/step-1.md) for exposure or [18.4](018-discoveries/step-4.md) for first chest access. [31.1](031-loot/step-1.md) can test rolls with fixed inputs while encounters are pending. [23.2](023-personal-stash/step-2.md) and [33.1](033-progression/step-1.md) cover storage capacity and character saves. Reserve separate turns for their changes to checkpoint validation.

## Dispatch order

Each cell is one separate `$build-feature` invocation using the linked step. **Read down a column for a lead’s queue. Read across for work that can overlap once its own prerequisites pass.** A lead can pull forward a ready step while another is blocked. Shared files and the available agent slots still govern actual concurrency.

The schedule uses the fewest possible rows for three leads. All 56 other open steps feed 37.4, which must come last. They need at least 19 rows before it. Actual delivery time depends on each step’s scope, staffing and review.

| Order | A · Traveller and economy | B · World and encounters | C · Combat and progression |
| --- | --- | --- | --- |
| 1 | [24.1 Potions](024-consumables/step-1.md) | [27.1 Authored floor pieces](027-floor-generation/step-1.md) | [29.9 Equipped attacks](029-combat/step-9.md) |
| 2 | [24.3 Timed effects](024-consumables/step-3.md) | [27.2 Seeded floors](027-floor-generation/step-2.md) | [28.1 Madness and recovery](028-light-and-madness/step-1.md) |
| 3 | [26.4 Escape scroll](026-dungeon-lifecycle/step-4.md) | [27.3 Permanent routes](027-floor-generation/step-3.md) | [28.2 Carried light](028-light-and-madness/step-2.md) |
| 4 | [33.1 Character timelines](033-progression/step-1.md) | [25.1 Persistent villagers](025-villagers/step-1.md) | **[28.3 Supply-limited descent](028-light-and-madness/step-3.md)** |
| 5 | [26.6 Return to Ashwick](026-dungeon-lifecycle/step-6.md) | [25.2 Villager movement](025-villagers/step-2.md) | [29.4 Passive lifetimes](029-combat/step-4.md) |
| 6 | [23.2 Restore capacity](023-personal-stash/step-2.md) | [25.3 Trust and deeds](025-villagers/step-3.md) | [29.5 Conditions](029-combat/step-5.md) |
| 7 | [23.3 Bags and stash upgrades](023-personal-stash/step-3.md) | [25.4 Approach and services](025-villagers/step-4.md) | [29.6 Recovery and final death](029-combat/step-6.md) |
| 8 | [31.1 Equipment rolls](031-loot/step-1.md) | [18.4 First chest access](018-discoveries/step-4.md) | [29.7 Manual skills](029-combat/step-7.md) |
| 9 | [31.2 Drop tables](031-loot/step-2.md) | [30.1 Deaths and destruction](030-encounters/step-1.md) | [29.8 Projectiles](029-combat/step-8.md) |
| 10 | [33.2 Kill XP and levels](033-progression/step-2.md) | [30.2 Pursuit and combat](030-encounters/step-2.md) | [32.1 Death by location](032-death/step-1.md) |
| 11 | [35.1 Gold payments](035-trade/step-1.md) | [30.3 Gated encounters](030-encounters/step-3.md) | [32.2 Grave return](032-death/step-2.md) |
| 12 | [35.2 Trade and buyback](035-trade/step-2.md) | [31.4 Monster drops](031-loot/step-4.md) | **[32.3 Combat expedition](032-death/step-3.md)** |
| 13 | [24.2 Identification scrolls](024-consumables/step-2.md) | [36.1 Elites and population](036-expedition/step-1.md) | [34.1 Learned abilities](034-abilities/step-1.md) |
| 14 | [33.3 Passive tree](033-progression/step-3.md) | [36.2 Bosses and waypoints](036-expedition/step-2.md) | [34.2 Manuscripts and grants](034-abilities/step-2.md) |
| 15 | [35.3 Merchant restock](035-trade/step-3.md) | [36.3 Expedition records](036-expedition/step-3.md) | [34.3 Ability loadout](034-abilities/step-3.md) |
| 16 | [35.4 Gambling](035-trade/step-4.md) | [31.3 Container loot](031-loot/step-3.md) | [37.1 Quest journal](037-quests/step-1.md) |
| 17 | [35.5 Merchant death](035-trade/step-5.md) | [31.5 Loot frequency](031-loot/step-5.md) | [37.2 Quest failure](037-quests/step-2.md) |
| 18 | [33.4 Shrine refunds](033-progression/step-4.md) | **[36.5 Campaign ending](036-expedition/step-5.md)** | [37.3 Quest hand-ins](037-quests/step-3.md) |
| 19 | **[36.4 Economy and progression](036-expedition/step-4.md)** | **[36.6 Endless attempts](036-expedition/step-6.md)** | — |
| 20 | — | — | **[37.4 Social consequences](037-quests/step-4.md)** |

Keep one lead responsible through each step’s review and verification. For Plan 31, A hands the generator and source tables to B for live rewards. For Plan 36, A verifies the economy in 36.4 while B owns the campaign and Endless. C brings all three outcomes together in 37.4.

**Example of moving work forward.** If the floor kit needs another art pass, A can still finish timed effects and start escape. C can work on light or passives once their inputs are ready. B can prepare the blacksmith. Keep 28.3 waiting for permanent routes. Never treat a completed sibling step as a substitute for a missing prerequisite.

## When work can split and rejoin

- **First trip, 28.3.** The shortest route uses nine open steps including the trip itself. Run 24.1 → 24.3 → 26.4 alongside 27.1 → 27.2 → 27.3. Combine 28.1 and 24.3 for 28.2. Join 26.4, 27.3 and 28.2 at 28.3. Test the same seed twice. Walking preserves the instance. A successful scroll closes it. Both paths retain the deposited find exactly once.
- **Combat, 32.3.** Start 29.4 as soon as 24.3 passes. After 29.5, recovery and death (29.6) can progress alongside skills and projectiles (29.7 → 29.8). Villager movement and service rules (25.2 and 25.3) can start separately after 25.1. Combine 18.4, 25.4 and 29.6 for 30.1. Build pursuit and the gated fight through 30.3 while 26.6 and 29.6 enable 32.1 → 32.2. Join 28.3, 29.9, 30.3 and 32.2 at 32.3. Fixed rewards suffice for escape, victory and death.
- **Loot and progress.** After 30.1, use one confirmed death for XP, loot and quest failure. With 31.2 ready, containers can proceed at 31.3 once 18.4, 27.2 and 30.1 pass. Monster rewards need 30.3. Bring 24.2 forward whenever identification will help testing. It must pass before 31.5 and 35.4.
- **Campaign and economy.** After 32.3 and 36.3, 36.5 can deliver the campaign ending independently of 36.4. Add 31.5 to unlock the 36.6 build. Verify the shared Endless unlock, a fresh start at floor 1 and separate personal bests. In parallel, exercise the full economy in 36.4 and one-time quest hand-ins in 37.3.
- **Final integration, 37.4.** Require 36.4, 36.6 and 37.3. Repeat with a thriving village, a dead quest giver and no surviving merchants. Check permanent failure, continued campaign access and restart after irreversible outcomes.

**Scheduling preferences.** Do 33.1 before 26.6 to exercise distinct character histories, 23.3 before 32.1 to test losses in expanded bags, and 32.2 and 36.2 before 35.3 to exercise actual grave and waypoint returns. These preferences leave the formal dependencies unchanged.

## How to run the builds

1. **Dispatch.** The orchestrator checks the current branch, active changes, prerequisites, file ownership and available agents. Assign the step to a GPT-6.3 Astra lead at extra-high reasoning. Each lead acts as the [Build Feature](../.agents/skills/build-feature/SKILL.md) coordinator for that step. Only the step coordinator dispatches its project roles. Use the named designers as needed, the implementer for production and documentation, the test writer for tests and evidence, and a fresh reviewer for independent review.
2. **Control concurrency.** This session has four active agent slots including the orchestrator. Three leads can plan at once. During a build, rotate leads out to leave room for their specialists. For example, run the orchestrator, a step lead, its active specialist and one lead preparing the next independent step. Release that last slot if the active step needs another role. Keep one writer at a time in a shared checkout. For concurrent full builds, use separate worktrees from a verified base with separate Godot imports, test profiles and captures, and enough agent capacity for each. Freeze each reviewed revision throughout all three reviews.
3. **Coordinate changes.** Before changing an interface used by another plan, send the orchestrator the affected step IDs, existing rule, proposed change, files, consumers and a failure case to test. Hold the affected change. The orchestrator checks the consumers, settles ownership, updates dependent plans together and records the integration check. Escalate unresolved gameplay or binding design choices to the player. Keep unrelated work moving.
4. **Verify each step.** Check the exact diff, Godot built-ins, required captures, independent Codex, Opus and Fable reviews, triage, regression evidence and documentation under the skill. A missing required review keeps that step open. Report the reason and continue independently ready work. Prior exceptions for Plan 22 do not carry forward.
5. **Integrate.** A lead returns the verified changes, evidence, remaining risks and next eligible steps. Build Feature leaves changes uncommitted. The orchestrator handles authorized Git operations separately. Bring shared changes together one at a time, repeat affected suites and same-build restart checks on the combined revision, and re-review changed behavior. A dependent build starts from a revision containing the verified prerequisite. Refresh the [roadmap](index.md#entry-points) and handoffs as steps close.

## Shared files and decisions

| Boundary | Coordination rule |
| --- | --- |
| Save and restore | Serialize edits to [WorldManager](../game/world/world_manager.gd), [WorldSnapshot](../game/world/world_snapshot.gd), [PlayerSession](../game/world/player_session.gd) and shared save fixtures. Retest a cold restore and interrupted write after combining changes. Preserve independent character ownership. |
| Floor identity | 27.2 distinguishes a template from a reached floor. Agree on mode, run, floor, local placement ID and area level before connecting encounters, containers and loot. Test two floors reusing local IDs. Keep permanent route endpoints independent of seed. |
| Clock and damage | 24.3 supplies timing. 28.1 applies madness once. 29.4 carries origin and credit through delayed effects. 29.6 determines final death. 30.1 publishes each final outcome once. Check simultaneous death, prevented death and an interrupted portal before paying rewards. |
| Travel and trade | 26.6 records one qualifying return before autosave. A floor transition alone never refreshes stock. Check the same return through 32.1, 35.3 and 36.2. |
| Shared presentation and tests | Coordinate the HUD, Bag and Inventory, translation template, project settings, test registry and roadmap by file and hunk. Preserve unrelated work. Keep each step’s review and captures scoped to its own changes. |
