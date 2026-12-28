# Settings, pause and debug tools

Separate player-facing preferences from developer diagnostics. The core settings system loads and saves configuration. Internal modules can contribute preferences for their own features.

## Player controls and pause

The player can switch between walking and running during play. Graphics and audio options belong to player-facing settings when those features are available. The character collision override is a debug tool.

**Only opening Settings pauses gameplay.** Use the square gear button in the left strip to open Settings in a modal dialog centered on the screen. Clicking or tapping the dimmed backdrop does nothing. While Settings is open, movement, enemies, attacks and gameplay timers stop. Use the gear, × or Escape to close Settings and resume play along the same route.

Opening inventory, equipment, a loot bag or a context menu leaves the world running. The player can still be attacked while managing items.

## Inventory window

Drag the [Inventory](items-and-loot.md#inventory-and-chest-contents) title bar with the mouse or one finger. Releasing it saves the preferred position with display settings across restarts. Item quantities last only for the current game session.

The panels fit beside the left strip and can exchange sides or stack vertically to stay accessible. On narrow portrait screens the standalone bag defaults to the bottom. Temporary adjustments during resizing or rotation preserve the saved position. If a panel covers the FPS or elevation readout, the readout hides until there is room again.

## Display switches

Each switch takes effect immediately and saves independently between sessions. Changing the display leaves movement and collision unchanged.

| Control | Default | Effect |
| --- | --- | --- |
| Grid | On in debug builds, off in release builds | Show only the lines between tiles. |
| FPS counter | On | Show frames per second beside the left strip. |
| Route line | On | Trace the [remaining route](navigation.md) to the destination. Hiding the line leaves the destination marker visible. |

## Debug collision override

| Control | Default | Effect |
| --- | --- | --- |
| Block movement through NPCs and enemies | On | Turning this off lets the player pass through those characters. Turning it back on restores normal collision. |

The collision override leaves walls, terrain, doors, footprint rules and ground-item capacity intact. Both route planning and actual movement must use the current setting.

**Check the result.** Place an NPC over a dropped item in a narrow passage. With collision on, the NPC blocks the player. With collision off, the player can enter the tile. The item still occupies the ground slot and the passage walls still block movement. Hiding the grid must leave these results unchanged.
