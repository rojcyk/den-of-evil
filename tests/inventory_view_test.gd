extends SceneTree
## Run with Godot --headless --path . --script res://tests/inventory_view_test.gd.

const Game := preload("res://game/main.gd")
const MainScene := preload("res://game/main.tscn")
const HudItems := preload("res://game/ui/inventory_view.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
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


func _open_chest() -> bool:
	var chest := _game.yard.chest
	for offset: Vector3 in [Vector3.ZERO, Vector3(0, -0.17, 0), Vector3(0, 0.22, 0), Vector3(0.13, 0, 0)]:
		var screen := _game.camera.unproject_position(CHEST_FACE + offset)
		if not root.get_visible_rect().has_point(screen):
			continue
		var pick := _game._pick(screen)
		if pick and pick.primary == chest:
			ViewportInput.click(root, screen)
			await _wait_for_walk()
			await _ticks(2)
			return _record(_at_front() and chest.is_open and not paused and _items.bag.visible and _items.chest.visible,
				"Open resolves by visible chest selection and shows both non-pausing panels")
	return _record(false, "The chest is reachable through the visible world")


func _mount(reset_preferences := true) -> void:
	await _unmount()
	if reset_preferences and FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	root.size = DESKTOP
	_game = MainScene.instantiate() as Game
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


func _saved_position() -> Vector2:
	var preferences := ConfigFile.new()
	if preferences.load(_settings_path) != OK:
		return Vector2.INF
	return preferences.get_value("display", "inventory_position", Vector2.INF)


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


func _touch(point: Vector2, down: bool, cancel := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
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


func _touch_drag(point: Vector2, previous: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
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
