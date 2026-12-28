extends SceneTree
## Run with Godot --headless --path . --script res://tests/chest_test.gd.

const Game := preload("res://game/main.gd")
const MainScene := preload("res://game/main.tscn")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractableView := preload("res://game/world/interactable_view.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
const DESKTOP := Vector2i(1280, 720)
const STONE := Vector2i(1, -3)
const NEAR := Vector2i(1, -2)
const FRONT := Vector2i(0, -5)
const SIDE := Vector2i(1, -6)
const HOUSE := Vector2i(-3, 4)
const SPAWN := Vector2i.ZERO
const CHEST_FACE := Vector3(0, 0.45, -6)
const STONE_FACE := Vector3(1, 0.82, -2.559)
const HOUSE_FACE := Vector3(-2.5, 0.65, 4)

var _game: Game
var _settings_path: String
var _passed := 0
var _failed := 0
var _events: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var directory := OS.get_environment("TEMP")
	if directory.is_empty():
		directory = "user://"
	_settings_path = directory.path_join("den-of-evil-chest-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	await _check_tap_pause_and_actions()
	await _check_locked_feedback()
	await _check_hold_refresh()
	await _check_overlap_menu()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("Chest viewport tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_tap_pause_and_actions() -> void:
	await _mount()
	var chest := _game.yard.chest
	var gate := _game.yard.doors[STONE]
	var point := _point_for(chest, CHEST_FACE)
	if not _record(point != Vector2.INF and not chest.is_open and not gate.is_open,
		"Fresh yard loads a closed chest that is visible from spawn"):
		return
	ViewportInput.touch(root, point, true)
	await _ticks(3)
	var rested_on_press := _at_rest(SPAWN)
	ViewportInput.touch(root, point, false)
	await _ticks(7)
	var approaching := _game.walk.is_moving() and not chest.is_open and STONE in _game.walk.remaining_route()
	_click_control(_game.hud.gear)
	var held_position := _game.walk.position
	await _ticks(18)
	var suspended := paused and _game.walk.position == held_position and not gate.is_open and not chest.is_open
	_click_control(_game.hud.gear)
	await _wait_for_walk()
	await _ticks(20)
	_record(rested_on_press and approaching and suspended and not paused and gate.is_open and chest.is_open
		and _at_rest(FRONT) and _game.walk.direction == Vector2i.UP and _successes(chest, &"Open") == 1,
		"A chest tap routes through the gate and resumes once after Settings closes")

	_game.actor.move_to(SIDE)
	await _wait_for_walk()
	point = _point_for(chest, CHEST_FACE)
	if not _record(point != Vector2.INF and _at_rest(SIDE), "Chest can be targeted from its side Examine tile"):
		return
	ViewportInput.click(root, point, MOUSE_BUTTON_RIGHT)
	await _ticks(3)
	var portrait_open := _game.hud.action_menu.visible and not paused
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(320, 568)
	await _ticks(3)
	var fits := _game.hud.action_menu.visible and root.get_visible_rect().encloses(_game.hud.action_menu.get_global_rect())
	var chose_examine := await _choose("Examine")
	_record(portrait_open and fits and chose_examine and _at_rest(SIDE) and chest.is_open
		and _successes(chest, &"Examine") == 1 and _game.hud.action_hint.visible
		and _game.hud.action_hint.text == "There are items inside.",
		"Portrait Examine does not click through and leaves the chest open at the side position")
	root.size = DESKTOP
	root.min_size = Vector2i(600, 400)
	await _ticks(3)
	point = _point_for(chest, CHEST_FACE)
	if not _record(point != Vector2.INF, "The open chest still picks as an interactive target"):
		return
	ViewportInput.click(root, point)
	await _wait_for_walk()
	_record(_at_rest(FRONT) and not chest.is_open and _successes(chest, &"Close") == 1,
		"Primary Close from the Examine side returns to the front and executes only once")


func _check_locked_feedback() -> void:
	await _mount(true)
	var chest := _game.yard.chest
	var gate := _game.yard.doors[STONE]
	var door_point := _point_for(gate, STONE_FACE)
	if not _record(door_point != Vector2.INF and gate.locked and not chest.is_open,
		"Initially locked door and closed chest are separate targets"):
		return
	ViewportInput.click(root, door_point, MOUSE_BUTTON_RIGHT)
	await _ticks(3)
	var title := _game.hud.action_menu.find_child("Title", true, false) as Label
	_record(title != null and title.text == "Locked door" and _choice_names() == ["Unlock"],
		"An initially locked door displays the correct title and only Unlock")
	_game.hud.action_menu.hide()
	var point := _point_for(chest, CHEST_FACE)
	if not _record(point != Vector2.INF, "Chest is visible beyond the locked doorway"):
		return
	ViewportInput.click(root, point)
	await _wait_for_walk()
	point = _point_for(chest, CHEST_FACE)
	if point != Vector2.INF:
		ViewportInput.hover(root, point)
	await _ticks(6)
	_record(point != Vector2.INF and _at_rest(NEAR) and not chest.is_open and _game.hud.action_hint.visible
		and _game.hud.action_hint.text == "Door locked" and _successes(chest, &"Open") == 0,
		"Lock feedback wins over chest hover and leaves the chest untouched")
	door_point = _point_for(gate, STONE_FACE)
	if door_point == Vector2.INF:
		_record(false, "Locked leaf is clickable from the approach")
		return
	ViewportInput.click(root, door_point, MOUSE_BUTTON_RIGHT)
	var chose_unlock := await _choose("Unlock")
	await _wait_for_walk()
	await _ticks(14)
	var waiting := chose_unlock and _at_rest(NEAR) and not gate.locked and not chest.is_open
	point = _point_for(chest, CHEST_FACE)
	if point == Vector2.INF:
		_record(false, "Chest is clickable again after unlocking")
		return
	ViewportInput.click(root, point)
	await _wait_for_walk()
	_record(waiting and _at_rest(FRONT) and chest.is_open and _successes(chest, &"Open") == 1,
		"Unlocking does not retry the old chest command, and a fresh click succeeds")


func _check_hold_refresh() -> void:
	await _mount()
	var gate := _game.yard.doors[STONE]
	var refreshed := true
	for action: StringName in [&"Open", &"Close"]:
		var point := _game.camera.unproject_position(Vector3(STONE.x, 0, STONE.y))
		var selection := _game._pick(point)
		refreshed = refreshed and selection != null and selection.tile == STONE
		ViewportInput.touch(root, point, true)
		await _ticks(3)
		gate.perform(action)
		await _ticks(31)
		var expected := ["Close", "Walk here"] if action == &"Open" else ["Open", "Lock"]
		var actual := _choice_names()
		refreshed = refreshed and _game.hud.action_menu.visible and actual == expected
		ViewportInput.touch(root, point, false)
		await _ticks(4)
		refreshed = refreshed and _at_rest(SPAWN) and _events.is_empty()
		_game.hud.action_menu.hide()
	_record(refreshed, "A long press refreshes Walk here after the threshold opens or closes without a release click")


func _check_overlap_menu() -> void:
	var alternate := Chest.new(HOUSE)
	alternate.solid = false
	await _mount(false, alternate)
	var house := _game.yard.doors[HOUSE]
	var point := _point_for(house, HOUSE_FACE)
	if not _record(point != Vector2.INF, "The real thin door picks in the overlapping-target fixture"):
		return
	var selection := _game._pick(point)
	ViewportInput.click(root, point, MOUSE_BUTTON_RIGHT)
	await _ticks(3)
	var ordered := selection.primary == house and selection.targets == [house, alternate] and selection.ground \
		and _choice_names() == ["Open door", "Lock door", "Open chest", "Examine chest", "Walk here"]
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(568, 320)
	await _ticks(4)
	var fits := _game.hud.action_menu.visible and root.get_visible_rect().encloses(_game.hud.action_menu.get_global_rect())
	_record(ordered and fits and _at_rest(SPAWN),
		"An overlapping context keeps distinct ordered targets, offers floor, and fits a short viewport")
	_game.world.remove_target(alternate)
	_record(not _game.hud.action_menu.visible and not _game.world.has_target(alternate) and not alternate.is_open,
		"Removing an overlapping target immediately dismisses the stale menu")

	root.size = DESKTOP
	root.min_size = Vector2i(600, 400)
	await _ticks(3)
	point = _point_for(house, HOUSE_FACE)
	if point == Vector2.INF:
		_record(false, "Remaining door is clickable after removing its neighbor")
		return
	ViewportInput.click(root, point, MOUSE_BUTTON_RIGHT)
	await _ticks(3)
	var current := _choice_names() == ["Open", "Lock", "Walk here"]
	var walked := await _choose("Walk here")
	await _wait_for_walk()
	_record(current and walked and _at_rest(HOUSE) and house.is_open and not alternate.is_open and _events.is_empty(),
		"Walk here issues a floor route, with only automatic door passage and no stale object action")


func _mount(locked := false, alternate: Chest = null) -> void:
	root.size = DESKTOP
	if is_instance_valid(_game):
		current_scene = null
		_game.queue_free()
		await process_frame
	_game = MainScene.instantiate() as Game
	var yard = _game.get_node("TestYard")
	if locked:
		yard.doors[STONE].locked = true
	if alternate:
		yard.targets.append(alternate)
	_game.get_node("HUD").settings_path = _settings_path
	root.add_child(_game)
	current_scene = _game
	_events.clear()
	_game.actor.resolved.connect(_on_result)
	await _ticks(3)


func _on_result(target: Interactable, action: StringName, result: Interactable.Result) -> void:
	_events.append([target, action, result.success])


func _successes(target: Interactable, action: StringName) -> int:
	var count := 0
	for event in _events:
		if event[0] == target and event[1] == action and event[2]:
			count += 1
	return count


func _point_for(target: Interactable, point: Vector3) -> Vector2:
	for offset in [Vector3.ZERO, Vector3(0, -0.17, 0), Vector3(0, 0.22, 0), Vector3(0.13, 0, 0)]:
		var screen := _game.camera.unproject_position(point + offset)
		if root.get_visible_rect().has_point(screen):
			var selection := _game._pick(screen)
			if selection and selection.primary == target:
				return screen
	return Vector2.INF


func _choose(label: String) -> bool:
	await _ticks(2)
	var choice := _game.hud.action_menu.find_child(label, true, false) as Button
	if not choice or not choice.is_visible_in_tree():
		return false
	_click_control(choice)
	await _ticks(3)
	return true


func _choice_names() -> Array:
	return _game.hud.action_menu.find_children("*", "Button", true, false).map(func(node: Node): return node.text)


func _click_control(control: Control) -> void:
	ViewportInput.click(root, control.get_global_rect().get_center())


func _wait_for_walk() -> void:
	await physics_frame
	await physics_frame
	for i in range(300):
		if not _game.walk.is_moving():
			break
		await physics_frame
	await process_frame
	await process_frame


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame
	await process_frame
	await process_frame


func _at_rest(tile: Vector2i) -> bool:
	return _game.walk.tile == tile and _game.walk.position == Vector2(tile) and not _game.walk.is_moving()


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
