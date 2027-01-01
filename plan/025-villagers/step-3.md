# 25.3 · Gate NPC services by hidden reputation or deeds

[25 · NPCs and wandering](index.md)

**Depends on** — [25.1](step-1.md)

## Implementation

Extend the existing relationship on the stable NPC record. Keep a hidden per-character score and committed deed IDs. Author eligibility per offer, lesson or quest. Support score alone, deed alone or either as explicit alternatives. Enforce shared checks for life, relationship and one-time rewards separately. Keep the [exact reputation private](../../docs/npcs-and-quests.md#141-relationships-and-services).

Use test interactions to award trust once and preview the actions before dialogue, trade and journal integration. Restore changes by NPC identity, independently of the current dungeon.

## Acceptance checks

- Use two NPCs with the same model. Unlock a lesson with one through trust. Leave the other's score and services unchanged. Show no score, threshold, exact delta or revealing meter.
- A deed-only offer opens at low reputation and stays unavailable at high reputation without the deed. A separate either-route offer opens through each path independently. Meeting both never gives two rewards.
- Repeat a deed notification after unloading and restarting. Count it once. Hostility or death overrides both paths even when selected just before the change. Verify a fresh run preserves the village.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- entity_identity interaction_sim region_stream world_changes run_replacement save_exit
```

## Documentation

Explain eligibility and how to reproduce the checks without exposing hidden values. Update [entities.md](../../docs/entities.md), [npcs-and-quests.md](../../docs/npcs-and-quests.md), [architecture.md](../../docs/architecture.md).
