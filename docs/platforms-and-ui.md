# Platforms and responsive UI

Den of Evil targets **Windows, macOS and iOS**. Use Godot 4 with the [Mobile renderer](graphics.md) initially on all three platforms. The renderer name does not limit the game to phones.

| Platform | Input | Required layouts |
| --- | --- | --- |
| Windows | Mouse | Freely resizable desktop window, from small and narrow to full monitor width |
| macOS | Mouse | The same range of desktop window sizes and shapes |
| iOS | Touch | Portrait and landscape, including changes during play |

The [frame rate targets](graphics.md#frame-rate-targets) apply across these layouts, including narrow desktop windows and both phone orientations.

## Layout follows the available space

Choose the arrangement of panels, menus and controls from the available viewport. Choose [input behavior](controls-and-camera.md) from the device. A narrow desktop window can use the same compact arrangement as a phone in portrait while retaining mouse controls.

Keep the player centered and preserve usable world space. On resize or rotation, keep important controls reachable, fit context menus inside the visible area and update where pointer or touch positions land in the world. The UI can rearrange panels as space changes.

Layout changes must preserve gameplay state. Resizing during a walk should not replace its destination. Changing orientation while inspecting an item should not trigger a pickup or change the [pause state](settings-and-debug.md).

## Layout checks

- On each desktop platform, resize from a small narrow window to a wide window and back. Check the camera center, tile selection, action menu and walk/run toggle.
- On iOS, rotate in both directions while moving, with a context menu open and with Settings open. Check the control positions and resume behavior.
- Compare the same action on the same target across layouts. Differences in available screen space must not change its range or outcome.
