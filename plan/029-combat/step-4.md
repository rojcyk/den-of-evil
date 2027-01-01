# 29.4 · Own passive lifetimes and stop trigger loops

[29 · Combat, skills and effects](index.md)

**Depends on** — [22.1](../022-equipment/step-1.md), [24.3](../024-consumables/step-3.md), [26.2](../026-dungeon-lifecycle/step-2.md), [29.2](step-2.md)

## Implementation

Extend the gameplay clock and source records from 24.3. Use shared definitions for effects, including mixed benefit and drawback. Store each active passive by owner, source instance and effect identity. Apply and remove only its contributions. Support permanent, equipped, timed, tile proximity, until consumed, until final death and until leaving the dungeon. Implement refresh, extend and stacking with a configurable limit and shared or independent expiry. Retain the test consumable's duplicate rule.

Keep the live attacker check for new actions. For an already committed effect, preserve the source identity, player or NPC attribution, scope, release values and root origin separately from each later result. A confirmed death can authorize its own reaction. Queue reactions in stable order after the current hit batch. Never start another hit from a pool change callback. Validate the recipient and scope at delivery. No effect should rely on holding a live scene reference.

For each independent event start a new origin. Carry the branch of source-instance and trigger pairs through immediate and delayed work. Stop before repeating a pair on that branch. Keep sibling branches independent. Preserve pending work, its ancestry, due time, tick progress and one-shot outcomes across restoration. Periodic damage never starts ordinary on-hit effects or elemental buildup. Follow [the project rule](../../AGENTS.md).

## Acceptance checks

- With 2 seconds left, a new 5-second application yields 5 on refresh and 7 on extension. Test both stack expiry modes, removal of just one equipped source, a mixed passive and a proximity boundary.
- Make a worn item [ineligible](../../docs/attributes.md#requirements) without removing it. Its passive stops contributing, unrelated sources remain active and restoring eligibility restores exactly one contribution.
- Suspend a floor with a wounded NPC and a pending effect. Spend time on another floor, restart and return. Resume the remaining interval without catch-up. Player effects continue in active play. A view unloading alone freezes nothing.
- Changing dungeon floors preserves a dungeon passive. Returning alive to town removes it. Pause and offline time advance nothing. A consumed effect and a final-death effect expire only on their own events.
- Use test outcomes for two Volatile monsters. Death A triggers B, then B damages a door with an authored passive. Resume between reactions. Both dead sources resolve once and no branch restarts. Replay with real final deaths in [30.1](../030-encounters/step-1.md).
- Test self-trigger, A → B → A, delayed B → A across a restart, two distinct instances sharing a definition and a later independent attack. The first branch terminates, the distinct sources and later attack still fire.
- Save before a pending tick and restore twice. It occurs once at the original time. Unloading frees scene references without losing the pending effect.

## Verification

Add passive lifetime and trigger chain suites with deterministic event logs. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats inventory dungeon_travel region_stream world_snapshot save_exit
```

## Documentation

Document source ownership, expiry semantics, causal history and the finite-chain tests. Update [combat.md](../../docs/combat.md), [architecture.md](../../docs/architecture.md), [world-plan.md](../../docs/world-plan.md).
