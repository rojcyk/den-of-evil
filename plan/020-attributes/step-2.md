# 20.2 · Show the player their character values

[20 · Character attributes and statistics](index.md)

**Depends on** — [20.1](../020-attributes/step-1.md)

## Implementation

Add a character panel to the existing HUD. Show the five effective attributes, their base values and a readable breakdown of contributions. Indicate which values qualify for equipment. Show only calculated secondary values already supplied by the simulation. Keep future resources and leveling controls out of the panel.

Use existing window behavior and project Theme variations. Rebind the view on map replacement and session restore. Keep the view a reader of statistics.

## Acceptance checks

- A test character with permanent and temporary Strength bonuses sees both the current value and the smaller qualifying value.
- A source added or removed while open updates once. Closing, reopening and returning from the cellar never duplicates rows or resets values.
- At narrow desktop, portrait and landscape sizes, names, values and dismiss controls remain usable. Interacting with the panel never moves the player.

## Verification

Add regression coverage for these cases. Run the new or extended tests alongside the following existing suites.

```sh
godot --headless --script res://tests/run.gd -- inventory_view ui_theme world_manager
```

## Documentation

Explain how to read the panel and qualifying values. Update [attributes.md](../../docs/attributes.md), [platforms-and-ui.md](../../docs/platforms-and-ui.md).
