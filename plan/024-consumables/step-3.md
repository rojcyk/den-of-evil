# 24.3 · Preserve a temporary effect on the gameplay clock

[24 · Consumables and timed effects](index.md)

**Depends on** — [24.1](../024-consumables/step-1.md)

## Implementation

Use a test consumable that grants a timed attribute contribution. Extend the gameplay clock from [24.1](step-1.md). Keep its source, affected owner, effect data and remaining duration with the simulation. Advance once per unpaused gameplay step. Opening Bag or Inventory leaves the clock running. Saving or pausing freezes it. Restore the remaining duration with the consumed stack.

Prove one active effect at a time for this attribute test item and safely reject a duplicate. Confirm that health and mana potion doses still stack independently. Leave broader passive and light reapplication rules separate.

## Acceptance checks

- Observe a temporary bonus in the stat calculation. It cannot satisfy a permanent equipment requirement. Expiry removes only that contribution.
- Switch floors with part of the duration left. Pause, resume, save and restart after a real-world delay. No time passes offline, and there is no second application.
- Distinguish a view unloading from the player leaving a floor. Use the [inactive floor rules](../../docs/dungeon.md#one-active-dungeon). A departed floor freezes while a released view on the active floor changes no timers. Restore the travelling player’s remaining time independently of scene construction.
- After repeated transitions there is one expiry, no stranded timer on a freed scene and no late effect on a replacement actor.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory world_manager world_snapshot save_exit
```

## Documentation

Explain simulation time, source removal, persistence and the limited test policy. Update [attributes.md](../../docs/attributes.md), [combat.md](../../docs/combat.md), [architecture.md](../../docs/architecture.md).
