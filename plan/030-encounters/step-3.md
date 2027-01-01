# 30.3 · Bind a gated encounter to a floor and a portal escape

[30 · NPCs, destruction and encounters](index.md)

**Depends on** — [26.4](../026-dungeon-lifecycle/step-4.md), [26.5](../026-dungeon-lifecycle/step-5.md), [27.3](../027-floor-generation/step-3.md), [30.2](step-2.md)

## Implementation

Resolve a generated encounter marker by stable run, floor and placement identity. Store the chosen definition, area-derived or authored level, rank, modifiers, one-time effects and outcome independently from its view. Exercise an authored Boss gate and a separate Unique record in a reproducible test seed. For production characters follow [individual encounters](../../docs/monsters.md#individual-encounters), including distinct models, names and authored values. Keep stand-ins confined to test fixtures. Use a fixed reward and a test route unlock.

Bind the gate to final victory. Test the required first passage with a shortcut present. Preserve the encounter when unloading, using stairs, or saving. Record a Unique or Boss defeat, rewards, permanent progress and the autosave together.

Allow a three-second Scroll of Escape during the fight. Successful escape retires the entire run. Discard its pending attacks, projectiles, boss effects and phase state. Applied player effects obey their own lifetimes. Commit the travel, spent scroll, retirement and checkpoint together. An unconfirmed victory grants nothing.

## Acceptance checks

- Reload mid-fight with the same wound, phase and spent effects. Retreating within the map cannot heal a boss for free. The first gate cannot be bypassed or broken as an ordinary door.
- Movement, damage and stun each interrupt the portal, including damage on the last casting tick. A failed transfer preserves scroll and boss HP. Success returns to Ashwick, spends one scroll and closes the run. No victory, reward or new route is issued.
- Escape with a player projectile and pending Burning on the boss. Re-enter immediately and after a restart. Expect a new run and an opening-phase boss at full HP with no inherited effects. Compare a failed cast and a stair departure, which preserve the same encounter and floor-local effects.
- In a fresh instance, win and revisit the boss in that same instance. Only final defeat opens the gate and records the configured reward and unlock once. Restore after an interrupted write and after a successful autosave. Revisit from both directions without respawn.
- Check distinct markers on the same floor and same coordinates in a different run. Persist permanent earned access separately. Fight again when walking to the gate in a fresh campaign run. An already earned later waypoint can bypass the fight. Keep the interval configurable.

## Verification

Add seeded encounter, portal and autosave tests including interrupted travel and event replay. Run the new or extended coverage alongside these regression suites.

```sh
godot --headless --script res://tests/run.gd -- church_descent dungeon_run dungeon_travel dungeon_preparation world_changes world_snapshot world_manager save_exit
```

## Documentation

Record the test seed, encounter ownership, gate checks and successful escape commit. Update [monsters.md](../../docs/monsters.md), [dungeon.md](../../docs/dungeon.md), [combat.md](../../docs/combat.md), [architecture.md](../../docs/architecture.md), [world-plan.md](../../docs/world-plan.md).
