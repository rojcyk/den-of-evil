# 28.2 · Carry a timed light and see its remaining protection

[28 · Light, darkness and madness](index.md)

**Depends on** — [28.1](../028-light-and-madness/step-1.md), [24.3](../024-consumables/step-3.md), [20.2](../020-attributes/step-2.md)

## Implementation

Use the preferred inventory consumable approach for a candle, torch and lantern. Start a single timed light without occupying a hand slot. A candle slows buildup. A torch stops it with greater reach and shorter life than a lantern. Start with a configurable 15-minute torch example. Until switching is settled, explain and refuse overlapping uses without spending a second item.

Apply active light bonuses when present. Sight distance is distinct from light radius, darkness protection and enemy detection. Show the actual light, remaining gameplay duration and madness in the HUD. Use simulation time for the protection boundary. Keep graphical lights, shadow count, flicker, graphics settings and camera independent of exposure. Restore the active effect without re-consuming the item.

## Acceptance checks

- Demonstrate a candle slowing exposure and the different reach and duration of the torch and lantern. An occupied pair of hands works. A light stops at expiry with clear feedback.
- Inventory time advances the light. Settings, Maps, saving and offline time do not. Switch maps with partial time left and restore twice.
- Compare the same walk and hit with shadows and optional effects on and off. Timers, protection and damage match. The HUD is legible on a narrow phone layout.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory_view furniture_hearth graphics ui_theme world_manager world_snapshot save_exit
```

## Documentation

Explain light use, temporary overlap policy, timers, display and current test values. Update [dungeon.md](../../docs/dungeon.md), [items-and-loot.md](../../docs/items-and-loot.md), [settings-and-debug.md](../../docs/settings-and-debug.md).
