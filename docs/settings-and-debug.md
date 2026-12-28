# Settings, pause and debug tools

Separate player-facing preferences from developer diagnostics. The core settings system loads and saves configuration. Internal modules can contribute preferences for their own features.

## Player controls and pause

The player can switch between walking and running during play. Graphics and audio options belong to player-facing settings when those features are available. The character collision override is a debug tool.

**Only opening Settings pauses gameplay.** Use the gear at the bottom of the left menu to open Settings. This modal dialog starts centered when space permits. Moving it keeps the game paused and the gear accessible. Clicking or tapping the dimmed backdrop does nothing. While Settings is open, movement, enemies, attacks and gameplay timers stop. Use the gear, × or Escape to close Settings and resume play along the same route.

Opening inventory, equipment, a loot bag or a context menu leaves the world running. The player can still be attacked while managing items.

## Window positions

Release a [window's title bar](platforms-and-ui.md#movable-windows) after dragging to save its position across restarts. Settings and Inventory each remember their own position. Every openable container shares one position, so moving a chest window also sets where the next container opens.

Settings, Inventory and containers stop at the right edge of the left menu along its full height. You can drag them flush with the top, right and bottom of the screen. Reopening a window or resizing the game keeps it on screen and clear of the menu, even with an older saved position. These adjustments preserve the saved position.

### Inventory window

Inventory and the container start side by side or one above the other, depending on the available space. Drag either window over the other without moving its neighbor. A newly opened container comes to the front. Click or tap a visible part of either window to bring it forward. If one window completely covers the other, drag the front window aside.

On narrow portrait screens the standalone bag defaults to the bottom. A covered FPS or elevation readout hides until there is room again.

## Display switches

Each switch takes effect immediately and saves independently between sessions. Changing the display leaves movement and collision unchanged.

| Control | Default | Effect |
| --- | --- | --- |
| Grid | On in debug builds, off in release builds | Show only the lines between tiles. |
| FPS counter | On | Show frames per second beside the left strip. |
| Route line | On | Trace the [remaining route](navigation.md) to the destination. Hiding the line leaves the destination marker visible. |

## Debug collision override

In a debug build, open **Settings** and turn off **Actor collision** to let the player walk through NPCs and enemies. Collision resets to **On** when you restart the game. Other actors keep their own collision rules.

New routes use the current setting. If you change it during a walk, the player finishes the step underway and rechecks the route at the next tile center. Walls, terrain, doors, object footprints and ground-item capacity keep their usual rules. A character in a doorway still prevents the door from closing.

**Check the result.** Place an NPC over a dropped item in a narrow passage. With collision on, the NPC blocks the player. With collision off, the player can enter the tile. The item still occupies the ground slot and the passage walls still block movement. Hiding the grid must leave these results unchanged.
