# 34.3 · Bind learned skills and two quick consumables in play

[34 · Learning abilities and using a loadout](index.md)

**Depends on** — [22.2](../022-equipment/step-2.md), [34.2](step-2.md)

## Implementation

Connect the real learned list and active grants to [the loadout](../../docs/progression.md#128-controls-and-loadout) from 29.7. Provide one weapon attack, four active slots and two quick consumable references into the backpack. Persist references and cooldowns. Revalidate identity and eligibility on use. A quick slot owns nothing and cannot consume from storage.

Show disabled skills and missing requirements. Preserve ability cooldowns on reassignment and honor the existing three-second interruption rules. Use the same command paths for mouse, touch and optional shortcuts.

## Acceptance checks

- Assign a targeted, area and self ability. Preview the actual shape, cancel targeting and verify ordinary context actions still work. Check narrow desktop and both mobile orientations.
- Interrupt an assignment just before completion by movement, damage or stun. Save during reassignment and resume once. Restoring a previous assignment never clears its cooldown.
- Move, deposit, exhaust or lose a bound stack. No quick action can consume an unrelated replacement or stored unit. Use two potions in succession and verify independent expiry without a cooldown.
- Change gear and restore a saved loadout twice. Inactive abilities keep their slots and ranks. Switch characters with different bindings and verify isolation.

## Verification

Add regression tests for these cases. Run them with the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory_view character_panel combat_hit interaction_sim ui_theme world_snapshot save_exit
```

## Documentation

Record the binding, interruption and recovery controls. Update [progression.md](../../docs/progression.md), [controls-and-camera.md](../../docs/controls-and-camera.md), [platforms-and-ui.md](../../docs/platforms-and-ui.md), [combat.md](../../docs/combat.md).
