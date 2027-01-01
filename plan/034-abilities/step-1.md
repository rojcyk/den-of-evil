# 34.1 · Learn skills independently of their requirements

[34 · Learning abilities and using a loadout](index.md)

**Depends on** — [25.4](../025-villagers/step-4.md), [29.7](../029-combat/step-7.md), [33.1](../033-progression/step-1.md)

## Implementation

Give the character a persistent learned list keyed by ability ID. Accept a qualified NPC or spirit lesson, direct quest lesson or later manuscript through the same learning operation. Use stable IDs for one-time awards. Revalidate relationship, life, approach and availability on acceptance. Exercise [score and deed alternatives](../../docs/npcs-and-quests.md#141-relationships-and-services) independently. A deed-only teacher can teach at low reputation, and the same lesson never pays twice when both routes qualify.

Keep learned rank, granted ranks and eligibility distinct. Reuse 29.7 for use, timing and interruption. Never spend a tree point on an active skill.

## Acceptance checks

- At 15 Intelligence learn a spell requiring 40. Preserve the learned entry and explain why it cannot be cast. Qualify, cast, lose eligibility and restore it without learning again.
- Interrupt a moving teacher's interaction or change their relationship before resolution. No stale award. Complete a lesson, unload, restore twice and submit the same reward. One learned entry remains.
- Exercise a direct quest award without a physical book or quest XP. Two characters can learn the same lesson independently. Keep the teacher killable.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- character_stats interaction_sim region_stream world_snapshot save_exit
```

## Documentation

Document the learning sources and skill eligibility display. Update [progression.md](../../docs/progression.md), [entities.md](../../docs/entities.md), [combat.md](../../docs/combat.md).
