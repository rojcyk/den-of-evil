# 24.1 · Use a consumable exactly once

[24 · Consumables and timed effects](index.md)

**Depends on** — [19.2](../019-item-instances/step-2.md), [21.1](../021-health-and-damage/step-1.md)

## Implementation

Add **Use** to the context menu for eligible items in [Bag](../../docs/platforms-and-ui.md#bag-and-inventory). Deliver a minor health potion and a mana potion with configurable recovery amounts and durations and a small fixed supply. Revalidate the selected item, target, character state and effect at commit. Consume one unit immediately and register a [timed dose](../../docs/economy.md#potions) before any observer can save. Reject a no-op at full capacity without consuming anything.

Extend the existing [resource pools](../../game/characters/resource_pools.gd) with timed recovery owned by [PlayerSession](../../game/world/player_session.gd). Use the existing fractional gain operations on each tick. Drinking has no cooldown, wind-up or instant pool gain. Store each dose on the player with its resource, remaining recovery and time. Apply fractional recovery once per unpaused simulation step. Concurrent doses add their rates and expire independently. Reuse this clock in [24.3](step-3.md). Use the same command for clicking and tapping. Preserve Take, Drop and container actions. Leave hotkeys, prices and portal casting for later.

## Acceptance checks

- Use one from a stack and the final one from a slot. The effect begins immediately and recovery proceeds over time, capped at the pool maximum. Test HP and mana separately and together.
- With at least 100 HP missing, drink two 50 HP doses lasting five seconds each, two seconds apart. Verify 20 HP recovered by second two, 80 by second five and 100 by second seven. Restart at second four. Pause, travel, restore twice and confirm identical expiry and totals without offline recovery.
- At full health, after a slot swap or after cancelling, neither the pool nor the stack changes. A double input on the last unit applies once.
- Restore partway through a dose while already at the pool cap. Prevent overfill, a banked instant gain or revival after a final death. Recheck death integration in 29.6 and 32.1.
- Save from a change notification and restart. Pool, active doses, slot and HUD agree. Carrying unused supplies across maps never activates them.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- resource_pools vitals_checkpoint inventory inventory_view world_manager world_snapshot save_exit
```

## Documentation

Document Use, stacking, refusal feedback and how to obtain the sample potions. Update [economy.md](../../docs/economy.md), [items-and-loot.md](../../docs/items-and-loot.md), [attributes.md](../../docs/attributes.md).
