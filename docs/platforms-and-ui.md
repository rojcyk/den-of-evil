# Platforms and responsive UI

Den of Evil targets **Windows, macOS and iOS**. Use Godot 4 with the [Mobile renderer](graphics.md) initially on all three platforms. The renderer name does not limit the game to phones.

| Platform | Input | Required layouts |
| --- | --- | --- |
| Windows | Mouse | Freely resizable desktop window, from small and narrow to full monitor width |
| macOS | Mouse | The same range of desktop window sizes and shapes |
| iOS | Touch | Portrait and landscape, including changes during play |

The [frame rate targets](graphics.md#frame-rate-targets) apply across these layouts, including narrow desktop windows and both phone orientations.

English is the only supported language. Follow the [translation workflow](translations.md) when adding text. Allow room for longer labels and test wrapping with the same Theme, input targets and window constraints.

## Shared UI theme

Edit [default_theme.tres](../game/ui/theme/default_theme.tres) in Godot's Theme editor. The project loads it through `gui/theme/custom`. Set a control's **Theme Type Variation** to reuse a style, including on controls created in code.

| To change | Edit in the Theme |
| --- | --- |
| Window background, border and corners | The `panel` StyleBox shared by `WindowFrame` and `InventoryPanel`. Settings, Character, the action menu, Bag, Inventory and Chest all use this frame without a drop shadow. |
| Window headings | `WindowTitle` for the standard size and `AccentLabel` for the shared gold text. Narrow item panels use `CompactWindowTitle` and `SmallWindowTitle`. |
| Buttons | `ToolbarButton` for the gear, backpack and secondary actions, `SettingsButton` for gear icon colors, `WindowClose` for window close buttons and `PrimaryButton` for Take All, Save and Exit and primary recovery actions. |
| Settings switches | `SettingSwitch` for the CheckButton style, font size and checked and unchecked icons. The icons are embedded DPITexture resources so the project Theme loads before the first asset import. |
| Settings menus | `SettingChoice` for the option button and `SettingMenu` for its popup and row spacing. |
| Settings tabs and effects | `SettingsTabs` for tab styles, `SettingVolume` for sliders and `ShadowPicker` for the compact color picker. |
| Graphics rows | `SettingSection` for headings, `GraphicSwitch` and `GraphicLabel` for main rows, `SettingDetail` for indented controls and `GraphicScroll` for space beside the scrollbar. |
| Bag and container slots, highlights and stack counts | The custom styles, colors and font sizes on `InventoryPanel`. |
| Equipment slots | `GearSlot` for equipped items, `EmptyGearSlot` for silhouettes and `ReservedGearSlot` for the two-handed marker. `GearTarget` and `GearRefusal` highlight drag destinations. |
| Equipment details | `GearValues` for known values, `GearWarning` for the **!** marker and `InactiveGear` for unmet requirements. |
| Character statistics | `CompactWindowTitle` for current attributes, `StatDetail` for the breakdown and qualifying values, and `StatFlow` for spacing between values. |
| Health and mana | `VitalsFrame` around `HealthBar` and `ManaBar`. `MeterInset`, `MeterText` and `MeterLabel` control padding, spacing and text. |

Set the Theme's default font to change the typeface across the UI. Keep placement and responsive layout in the scenes and scripts. Custom drawing reads its styles from the same Theme through the control's `get_theme_*` methods.

## Health and mana meters

Look beside the bottom of the left toolbar for red **HP** and blue **Mana**. Each [meter](../game/ui/vitals.tscn) shows current / maximum. Positive HP rounds up, so 0.2 reads as 1 and only depletion reads as 0. Mana rounds down to at most two decimal places. A balance of 9.996 reads as 9.99 and a positive balance below 0.01 reads as `<0.01`. The [simulation](combat.md#health-and-mana-in-the-current-build) uses the full amounts.

Clicks and taps pass through to the world. The meters widen for long values and can split current and maximum across lines on narrow screens. They hide while a modal is open or a window or menu covers them.

## Layout follows the available space

Choose the arrangement of panels, menus and controls from the available viewport. Choose [input behavior](controls-and-camera.md) from the device. A narrow desktop window can use the same compact arrangement as a phone in portrait while retaining mouse controls.

Keep the player centered and preserve usable world space. On resize or rotation, keep important controls reachable, fit context menus inside the visible area and update where pointer or touch positions land in the world. The UI can rearrange panels as space changes.

Layout changes must preserve gameplay state. Resizing during a walk should not replace its destination. Changing orientation while inspecting an item should not trigger a pickup or change the [pause state](settings-and-debug.md).

## Movable windows

Give every persistent window a draggable title bar and a [remembered position](settings-and-debug.md#window-positions). Use the shared [window header](../game/ui/window_header.gd) for new windows. Context menus and tooltips stay anchored to the action or item that brought them up.

Drag the title bar with the mouse or one finger. A window may cover the character. Escape, a second touch, loss of focus, hiding the window or resizing the viewport cancels the drag without saving a new position. Keep controls reachable on rotation and restore the preferred position when space permits.

### Bag and Inventory

Select the backpack to open **Bag** for carried items and **Inventory** for worn gear. On a roomy desktop, Inventory opens left of the traveller and Bag to the right. At 568 × 320 they sit side by side. At 320 × 568 Inventory sits above Bag. Move each window independently. An automatically placed window leaves room for a saved position where possible. If you move both, both keep their preferred positions even when they overlap.

Each **×** closes one window. Use **Bag** or **Inventory** on the remaining window to reopen the other. Opening a [container](items-and-loot.md#inventory-and-chest-contents) pairs it with Bag instead. A press brings the window forward. A covered slot cannot receive a drop.

In Inventory, the head, body, pants and shoes run down the middle. Larger hand slots flank them, with gloves and amulet above and a ring on each side below. An empty slot has a silhouette. Select it to read the name. A two-handed weapon has one icon and a **2H** marker on the other hand. **!** marks inactive gear. Select the piece to see the required and available attributes.

To [equip a piece](items-and-loot.md#equipment-slots), right-click or hold it in Bag and choose **Equip**, or drag it to the matching slot. Inspect a worn piece for **Unequip**. A deliberate inspection keeps its actions available as the pointer moves. Scroll long descriptions on short screens. A tap on the description cannot issue a command underneath it. Feedback after a change or refusal lasts until the next press or a short timeout.

### Character window

Click or tap the hooded traveller below **Maps** to [inspect your attributes](attributes.md#read-the-character-panel). Press **C** on desktop to toggle the window. Close it with the same button, **×** or Escape. Settings and Maps temporarily hide Character while they pause play.

The [panel](../game/ui/character_panel.tscn) starts on the right. Drag its title bar to move it. Use the wheel or swipe vertically to scroll, leaving the title bar and **×** in reach. On narrow screens the contribution lines wrap and **Resistances** moves below **Vitals & Armor**. Scrolling over the panel leaves the camera and your route alone.

Opening Character cancels any unfinished item drag and hides Bag and Inventory. If a chest or loot bag is open, it stays accessible while you remain in reach. Close Character, select the backpack or access the same container again to return to its contents. Opening a different container also dismisses Character.

The window follows the [player session](architecture.md#character-statistics) through cellar trips and checkpoint restores. A map change cancels an unfinished window drag. Run `godot --headless --script res://tests/run.gd -- character_panel inventory_view ui_theme world_manager` for the [panel checks](../tests/character_panel_test.gd) and related suites.

## Layout checks

- On each desktop platform, resize from a small narrow window to a wide window and back. Check the camera center, tile selection, action menu and walk/run toggle.
- On iOS, rotate in both directions while moving, with a context menu open and with Settings open. Check the control positions and resume behavior.
- In a short Settings window, scroll to the last option and back. Check that the header and **Save and Exit** stay visible and that scrolling leaves the camera and settings unchanged.
- At 320 × 568 and 568 × 320, check [Save and Exit](settings-and-debug.md#save-and-exit) and recovery while paused. Keep the whole message and all actions visible beside the left menu. The Settings frame limits its own size without passing its desktop width to the wrapping label. On iOS, check **Return to game** after saving and confirm that load prompts omit **Quit**.
- At both phone sizes, inspect a weapon with the loot window open. Check that **Take All** stays reachable. Open Bag and Inventory, drag a ring between the windows, cancel before release and verify the original slot and bonuses. Repeat and release on a ring slot.
- Compare the same action on the same target across layouts. Differences in available screen space must not change its range or outcome.

Run `godot --headless --script res://tests/run.gd -- equipment_view inventory_view sword_persistence previews ashwick ashwick_journey furniture_hearth ui_theme save_exit` for the [equipment window checks](../tests/equipment_view_test.gd) and related suites.
