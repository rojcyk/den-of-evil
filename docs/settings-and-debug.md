# Settings, pause and debug tools

Separate player-facing preferences from developer diagnostics. The core settings system loads and saves configuration. Internal modules can contribute preferences for their own features.

## Player controls and pause

The player can switch between walking and running during play. Graphics and audio options belong to player-facing settings when those features are available. The character collision override is a debug tool.

**Only opening Settings pauses gameplay.** Use the square gear button in the left strip to open Settings. This modal dialog starts centered. Moving it keeps the game paused and the gear accessible. Clicking or tapping the dimmed backdrop does nothing. While Settings is open, movement, enemies, attacks and gameplay timers stop. Use the gear, × or Escape to close Settings and resume play along the same route.

Opening inventory, equipment, a loot bag or a context menu leaves the world running. The player can still be attacked while managing items.

## Window positions

Release a [window's title bar](platforms-and-ui.md#movable-windows) after dragging to save its position across restarts. Settings and Inventory each remember their own position. Every openable container shares one position, so moving a chest window also sets where the next container opens.

### Inventory window

Inventory and the container fit beside the left strip. They can exchange sides or stack vertically to avoid overlap. If their saved positions conflict, the last window moved takes priority. Temporary adjustments preserve both preferences. On narrow portrait screens the standalone bag defaults to the bottom. A covered FPS or elevation readout hides until there is room again.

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
