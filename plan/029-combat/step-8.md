# 29.8 · Launch, intercept and resume projectiles

[29 · Combat, skills and effects](index.md)

**Depends on** — [29.7](step-7.md), [19.2](../019-item-instances/step-2.md)

## Implementation

Use the same release check for automatic ranged attacks and manual shots. Predict an ordinary attack's intercept using target motion and projectile speed at release. Keep its trajectory fixed. Only explicit homing can steer. Check the entire travelled segment on each fixed tick against actors, doors, walls, solid obstacles and elevation. Resolve contacts in travel order with a stable tie break. Roll evasion only after contact. Apply impact areas through 29.7.

Track speed, remaining distance, position, direction, source and target identity, hit history, piercing and remaining additional chain targets. Carry 29.4 ancestry. Continue piercing along the path and redirect chains only to eligible targets. End on stopping contact or range exhaustion. Keep bouncing, projectile radius and timed chain expiry out.

Ordinary ammunition is unlimited. Validate and spend special ammunition through the existing item owner in the same commit as release, mana and cooldown. Persist flight independently of the shooter view, including the release outcome and random state.

## Acceptance checks

- Lead a walking target across a corridor. A turn evades an ordinary arrow while a homing shot can follow. Neither passes through a closed door. A faster-than-one-tile step still hits an intervening actor. Test exposed balcony and solid ceiling.
- Prove that a geometric miss spends no evasion roll. Test piercing order, two additional chain targets at most, no repeated hit from the same crossing and exhaustion of range without contact.
- Cancel before release, then miss after release. Only the released special shot spends one unit. No special shot launches with an empty stack.
- Kill the shooter after release. Under the [committed attack rule](../../docs/combat.md#reach-projectiles-and-areas), resolve the shot against a still-valid recipient with the original attribution. Prevent a second charge or a new shot from the dead source. Test a target leaving the floor and a different actor reusing its local ID elsewhere.
- Leave the floor while a released shot travels. It resumes at the same position on return with no catch-up. Retiring the run discards it without affecting anyone in a new run.
- Save mid-flight, unload the shooter view and restore twice. Compare trajectory, intercepted target, hit order, next roll and costs with uninterrupted play. A stale target on another floor cannot be hit.

## Verification

Add a projectile suite with deterministic moving targets and test the rendered shot against the hit log. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- layered_world door region_stream item_instances inventory world_snapshot save_exit
```

## Documentation

Document launch, collision order, chain bounds and restored flight state. Update [combat.md](../../docs/combat.md), [items-and-loot.md](../../docs/items-and-loot.md), [architecture.md](../../docs/architecture.md).
