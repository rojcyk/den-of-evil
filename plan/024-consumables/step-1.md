# 24.1 · Use a consumable exactly once

[24 · Consumables and timed effects](index.md)

**Depends on** — [19.2](../019-item-instances/step-2.md), [21.1](../021-health-and-damage/step-1.md)

## Implementation

Add Use to eligible inventory items. Deliver a minor health potion and a mana potion with configurable amounts and a small fixed supply. Revalidate the selected item, target, character state and effect at commit. A successful use consumes one unit and applies the effect before any observer can save. Reject a no-op at full capacity without consuming anything.

Use the same command for clicking and tapping. Preserve Take, Drop and container actions. Leave hotkeys, combat interruption, potion cooldowns, vendor prices and portal casting for later.

## Acceptance checks

- Use one from a stack and the final one from a slot. The pool increases by the correct amount and never exceeds its maximum.
- At full health, after a slot swap or after cancelling, neither the pool nor the stack changes. A double input on the last unit applies once.
- Save from a change notification and restart. Pool, slot and HUD agree. Carrying supplies across maps never activates them.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory inventory_view world_manager world_snapshot save_exit
```

## Documentation

Document Use, refusal feedback and how to obtain the sample potions. Update [items-and-loot.md](../../docs/items-and-loot.md), [attributes.md](../../docs/attributes.md).
