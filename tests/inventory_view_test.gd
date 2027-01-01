extends SceneTree
## Run with Godot --headless --path . --script res://tests/inventory_view_test.gd.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const MainScene := preload("res://game/main.tscn")
const GraphicsFixture := preload("res://tests/graphics_fixture.gd")
const HudItems := preload("res://game/ui/inventory_view.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
const Chest := preload("res://game/world/chest.gd")
const ChestView := preload("res://game/world/chest_view.gd")
const StorageFixture := preload("res://tests/storage_fixture.gd")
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
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://den-of-evil-inventory-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _check_standalone_and_settings()
	await _check_mouse_transfers()
	await _check_overlapping_item_input()
	await _check_touch_and_rotation()
	await _check_item_touch_ownership()
	await _check_inspection_tap_with_emulation()
	await _check_moved_window()
	await _check_covered_labels()
	await _check_container_window()
	await _check_medium_container()
	await _check_window_edges()
	await _check_moved_settings()
	await _check_legacy_window_positions()
	await _check_long_press_during_settings_drag()
	await _check_settings_swipes()
	await _unmount()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("Inventory viewport tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_standalone_and_settings() -> void:
	await _mount()
	_record(_menu_positioned(), "Inventory sits at the top of the left menu and Settings sits at the bottom")
	var count := [0]
	_items.opened.connect(func() -> void: count[0] += 1)
	var destination := Vector2i(2, 1)
	var screen := _game.camera.unproject_position(Vector3(destination.x, 0, destination.y))
	ViewportInput.click(root, screen)
	await _ticks(2)
	_tap_with_mouse_emulation(_center(_items.backpack))
	var before := _game.walk.position
	await _ticks(5)
	_record(count[0] == 1 and _items.bag.visible and not _items.container.visible and not paused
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
	var frame := _items.bag.get_global_rect()
	var close := _items.close.get_global_rect()
	var left_slot := _items.bag.slot_rect(0)
	var right_slot := _items.bag.slot_rect(_items.bag.COLUMNS - 1)
	var inset := left_slot.position.x - frame.position.x
	_record(is_equal_approx(close.position.y - frame.position.y, inset)
		and is_equal_approx(close.end.x, right_slot.end.x) and close.end.y <= left_slot.position.y
		and close.size.x < _items.backpack.size.x and close.size.y < _items.backpack.size.y,
		"Bag Close is smaller than the toolbar and aligned with the slot grid padding")
	var chest_frame := _items.container.get_global_rect()
	var chest_close := _items.container_close.get_global_rect()
	_record(chest_close.size == close.size
		and is_equal_approx(chest_close.position.y - chest_frame.position.y, close.position.y - frame.position.y)
		and is_equal_approx(chest_frame.end.x - chest_close.end.x, frame.end.x - close.end.x),
		"Chest Close matches Bag Close size and window padding")
	_record(_visible_header_labels(_items.bag) == ["Bag"]
		and _visible_header_labels(_items.container) == ["Chest"],
		"Bag and Chest headers display only their titles with a populated chest")
	await _resize(Vector2i(600, 440))
	ViewportInput.hover(root, _items.container.slot_rect(0).get_center())
	await _ticks(2)
	var detail: Label = _items.detail
	var bounds := detail.get_global_rect()
	var sidebar: Control = _game.hud.get_node("Strip")
	_record(detail.is_visible_in_tree() and "Gold coins" in detail.text
		and root.get_visible_rect().encloses(bounds) and not bounds.intersects(sidebar.get_global_rect()),
		"Hovering a chest slot keeps item details on-screen and clear of the sidebar")
	await _resize(DESKTOP)
	var bag := _game.items.bag
	var stock := _game.yard.chest.contents
	var origin := _items.container.slot_rect(0).get_center()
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
	_viewport_click(_items.container_close)
	await _ticks(22)
	_record(not _items.container.visible and not _game.yard.chest.is_open
		and is_zero_approx(_game.yard.chest.progress) and _game.items.container == null
		and _items.bag.is_visible_in_tree() and _items.backpack.button_pressed
		and stock.quantity_at(0) == 100 and bag.used() == 0 and not paused and _at_front(),
		"Clicking Chest Close closes the lid and leaves Inventory open and contents intact")
	if not await _open_chest():
		return
	_viewport_click(_items.take_all)
	_viewport_click(_items.take_all)
	_record(stock.used() == 0 and bag.quantity_at(0) == 100 and _items.take_all.disabled and _at_front(),
		"Take All moves the stack once and disables itself for an empty chest")

	_game.actor.interact(_game.yard.chest, &"Examine")
	await _ticks(2)
	_record(_game.hud.action_hint.visible and _game.hud.action_hint.text == "The chest is empty."
		and _game.yard.chest.is_open and _items.container.visible and _at_front(),
		"Examine reflects empty contents after looting without closing the lid")
	_viewport_click(_items.close)
	await _ticks(22)
	_record(not _items.bag.visible and not _items.container.visible and not _game.yard.chest.is_open
		and bag.quantity_at(0) == 100 and _at_front(),
		"The close control closes the lid and preserves the looted bag contents")
	if not await _open_chest():
		return
	_record(stock.used() == 0 and bag.quantity_at(0) == 100 and _items.take_all.disabled,
		"Reopening a looted chest in the same scene keeps it empty")
	_viewport_click(_items.backpack)
	await _ticks(22)
	_record(not _items.bag.visible and not _items.container.visible and not _game.yard.chest.is_open,
		"The backpack still closes both panels and the chest lid")
	if not await _open_chest():
		return
	_escape()
	await _ticks(22)
	_record(not _items.bag.visible and not _items.container.visible and not _game.yard.chest.is_open,
		"Escape still closes both panels and the chest lid")


func _check_overlapping_item_input() -> void:
	var preferences := ConfigFile.new()
	preferences.set_value("display", "inventory_position", Vector2(380, 140))
	preferences.set_value("display", "container_position", Vector2(460, 230))
	if not _record(preferences.save(_settings_path) == OK, "Save an overlapping pair for the input test"):
		return
	await _mount(false)
	if not await _open_chest():
		return

	var inventory := _items.bag
	var chest := _items.container
	var stock := chest.storage
	var bag := inventory.storage
	var preview := _items.get_node("Preview") as Control
	var shared := chest.slot_rect(0).get_center()
	var covered_slot := inventory.slot_at(shared)
	if not _record(covered_slot > 0, "The overlapping panels put a bag slot behind the first chest slot"):
		return

	ViewportInput.hover(root, shared)
	var hovered_chest := chest.highlighted == 0 and inventory.highlighted == -1
	ViewportInput.click(root, shared)
	_record(hovered_chest and stock.used() == 0 and bag.quantity_at(0) == 100 and _at_front(),
		"Opening a chest puts it in front for hover and click at a shared slot")

	var exposed_bag := inventory.slot_rect(0).get_center()
	_touch(exposed_bag, true)
	_touch_drag(shared, exposed_bag)
	var highlights_bag := preview.visible and inventory.highlighted == covered_slot and chest.highlighted == -1
	_touch(shared, false)
	_record(highlights_bag and not preview.visible and stock.used() == 0
		and bag.quantity_at(0) == 0 and bag.quantity_at(covered_slot) == 100 and _at_front(),
		"Touching exposed Inventory raises it and drops onto its visible slot")

	ViewportInput.click(root, shared)
	var exposed_chest := chest.slot_rect(chest.COLUMNS - 1).get_center()
	ViewportInput.click(root, exposed_chest)
	ViewportInput.hover(root, shared)
	var raised_chest := chest.highlighted == 0 and inventory.highlighted == -1
	_record(raised_chest and stock.quantity_at(0) == 100 and bag.used() == 0 and _at_front(),
		"Clicking the exposed chest raises it after depositing through the front Inventory")

	var take_all := _center(_items.take_all)
	ViewportInput.mouse_button(root, shared, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(take_all, shared)
	var blocked := inventory.slot_at(take_all) >= 0 and preview.visible
	blocked = blocked and inventory.highlighted == -1 and chest.highlighted == -1
	ViewportInput.mouse_button(root, take_all, MOUSE_BUTTON_LEFT, false)
	_record(blocked and not preview.visible and stock.quantity_at(0) == 100
		and bag.used() == 0 and _at_front(),
		"Dragging onto the front Take All button leaves the covered slot and stack alone")
	_mouse_drop(shared, exposed_bag)
	_record(stock.used() == 0 and bag.quantity_at(0) == 100 and _at_front(),
		"A subsequent drop onto an exposed slot works with the panels still overlapping")


func _check_touch_and_rotation() -> void:
	await _mount()
	if not await _open_chest():
		return
	var bag := _game.items.bag
	var stock := _game.yard.chest.contents
	var preview := _items.get_node("Preview") as Control
	var details := _items.detail
	await _resize(Vector2i(320, 568))
	_record(_pair_fits() and not _panels_overlap(),
		"The default layout keeps the chest and bag separate in phone portrait")
	var origin := _items.container.slot_rect(0).get_center()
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
	var dest := _items.container.slot_rect(2).get_center()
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
	dest = _items.container.slot_rect(2).get_center()
	_touch(dest, false)
	_record(_pair_fits() and not _panels_overlap()
		and not preview.visible and bag.quantity_at(0) == 100 and stock.used() == 0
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
	_tap_with_mouse_emulation(_center(_items.container_close))
	await _ticks(22)
	_record(not _items.container.visible and not _game.yard.chest.is_open
		and is_zero_approx(_game.yard.chest.progress) and _game.items.container == null
		and _items.bag.is_visible_in_tree() and _items.backpack.button_pressed
		and bag.quantity_at(0) == 100 and stock.used() == 0 and not paused and _at_front(),
		"Tapping Chest Close after rotation closes the lid and leaves the looted bag open")


func _check_item_touch_ownership() -> void:
	await _mount()
	if not await _open_chest():
		return
	var bag := _game.items.bag
	var stock := _game.yard.chest.contents
	var preview := _items.get_node("Preview") as Control
	var origin := _items.container.slot_rect(0).get_center()
	var other := origin + Vector2(52, 4)
	_press_with_held_finger(origin)
	_touch_drag(other, origin, 1)
	var stayed_tap := not preview.visible and _items.container.highlighted == 0
	_touch(origin, false)
	_touch(other, false, false, 1)
	_record(stayed_tap and not preview.visible and stock.used() == 0
		and bag.quantity_at(0) == 100 and _at_front(),
		"An already-held second finger cannot turn an item tap into a drag")
	# Restore the input for the drag case if the previous tap was swallowed.
	if stock.quantity_at(0) == 100:
		_tap(origin)

	origin = _items.bag.slot_rect(0).get_center()
	var dest := _items.container.slot_rect(2).get_center()
	other = _items.container.slot_rect(3).get_center()
	_press_with_held_finger(origin)
	_touch_drag(dest, origin)
	var position := preview.position
	var started := preview.visible and _items.container.highlighted == 2
	_touch_drag(other, origin, 1)
	_touch(other, false, false, 1)
	var kept_drag := preview.visible and preview.position == position and _items.container.highlighted == 2
	kept_drag = kept_drag and bag.quantity_at(0) == 100 and stock.used() == 0
	_touch(dest, false)
	_record(started and kept_drag and not preview.visible and bag.used() == 0
		and stock.quantity_at(2) == 100 and stock.used() == 1 and _at_front(),
		"Only the initiating finger steers the item preview and completes the exact-slot drop")

	_touch(dest, true)
	_touch_drag(origin, dest)
	started = preview.visible
	_touch(other, true, false, 1)
	var canceled := not preview.visible
	_touch(origin, false)
	_touch(other, false, false, 1)
	_record(started and canceled and not preview.visible and bag.used() == 0
		and stock.quantity_at(2) == 100 and stock.used() == 1 and _at_front(),
		"A new second finger cancels the active item drag without transferring the stack")


func _check_inspection_tap_with_emulation() -> void:
	await _mount()
	if not await _open_chest():
		return
	var bag := _game.items.bag
	var chest := _game.yard.chest.contents
	var slots := bag.snapshot()
	var inspected := _items.bag.COLUMNS * 3
	for index in inspected:
		slots[index] = [&"rope", 1]
	slots[inspected] = [&"coins", 17]
	bag.restore(slots)
	var source := _items.bag.slot_rect(inspected).get_center()
	_touch(source, true)
	await _ticks(33)
	_touch(source, false)
	var detail := _items.detail
	var text_point := detail.get_global_rect().get_center()
	var covered := _items.bag.slot_at(text_point)
	if not _record(detail.visible and _items.drop_button.visible and covered >= 0
			and bag.item_at(covered) == &"rope" and _items.container.visible,
			"Holding a backpack item shows its details over a second occupied slot with the chest open"):
		return
	var before_bag := bag.snapshot()
	var before_chest := chest.snapshot()
	_tap_with_mouse_emulation(text_point)
	_record(not detail.visible and not _items.drop_button.visible and bag.snapshot() == before_bag
		and chest.snapshot() == before_chest and _at_front(),
		"An emulated mouse press followed by native touch dismisses inspection without transferring the covered item")
	var chest_used := chest.used()
	_tap_with_mouse_emulation(_items.bag.slot_rect(0).get_center())
	_record(bag.quantity_at(0) == 0 and chest.used() == chest_used + 1 and _at_front(),
		"A deliberate emulated and native tap transfers an unobstructed slot exactly once")


func _check_moved_window() -> void:
	await _mount()
	_viewport_click(_items.backpack)
	var header := _items.bag.get_node("Header") as Control
	for dimensions: Vector2i in [Vector2i(320, 568), Vector2i(375, 667), Vector2i(390, 844)]:
		await _resize(dimensions)
		var available := _window_bounds()
		var capacity := _game.items.bag.capacity
		var fits := _items.bag.is_visible_in_tree() and available.encloses(_items.bag.get_global_rect())
		fits = fits and header.is_visible_in_tree() and available.encloses(header.get_global_rect())
		fits = fits and _items.close.is_visible_in_tree() and available.encloses(_items.close.get_global_rect())
		for index in capacity:
			var slot := _items.bag.slot_rect(index)
			fits = fits and available.encloses(slot) and _items.bag.slot_at(slot.get_center()) == index
		_record(fits and capacity == 20,
			"All 20 slots, the title and close are reachable beside the side menu in portrait %s" % dimensions)
		_record(_menu_positioned(), "Inventory and Settings stay at opposite menu ends in portrait %s" % dimensions)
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
	var chest_before := _items.container.position
	var slot := _items.bag.slot_rect(0).get_center()
	var detail := _items.detail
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
	_record(inspected and moving and _items.container.position == chest_before
		and not detail.visible and _game.items.bag.quantity_at(0) == 100
		and _game.yard.chest.contents.used() == 0 and _at_front(),
		"Touch title drag dismisses inspection and moves only Inventory without changing the contents")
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
	_record(_pair_fits() and not _panels_overlap()
		and _game.hud.fps_counter.button_pressed
		and not _game.fps_label.visible and not _game.elevation.visible,
		"A short paired layout hides both status labels if their rectangles intersect the panels")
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
	# These containers share a front tile so switching needs no walking.
	var supply := StorageFixture.new(second.tile)
	supply.contents.add(&"coins", 37)
	await _mount(true, second, supply)
	if not await _open_chest():
		return
	var first := _game.yard.chest
	var header := _items.layout.container_header
	var bag_position := _items.bag.position
	_record(_ignore_held_finger(header, _items.container, "container_position"),
		"A secondary finger already on the chest header cannot move or save it")
	var chest_position := Vector2(500, 285)
	_move_panel(_items.container, header, chest_position)
	_record(_items.container.position == chest_position and _items.bag.position == bag_position
		and _items.container.get_global_rect().has_point(root.get_visible_rect().get_center())
		and _saved_position("container_position") == chest_position and _saved_position() == Vector2.INF,
		"Mouse moves a chest across the player and saves only the shared container origin")

	bag_position = Vector2(940, 48)
	_move_panel(_items.bag, _items.layout.bag_header, bag_position, true)
	var from := _center(header)
	var overlap_position := bag_position + Vector2(-80, 69)
	var dest := from + overlap_position - _items.container.position
	ViewportInput.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(dest, from)
	var overlapped := _panels_overlap() and _items.container.position == overlap_position
	overlapped = overlapped and _items.bag.position == bag_position
	root.focus_exited.emit()
	ViewportInput.mouse_button(root, dest, MOUSE_BUTTON_LEFT, false)
	_record(overlapped and _items.container.position == chest_position and _items.bag.position == bag_position
		and _saved_position("container_position") == chest_position and _saved_position() == bag_position,
		"An overlapping drag moves only Chest and focus loss restores its prior position")

	_move_panel(_items.container, header, overlap_position, true)
	_record(_panels_overlap() and _items.container.position == overlap_position and _items.bag.position == bag_position
		and _saved_position("container_position") == overlap_position and _saved_position() == bag_position,
		"A touch drag saves Chest at an overlapping position without moving Inventory")
	for dimensions: Vector2i in [Vector2i(600, 400), Vector2i(320, 568), Vector2i(568, 320)]:
		await _resize(dimensions)
		_record(_pair_fits() and _saved_position("container_position") == overlap_position
			and _saved_position() == bag_position,
			"Resizing clamps both item windows and preserves their saved origins at %s" % dimensions)
	_tap(_center(_items.take_all))
	_record(first.contents.used() == 0 and _game.items.bag.quantity_at(0) == 100
		and second.contents.quantity_at(0) == 37 and _at_front(),
		"Taking from the first chest after reflow does not change the second chest")
	await _resize(DESKTOP)
	_tap(_center(_items.close))
	await _ticks(20)
	if await _open_chest(second):
		_record(_panels_overlap() and _items.container.position == overlap_position and _items.bag.position == bag_position
			and _items.container.storage == second.contents and second.contents.quantity_at(0) == 37
			and _game.items.bag.quantity_at(0) == 100,
			"Opening a different chest uses the same saved container position and that chest's own contents")
		var point := _center(_items.container_close)
		var queued := _game.actor.interact(supply, &"Browse")
		_touch(point, true)
		var held := _items.container_close.button_pressed and _game.items.container == second
		await _ticks(2)
		var switched := _game.items.container == supply and _items.container.visible
		_touch(point, false)
		_record(queued and held and switched and _game.items.container == supply
			and _items.container.visible and second.is_open and supply.contents.quantity_at(0) == 37,
			"Releasing a Close press from Chest cannot dismiss a different container after switching")
	await _check_storage_panel(supply, overlap_position, bag_position)
	await _mount(false)
	if await _open_chest():
		_record(_panels_overlap() and _items.container.position == overlap_position and _items.bag.position == bag_position
			and _game.items.bag.used() == 0 and _game.yard.chest.contents.quantity_at(0) == 100,
			"Fresh world restores the overlapping window origins while resetting session contents")


func _check_storage_panel(crate: StorageFixture, origin: Vector2, bag_origin: Vector2) -> void:
	_game.actor.interact(crate, &"Browse")
	await _wait_for_walk()
	var panel := _items.container
	if not _record(_game.items.container == crate and panel.storage == crate.contents
		and panel.visible and _items.bag.visible and _pair_fits() and not paused,
		"Browsing a supply crate binds its storage to the existing external panel"):
		return
	_record(panel.position == origin and _items.bag.position == bag_origin and _panels_overlap()
		and _saved_position("container_position") == origin
		and _visible_header_labels(panel) == ["Supply crate"]
		and _items.container_close.tooltip_text == "Close Supply crate" and panel.rows() == 1,
		"The supply crate uses its own title, tooltip and slot count at the saved container position")

	_tap(_center(_items.take_all))
	_record(crate.contents.used() == 0 and _game.items.bag.quantity_at(0) == 137 and _items.take_all.disabled,
		"Tapping Take All collects the supply crate's contents")
	_viewport_click(_items.container_close)
	await _ticks(2)
	_record(not _game.items.container and not panel.visible and panel.storage == null and _items.bag.visible,
		"Closing the supply crate releases its panel and leaves Inventory open")

	crate.contents.add(&"coins", 19)
	_game.actor.interact(crate, &"Browse")
	await _wait_for_walk()
	var from := panel.slot_rect(0).get_center()
	var destination := _items.bag.slot_rect(12).get_center()
	var preview := _items.get_node("Preview") as Control
	ViewportInput.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(destination, from)
	var started := preview.visible
	_game.world.remove_target(crate)
	ViewportInput.mouse_button(root, destination, MOUSE_BUTTON_LEFT, false)
	_record(started and not preview.visible and not panel.visible and panel.storage == null
		and not _items.bag.visible and crate.contents.quantity_at(0) == 19
		and _game.items.bag.quantity_at(0) == 137 and _game.items.bag.used() == 1,
		"Removing the supply crate during a drag cancels the gesture without transferring items")


func _check_medium_container() -> void:
	var supply := StorageFixture.new(Vector2i(2, -2), 20)
	supply.contents.add(&"coins", 9999 * 19 + 1)
	await _mount(true, null, supply)
	await _resize(Vector2i(600, 400))
	_game.actor.interact(supply, &"Browse")
	await _wait_for_walk()
	var last_slot := _items.container.slot_rect(19)
	_record(_items.container.storage == supply.contents and _pair_fits()
		and root.get_visible_rect().encloses(last_slot) and _items.container.slot_at(last_slot.get_center()) == 19,
		"Twenty external slots and Take All fit in a 600 by 400 landscape viewport")
	_viewport_click(_items.take_all)
	_record(supply.contents.used() == 0 and _game.items.bag.used() == 20
		and _game.items.bag.quantity_at(19) == 1 and _items.take_all.disabled,
		"Take All remains usable with both twenty-slot windows visible")


func _check_window_edges() -> void:
	await _mount()
	if not await _open_chest():
		return
	var bag := _items.bag
	var chest := _items.container
	var available := _window_bounds()
	var bag_corner := Vector2(available.position.x, available.end.y - bag.size.y)
	var from := _center(_items.layout.bag_header)
	var beyond_strip := from + Vector2(0, bag_corner.y + 6) - bag.position
	ViewportInput.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	_mouse_motion(beyond_strip, from)
	var held_at_edge := bag.position == bag_corner and _pair_fits() and _items.layout.bag_header.dragging
	ViewportInput.mouse_button(root, beyond_strip, MOUSE_BUTTON_LEFT, false)
	_record(held_at_edge and bag.position == bag_corner and _saved_position() == bag_corner,
		"Mouse drag keeps Inventory beside the menu while held and saves that position on release")

	_move_panel(chest, _items.layout.container_header, Vector2(0, 100), true)
	_record(chest.position == Vector2(available.position.x, 100) and _pair_fits(),
		"Touch drag keeps Chest outside the middle of the left menu")

	var chest_corner := Vector2(available.end.x - chest.size.x, available.position.y)
	_move_panel(chest, _items.layout.container_header, chest_corner + Vector2(6, -6), true)
	_record(chest.position == chest_corner and _saved_position("container_position") == chest_corner
		and _pair_fits() and _at_front(),
		"Touch drag places Chest flush against the top and right viewport edges")

	await _mount(false)
	if await _open_chest():
		_record(_items.bag.position == bag_corner and _items.container.position == chest_corner,
			"Reload restores Inventory beside the menu and Chest at the opposite edge")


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
	var bottom_y := root.get_visible_rect().end.y - panel.size.y
	var origin := Vector2(488, floorf(bottom_y * 0.75))
	_move_panel(panel, header, origin, true)
	ViewportInput.click(root, Vector2(1200, 680))
	await _ticks(4)
	_record(panel.position == origin and _saved_position("settings_position") == origin
		and paused and _game.walk.position == before and _game.walk.destination == tile,
		"Moved Settings stays modal and paused when the player clicks its backdrop")

	var close := _game.hud.get_node("%Close") as Button
	var scroll := _game.hud.settings_scroll
	var save := _game.hud.save_exit
	for dimensions: Vector2i in [Vector2i(320, 568), Vector2i(568, 320), Vector2i(480, 320)]:
		await _resize(dimensions)
		var frame := panel.get_global_rect()
		var button := close.get_global_rect()
		var clip := scroll.get_global_rect()
		var footer := save.get_global_rect()
		var title := header.get_global_rect()
		_record(button.size == _items.close.size and is_equal_approx(button.end.x, clip.end.x)
			and is_equal_approx(button.position.y - frame.position.y, clip.position.x - frame.position.x),
			"Settings Close matches Bag Close and aligns with the scroll pane at %s" % dimensions)
		var fits := _window_bounds().encloses(frame) and not clip.intersects(footer) and not clip.intersects(title)
		for control: Control in [close, header, scroll, save]:
			fits = fits and control.is_visible_in_tree() and frame.encloses(control.get_global_rect())
		var reached := await _tab_through_settings(close, scroll)
		_record(fits and reached and button == close.get_global_rect() and title == header.get_global_rect()
			and footer == save.get_global_rect() and paused and _game.walk.position == before
			and _game.walk.destination == tile and _saved_position("settings_position") == origin,
			"Tab reveals every Settings row while the header and Save and Exit stay fixed at %s" % dimensions)
	_tap(_center(close))
	await _wait_for_walk()
	_record(not paused and not panel.visible and _game.walk.tile == tile,
		"Closing Settings after rotation resumes the original route")
	await _mount(false)
	_viewport_click(_game.hud.gear)
	_record(_game.hud.panel.visible and _game.hud.panel.position == origin and paused,
		"Fresh scene restores Settings origin and opens it as a modal")
	await _ticks(2)
	panel = _game.hud.panel
	var available := _window_bounds()
	var floor_corner := Vector2(available.position.x, available.end.y - panel.size.y)
	_move_panel(panel, _game.hud.settings_header, Vector2(0, floor_corner.y + 6), true)
	_record(panel.position == floor_corner and _saved_position("settings_position") == floor_corner and paused,
		"Touch drag moves Settings flush to the menu and bottom edge while keeping gameplay paused")
	_viewport_click(_game.hud.gear)
	_record(not paused and not panel.visible, "The bottom gear closes Settings when the panel is dragged beside it")
	_viewport_click(_game.hud.gear)
	await _resize(Vector2i(633, 520))
	var viewport := root.get_visible_rect()
	var right_edge := viewport.end.x - panel.size.x
	_move_panel(panel, _game.hud.settings_header, Vector2(right_edge + 6, 82), true)
	_record(is_equal_approx(panel.get_global_rect().end.x, viewport.end.x) and paused,
		"Settings fits flush against the right edge at 633 by 520")
	_escape()


func _tab_through_settings(close: Button, scroll: ScrollContainer) -> bool:
	var hud := _game.hud
	var pending: Array[Control] = [hud.grid_toggle, hud.fps_counter, hud.route_line,
		hud.player_outline, hud.music_volume, hud.effects_volume]
	if hud.grid_toggle.button_pressed:
		pending.append(hud.grid_opacity)
	if OS.is_debug_build():
		pending.append(hud.actor_collision)
	var focus_steps := pending.size() + 4
	scroll.scroll_vertical = 0
	close.grab_focus()
	await _ticks(1)
	for step in focus_steps:
		_press_key(KEY_TAB)
		await _ticks(1)
		var focused := root.gui_get_focus_owner()
		if pending.has(focused) and scroll.get_global_rect().encloses(focused.get_global_rect()):
			pending.erase(focused)
		if pending.is_empty():
			break
	if not pending.is_empty():
		return false
	var tabs := hud.settings_tabs
	var tab_bar := tabs.get_tab_bar()
	tab_bar.grab_focus()
	_press_key(KEY_RIGHT)
	await _ticks(2)
	if tabs.current_tab != 1 or root.gui_get_focus_owner() != tab_bar:
		return false
	var graphics := GraphicsFixture.plugin(tabs)
	var panel := tabs.get_current_tab_control() as ScrollContainer
	var film_enabled := graphics.film_grain.button_pressed
	graphics.film_grain.button_pressed = true
	await _ticks(1)
	pending = [graphics.pixel_textures, graphics.anti_aliasing, graphics.base_brightness,
		graphics.shadows, graphics.shadow_intensity, graphics.shadow_color, graphics.reset_shadow_color,
		graphics.light_bloom, graphics.bloom_intensity, graphics.contact_shadows, graphics.contact_intensity,
		graphics.ambient_occlusion, graphics.occlusion_intensity, graphics.film_grain, graphics.film_intensity]
	for step in pending.size() + 4:
		_press_key(KEY_TAB)
		await _ticks(1)
		var focused := root.gui_get_focus_owner()
		if pending.has(focused) and panel.get_global_rect().encloses(focused.get_global_rect()):
			pending.erase(focused)
		if pending.is_empty():
			break
	graphics.film_grain.button_pressed = film_enabled
	tab_bar.grab_focus()
	_press_key(KEY_LEFT)
	await _ticks(2)
	return pending.is_empty() and tabs.current_tab == 0


func _check_settings_swipes() -> void:
	const TOUCH_SETTING := "input_devices/pointing/emulate_touch_from_mouse"
	var runtime_setting := Input.emulate_touch_from_mouse
	var project_setting: Variant = ProjectSettings.get_setting(TOUCH_SETTING)
	Input.emulate_touch_from_mouse = true
	ProjectSettings.set_setting(TOUCH_SETTING, true)
	await _exercise_settings_swipes()
	Input.emulate_touch_from_mouse = runtime_setting
	ProjectSettings.set_setting(TOUCH_SETTING, project_setting)


func _exercise_settings_swipes() -> void:
	await _mount()
	await _resize(Vector2i(480, 320))
	var hud := _game.hud
	var live := _game.manager.snapshot()
	_viewport_click(hud.gear)
	await _ticks(3)
	var scroll := hud.settings_scroll
	var route := hud.route_line
	var route_before := route.button_pressed
	var footer := hud.save_exit.get_global_rect()
	var position := hud.panel.position
	var switches_changed := [false]
	for option: CheckButton in [hud.grid_toggle, hud.fps_counter, route, hud.player_outline,
			GraphicsFixture.plugin(hud.settings_tabs).pixel_textures, hud.actor_collision]:
		option.toggled.connect(func(_value: bool) -> void: switches_changed[0] = true)
	scroll.ensure_control_visible(route)
	await _ticks(3)
	if not _record(scroll.get_global_rect().encloses(route.get_global_rect()),
			"A switch is visible as a starting point for the Settings swipe"):
		return
	var initial_offset := scroll.scroll_vertical
	await _settings_swipe(_center(route), Vector2(0, -9))
	_record(scroll.scroll_vertical > initial_offset and not switches_changed[0]
		and route.button_pressed == route_before and paused and _game.manager.snapshot() == live,
		"A vertical touch swipe starting over a switch scrolls the paused list without toggling anything")

	var slider := hud.music_volume
	scroll.ensure_control_visible(slider)
	await _ticks(3)
	var clip := scroll.get_global_rect()
	var bar := slider.get_global_rect()
	var initial_volume := slider.value
	var initial_effects := hud.effects_volume.value
	var changes := [0]
	slider.adjusted.connect(func(_value: float) -> void: changes[0] += 1)
	var had_preferences := FileAccess.file_exists(_settings_path)
	var saved_preferences := FileAccess.get_file_as_bytes(_settings_path) if had_preferences else PackedByteArray()
	var start := Vector2(lerpf(bar.position.x, bar.end.x, 0.25), bar.get_center().y)
	var before_slider_swipe := scroll.scroll_vertical
	if not _record(clip.encloses(bar) and scroll.get_v_scroll_bar().max_value
			- scroll.get_v_scroll_bar().page > before_slider_swipe,
			"Music volume is visible with room to scroll down"):
		return
	await _settings_swipe(start, Vector2(0, -9))
	var saved_unchanged := FileAccess.file_exists(_settings_path) == had_preferences
	if had_preferences:
		saved_unchanged = saved_unchanged and FileAccess.get_file_as_bytes(_settings_path) == saved_preferences
	_record(scroll.scroll_vertical > before_slider_swipe and changes[0] == 0 and saved_unchanged
		and slider.value == initial_volume and hud.effects_volume.value == initial_effects,
		"A vertical swipe over the music slider scrolls without changing either volume (scroll %d → %d, volume %s → %s, committed %d)" % [
			before_slider_swipe, scroll.scroll_vertical, initial_volume, slider.value, changes[0],
		])

	scroll.ensure_control_visible(slider)
	await _ticks(3)
	var touch := InputEventScreenTouch.new()
	touch.position = _center(slider)
	touch.pressed = true
	Input.parse_input_event(touch)
	await _ticks(2)
	var previewed := slider.value != initial_volume
	touch = InputEventScreenTouch.new()
	touch.position = _center(slider)
	touch.canceled = true
	Input.parse_input_event(touch)
	await _ticks(2)
	_record(previewed and slider.value == initial_volume and changes[0] == 0,
		"Canceling a touch restores the volume without committing the preview")

	var before_slider_drag := scroll.scroll_vertical
	bar = slider.get_global_rect()
	start = Vector2(lerpf(bar.position.x, bar.end.x, 0.7), bar.get_center().y)
	# Allow a little vertical drift during an intentional horizontal adjustment.
	await _settings_swipe(start, Vector2(-5, 1))
	var preferences := ConfigFile.new()
	_record(slider.value < initial_volume and hud.effects_volume.value == initial_effects
		and preferences.load(_settings_path) == OK
		and float(preferences.get_value("audio", "music_volume", -1.0)) == slider.value
		and scroll.scroll_vertical == before_slider_drag and paused and _game.manager.snapshot() == live
		and hud.panel.position == position and hud.save_exit.get_global_rect() == footer,
		"A horizontal drag saves the music volume without scrolling the list or moving the paused window")

	await _check_grid_opacity_swipe()
	await _check_brightness_swipe()


func _check_grid_opacity_swipe() -> void:
	var hud := _game.hud
	var slider := hud.grid_opacity
	var scroll := hud.settings_scroll
	if not hud.grid_toggle.button_pressed:
		scroll.ensure_control_visible(hud.grid_toggle)
		await _ticks(3)
		_viewport_click(hud.grid_toggle)
		await _ticks(3)
	scroll.ensure_control_visible(slider)
	await _ticks(3)
	var before := slider.value
	var before_shader: float = _game.grid.get_shader_parameter("grid_opacity")
	var before_scroll := scroll.scroll_vertical
	var before_file := FileAccess.get_file_as_bytes(_settings_path)
	var snapshot := _game.manager.snapshot()
	if not _record(scroll.get_global_rect().encloses(slider.get_global_rect()) and slider.is_visible_in_tree(),
			"Grid opacity is reachable in the short General tab"):
		return
	var previewed := [false]
	slider.preview_changed.connect(func(value: float) -> void:
		if value != before and is_equal_approx(_game.grid.get_shader_parameter("grid_opacity"), slider.ratio):
			previewed[0] = true)
	await _settings_swipe(_center(slider), Vector2(0, -9))
	_record(previewed[0] and scroll.scroll_vertical > before_scroll and slider.value == before
		and is_equal_approx(_game.grid.get_shader_parameter("grid_opacity"), before_shader)
		and FileAccess.get_file_as_bytes(_settings_path) == before_file,
		"A vertical swipe cancels the visible Grid opacity preview without saving")
	scroll.ensure_control_visible(slider)
	await _ticks(3)
	before_scroll = scroll.scroll_vertical
	var rect := slider.get_global_rect()
	var point := Vector2(lerpf(rect.position.x, rect.end.x, 0.75), rect.get_center().y)
	await _settings_swipe(point, Vector2(-5, 1))
	var saved := ConfigFile.new()
	_record(slider.value < before and scroll.scroll_vertical == before_scroll and paused
		and _game.manager.snapshot() == snapshot
		and is_equal_approx(_game.grid.get_shader_parameter("grid_opacity"), slider.ratio)
		and saved.load(_settings_path) == OK and saved.get_value("display", "grid_opacity", -1.0) == slider.value,
		"A horizontal touch drag previews and saves Grid opacity while the game stays paused")


func _check_brightness_swipe() -> void:
	var hud := _game.hud
	var tabs := hud.settings_tabs
	GraphicsFixture.click_tab(root, tabs, 1)
	await _ticks(3)
	var scroll := tabs.get_current_tab_control() as ScrollContainer
	var graphics := GraphicsFixture.plugin(tabs)
	var slider := graphics.base_brightness
	var shader := graphics.get_node("Globals")
	var before := slider.value
	var before_shader: Variant = shader.get("params/base_brightness")
	var before_scroll := scroll.scroll_vertical
	var before_file := FileAccess.get_file_as_bytes(_settings_path)
	var snapshot := _game.manager.snapshot()
	var rect := slider.get_global_rect()
	if not _record(tabs.current_tab == 1 and scroll.get_global_rect().encloses(rect)
			and scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page,
			"Base brightness fits in the scrollable Graphics tab"):
		return
	await _settings_swipe(rect.get_center(), Vector2(0, -9))
	_record(scroll.scroll_vertical > before_scroll and slider.value == before
		and shader.get("params/base_brightness") == before_shader
		and FileAccess.get_file_as_bytes(_settings_path) == before_file,
		"A vertical swipe cancels the brightness preview and leaves the saved preference alone")
	scroll.ensure_control_visible(slider)
	await _ticks(3)
	before_scroll = scroll.scroll_vertical
	rect = slider.get_global_rect()
	var point := Vector2(lerpf(rect.position.x, rect.end.x, 0.75), rect.get_center().y)
	await _settings_swipe(point, Vector2(-5, 1))
	var saved := ConfigFile.new()
	_record(slider.value > before and scroll.scroll_vertical == before_scroll and paused
		and _game.manager.snapshot() == snapshot and saved.load(_settings_path) == OK
		and float(saved.get_value("display", "base_brightness", -1.0)) == slider.value,
		"A horizontal touch drag saves brightness without scrolling or changing the paused game")
	await _check_anti_aliasing_swipe(scroll, graphics.anti_aliasing)
	scroll.ensure_control_visible(graphics.cel_shading)
	await _ticks(3)
	ViewportInput.click(root, _center(graphics.cel_shading))
	await _ticks(3)
	await _check_graphics_slider_swipes(scroll, graphics)


func _check_anti_aliasing_swipe(scroll: ScrollContainer, choice: OptionButton) -> void:
	var popup := choice.get_popup()
	var openings := [0]
	popup.about_to_popup.connect(func() -> void: openings[0] += 1)
	scroll.ensure_control_visible(choice)
	await _ticks(3)
	var before := scroll.scroll_vertical
	var selection := choice.selected
	var preferences := FileAccess.get_file_as_bytes(_settings_path)
	if not _record(scroll.get_global_rect().encloses(choice.get_global_rect()),
			"Anti-aliasing is reachable in the short Graphics tab"):
		return
	await _settings_swipe(_center(choice), Vector2(0, -9))
	_record(scroll.scroll_vertical > before and openings[0] == 0 and not popup.visible
		and choice.selected == selection and FileAccess.get_file_as_bytes(_settings_path) == preferences and paused,
		"A vertical swipe over Anti-aliasing scrolls without opening the menu or changing preferences")
	scroll.ensure_control_visible(choice)
	await _ticks(3)
	var tap := InputEventScreenTouch.new()
	tap.position = _center(choice)
	tap.pressed = true
	Input.parse_input_event(tap)
	await _ticks(1)
	tap = InputEventScreenTouch.new()
	tap.position = _center(choice)
	Input.parse_input_event(tap)
	await _ticks(2)
	_record(openings[0] == 1 and popup.visible and root.get_visible_rect().encloses(Rect2(popup.position, popup.size)),
		"A touch tap opens the native AA choices fully inside the short viewport")
	popup.hide()


func _check_graphics_slider_swipes(scroll: ScrollContainer, graphics: GraphicsFixture.Graphics) -> void:
	var sliders := [graphics.cel_intensity, graphics.outline_thickness, graphics.shadow_intensity,
		graphics.bloom_intensity, graphics.contact_intensity, graphics.occlusion_intensity, graphics.film_intensity]
	var keys := ["cel_intensity", "outline_thickness", "shadow_intensity", "bloom_intensity",
		"contact_intensity", "occlusion_intensity", "film_intensity"]
	for i in sliders.size():
		var slider: HSlider = sliders[i]
		scroll.ensure_control_visible(slider)
		await _ticks(3)
		var clip := scroll.get_global_rect()
		var rect := slider.get_global_rect()
		if not _record(clip.encloses(rect), "%s is reachable on the short Graphics tab" % slider.tooltip_text):
			continue
		var initial := slider.value
		var snapshot := _game.manager.snapshot()
		var file := FileAccess.get_file_as_bytes(_settings_path)
		var before := scroll.scroll_vertical
		var scrollbar := scroll.get_v_scroll_bar()
		var direction := 9 if before >= scrollbar.max_value - scrollbar.page - 1 else -9
		await _settings_swipe(rect.get_center(), Vector2(0, direction))
		_record(scroll.scroll_vertical != before and slider.value == initial
			and FileAccess.get_file_as_bytes(_settings_path) == file,
			"Scrolling cancels the %s touch preview without saving" % slider.tooltip_text)
		scroll.ensure_control_visible(slider)
		await _ticks(3)
		before = scroll.scroll_vertical
		rect = slider.get_global_rect()
		var decrease := initial == slider.max_value
		var start_ratio := 0.75 if decrease else 0.90
		var horizontal_start := Vector2(lerpf(rect.position.x, rect.end.x, start_ratio), rect.get_center().y)
		await _settings_swipe(horizontal_start, Vector2(-3 if decrease else 3, 1))
		var changed := slider.value < initial if decrease else slider.value > initial
		var saved := ConfigFile.new()
		_record(changed and scroll.scroll_vertical == before and paused
			and _game.manager.snapshot() == snapshot and saved.load(_settings_path) == OK
			and float(saved.get_value("display", keys[i], -1.0)) == slider.value,
			"A horizontal %s drag commits without moving the world" % slider.tooltip_text)



func _settings_swipe(start: Vector2, delta: Vector2) -> void:
	var finger := InputEventScreenTouch.new()
	finger.position = start
	finger.pressed = true
	Input.parse_input_event(finger)
	await process_frame
	await physics_frame
	var point := start
	for step in 11:
		point += delta
		var drag := InputEventScreenDrag.new()
		drag.position = point
		drag.relative = delta
		drag.screen_relative = delta
		Input.parse_input_event(drag)
		await process_frame
		await physics_frame
	finger = InputEventScreenTouch.new()
	finger.position = point
	Input.parse_input_event(finger)
	await _ticks(8)


func _check_legacy_window_positions() -> void:
	await _mount()
	var preferences := ConfigFile.new()
	var legacy := Vector2(0, 200)
	for key in ["inventory_position", "container_position", "settings_position"]:
		preferences.set_value("display", key, legacy)
	if not _record(preferences.save(_settings_path) == OK, "Set up legacy window positions in the left strip"):
		return
	await _mount(false)
	if not await _open_chest():
		return
	_record(_pair_fits() and _items.bag.position.y == legacy.y and _items.container.position.y == legacy.y,
		"Opening Inventory and Chest clamps legacy positions beside the menu")
	_viewport_click(_game.hud.gear)
	var panel := _game.hud.panel
	_record(paused and panel.visible and _window_bounds().encloses(panel.get_global_rect())
		and panel.position.y == minf(legacy.y, _window_bounds().end.y - panel.size.y),
		"Opening Settings clamps a legacy position inside the available area")
	await _resize(Vector2i(320, 568))
	var portrait_fits := paused and _window_bounds().encloses(panel.get_global_rect())
	_viewport_click(_game.hud.gear)
	_record(portrait_fits and not paused and _pair_fits()
		and _saved_position() == legacy and _saved_position("container_position") == legacy
		and _saved_position("settings_position") == legacy,
		"Resizing keeps restored windows beside the menu and preserves legacy preferences")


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
	var original := panel.position
	var saved := _saved_position(preference)
	_press_with_held_finger(start)
	var grabbed := header.dragging
	_touch_drag(dest, start, 1)
	_touch(start, false)
	_touch(dest, false, false, 1)
	return grabbed and panel.position == original and _saved_position(preference) == saved


func _press_with_held_finger(point: Vector2) -> void:
	var neutral := Vector2(58, 135)
	_touch(neutral, true)
	_touch(point, true, false, 1)
	_touch(neutral, false)
	_touch(point, true)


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
			return _record(arrived and chest.is_open and not paused and _items.bag.visible and _items.container.visible,
				"Open resolves by visible chest selection and shows both non-pausing panels")
	return _record(false, "The chest is reachable through the visible world")


func _mount(reset_preferences := true, alternate: Chest = null, supply: StorageFixture = null) -> void:
	await _unmount()
	if reset_preferences and FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	root.size = DESKTOP
	_game = MainScene.instantiate() as Game
	var yard := YardFixture.add_unkeyed_yard(_game)
	if alternate:
		yard.targets.append(alternate)
		yard.add_child(ChestView.new(alternate))
	if supply:
		yard.targets.append(supply)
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
	var bounds := _window_bounds()
	for control: Control in [_items.bag, _items.container, _items.close, _items.container_close, _items.take_all]:
		if not control.is_visible_in_tree() or not bounds.encloses(control.get_global_rect()):
			return false
	return _menu_positioned()


func _window_bounds() -> Rect2:
	var viewport := root.get_visible_rect()
	var strip := _game.hud.get_node("Strip") as Control
	var left := Vector2(strip.get_global_rect().end.x, viewport.position.y)
	return Rect2(left, viewport.end - left)


func _menu_positioned() -> bool:
	var strip := _game.hud.get_node("Strip") as Control
	var menu := strip.get_global_rect()
	var inventory := _items.backpack.get_global_rect()
	var settings := _game.hud.gear.get_global_rect()
	return _items.backpack.is_visible_in_tree() and _game.hud.gear.is_visible_in_tree() \
		and menu.encloses(inventory) and menu.encloses(settings) \
		and inventory.position.y - menu.position.y < inventory.size.y \
		and menu.end.y - settings.end.y < settings.size.y


func _panels_overlap() -> bool:
	return _items.bag.get_global_rect().intersects(_items.container.get_global_rect())


func _visible_header_labels(panel: Control) -> Array[String]:
	var labels: Array[String] = []
	for label: Label in panel.get_node("Header").find_children("*", "Label"):
		if label.is_visible_in_tree():
			labels.append(label.text)
	return labels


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
	_press_key(KEY_ESCAPE)


func _press_key(keycode: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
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
