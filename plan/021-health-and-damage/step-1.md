# 21.1 · Track health, healing and mana

[21 · Health, mana and damage](index.md)

**Depends on** — [20.1](../020-attributes/step-1.md)

## Implementation

Give characters current and maximum HP and mana. Give a destructible object HP only. Use simulation-owned state, validate costs before spending and constrain healing and restoration to current maxima. Give the player readable health and mana indicators. Use configurable starting values and test inputs for injury and spending.

Use [CharacterStats](../../game/characters/character_stats.gd) for maxima. Keep fractional pools on the [player session](../../game/world/player_session.gd) or the owning NPC or placement record. Recompute maxima when a source changes, clamp to a lower maximum and avoid a free refill when it rises. Round living HP up for display only. Return actual pool changes and report the transition to zero exactly once. Leave final death to the [Section 11 lifecycle steps](../section-11.md).

Save current pools separately from maxima, keyed by stable owner and world location where applicable. Initialize a legacy owner missing the new fields at its authored starting values once. Validate finite values and ownership on restore. Keep AI, regeneration balance, rage and stamina outside this step.

## Acceptance checks

- Healing near full HP stops at maximum. A refused mana spend changes nothing. A zero-HP transition is reported only once.
- Four ticks of 0.25 remove exactly 1 HP. At 0.2 HP the HUD shows 1. Only actual depletion shows 0. Losing and restoring a maximum bonus never heals the actor.
- Player, NPC example and object take changes independently. Scenery with no HP cannot be damaged.
- Change maps and resume a wounded character with partially spent mana. A second restore gives no free recovery. The HUD follows the restored state. Load a legacy snapshot and reject a malformed new one without altering live pools.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- world_manager world_changes world_snapshot save_exit ui_theme
```

## Documentation

Document resource ownership and the boundary between depletion and final death. Update [combat.md](../../docs/combat.md), [attributes.md](../../docs/attributes.md), [architecture.md](../../docs/architecture.md).
