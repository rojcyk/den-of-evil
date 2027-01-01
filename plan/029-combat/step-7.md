# 29.7 · Cast manual skills and resolve their areas

[29 · Combat, skills and effects](index.md)

**Depends on** — [29.5](step-5.md), [24.1](../024-consumables/step-1.md)

## Implementation

Add data-defined target rules, range, shapes, preparation, execution, recovery, mana, cooldown, typed damage and effects. Exercise ordinary, instant and channeled skills with real controls in the 29.3 scenario. Reuse its command state. Give an ability priority and resume the original attack only if still valid and no new order superseded it. Check the actual restrictions on each action. Keep casting speed independent of attack speed.

Use fixed learned skills in the [planned loadout](../../docs/progression.md#128-controls-and-loadout) for this scenario. Check eligibility at use. An unavailable skill keeps its slot and rank. Reassigning a slot cannot clear a cooldown. Leave manuscript acquisition and the passive tree to progression work.

Use [map geometry](../../docs/grid-and-occupancy.md) for line of sight, elevation and selection. Cover self, single, circle, cone, line, arc, ring and persistent ground. Return a stable set of target IDs per impact or scheduled pulse. Apply collateral to allies, villagers, enemies and damageable objects. Feed each through 29.2 separately. Hand moving shots and limited chains to [29.8](step-8.md).

Commit ordinary costs and cooldown once at execution. Pay channels as they run. Persist the remaining action, cooldown, area, next pulse and original command. Keep presentation and camera picking separate from simulation decisions.

## Acceptance checks

- Reassign an active slot. Interrupt it separately with movement, damage and stun just before three seconds. Each cancellation preserves the old assignment. A full three seconds commits the change once. Swapping back never clears the ability's cooldown.
- Cancelling preparation by movement or stun costs nothing. Ordinary damage interrupts a channel but leaves an ordinary cast and chest opening intact. Silence prevents spells. Drinking immediately starts gradual recovery. Two doses can overlap without a cooldown. No free cast with insufficient mana.
- An evaded or ineffective released cast gets no refund. Pause, restore during a channel and save after a pulse. Compare mana, cooldown, hit IDs and next pulse with a continuous run.
- An area component that hits one target still uses only the area bonus. A direct strike and separate blast check independently. Apply family bonuses only to matching recipients.
- Test each shape at its boundary and on disconnected elevations. Three cells of one large target yield one hit per pulse. A friendly actor and a chest in the area take independent hits. Scenery and loose items take none.
- Reissue a move order during the skill. The old attack stays cancelled. With no replacement command it resumes against the same target. Verify selection and cancellation by mouse and touch.

## Verification

Add casting, interruption and area-selection coverage. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- interaction_sim layered_world footprint inventory chest world_snapshot save_exit
```

## Documentation

Record skill fields, controls, shape boundaries and repeat attack behavior. Update [combat.md](../../docs/combat.md), [controls-and-camera.md](../../docs/controls-and-camera.md), [interactions.md](../../docs/interactions.md).
