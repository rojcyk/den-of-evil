# 21.1 · Track health, healing and mana

[21 · Health, mana and damage](index.md)

**Depends on** — [20.1](../020-attributes/step-1.md)

## Implementation

Give characters current and maximum HP and mana. Give a destructible object HP only. Use simulation-owned state, validate costs before spending and constrain healing and restoration to current maxima. Give the player readable health and mana indicators. Use configurable starting values and test inputs for injury and spending.

Save current pools separately from recomputed maxima, keyed by owner. Resolve depletion once and expose that result for later lifecycle work. Keep player death, AI, regeneration balance, rage and stamina outside this step.

## Acceptance checks

- Healing near full HP stops at maximum. A refused mana spend changes nothing. A zero-HP transition is reported only once.
- Player, NPC example and object take changes independently. Scenery with no HP cannot be damaged.
- Change maps and resume a wounded character with partially spent mana. A second restore gives no free recovery. The HUD follows the restored state.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- world_manager world_changes world_snapshot save_exit ui_theme
```

## Documentation

Document resource ownership and the boundary between depletion and final death. Update [combat.md](../../docs/combat.md), [attributes.md](../../docs/attributes.md), [architecture.md](../../docs/architecture.md).
