# 18.3 · Reveal and operate a hidden lever

[18 · Examination and discoveries](index.md)

**Depends on** — [18.1](../018-discoveries/step-1.md)

## Implementation

Use one extinguishable fireplace and a nearby optional passage in Ashwick. Examine the cold hearth to reveal Pull lever. The player chooses when to pull it. Use a stable reference to the affected gate. Opening it must update the normal route and targeting rules. Keep Light and Extinguish available according to fixture state.

Persist discovery and operation separately. If the linked gate is unloaded, store the change against its placement and reconstruct it when loaded. Never depend on a scene node path. This example does not require the dungeon generator.

## Acceptance checks

- Looking at the menu, lighting the hearth or abandoning the approach cannot open the gate. The lever appears only after discovery and is usable under its stated conditions.
- Save before discovery, after discovery and after pulling. Each reload restores the corresponding state, including collision and route availability.
- Operate twice or revisit after streaming. The gate cannot reverse or replay a one-time result accidentally.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- furniture_hearth door interaction_sim navigation_search world_changes ashwick_journey
```

## Documentation

Describe the hidden action, its conditions and the persistent passage. Update [interactions.md](../../docs/interactions.md), [ashwick.md](../../docs/ashwick.md).
