# Settings, pause and debug tools

Separate player-facing preferences from developer diagnostics. The core settings system loads and saves configuration. Internal modules can contribute preferences for their own features.

## Player controls and pause

The player can switch between walking and running during play. The character collision override is a debug tool.

Open **Settings** with the gear at the bottom of the left menu or press **Escape** during desktop play when no other window or menu is open. The window starts centered when space permits. It opens on **General**, with [display switches](#display-switches), audio, language and a collision override in debug builds. Select [Graphics](#graphics) to adjust lighting and surface detail.

Opening Settings pauses movement, attacks and gameplay timers. The scene stays at normal brightness for live previews. Drag the title bar to uncover the view. The transparent backdrop blocks clicks, taps and camera zoom. Use the gear, × or Escape to close Settings and resume the same route. Maps, saving and recovery still dim the scene.

Use the mouse wheel or swipe up to see the rest of a tab. The title bar, close button and **Save and Exit** stay in place while the list scrolls.

**Music** starts at 70% and **Effects** at 80%. Drag a slider to zero to mute it. Each level saves separately from your game progress. Closing Settings resumes [the score or its current quiet interval](audio.md#ashwick).

**Language** currently offers **English** only. The list includes [registered translations](translations.md#add-a-language) when available. Choosing a different language saves the preference separately from character progress and applies it the next time you start the game.

[Maps](world.md#choose-a-map) also pauses the game. Closing it resumes the pending walk or action. Choosing a different map ends the old route and closes any open container. Maps is unavailable during Settings, saving and recovery.

Opening [Character](platforms-and-ui.md#character-window), Bag, Inventory, a loot bag or a context menu leaves the world running. The player can still be attacked while managing items. The [Anvil preview](items-and-loot.md#equipment-preview) pauses play while you dress a separate figure.

## Autosaves

The game saves in the background when you [enter the church archive, change floors or climb back to Ashwick](world.md#descend-through-the-church). It also saves every **120 seconds of play** in Ashwick, the storage cellar and both church floors. Settings and Maps pause the clock. Bag, Inventory and Character leave it running. Display maps and canceled trips do not trigger a save.

If **Autosave failed** appears, play pauses and the last verified save stays intact. **Retry** saves your current progress and resumes play on success. **Return to game** keeps your progress in memory. For desktop recovery options, use **Save and Exit**.

If **Game saved** warns that the game could not remember your chosen folder, the verified copy is already on disk. Use **Open save folder** to find it. On this autosave warning, **Retry** updates only the folder reference. **Return to game** lets you continue.

## Save and Exit

Choose **Save and Exit** in Settings. Closing the desktop game window during play starts the same save. The game finishes any accepted transfer, cancels an unfinished drag and shows progress in the movable Settings window. Repeated close requests and Escape cannot skip the save.

- **Success.** The desktop game exits. On iOS, wait for **Game saved**, then close the app yourself or choose **Return to game** to keep playing.
- **Save failed.** The game stays paused and keeps the previous save intact. **Retry** checks the same folder again. If its files changed during play, restore the original files first or choose **Save elsewhere…** on desktop. **Return to game** keeps your current progress in memory. If nearby terrain is unavailable, you can walk back to a loaded area and save there.
- **Save elsewhere…** On desktop, choose a folder. The game creates a new subfolder, verifies the save there and exits. On the next launch, it resumes from that subfolder. If the game cannot remember the location, it stays open and offers **Open save folder** so you can find the verified copy. Canceling the folder picker takes you back to the error.
- **Quit without saving** on desktop asks you to confirm that you want to lose progress since the last successful save. **Cancel** returns to the error with the session still paused.
- **Restart.** Even if a region was loading or unloading during the save, you resume at the last tile center reached with the surrounding area ready. An interrupted walk does not resume, and any open chest window stays closed. **Save and Exit** waits for an active autosave and writes your latest progress. Forcing the app to stop can lose changes since the last successful save.

Saving while approaching a hatch or ladder keeps you on the departure map, even while waiting to travel. Select it again after restarting. Saving after the switch keeps you at the destination. The [storage cellar](ashwick.md#storage-cellar) stairs do not trigger an immediate autosave.

**Older saves.** A valid version 1–3 save from the retired yard, Toll Fork or watch vaults resumes at Ashwick’s square with your bag. Items left on those maps remain in the original file and cannot be reached in the current game. Existing Ashwick changes carry over. Version 4 saves also retain the Asset Map’s surviving doors and chest. If a new obstacle covers your saved tile, you return to the square in Ashwick or the entrance aisle in the gallery. If your old Ashwick spot is blocked and the save also contains retired map records, one notice explains both the move and where the old items remain. Displaced drops move intact to nearby free tiles.

In version 5 through 11 saves, the Asset Map can move you or your drops if a character, bush or tree now occupies the saved tile. Older layouts also allow moves for the shrine, cart, smithy, furniture, open grave and church wall sample. Keep the [original checkpoint and its `.keep` marker](architecture.md#upgrading-older-saves) together.

If a save was interrupted, damaged or incompatible, check the message before continuing. **Recover save** loads a verified alternative and can roll back recent progress. If no usable save exists, **Start new game** begins fresh and keeps the existing files. **Retry** checks again after a read or folder error. On desktop, **Quit** or closing the window at a load prompt leaves the files untouched.

If the folder you chose is unavailable, reconnect it and choose **Retry**. On desktop, **Use original folder…** lets you switch back after a warning. This can load older progress or start a new game if the original folder is empty. The alternate save stays intact.

If **Cannot start** appears, the starting map failed to load. After repairing the map files, choose **Retry** to start again.

Display preferences and window positions save separately as you change them. Recovering a [game checkpoint](architecture.md#checkpoint-storage-and-recovery) leaves those preferences alone.

## Window positions

Release a [window's title bar](platforms-and-ui.md#movable-windows) after dragging to save its position across restarts. Settings, Maps, Character, Bag and Inventory each remember their own position. Every openable container shares one position, so moving a chest window also sets where the next container opens.

These windows stop at the right edge of the left menu along its full height. You can drag them flush with the top, right and bottom of the screen. Reopening a window or resizing the game keeps it on screen and clear of the menu, even with an older saved position. These adjustments preserve the saved position.

### Inventory window

[Bag and Inventory](platforms-and-ui.md#bag-and-inventory) open together. A container replaces Inventory beside Bag. The windows start side by side or one above the other, depending on the available space. Drag either window over the other without moving its neighbor. A newly opened container comes to the front. Click or tap a visible part of either window to bring it forward. If one window completely covers the other, drag the front window aside.

On narrow portrait screens the standalone bag defaults to the bottom. A covered FPS or elevation readout hides until there is room again.

## Display switches

These controls on **General** take effect while Settings is open. The game saves each change immediately in the current settings file, independently of game checkpoints. Changing the display leaves movement, collision and selection unchanged.

| Control | Default | Effect |
| --- | --- | --- |
| Grid | On in debug builds, off in release builds | Show the lines between tiles and reveal the **Grid opacity** slider. Turning Grid off hides both and keeps the chosen opacity. |
| Grid opacity | 100% | Drag from 0% to 100% in five-point steps to preview the lines. At 0% the lines disappear while Grid stays on and the slider remains available. |
| FPS counter | On | Show frames per second beside the left strip. |
| Route line | On | Trace the [remaining route](navigation.md) to the destination. Hiding the line leaves the destination marker visible. |
| Player outline | On | Draw a [thin outline](graphics.md#player-outline) around the parts of the player hidden by scenery. Walls and bridges stay opaque either way. |

## Graphics

Open **Settings → Graphics** and drag the window aside to compare the same view as you adjust it. Each setting has its own row. Turn on an effect to reveal its controls directly below it. Turning it off hides those controls and remembers their values.

| Group | Control | Default | Effect |
| --- | --- | --- | --- |
| Image | Base brightness | 45% | Set the brightness of painted surfaces from 40% to 100%. Look beyond the reach of lanterns and fires. |
| Image | [Anti-aliasing](graphics.md#anti-aliasing) | Off | Choose **MSAA 2×** or **MSAA 4×** to smooth model edges, or **SMAA** to smooth the rendered image. |
| Art style | Pixel textures | On | Apply the [Pixel finish](ashwick.md#pixel-finish) to the traveller, terrain, scenery and drops. |
| Art style | [Cel shading](graphics.md#cel-shading) | Off | Give the traveller, scenery and drops distinct bands of light and shade. |
| Art style | Cel intensity | 100% | Strengthen the contrast between bands and darken the outlines. |
| Art style | Outline thickness | 1 px | Choose 0–3 pixels in one-pixel steps. At 0 px the bands remain. The gold [Player outline](#display-switches) works independently. |
| Shadows | Cast shadows | On, 85% | Adjust shadows cast by daylight and by the traveller under hooded lanterns. |
| Shadows | Shadow color | `#706960` | Tint daylight shadows on the ground. Lantern shadows, figures, props and contact shading keep their own colors. |
| Shadows | [Contact shadows](graphics.md#contact-shadows) | On, 55% | Darken the ground at the base of the well and under furniture legs, sacks and barrels. |
| Shadows | [Ambient occlusion](graphics.md#ambient-occlusion) | On, 50% | Shade tight corners and creases where visible surfaces meet. |
| Effects | [Light bloom](graphics.md#light-bloom) | On, 35% | Soften the edges of lantern glass, hearth flames and altar candles. |
| Effects | [Film grain](graphics.md#film-grain) | On, 20% | Add fine moving grain over the 3D scene. The pattern holds still in Settings, so resume play to see the motion. |

Percentage sliders move in five-point steps. Each intensity ranges from 0% to 100%. At zero the effect stops and its controls stay visible. For cel shading this stops both the bands and the outlines.

On narrow screens the intensity sliders keep each effect's name, such as **Cel**, **Contact** or **Bloom**, even when its switch scrolls out of view. Other labels shorten to **Brightness**, **Outline** and **Color**. Open the color picker to see the hex value.

With **Cast shadows** on, select the color swatch. Pick a hue on the strip and drag in the square, or enter a six-digit RGB hex value and press Enter. Watch the ground change as you adjust the color. Click or tap outside the picker to close it and save the color. **Reset** restores the warm default without changing intensity.

Changes preview immediately while play is paused. The game remembers each graphics preference across maps and restarts, separately from game progress.

## Debug collision override

In a debug build, open **Settings** and turn off **Actor collision** to let the player walk through NPCs and enemies. Collision resets to **On** when you restart the game. Other actors keep their own collision rules.

New routes use the current setting. If you change it during a walk, the player finishes the step underway and rechecks the route at the next tile center. Walls, terrain, doors, object footprints and ground-item capacity keep their usual rules. A character in a doorway still prevents the door from closing.

**Check the result.** Place an NPC over a dropped item in a narrow passage. With collision on, the NPC blocks the player. With collision off, the player can enter the tile. The item still occupies the ground slot and the passage walls still block movement. Hiding the grid must leave these results unchanged.
