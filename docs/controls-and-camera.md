# Controls and camera

Use the mouse on Windows and macOS and touch on iOS. The player points to a destination or target. Both input methods issue the same [movement](navigation.md) and [interaction](interactions.md) commands. Direct keyboard movement is outside the initial control scheme.

## Input mapping

The working bindings follow the Old School RuneScape interaction model. The same action should be reachable in a narrow desktop window, on a landscape phone and on a portrait phone.

| Intent | Desktop | iOS |
| --- | --- | --- |
| Move to a tile | Left click on the ground | Tap the ground |
| Perform a target's default action | Left click the target | Tap the target |
| Show contextual actions | Right click | Long press |
| Orbit the player | Middle mouse button and horizontal drag | Horizontal swipe |
| Tilt the view | Middle mouse button and vertical drag | Vertical swipe |
| Zoom in or out | Scroll wheel | Pinch |
| Switch between walking and running | Click the toggle | Tap the toggle |
| Replace a pending action | Issue a new command | Issue a new command |

An alternate desktop cancel binding such as Escape is a possible convenience. All actions needed for play must remain accessible with the primary input device.

## Camera behavior

Keep the player centered as the character moves. Allow a full horizontal orbit around the character, constrained vertical tilt, and zoom in both directions. Camera gestures change the view without changing the route, target or movement speed.

Distinguish a tap from a swipe, pinch or long press. For example, lifting a finger after orbiting the camera should not send the player walking. Choosing a menu action or pressing the run toggle should not also select the ground behind the UI.

## Selection feedback

Use subtle feedback for the destination and interactable targets, with hover feedback where a pointer is available. Touch users must be able to choose actions without hovering. The full grid is a separate [debug overlay](settings-and-debug.md).

**Check the result.** Approach a chest, orbit and zoom while moving, then use an alternate action. Repeat after rotating the phone or resizing the desktop window. The same target should remain selectable under the current camera view.
