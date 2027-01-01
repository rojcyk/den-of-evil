# Section 11 · Combat implementation handoff

[Implementation plan](index.md) · [Combat rules](../docs/combat.md) · [Monster behavior](../docs/monsters.md) · [Dungeon consequences](../docs/dungeon.md)

**[29.9 · Equipped attacks](029-combat/step-9.md) is ready.** [Equipment](022-equipment/step-1.md) and [repeating melee attacks](029-combat/step-3.md) are playable. Ordinary attacks still need the active weapon’s damage range, attack period and eligible bonuses. Grave Watch and Ashwick’s graveyard use fixed practice attacks.

For [29.4 · Passive lifetimes](029-combat/step-4.md), the only outstanding prerequisite is [24.3 · Timed effects](024-consumables/step-3.md). That branch starts at [24.1 · Consumables](024-consumables/step-1.md) and can proceed independently of 29.9.

```text
$build-feature plan/029-combat/step-9.md
Read plan/section-11.md for context. Implement just the named step.
```

For subsequent builds substitute the path of the next ready step. Check its dependencies in the linked milestone checklists. Follow the [shared rules](index.md#shared-rules). Each step owns its tests, current-build persistence and documentation. Record completion only in its milestone index. The design pages govern behavior. The order, test maps, sample numbers and suggested code boundaries here are implementation choices.

## Route to a playable fight

1. **Connect gear to the first attack.** [21.1–2](021-health-and-damage/index.md) and [29.1–3](029-combat/index.md) cover resource pools, hit resolution and repeating attacks. In [29.9](029-combat/step-9.md), exercise two weapons outside practice. Preserve committed strikes and recovery on swap and restart. Keep the Grave Watch checks for approach, contact and cancellation.
2. **Add effects and actions.** Build [24.1](024-consumables/step-1.md) → [24.3](024-consumables/step-3.md). Continue with [29.4–29.5](029-combat/index.md) for passives and conditions. From there [29.6](029-combat/step-6.md) covers recovery and final death while [29.7](029-combat/step-7.md) → [29.8](029-combat/step-8.md) covers skills and projectiles.
3. **Prepare encounter dependencies as they become available.** [25](025-villagers/index.md) supplies mobile NPCs, [26](026-dungeon-lifecycle/index.md) supplies run retirement, portals and autosaves, [27](027-floor-generation/index.md) supplies stable encounter markers and permanent routes, and [28](028-light-and-madness/index.md) supplies exposure and real light. These can progress alongside combat. Serialize changes to the shared save reader.
4. **Resolve both sides of the fight.** After 29.6, [30.1](030-encounters/step-1.md) can resolve deaths and destruction once 18.4 and 25.4 are ready. [32.1](032-death/step-1.md) needs 29.6 and [26.6](026-dungeon-lifecycle/step-6.md) for player loss inside and outside the dungeon. Equipment and personal storage are already available. Finish [30](030-encounters/index.md) with pursuit and a gated fight. Finish [32.2](032-death/step-2.md) with the grave return.
5. **Verify ordinary play.** [32.3](032-death/step-3.md) brings those branches together with [22.2](022-equipment/step-2.md), [29.9](029-combat/step-9.md) and [28.3](028-light-and-madness/step-3.md). Enter through the church. Demonstrate escape, victory and death on separate attempts. Compare the same seed and commands with and without a restart.

## Where each design decision lands

| Section | Implementation and proof |
| --- | --- |
| 11.1 · Automatic attacks | [29.3](029-combat/step-3.md) owns approach, timing and cancellation. [29.9](029-combat/step-9.md) connects active weapons. [29.7](029-combat/step-7.md) resumes the original command. |
| 11.2–11.5 · Contact through HP loss | [21](021-health-and-damage/index.md) owns fractional pools and mitigation. [29.1](029-combat/step-1.md) migrates player defenses. [29.2](029-combat/step-2.md) adds rolls and penetration. [28.1](028-light-and-madness/step-1.md) supplies madness once. |
| 11.6 · Conditions | [29.5](029-combat/step-5.md) owns post-mitigation buildup, eligibility, separate condition resistance, duration and Smited. |
| 11.7 · Recovery | [29.6](029-combat/step-6.md) uses actual HP removed and distinguishes a hit from a final kill. |
| 11.8 · Passives | [29.4](029-combat/step-4.md) owns lifetimes and branch history. [30.1](030-encounters/step-1.md) proves the two Volatile deaths and door destruction. |
| 11.9 · Reach and projectiles | [29.3](029-combat/step-3.md), [29.7](029-combat/step-7.md) and [29.8](029-combat/step-8.md) share reach, sight, area selection and collision rules. |
| 11.10 · NPCs and collateral | [30.1–30.2](030-encounters/index.md) apply the same outcomes to bystanders, objects and enemies, then add pursuit. |
| 11.11 · Interruptions and death | [29.7](029-combat/step-7.md) owns action restrictions, [30.3](030-encounters/step-3.md) owns boss escape and [32](032-death/index.md) owns player loss everywhere. Only death in the church dungeon retires the run. |
| 11.12 · Boundaries | Check [later design and exclusions](../docs/combat.md#later-design-and-exclusions) before adding a rule or property. |

## Contracts between steps

- **One clock.** Advance on the existing unpaused [WorldSimulation](../game/world/world_simulation.gd) step. Keep stable ordering for movement, contacts, scheduled effects and final outcomes. Resolve damage and interruptions before [WorldManager](../game/world/world_manager.gd) commits a pending portal. Test a hit on the last cast tick. No animation callback decides whether a hit landed.
- **One exit outcome.** Stairs and waypoints preserve the attempt. A Scroll of Escape closes it with carried loot intact. Death in the dungeon closes it with backpack loss. Outside death keeps the dungeon and creates no return. On a mutual kill, keep confirmed victory and unlocks once. See [return rules](../docs/dungeon.md#getting-back-to-ashwick).
- **One result per contact.** Distinguish a result’s identity from the root origin shared by its reactions. Carry origin, action, source, target and location through contact, mitigation, block, incoming modifiers, HP loss, conditions, recovery and final outcomes. Retain the final typed amounts and actual HP removed separately. Presentation reads the committed result. Reuse it for skill, projectile, NPC and hazard tests.
- **One owner per record.** [PlayerSession](../game/world/player_session.gd) travels with the player. Keep NPCs, placements, flights and pending floor effects scoped to their map, run and floor. Keep earned routes outside the run. Use stable IDs across [streaming](../docs/architecture.md#world-streaming). Releasing a view never kills an actor, cancels a committed hit or rerolls a reward.
- **One restart test per change.** Extend [WorldSnapshot](../game/world/world_snapshot.gd) from the current reader. Validate before installation and reject inconsistent records. Use [current-build fixtures](../docs/world-plan.md#save-and-exit). Save on both sides of the step's irreversible action. Compare ordered outcomes, next random draw, remaining timers and ownership after two restores and a fresh process. Preserve [trigger ancestry](../docs/combat.md#preventing-infinite-effect-chains) through delays.
- **One handoff per build.** Record the scenario launch path, seed or fixture, targeted and full test results as applicable, save format and any fresh-start requirement, visible evidence, review status, remaining gaps and next eligible step. Keep test profiles separate from normal saves.

## Decisions left open

Use fixed rewards through 32.3. [Milestone 31](031-loot/index.md) uses resolved source identity and level for generated rewards on separately configured sources. Keep the bell quest separate. Follow [Section 12](../docs/progression.md) for progression and equipment eligibility. Do not apply automatic attribute damage scaling. Apply [Section 13 chest losses](../docs/interactions.md#breaking-doors-and-chests) to quest items too. Leave final tuning, advanced conditions, post-death resource values and boss cadence open. Test values must be replaceable without changing combat resolution.
