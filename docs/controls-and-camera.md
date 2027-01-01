# Controls and camera

Use the mouse on Windows and macOS and touch on iOS. The player points to a destination or target. Both input methods issue the same [movement](navigation.md) and [interaction](interactions.md) commands. Direct keyboard movement is outside the initial control scheme.

## Input mapping

The working bindings follow the Old School RuneScape interaction model. The same action should be reachable in a narrow desktop window, on a landscape phone and on a portrait phone. All actions needed for play must remain accessible with the primary input device.

| Intent | Desktop | iOS |
| --- | --- | --- |
| Move to a tile | Left click the visible floor | Tap the visible floor |
| Perform a target's default action | Left click the target | Tap the target |
| Show contextual actions | Right click | Long press |
| Attack [Ashwick's zombie](ashwick.md#graveyard-sword-practice) or the [Grave Watch skeleton](combat.md#play-grave-watch) | Left click the target | Tap the target |
| Restore the zombie at zero HP | Right click and choose **Reset** | Long press and choose **Reset** |
| Deliberately attack a damageable object | Right click and choose **Attack** | Long press and choose **Attack** |
| Stop repeating an attack | Click open ground or choose a different action | Tap open ground or choose a different action |
| Show [ground item names](items-and-loot.md#ground-items-and-pickups) | Hold either Alt key | — |
| Open or close [Bag and Inventory](items-and-loot.md#inventory-and-chest-contents) | Click the backpack | Tap the backpack |
| [Equip or replace gear](items-and-loot.md#equipment-slots) | Right-click in Bag and choose **Equip**, or drag to an Inventory slot | Hold in Bag and choose **Equip**, or drag with one finger to an Inventory slot |
| Remove gear | Click a worn piece and choose **Unequip** | Tap a worn piece and choose **Unequip** |
| Open or close [Maps](world.md#choose-a-map) | Press M or click the folded map below the backpack | Tap the folded map below the backpack |
| Open or close [Character](attributes.md#read-the-character-panel) | Press C or click the hooded traveller below Maps | Tap the hooded traveller below Maps |
| Open or close [Settings](settings-and-debug.md#player-controls-and-pause) | Press Escape or click the gear at the bottom left | Tap the gear at the bottom left |
| Move [Bag, Inventory, a container, Character, Maps or Settings](platforms-and-ui.md#movable-windows) | Drag the title bar | Drag the title bar with one finger |
| Orbit the player | Hold the middle mouse button and drag horizontally, or use the Left and Right arrows | Horizontal swipe |
| Tilt the view | Hold the middle mouse button and drag vertically, or use the Up and Down arrows | Vertical swipe |
| Zoom in or out | Scroll wheel | Pinch |
| Switch between walking and running | Click the toggle | Tap the toggle |
| Replace a pending action | Issue a new command | Issue a new command |

Use **×** to close Character, Maps or Settings. On desktop, Escape first cancels an active drag or dismisses the current menu or window. With nothing to dismiss during play, it opens Settings on **General**. Press Escape again to resume. Save and recovery prompts cannot be dismissed with Escape. Change the Character and Maps shortcuts under **Project Settings → Input Map** using `toggle_character` and `toggle_maps`.

Release Alt to hide ground item names. If both Alt keys are down, the names stay visible until you release both. Change the binding under **Project Settings → Input Map** using `show_ground_items`.

Edit the four `camera_orbit_*` and `camera_tilt_*` actions in **Project Settings → Input Map** to change the arrow bindings. A press starts camera motion only if the UI passes it through. Releasing the key stops the input even over a control.

World actions and item inspection use a 450 ms hold. Keep [TouchFilter](../game/touch_filter.gd) after the HUD in the main scene so it receives input first, including during pause. It consumes the extra long-press notification that iOS can send for an existing contact. The original gesture keeps its target and release.

### Planned villager controls

For an ally or neutral villager, right click or long press to see available social actions, including **Talk**, **Trade** and **Examine**. Leave **Attack** out of that list. To initiate a direct attack, first select **Attack** in the interaction menu, then click or tap the intended villager. Cancel targeting before choosing a victim to leave the relationship untouched.

Clicking or tapping a hostile NPC starts the ordinary repeating attack. A conversation or trade command selected before the NPC turned hostile cancels safely. It cannot turn into an attack on arrival. [Collateral damage](combat.md#collateral-damage) still applies without explicit selection.

### Grave Watch controls

As in [Ashwick's graveyard](ashwick.md#graveyard-sword-practice), one selection starts the repeat command. There is no need to hold the button or finger down. The watchman's menu also offers **Examine**. Doors and chests keep their normal primary action. After HP reaches zero, **Attack** disappears.

The marker shows the target's remaining HP and the outcome of each swing. It shifts away from the head and controls when space is tight. This ground-only scene hides the elevation readout. **Retry** starts the encounter over. **Save and Exit** keeps the current swing for the next launch of this scene.

## Camera behavior

Keep the player centered as the character moves. The camera can orbit continuously in either direction. Camera gestures change the view without changing the route, target or movement speed.

On desktop, drag up with the middle mouse button or hold Up to lower the camera to 22.5° above the ground. Drag down or hold Down to raise it to 90° directly overhead. You can still rotate the view while looking straight down. The perspective camera keeps the same focal length and zoom throughout the tilt.

Scroll up to zoom in or down to zoom out. A close-up can reach four times the starting scale. Resizing normally changes how much of the world you see at the same scale. Short windows limit zoom to keep the standing hero in frame. Enlarge the window again without scrolling to restore your chosen zoom.

Selecting the [Asset Map](ashwick.md#asset-map) aligns the camera with the rows. You can still orbit, tilt and zoom. Returning to Ashwick restores the horizontal angle you used before entering the gallery during that session.

The [horizon](graphics.md#streaming-horizon) follows the player. At a shallow angle or wide zoom, distant ground and objects fade out between 22 and 29 tiles away. Zooming out leaves that distance unchanged. Click or tap closer ground to bring the next stretch of road into view.

Distinguish a tap from a swipe, pinch or long press. For example, lifting a finger after orbiting the camera should not send the player walking. Choosing a menu action or pressing the run toggle should not also select the ground behind the UI.

## Selection feedback

In the [yard bridge fixture](world.md#cross-the-bridge), clicking or tapping the deck from overhead selects the deck, even over the [player outline](settings-and-debug.md#display-switches). To select the road below, tilt or orbit until you can see the road and aim there. The hover highlight and destination marker each appear only on their own floor.

Use subtle feedback for the destination and interactable targets, with hover feedback where a pointer is available. Touch users must be able to choose actions without hovering. The [Grid switch](settings-and-debug.md#display-switches) shows or hides grid lines without affecting hover feedback or the destination marker.

**Check the result.** Approach a chest, orbit and zoom while moving, then use an alternate action. Repeat after rotating the phone or resizing the desktop window. The same target should remain selectable under the current camera view.
