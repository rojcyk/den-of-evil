extends SceneTree
## Run with Godot --headless --path . --script res://tests/inventory_view_test.gd.

const Game := preload("res://game/main.gd")
const MainScene := preload("res://game/main.tscn")
const HudItems := preload("res://game/ui/inventory_view.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
const Chest := preload("res://game/world/chest.gd")
const ChestView := preload("res://game/world/chest_view.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")
const DESKTOP := Vector2i(1280, 720)
const FRONT := Vector2i(0, -5)
const CHEST_FACE := Vector3(0, 0.45, -6)

var _game: Game
var _items: HudItems
var _settings_path: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://den-of-evil-inventory-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _check_standalone_and_settings()
	await _check_mouse_transfers()
	await _check_touch_and_rotation()
	await _check_moved_window()
	await _check_covered_labels()
	await _check_container_window()
	await _check_moved_settings()
	await _check_long_press_during_settings_drag()
	await _unmount()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("Inventory viewport tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_standalone_and_settings() -> void:
	await _mount()
	var count := [0]
	_items.opened.connect(func() -> void: count[0] += 1)
	var destination := Vector2i(2, 1)
	var screen := _game.camera.unproject_position(Vector3(destination.x, 0, destination.y))
	ViewportInput.click(root, screen)
	await _ticks(2)
	_tap_with_mouse_emulation(_center(_items.backpack))
	var before := _game.walk.position
	await _ticks(5)
	_record(count[0] == 1 and _items.bag.visible and not _items.chest.visible and not paused
		and _game.items.bag.capacity == 20 and _game.items.bag.used() == 0
		and _game.walk.destination == destination and _game.walk.position.distance_to(before) > 0.05,
		"One native and emulated backpack tap opens the bag once and leaves movement running")

	_viewport_click(_game.hud.gear)
	var stop := _game.walk.position
	await _ticks(6)
	_record(paused and not _items.is_visible_in_tree() and _game.walk.position == stop,
		"Settings hides inventory and suspends the current route")
	_escape()
	await _ticks(5)
	_record(not paused and _items.bag.is_visible_in_tree() and _game.walk.position.distance_to(stop) > 0.05,
		"Escape closes Settings first and resumes the same route with inventory visible")
	_escape()
	await _wait_for_walk()
	_record(not paused and not _items.bag.visible and _game.walk.tile == destination,
		"Escape also closes the standalone bag without replacing the movement command")

	_touch(_center(_items.backpack), true)
	_touch(_center(_items.backpack), false, true)
	await _ticks(2)
	_record(count[0] == 1 and not _items.bag.visible,
		"A canceled backpack touch does not open a window")


func _check_mouse_transfers() -> void:
	await _mount()
	if not await _open_chest():
		return
	await _resize(Vector2i(600, 440))
	ViewportInput.hover(root, _items.chest.slot_rect(0).get_center())
	await _ticks(2)
	var detail: Label = _items.get_node("Detail")
	var bounds := detail.get_global_rect()
	var sidebar: Control = _game.hud.get_node("Strip")
	_record(detail.is_visible_in_tree() and "Gold coins" in detail.text
		and root.get_visible_rect().encloses(bounds) and not bounds.intersects(sidebar.get_global_rect()),
		"Hovering a chest slot keeps item details on-screen and clear of the sidebar")
	await _resize(DESKTOP)
	var bag := _game.items.bag
	var stock := _game.yard.chest.contents
	var origin := _items.chest.slot_rect(0).get_center()
	var dest := _items.bag.slot_rect(4).get_center()
	var preview := _items.get_node("Preview") as Control
	var world_point := _game.camera.unproject_position(Vector3(0, 0, -4))
	ViewportInput.mouse_button(root, origin, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(origin.lerp(dest, 0.4), origin)
	_record(preview.visible and stock.quantity_at(0) == 100 and bag.used() == 0,
		"A held stack only shows a preview until its drop resolves")
	_mouse_motion(world_point, origin)
	ViewportInput.mouse_button(root, world_point, MOUSE_BUTTON_LEFT, false)
	await _ticks(3)
	_record(stock.quantity_at(0) == 100 and bag.used() == 0 and not preview.visible and _at_front(),
		"Mouse release away from both grids preserves the stack and does not issue a walk")

	_mouse_drop(origin, dest)
	_record(stock.used() == 0 and bag.quantity_at(4) == 100 and _at_front(),
		"Mouse drag places coins in the exact requested inventory slot")
	var rearranged := _items.bag.slot_rect(12).get_center()
	var bag_position := _items.bag.position
	_mouse_drop(dest, rearranged)
	_record(bag.quantity_at(4) == 0 and bag.quantity_at(12) == 100 and _items.bag.position == bag_position,
		"Dragging a stack rearranges it inside the bag without dragging the window")
	ViewportInput.click(root, rearranged)
	_record(bag.used() == 0 and stock.quantity_at(0) == 100 and _at_front(),
		"Click deposits a stack into available chest space without a world command")
	_viewport_click(_items.take_all)
	_viewport_click(_items.take_all)
	_record(stock.used() == 0 and bag.quantity_at(0) == 100 and _items.take_all.disabled and _at_front(),
		"Take All moves the stack once and disables itself for an empty chest")

	_game.actor.interact(_game.yard.chest, &"Examine")
	await _ticks(2)
	_record(_game.hud.action_hint.visible and _game.hud.action_hint.text == "The chest is empty."
		and _game.yard.chest.is_open and _items.chest.visible and _at_front(),
		"Examine reflects empty contents after looting without closing the lid")
	_viewport_click(_items.close)
	await _ticks(22)
	_record(not _items.bag.visible and not _items.chest.visible and not _game.yard.chest.is_open
		and bag.quantity_at(0) == 100 and _at_front(),
		"The close control closes the lid and preserves the looted bag contents")
	if await _open_chest():
		_record(stock.used() == 0 and bag.quantity_at(0) == 100 and _items.take_all.disabled,
			"Reopening a looted chest in the same scene keeps it empty")


func _check_touch_and_rotation() -> void:
	await _mount()
	if not await _open_chest():
		return
	var bag := _game.items.bag
	var stock := _game.yard.chest.contents
	var preview := _items.get_node("Preview") as Control
	var details := _items.get_node("Detail") as Label
	await _resize(Vector2i(320, 568))
	_record(_pair_fits(), "The active chest, bag, and controls fit in phone portrait")
	var origin := _items.chest.slot_rect(0).get_center()
	_touch(origin, true)
	await _ticks(31)
	var showed_details := details.visible and "Gold coins" in details.text
	_touch(origin, false)
	await _ticks(2)
	_record(showed_details and details.visible and stock.quantity_at(0) == 100 and bag.used() == 0,
		"Touch hold and its release inspect without transferring the stack")
	_touch(origin, true)
	await _ticks(32)
	showed_details = details.visible and "Gold coins" in details.text
	ViewportInput.touch(root, origin + Vector2(1, 0), true, 0, true)
	await _ticks(2)
	_touch(origin + Vector2(1, 0), false)
	await _ticks(2)
	_record(showed_details and details.visible and stock.quantity_at(0) == 100 and bag.used() == 0
		and _at_front(),
		"The native long-press notification preserves item inspection and does not loot on release")
	_tap(origin)
	_record(stock.used() == 0 and bag.quantity_at(0) == 100 and _at_front(), "Touch tap takes the coins")

	origin = _items.bag.slot_rect(0).get_center()
	var dest := _items.chest.slot_rect(2).get_center()
	_touch(origin, true)
	_touch_drag(dest, origin)
	_touch(dest, false, true)
	_record(not preview.visible and bag.quantity_at(0) == 100 and stock.used() == 0,
		"Canceled screen touch aborts an otherwise valid drop")

	_touch(origin, true)
	_touch_drag(dest, origin)
	root.focus_exited.emit()
	_touch(dest, false)
	_record(not preview.visible and bag.quantity_at(0) == 100 and stock.used() == 0,
		"Losing window focus cancels the drag and suppresses its release")

	_touch(origin, true)
	_touch_drag(dest, origin)
	_viewport_click(_game.hud.gear)
	_touch(dest, false)
	_escape()
	_record(not paused and _items.bag.is_visible_in_tree() and not preview.visible
		and bag.quantity_at(0) == 100 and stock.used() == 0 and _at_front(),
		"Settings cancels an active drag and its old release cannot transfer coins")

	_touch(origin, true)
	_touch_drag(dest, origin)
	await _resize(Vector2i(568, 320))
	dest = _items.chest.slot_rect(2).get_center()
	_touch(dest, false)
	_record(_pair_fits() and not preview.visible and bag.quantity_at(0) == 100 and stock.used() == 0
		and not paused and _at_front(), "Rotation refits both panels and cancels pending touch drop")
	origin = _items.bag.slot_rect(0).get_center()
	_touch(origin, true)
	_touch_drag(dest, origin)
	_touch(dest, false)
	_record(stock.quantity_at(2) == 100 and bag.used() == 0 and _at_front(),
		"Touch drag to reflowed chest deposits in the chosen slot")
	var take := _center(_items.take_all)
	_touch(take, true)
	_touch(take, false, true)
	_record(stock.quantity_at(2) == 100 and bag.used() == 0,
		"A canceled Take All touch leaves the contents unchanged")
	_tap_with_mouse_emulation(take)
	_record(stock.used() == 0 and bag.quantity_at(0) == 100 and _items.take_all.disabled and _at_front(),
		"One native and emulated Take All gesture collects the stack exactly once")


func _check_moved_window() -> void:
	await _mount()
	_viewport_click(_items.backpack)
	var strip := _game.hud.get_node("Strip") as Control
	var header := _items.bag.get_node("Header") as Control
	for dimensions: Vector2i in [Vector2i(320, 568), Vector2i(375, 667), Vector2i(390, 844)]:
		await _resize(dimensions)
		var available := root.get_visible_rect()
		var strip_end := strip.get_global_rect().end.x
		available.position.x += strip_end
		available.size.x -= strip_end
		var capacity := _game.items.bag.capacity
		var fits := _items.bag.is_visible_in_tree() and available.encloses(_items.bag.get_global_rect())
		fits = fits and header.is_visible_in_tree() and available.encloses(header.get_global_rect())
		fits = fits and _items.close.is_visible_in_tree() and available.encloses(_items.close.get_global_rect())
		for index in capacity:
			var slot := _items.bag.slot_rect(index)
			fits = fits and available.encloses(slot) and _items.bag.slot_at(slot.get_center()) == index
		_record(fits and capacity == 20,
			"All 20 slots, the title and close are reachable beside the side menu in portrait %s" % dimensions)
	await _resize(DESKTOP)
	var desired := Vector2(520, 115)
	var from := _center(_items.bag.get_node("Header"))
	var dest := from + desired - _items.bag.position
	ViewportInput.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(dest, from)
	var preview := _items.bag.position == desired and not FileAccess.file_exists(_settings_path)
	ViewportInput.mouse_button(root, dest, MOUSE_BUTTON_LEFT, false)
	_record(preview and _saved_position() == desired and not paused and _game.walk.tile == Vector2i.ZERO,
		"Mouse title drag moves only the window and persists the position on release")

	_viewport_click(_items.backpack)
	_viewport_click(_items.backpack)
	_record(_items.bag.visible and _items.bag.position == desired, "Reopening retains the chosen window position")
	await _resize(Vector2i(320, 568))
	_record(root.get_visible_rect().encloses(_items.bag.get_global_rect()) and _saved_position() == desired,
		"Portrait clamps the moved bag without replacing its preferred position")
	await _resize(DESKTOP)
	_record(_items.bag.position == desired, "Returning to the original viewport restores preferred position")

	_viewport_click(_items.backpack)
	if not await _open_chest():
		return
	_viewport_click(_items.take_all)
	await _resize(Vector2i(568, 320))
	var rect_before := _items.bag.get_global_rect()
	var slot := _items.bag.slot_rect(0).get_center()
	var detail := _items.get_node("Detail") as Label
	_touch(slot, true)
	await _ticks(31)
	_touch(slot, false)
	var inspected := detail.visible
	from = _center(_items.bag.get_node("Header"))
	var shift := 390 if rect_before.position.x < 260 else -390
	dest = from + Vector2(shift, 18)
	_touch(from, true)
	_touch_drag(dest, from)
	var moving := _items.bag.position.distance_to(rect_before.position) > 200 and _pair_fits()
	_touch(dest, false)
	_record(inspected and moving and not detail.visible and _game.items.bag.quantity_at(0) == 100
		and _game.yard.chest.contents.used() == 0 and _at_front(),
		"Touch title drag dismisses inspection, keeps contents and reflows both panels")
	var touch_saved := _saved_position()
	_record(touch_saved == _items.bag.position and touch_saved != desired, "Touch title drag saves its final position")

	_viewport_click(_items.close)
	await _ticks(20)
	await _resize(DESKTOP)
	_viewport_click(_items.backpack)
	var exact := Vector2(356, 132)
	from = _center(_items.bag.get_node("Header"))
	_mouse_drop(from, from + exact - _items.bag.position)
	var saved := _saved_position() == exact and _game.items.bag.quantity_at(0) == 100
	await _mount(false)
	_viewport_click(_items.backpack)
	_record(saved and _items.bag.position == exact and _game.items.bag.used() == 0
		and _game.yard.chest.contents.quantity_at(0) == 100,
		"Reload restores the exact preferred position while inventory and chest get fresh session data")


func _check_covered_labels() -> void:
	await _mount()
	if not await _open_chest():
		return
	await _resize(Vector2i(500, 320))
	_record(_pair_fits() and _game.hud.fps_counter.button_pressed and _game.terrain_switch.button_pressed
		and not _game.fps_label.visible and not _game.elevation.visible,
		"A short paired layout hides both enabled labels if their rectangles intersect the panels")
	_viewport_click(_items.close)
	await _ticks(20)
	_record(_game.fps_label.visible and _game.elevation.visible and not _items.bag.visible,
		"Both status labels return after closing the paired view")

	await _resize(DESKTOP)
	_viewport_click(_items.backpack)
	var from := _center(_items.bag.get_node("Header"))
	_mouse_drop(from, from + Vector2(520, 115) - _items.bag.position)
	_game.actor.interact(_game.yard.chest, &"Examine")
	await _ticks(2)
	var hint := _game.hud.action_hint
	_record(hint.visible and hint.text == "An iron-bound chest." and _game.hud.covered_by_items(hint)
		and _items.get_index() < hint.get_index(),
		"Resolved Examine feedback draws visibly above the moved inventory")


func _check_container_window() -> void:
	var second := Chest.new(Vector2i(2, -6))
	second.contents.add(&"coins", 37)
	await _mount(true, second)
	if not await _open_chest():
		return
	var first := _game.yard.chest
	var header := _items.layout.chest_header
	var bag_position := _items.bag.position
	_record(_ignore_held_finger(header, _items.chest, "container_position"),
		"A secondary finger already on the chest header cannot move or save it")
	var chest_position := Vector2(500, 285)
	_move_panel(_items.chest, header, chest_position)
	_record(_items.chest.position == chest_position and _items.bag.position == bag_position
		and _items.chest.get_global_rect().has_point(root.get_visible_rect().get_center())
		and _saved_position("container_position") == chest_position and _saved_position() == Vector2.INF,
		"Mouse moves a chest across the player and saves only the shared container origin")

	bag_position = Vector2(940, 48)
	_move_panel(_items.bag, _items.layout.bag_header, bag_position, true)
	var from := _center(header)
	var dest := from + bag_position - _items.chest.position
	ViewportInput.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(dest, from)
	var separated := _pair_fits() and _items.chest.position == bag_position and _items.bag.position != bag_position
	root.focus_exited.emit()
	ViewportInput.mouse_button(root, dest, MOUSE_BUTTON_LEFT, false)
	_record(separated and _items.chest.position == chest_position and _items.bag.position == bag_position
		and _saved_position("container_position") == chest_position and _saved_position() == bag_position,
		"Overlapping drag temporarily shifts the neighboring window and focus loss restores both origins")

	_move_panel(_items.chest, header, bag_position, true)
	_record(_pair_fits() and _items.chest.position == bag_position and _items.bag.position != bag_position
		and _saved_position("container_position") == bag_position and _saved_position() == bag_position,
		"Touch chest drag wins the committed overlap while the bag's preferred origin stays saved")
	_move_panel(_items.chest, header, chest_position, true)
	for dimensions: Vector2i in [Vector2i(600, 400), Vector2i(320, 568), Vector2i(568, 320)]:
		await _resize(dimensions)
		_record(_pair_fits() and _saved_position("container_position") == chest_position and _saved_position() == bag_position,
			"Window reflow keeps saved origins and both item panels reachable at %s" % dimensions)
	_tap(_center(_items.take_all))
	_record(first.contents.used() == 0 and _game.items.bag.quantity_at(0) == 100
		and second.contents.quantity_at(0) == 37 and _at_front(),
		"Taking from the first chest after reflow does not change the second chest")
	await _resize(DESKTOP)
	_tap(_center(_items.close))
	await _ticks(20)
	if await _open_chest(second):
		_record(_items.chest.position == chest_position and _items.bag.position == bag_position
			and _items.chest.storage == second.contents and second.contents.quantity_at(0) == 37
			and _game.items.bag.quantity_at(0) == 100,
			"Opening a different chest uses the same saved container position and that chest's own contents")
	await _mount(false)
	if await _open_chest():
		_record(_items.chest.position == chest_position and _items.bag.position == bag_position
			and _game.items.bag.used() == 0 and _game.yard.chest.contents.quantity_at(0) == 100,
			"Fresh world restores both window origins while resetting session contents")


func _check_moved_settings() -> void:
	await _mount()
	var tile := Vector2i(2, 1)
	ViewportInput.click(root, _game.camera.unproject_position(Vector3(tile.x, 0, tile.y)))
	await _ticks(3)
	_viewport_click(_game.hud.gear)
	await _ticks(3)
	var panel := _game.hud.panel
	var header := _game.hud.settings_header
	var before := _game.walk.position
	_record(panel.get_global_rect().get_center().distance_to(root.get_visible_rect().get_center()) <= 1.0 and paused,
		"Settings starts centered with no preference and pauses the current walk")
	_record(_ignore_held_finger(header, panel, "settings_position"),
		"A secondary finger already on the Settings header cannot move or save it")
	var origin := Vector2(488, 218)
	_move_panel(panel, header, origin, true)
	ViewportInput.click(root, Vector2(1200, 680))
	await _ticks(4)
	_record(panel.position == origin and _saved_position("settings_position") == origin
		and paused and _game.walk.position == before and _game.walk.destination == tile,
		"Moved Settings stays modal and paused when the player clicks its backdrop")

	var close := _game.hud.get_node("%Close") as Button
	for dimensions: Vector2i in [Vector2i(320, 568), Vector2i(568, 320)]:
		await _resize(dimensions)
		var fits := not panel.get_global_rect().intersects(_game.hud.gear.get_global_rect())
		for control: Control in [panel, close, header, _game.hud.grid_toggle,
				_game.hud.fps_counter, _game.hud.route_line, _game.terrain_switch]:
			fits = fits and control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect())
		_record(fits and paused and _saved_position("settings_position") == origin,
			"Settings controls stay reachable and preserve preference at %s" % dimensions)
	_tap(_center(close))
	await _wait_for_walk()
	_record(not paused and not panel.visible and _game.walk.tile == tile,
		"Closing Settings after rotation resumes the original route")
	await _mount(false)
	_viewport_click(_game.hud.gear)
	_record(_game.hud.panel.visible and _game.hud.panel.position == origin and paused,
		"Fresh scene restores Settings origin and opens it as a modal")
	_escape()


func _move_panel(panel: Control, header: Control, origin: Vector2, use_touch := false) -> void:
	var from := _center(header)
	var dest := from + origin - panel.position
	if use_touch:
		_touch(from, true)
		_touch_drag(dest, from)
		_touch(dest, false)
	else:
		_mouse_drop(from, dest)


func _check_long_press_during_settings_drag() -> void:
	await _mount()
	_viewport_click(_game.hud.gear)
	await _ticks(3)
	var panel := _game.hud.panel
	var header := _game.hud.settings_header
	var from := _center(header)
	var move := Vector2(50, 20)
	var expected := panel.position + move
	_touch(from, true)
	await _ticks(32)
	ViewportInput.touch(root, from + Vector2(1, 0), true, 0, true)
	await _ticks(2)
	_touch_drag(from + move, from)
	var after_notification := header.dragging and panel.position == expected
	_touch(from + move, false)
	_record(after_notification and not header.dragging and panel.position == expected
		and _saved_position("settings_position") == expected and paused and _game.walk.tile == Vector2i.ZERO,
		"The native long-press notification leaves a Settings title drag active during pause")
	_escape()


# The secondary finger acquires GUI focus before the primary one grabs the
# header. It must not steer or save the active gesture.
func _ignore_held_finger(header: WindowHeader, panel: Control, preference: String) -> bool:
	var start := _center(header)
	var dest := start + Vector2(70, 40)
	var neutral := Vector2(58, 135)
	var original := panel.position
	var saved := _saved_position(preference)
	_touch(neutral, true)
	_touch(start, true, false, 1)
	_touch(neutral, false)
	_touch(start, true)
	var grabbed := header.dragging
	_touch_drag(dest, start, 1)
	_touch(start, false)
	_touch(dest, false, false, 1)
	return grabbed and panel.position == original and _saved_position(preference) == saved


func _open_chest(alternate: Chest = null) -> bool:
	var chest := alternate if alternate else _game.yard.chest
	var face := Vector3(chest.center.x, CHEST_FACE.y, chest.center.y)
	for offset: Vector3 in [Vector3.ZERO, Vector3(0, -0.17, 0), Vector3(0, 0.22, 0), Vector3(0.13, 0, 0)]:
		var screen := _game.camera.unproject_position(face + offset)
		if not root.get_visible_rect().has_point(screen):
			continue
		var pick := _game._pick(screen)
		if pick and pick.primary == chest:
			ViewportInput.click(root, screen)
			await _wait_for_walk()
			await _ticks(2)
			var arrived := _game.walk.tile == chest.tile + chest.facing and not _game.walk.is_moving()
			return _record(arrived and chest.is_open and not paused and _items.bag.visible and _items.chest.visible,
				"Open resolves by visible chest selection and shows both non-pausing panels")
	return _record(false, "The chest is reachable through the visible world")


func _mount(reset_preferences := true, alternate: Chest = null) -> void:
	await _unmount()
	if reset_preferences and FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	root.size = DESKTOP
	_game = MainScene.instantiate() as Game
	if alternate:
		var yard = _game.get_node("TestYard")
		yard.targets.append(alternate)
		yard.add_child(ChestView.new(alternate))
	_game.get_node("HUD").settings_path = _settings_path
	root.add_child(_game)
	current_scene = _game
	_items = _game.hud.items
	await _ticks(3)


func _unmount() -> void:
	if is_instance_valid(_game):
		current_scene = null
		_game.queue_free()
		await process_frame
	paused = false


func _resize(dimensions: Vector2i) -> void:
	root.min_size = Vector2i.ZERO
	root.size = dimensions
	await _ticks(3)


func _pair_fits() -> bool:
	var bounds := root.get_visible_rect()
	for control: Control in [_items.bag, _items.chest, _items.close, _items.take_all, _items.backpack]:
		if not control.is_visible_in_tree() or not bounds.encloses(control.get_global_rect()):
			return false
	return not _items.bag.get_global_rect().intersects(_items.chest.get_global_rect())


func _saved_position(preference := "inventory_position") -> Vector2:
	var preferences := ConfigFile.new()
	if preferences.load(_settings_path) != OK:
		return Vector2.INF
	return preferences.get_value("display", preference, Vector2.INF)


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _viewport_click(control: Control) -> void:
	ViewportInput.click(root, _center(control))


func _mouse_motion(point: Vector2, previous: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = point - previous
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _mouse_drop(from: Vector2, dest: Vector2) -> void:
	ViewportInput.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(dest, from)
	ViewportInput.mouse_button(root, dest, MOUSE_BUTTON_LEFT, false)


func _touch(point: Vector2, down: bool, cancel := false, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	event.canceled = cancel
	root.push_input(event, true)


func _tap(point: Vector2) -> void:
	_touch(point, true)
	_touch(point, false)


func _emulate_mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(event, true)


func _tap_with_mouse_emulation(point: Vector2) -> void:
	_emulate_mouse(point, true)
	_touch(point, true)
	_touch(point, false)
	_emulate_mouse(point, false)


func _touch_drag(point: Vector2, previous: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	event.relative = point - previous
	event.screen_relative = event.relative
	root.push_input(event, true)


func _escape() -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)


func _wait_for_walk() -> void:
	await _ticks(2)
	for i in 300:
		if not _game.walk.is_moving():
			break
		await physics_frame
	await _ticks(2)


func _at_front() -> bool:
	return _game.walk.tile == FRONT and not _game.walk.is_moving()


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame
	await process_frame


func _record(passed: bool, label: String) -> bool:
	print(("PASS " if passed else "FAIL ") + label)
	if passed:
		_passed += 1
	else:
		_failed += 1
	return passed
