extends SceneTree
## Exercise the Alt overlay through the normal viewport and live yard.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const DESKTOP := Vector2i(1280, 720)
const COMPACT := Vector2i(600, 400)
const CHEST_KEY_ID := &"courtyard_chest_key"

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_folder = ProjectSettings.globalize_path("user://ground-labels-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate the label test settings and saves"):
		root.size = DESKTOP
		_game = Main.instantiate() as Game
		_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
		_game.saves.directory = _folder.path_join("checkpoints")
		root.add_child(_game)
		await _settle()
		if _check(_game.phase == Game.Phase.PLAYING, "Start the real yard with its authored ground items"):
			await _binding()
			await _status_row()
			await _live_items()
			await _interruption()
		_game.queue_free()
		await _settle()
		paused = false
		for file in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(file))
		_check(DirAccess.remove_absolute(_folder) == OK, "Remove the isolated test profile")
	print("Ground item label tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _binding() -> void:
	_check(_captions().is_empty(), "No ground labels appear before Alt is pressed")
	for side: KeyLocation in [KEY_LOCATION_LEFT, KEY_LOCATION_RIGHT]:
		_alt(true, side)
		await _settle()
		_check(_captions() == ["Chest key", "Rope"] and _game.walk.tile == Vector2i.ZERO
			and not _game.walk.is_moving(), "Alt at location %d reveals only ground items without moving" % side)
		_alt(false, side)
		await _settle()
		_check(_captions().is_empty(), "Alt release at location %d hides all ground labels" % side)
	_alt(true, KEY_LOCATION_LEFT)
	_alt(true, KEY_LOCATION_RIGHT)
	_alt(false, KEY_LOCATION_RIGHT, true)
	await _settle()
	_check(_captions() == ["Chest key", "Rope"], "Releasing one Alt keeps labels while the other Alt remains held")
	_alt(false, KEY_LOCATION_LEFT)
	await _settle()
	_check(_captions().is_empty(), "Only releasing the final Alt hides labels")


func _status_row() -> void:
	var camera := _game.camera
	var yaw := camera._yaw
	var pitch := camera._pitch
	root.size = COMPACT
	camera._orbit(Vector2(654, 512))
	_zoom(MOUSE_BUTTON_WHEEL_UP, 14.0)
	_alt(true)
	await _settle()
	var first := _game.yard.targets_by_id.get(CHEST_KEY_ID) as GroundItem
	if _check(first != null, "Keep the original chest key in place for the overhead check"):
		var point := camera.unproject_position(_game.yard.ground_items[first.cell].global_position)
		var labels := _visible_labels()
		var in_status_area := point.y < 75.0 and root.get_visible_rect().has_point(point)
		var clear := _game.fps_label.visible and _game.elevation.visible
		for label in labels:
			var rect := label.get_global_rect()
			clear = clear and not rect.intersects(_game.elevation.get_global_rect()) \
				and not rect.intersects(_game.fps_label.get_global_rect())
		_check(in_status_area and _captions().has("Chest key") and clear,
			"The compact overhead key caption stays clear of the FPS and elevation readouts")
	_alt(false)
	_zoom(MOUSE_BUTTON_WHEEL_DOWN, 14.0)
	camera._orbit(Vector2(camera._yaw - yaw, pitch - camera._pitch))
	root.size = DESKTOP
	await _settle()


func _live_items() -> void:
	_alt(true)
	await _settle()
	var first := _game.yard.targets_by_id.get(CHEST_KEY_ID) as GroundItem
	if not _check(first != null, "Use the authored key for a real viewport pickup"):
		_alt(false)
		return
	var model_point := _game.yard.ground_items[first.cell].global_position + Vector3.UP * 0.02
	var pointer := _game.camera.unproject_position(model_point)
	var pick := _game._pick(pointer)
	if not _check(pick and pick.primary == first, "Pick the key from the ground while Alt is held"):
		_alt(false)
		return
	Inputs.click(root, pointer)
	var bag := _game.items.bag
	for tick in 240:
		if bag.has_item(&"chest_key"):
			break
		await physics_frame
	await _settle()
	if not _check(bag.has_item(&"chest_key") and not _game.yard.targets_by_id.has(CHEST_KEY_ID)
			and _captions() == ["Rope"], "The click takes the key and its label disappears while still holding Alt"):
		_alt(false)
		return

	bag.add(&"house_key", 1)
	bag.add(&"coins", 28)
	_check(_game.items.drop(0) and _game.items.drop(1) and _game.items.drop(2),
		"Drop both keys and a stack of 28 coins to create a tight cluster")
	var origin := _game.actor.location
	var first_bag := _game.world.spawn_loot(origin, [[&"coins", 13], [&"rope", 1]])
	var second_bag := _game.world.spawn_loot(origin, [[&"coins", 5], [&"rope", 1]])
	await _settle()
	_check(first_bag and second_bag and _captions() == ["Chest key", "Coins × 28", "House key", "Loot bag", "Loot bag", "Rope"],
		"New drops appear while Alt stays held and loot bag contents stay in the bag")

	_game.camera._orbit(Vector2(195, 0))
	_zoom(MOUSE_BUTTON_WHEEL_DOWN, 6.0)
	root.size = COMPACT
	await _settle()
	_check(root.size == COMPACT and _captions().has("Chest key") and _captions().has("House key")
		and _captions().has("Coins × 28") and _layout_fits(),
		"Both key names and the coin count fit without label overlap after zoom and resize")
	root.size = DESKTOP
	_alt(false)
	await _settle()


func _interruption() -> void:
	_alt(true)
	_alt(true, KEY_LOCATION_RIGHT)
	await _settle()
	_check(not _captions().is_empty(), "The label input remains usable after a resize")
	root.focus_exited.emit()
	await _settle()
	_check(_captions().is_empty(), "Losing window focus hides labels while two Alt keys were held")
	_alt(true, KEY_LOCATION_RIGHT)
	await _settle()
	var reappeared := not _captions().is_empty()
	_alt(false, KEY_LOCATION_RIGHT)
	await _settle()
	_check(reappeared and _captions().is_empty(), "Focus loss clears both holds so a new single Alt press and release works")
	_alt(false)

	_alt(true)
	await _settle()
	Inputs.click(root, _game.hud.gear.get_global_rect().get_center())
	await _settle()
	_check(paused and _game.hud.panel.visible and _captions().is_empty(),
		"Opening Settings clears the labels immediately")
	_alt(false)
	Inputs.click(root, _game.hud.gear.get_global_rect().get_center())
	await _settle()
	_check(not paused and _captions().is_empty(), "Releasing Alt in Settings leaves labels hidden on resume")

	_alt(true)
	await _settle()
	_check(not _captions().is_empty(), "A fresh press restores labels after resuming")
	var replaced := _game.manager.replace_map(&"toll_fork").is_empty()
	await _settle()
	_check(replaced and _game.yard.ground_items.is_empty() and _captions().is_empty(),
		"Changing to a map with no ground items clears every old label while Alt stays held")
	_alt(false)


func _visible_labels() -> Array[Label]:
	var labels: Array[Label] = []
	for child in _game.hud.ground_labels.get_children():
		var label := child as Label
		if label and label.is_visible_in_tree():
			labels.append(label)
	return labels


func _captions() -> Array[String]:
	var captions: Array[String] = []
	for label in _visible_labels():
		captions.append(label.text)
	captions.sort()
	return captions


func _layout_fits() -> bool:
	var placed: Array[Rect2] = []
	for label in _visible_labels():
		var rect := label.get_global_rect()
		if label.mouse_filter != Control.MOUSE_FILTER_IGNORE or not root.get_visible_rect().encloses(rect):
			return false
		for other in placed:
			if rect.intersects(other):
				return false
		placed.append(rect)
	return true


func _zoom(button: MouseButton, ticks: float) -> void:
	var point := Vector2(root.size) * 0.5
	Inputs.mouse_button(root, point, button, true, ticks)
	Inputs.mouse_button(root, point, button, false, ticks)


func _alt(down: bool, side := KEY_LOCATION_LEFT, other_side_held := false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ALT
	event.physical_keycode = KEY_ALT
	event.location = side
	event.pressed = down
	event.alt_pressed = down or other_side_held
	root.push_input(event)


func _settle() -> void:
	for frame in 3:
		await process_frame


func _check(condition: bool, description: String) -> bool:
	print(("PASS " if condition else "FAIL ") + description)
	if condition:
		_passed += 1
	else:
		_failed += 1
	return condition
