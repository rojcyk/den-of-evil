extends SceneTree
## Run with Godot --headless --path . --script res://tests/chest_test.gd.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const MainScene := preload("res://game/main.tscn")
const Chest := preload("res://game/world/chest.gd")
const ChestView := preload("res://game/world/chest_view.gd")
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
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	var directory := OS.get_environment("TEMP")
	if directory.is_empty():
		directory = "user://"
	_settings_path = directory.path_join("den-of-evil-chest-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	await _check_tap_pause_and_actions()
	await _check_locked_feedback()
	await _check_hold_refresh()
	await _check_native_long_press()
	await _check_paused_hold()
	await _check_notice_lifetime()
	await _check_overlap_menu()
	await _check_removed_target_during_hold()
	await _check_chest_lock_menu()
	await _check_chest_picking_shapes()
	await _check_removed_mounted_targets()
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


func _check_native_long_press() -> void:
	await _mount()
	var chest := _game.yard.chest
	var point := _point_for(chest, CHEST_FACE)
	if not _record(point != Vector2.INF, "The closed chest is selectable for the long-press gesture"):
		return
	ViewportInput.touch(root, point, true)
	await _ticks(32)
	var choices := _choice_names()
	var opened := _game.hud.action_menu.visible and "Examine" in choices
	# iOS can send another pressed event for the same finger after 500 ms.
	var continued := point + Vector2(1, 0)
	ViewportInput.touch(root, continued, true, 0, true)
	await _ticks(2)
	ViewportInput.touch(root, continued, false)
	await _ticks(4)
	var kept_original := opened and _game.hud.action_menu.visible and _choice_names() == choices and _at_rest(SPAWN)
	var examined := await _choose("Examine")
	await _wait_for_walk()
	_record(kept_original and examined and not chest.is_open and _successes(chest, &"Examine") == 1
		and _successes(chest, &"Open") == 0,
		"The native long-press notification leaves the chest menu open without issuing its default action")


func _check_paused_hold() -> void:
	await _mount()
	var chest := _game.yard.chest
	var point := _point_for(chest, CHEST_FACE)
	if point == Vector2.INF:
		_record(false, "A world hold can start on the closed chest before pausing")
		return
	ViewportInput.touch(root, point, true)
	await _ticks(16)
	var early := not _game.hud.action_menu.visible and _at_rest(SPAWN)
	_click_control(_game.hud.gear)
	await _ticks(35)
	var canceled := paused and not _game.hud.action_menu.visible and _at_rest(SPAWN)
	_click_control(_game.hud.gear)
	await _ticks(35)
	ViewportInput.touch(root, point, false)
	await _ticks(4)
	canceled = canceled and not paused and not _game.hud.action_menu.visible and _at_rest(SPAWN)

	ViewportInput.touch(root, point, true)
	await _ticks(16)
	var no_stale_timeout := not _game.hud.action_menu.visible
	await _ticks(16)
	ViewportInput.touch(root, point, false)
	_record(early and canceled and no_stale_timeout and _game.hud.action_menu.visible and _at_rest(SPAWN),
		"Pause cancels the pending hold and a fresh hold uses its own full delay")


func _check_notice_lifetime() -> void:
	await _mount()
	var chest := _game.yard.chest
	var hint := _game.hud.action_hint
	_game.actor.move_to(FRONT)
	await _wait_for_walk()
	# Keep the pointer over the HUD so hover never replaces an expired notice.
	var gear := _game.hud.gear.get_global_rect().get_center()
	ViewportInput.hover(root, gear)
	_game.actor.interact(chest, &"Examine")
	await _ticks(60)
	var examined := hint.visible and hint.text == "An iron-bound chest."
	_game.actor.interact(chest, &"Lock")
	await _ticks(16)
	var replaced := hint.visible and hint.text == "Chest locked"
	_click_control(_game.hud.gear)
	await _ticks(110)
	_click_control(_game.hud.gear)
	await _ticks(35)
	var resumed := not paused and hint.visible and hint.text == "Chest locked"
	await _ticks(50)
	_record(examined and replaced and resumed and not hint.visible
		and _at_rest(FRONT) and chest.locked,
		"Replacement feedback has a fresh lifetime, suspends its countdown in Settings and eventually hides")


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
		and _choice_names() == ["Open door", "Lock door", "Open chest", "Lock chest", "Examine chest", "Walk here"]
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(568, 320)
	await _ticks(4)
	var fits := _game.hud.action_menu.visible and root.get_visible_rect().encloses(_game.hud.action_menu.get_global_rect())
	_record(ordered and fits and _at_rest(SPAWN),
		"An overlapping context keeps distinct ordered targets, offers floor, and fits a short viewport")
	selection = null
	var removed: WeakRef = weakref(alternate)
	_game.world.remove_target(alternate)
	_record(not _game.hud.action_menu.visible and not _game.world.has_target(alternate) and not alternate.is_open,
		"Removing an overlapping target immediately dismisses the stale menu")
	alternate = null

	root.size = DESKTOP
	root.min_size = Vector2i(600, 400)
	await _ticks(3)
	_record(removed.get_ref() == null, "The mounted yard releases the removed overlapping target")
	point = _point_for(house, HOUSE_FACE)
	if point == Vector2.INF:
		_record(false, "Remaining door is clickable after removing its neighbor")
		return
	ViewportInput.click(root, point, MOUSE_BUTTON_RIGHT)
	await _ticks(3)
	var current := _choice_names() == ["Open", "Lock", "Walk here"]
	var walked := await _choose("Walk here")
	await _wait_for_walk()
	_record(current and walked and _at_rest(HOUSE) and house.is_open and _events.is_empty(),
		"Walk here issues a floor route, with only automatic door passage and no stale object action")


func _check_removed_target_during_hold() -> void:
	var chest := Chest.new(HOUSE)
	chest.solid = false
	await _mount(false, chest)
	var house := _game.yard.doors[HOUSE]
	var point := _point_for(house, HOUSE_FACE)
	if not _record(point != Vector2.INF, "The overlapping door can be targeted before a long press"):
		return
	var removed: WeakRef = weakref(house)
	ViewportInput.touch(root, point, true)
	await _ticks(3)
	var early := not _game.hud.action_menu.visible
	_game.world.remove_target(house)
	house = null
	await _ticks(31)
	ViewportInput.touch(root, point, false)
	await _ticks(2)
	var chest_menu := _game.hud.action_menu.visible and _choice_names() == ["Open", "Lock", "Examine", "Walk here"]
	_record(early and chest_menu and removed.get_ref() == null and _at_rest(SPAWN) and _events.is_empty(),
		"A hold releases its removed door while the surviving chest menu is open")
	var examined := await _choose("Examine")
	await _wait_for_walk()
	_record(examined and _successes(chest, &"Examine") == 1 and not chest.is_open,
		"The surviving chest can be examined after the held door disappears")


func _check_chest_lock_menu() -> void:
	await _mount()
	var chest := _game.yard.chest
	var point := _point_for(chest, CHEST_FACE)
	if not _record(point != Vector2.INF, "Closed chest can be targeted to lock"):
		return
	ViewportInput.click(root, point, MOUSE_BUTTON_RIGHT)
	await _ticks(2)
	var lock_offered := _choice_names() == ["Open", "Lock", "Examine"]
	var chose_lock := await _choose("Lock")
	await _wait_for_walk()
	_record(lock_offered and chose_lock and _at_rest(FRONT) and chest.locked and not chest.is_open
		and _successes(chest, &"Lock") == 1 and not _game.hud.items.container.visible,
		"Lock is chosen in context, walks to the front and cannot open the lid")

	_game.actor.move_to(SIDE)
	await _wait_for_walk()
	point = _point_for(chest, CHEST_FACE)
	if not _record(point != Vector2.INF, "Locked chest can be targeted from its Examine side"):
		return
	ViewportInput.touch(root, point, true)
	ViewportInput.touch(root, point, false)
	await _ticks(3)
	_record(chest.locked and _at_rest(SIDE) and _successes(chest, &"Examine") == 1
		and _game.hud.action_hint.visible and _game.hud.action_hint.text == "The chest is locked."
		and _game.items.bag.used() == 0 and not _game.hud.items.container.visible,
		"Tapping a locked chest examines it from the side without opening or taking stock")
	ViewportInput.click(root, point, MOUSE_BUTTON_RIGHT)
	await _ticks(2)
	var unlock_offered := _choice_names() == ["Examine", "Unlock"]
	chest.perform(&"Unlock")
	_record(unlock_offered and not _game.hud.action_menu.visible and not chest.is_open and _at_rest(SIDE),
		"Changing lock state dismisses the stale context immediately")
	chest.perform(&"Lock")
	ViewportInput.click(root, point, MOUSE_BUTTON_RIGHT)
	var chose_unlock := await _choose("Unlock")
	await _wait_for_walk()
	_record(chose_unlock and _at_rest(FRONT) and not chest.locked and not chest.is_open
		and _successes(chest, &"Unlock") == 1 and not _game.hud.items.container.visible,
		"Explicit context Unlock walks from the side to the front and leaves the lid closed")
	point = _point_for(chest, CHEST_FACE)
	if not _record(point != Vector2.INF, "Unlocked chest is available for a fresh Open"):
		return
	ViewportInput.click(root, point)
	await _wait_for_walk()
	_record(chest.is_open and _successes(chest, &"Open") == 1
		and _game.hud.items.container.visible and chest.contents.quantity_at(0) == 100,
		"Only a fresh Open reveals the original chest stock")


func _check_chest_picking_shapes() -> void:
	var second := Chest.new(Vector2i(2, -6))
	await _mount(false, second, true)
	var first := _game.yard.chest
	var first_view: ChestView
	var second_view: ChestView
	for child: Node in _game.yard.find_children("*", "Node3D", true, false):
		if child is ChestView:
			if child.target == first:
				first_view = child
			elif child.target == second:
				second_view = child
	if not _record(first_view != null and second_view != null, "Picking fixture mounts two actual chest views"):
		return
	var first_shapes := _colliders(first_view)
	var second_shapes := _colliders(second_view)
	if not _record(first_shapes.size() > 0 and first_shapes.size() == second_shapes.size(),
		"Each chest view mounts matching picking parts"):
		return
	var first_before: Array[Transform3D] = []
	var second_before: Array[Transform3D] = []
	var shared := true
	for i in first_shapes.size():
		var a := first_shapes[i]
		var b := second_shapes[i]
		first_before.append(a.global_transform)
		second_before.append(b.global_transform)
		shared = shared and a != b and a.shape != null and a.shape == b.shape
	var second_face := Vector3(2, 0.45, -6)
	_record(shared and _point_for(first, CHEST_FACE) != Vector2.INF and _point_for(second, second_face) != Vector2.INF,
		"Same-model chest views share shape resources but own separate colliders and picks")

	first.perform(&"Open")
	await _ticks(22)
	var moving_part := -1
	var stationary_part := -1
	var unchanged := true
	for i in first_shapes.size():
		if not first_shapes[i].global_transform.is_equal_approx(first_before[i]):
			moving_part = i
		else:
			stationary_part = i
		unchanged = unchanged and second_shapes[i].global_transform.is_equal_approx(second_before[i])
	if not _record(moving_part >= 0 and unchanged and first.is_open and not second.is_open,
		"Opening one chest updates only its own picking pose"):
		return
	_record(stationary_part >= 0 and first_shapes[stationary_part].shape != first_shapes[moving_part].shape,
		"The chest body and moving lid use distinct shape resources")
	var mesh := first_view.model.find_children("*", "MeshInstance3D")[moving_part] as MeshInstance3D
	mesh.hide()
	first.changed.emit()
	await _ticks(2)
	_record(first_shapes[moving_part].disabled and not second_shapes[moving_part].disabled
		and _point_for(second, second_face) != Vector2.INF,
		"Hiding a picking mesh leaves the other chest's matching part visible and selectable")
	var reused_shape := second_shapes[moving_part].shape
	_game.world.remove_target(first)
	await _ticks(2)
	_record(not is_instance_valid(first_view) and second_shapes[moving_part].shape == reused_shape
		and _point_for(second, second_face) != Vector2.INF,
		"Removing one chest releases its view while the other retains shared shape and picking")


func _check_removed_mounted_targets() -> void:
	await _mount()
	var gate := _game.yard.doors[STONE]
	var chest := _game.yard.chest
	_game.actor.interact(gate, &"Open")
	await _wait_for_walk()
	var gate_opened := _at_rest(NEAR) and gate.is_open and _successes(gate, &"Open") == 1
	var removed_gate: WeakRef = weakref(gate)
	_game.world.remove_target(gate)
	gate = null
	await _ticks(2)
	_record(gate_opened and removed_gate.get_ref() == null and _at_rest(NEAR),
		"The mounted yard releases an operated door while the actor stays idle")

	_game.actor.interact(chest, &"Open")
	await _wait_for_walk()
	var chest_opened := _at_rest(FRONT) and chest.is_open and _successes(chest, &"Open") == 1 \
		and _game.items.container == chest and _game.hud.items.container.visible
	var removed_chest: WeakRef = weakref(chest)
	_game.world.remove_target(chest)
	chest = null
	await _ticks(2)
	_record(chest_opened and removed_chest.get_ref() == null and _at_rest(FRONT)
		and _game.items.container == null and not _game.hud.items.container.visible,
		"Removing the active chest releases it and closes its container panel in the mounted yard")


func _colliders(view: ChestView) -> Array[CollisionShape3D]:
	var parts: Array[CollisionShape3D] = []
	for child: Node in view.get_children():
		if child is CollisionShape3D:
			parts.append(child)
	return parts


func _mount(locked := false, alternate: Chest = null, show_alternate := false) -> void:
	root.size = DESKTOP
	if is_instance_valid(_game):
		current_scene = null
		_game.queue_free()
		await process_frame
	_game = MainScene.instantiate() as Game
	var yard := YardFixture.add_unkeyed_yard(_game)
	if locked:
		yard.doors[STONE].locked = true
	if alternate:
		yard.targets.append(alternate)
		if show_alternate:
			yard.add_child(ChestView.new(alternate))
	_game.get_node("HUD").settings_path = _settings_path
	root.add_child(_game)
	current_scene = _game
	_events.clear()
	_game.actor.resolved.connect(_on_result)
	await _ticks(3)


func _on_result(target: Interactable, action: StringName, result: Interactable.Result) -> void:
	var target_id := target.get_instance_id() if target else 0
	_events.append([target_id, action, result.success])


func _successes(target: Interactable, action: StringName) -> int:
	var count := 0
	for event in _events:
		if event[0] == target.get_instance_id() and event[1] == action and event[2]:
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
