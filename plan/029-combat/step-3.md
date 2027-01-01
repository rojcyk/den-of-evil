# 29.3 · Play a repeating melee attack

[29 · Combat, skills and effects](index.md)

**Depends on** — [17.2](../017-entities/step-2.md), [29.2](step-2.md)

## Implementation

Build a repeatable, isolated scenario using normal world input, a controllable character and a moving damageable target. Record how to launch it. Route Attack from [picking](../../game/world/world_pointer.gd) through InteractionController and GridWalk. Keep Examine, Open and ordinary walking intact. Initiating against a non-hostile actor or object requires deliberate Attack.

Approach, face, wind up, validate again, execute once, recover and follow only the original target. Use [one-tile reach](../../docs/combat.md#reach-projectiles-and-areas) to the nearest occupied part on a connected surface. Advance action phases in the existing fixed step. Store command identity, target, committed phase, remaining time and earliest next start. Preserve cadence across movement and animation cancellation. Stop on invalid route, death, action restriction or replacement.

Show a readable preparation, contact and recovery. Distinguish a miss, evasion, block and zero damage using the committed outcome. Include at least one real input path in the regression.

## Acceptance checks

- Attack from each adjacent direction and the edge of a large target. Fail across a shut door, a blocked corner or the wrong floor. Moving away during preparation cannot grant a free hit.
- 1.2 attacks per second with +20% and +30% gives 1.8. Compare attack start ticks at different render rates. Cancelling recovery cannot start the next attack early. Ordinary damage alone leaves preparation intact.
- Follow a moving target, then block its route or remove it. A nearby second target is never auto-selected. Move explicitly to cancel.
- Pause, unload and resume during preparation and after contact. Each swing deals damage at most once. At zero HP the controlled target stops accepting attacks. Verify readable feedback on mouse and touch.

## Verification

Add an attack timing suite and a repeatable manual playthrough of the isolated map. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim footprint navigation_search layered_world door region_stream save_exit
```

## Documentation

Document the launch command, controls, fixed-step ordering and cancellation rules. Update [combat.md](../../docs/combat.md), [controls-and-camera.md](../../docs/controls-and-camera.md), [navigation.md](../../docs/navigation.md), [architecture.md](../../docs/architecture.md).
