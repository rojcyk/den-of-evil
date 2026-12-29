extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- world_location.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Location := preload("res://game/world/world_location.gd")
const World := preload("res://game/world/world_simulation.gd")
const WorldPick := preload("res://game/world/world_pick.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Chest := preload("res://game/world/chest.gd")
const Pointer := preload("res://game/world/world_pointer.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
const STEP := 1.0 / 60.0
const BOUNDS := Rect2i(-4, -4, 9, 10)
const START := Vector2i(-2, 3)
const BOX := Vector2i(1, -2)
const FRONT := Vector2i(0, -5)
const HOUSE := Vector2i(-3, 4)
const MENU_POINT := Vector2(740, 410)

var _passed := 0
var _failed := 0
var _game: Game
var _settings_path: String
var _events: Array[Array] = []


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://den-of-evil-location-test-%d.cfg" % OS.get_process_id()
	_check_key_and_reconstruction()
	_check_bad_ids()
	_check_simulation_isolation()
	await _check_foreign_picks()
	await _check_removed_tap()
	await _unmount()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("World location tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_key_and_reconstruction() -> void:
	var layout := load("res://tests/fixtures/toll_fork.tres") as MapDefinition
	var first := MapInstance.new(layout, &"visit_17")
	var arrival := first.entrance_location(&"north_road")
	var owner: WeakRef = weakref(first)
	var expected := [&"toll_fork", &"visit_17", &"ground", Vector2i(1, -4)]
	var key := arrival.key()
	var indexed: Dictionary[Array, bool] = {key: true}
	first.free()
	var restored := MapInstance.new(layout, &"visit_17")
	var recreated := restored.entrance_location(&"north_road")
	_record(owner.get_ref() == null and arrival != recreated and recreated.key() == expected
		and key.is_read_only() and indexed.has(recreated.key()) and indexed.has(bytes_to_var(var_to_bytes(key))),
		"An entrance address survives map recreation and native value serialization without retaining the map")
	_record(not indexed.has(recreated.surface.at(Vector2i(2, -4)).key())
		and restored.entrance_location(&"unknown") == null,
		"Another tile gets its own key and an unknown entrance has no address")
	restored.free()
	var a := MapInstance.new(layout)
	var b := MapInstance.new(layout)
	_record(a.surface.is_valid() and b.surface.is_valid() and a.surface.instance_id != b.surface.instance_id,
		"Two new instances of the same layout receive different IDs")
	a.free()
	b.free()


func _check_bad_ids() -> void:
	var bad_scopes: Array[Location.Surface] = [
		Location.Surface.new(&" ", &"visit", &"ground"),
		Location.Surface.new(&"map", &"", &"ground"),
		Location.Surface.new(&"map", &"visit", &" "),
	]
	for scope in bad_scopes:
		var world := World.new({}, {}, {}, [], BOUNDS, scope)
		_record(not scope.is_valid() and not world.placement_error.is_empty()
			and world.add_actor_at(scope.at(START)) == null and world.pick_at(scope.at(START)) == null,
			"A blank ID leaves the simulation unavailable")
	var layout := (load("res://tests/fixtures/test_yard_layout.tres") as MapDefinition).duplicate() as MapDefinition
	var missing_instance := MapInstance.new(layout, &" ")
	layout.surface_id = &" "
	var missing_surface := MapInstance.new(layout, &"valid_instance")
	_record(missing_instance.load_error.contains("instance") and missing_instance.surface == null
		and missing_surface.load_error.contains("surface") and missing_surface.surface == null,
		"A map instance rejects blank instance and authored surface IDs")
	missing_instance.free()
	missing_surface.free()


func _check_simulation_isolation() -> void:
	var ground := Location.Surface.new(&"cavern", &"visit_1", &"ground")
	var scopes: Array[Location.Surface] = [
		ground,
		Location.Surface.new(&"cavern", &"visit_1", &"bridge"),
		Location.Surface.new(&"cavern", &"visit_2", &"ground"),
		Location.Surface.new(&"tunnels", &"visit_1", &"ground"),
	]
	var worlds: Array[World] = []
	var boxes: Array[Chest] = []
	var keys: Dictionary[Array, bool] = {}
	for scope in scopes:
		var box := Chest.new(BOX)
		boxes.append(box)
		worlds.append(World.new({}, {}, {}, [box], BOUNDS, scope))
		keys[scope.at(START).key()] = true
	_record(keys.size() == scopes.size(), "Equal signed tiles on different maps, instances or surfaces have distinct keys")
	var a := worlds[0]
	var equivalent := Location.Surface.new(&"cavern", &"visit_1", &"ground")
	var actor := a.add_actor_at(equivalent.at(START))
	if not _record(actor != null and actor.location.key() == ground.at(START).key(),
			"A separately constructed matching address adds an actor at its exact tile"):
		return
	var next := START + Vector2i.ONE
	var goal := START + Vector2i(2, 2)
	var departed := actor.move_to_location(equivalent.at(goal))
	for tick in 4:
		a.advance(STEP)
	_record(departed and actor.walk.position != Vector2(START)
		and actor.location.key() == ground.at(START).key() and actor.destination.key() == ground.at(goal).key(),
		"An in-progress diagonal retains its logical origin and qualified destination")
	var swept := [START, next, START + Vector2i.RIGHT, START + Vector2i.DOWN]
	for cell: Vector2i in swept:
		departed = a.add_actor_at(ground.at(cell)) == null and departed
	_record(departed, "The actor reserves both endpoints and both flanks on its own surface")
	for index in range(1, worlds.size()):
		var other := worlds[index]
		var scope := scopes[index]
		var independent := true
		for cell: Vector2i in swept:
			independent = other.add_actor_at(scope.at(cell)) != null and independent
		_record(independent, "Reservations stay independent in %s" % [scope.at(START).key()])
		var local_box := a.pick_at(ground.at(BOX))
		var other_box := other.pick_at(scope.at(BOX))
		_record(local_box != null and local_box.targets == [boxes[0]]
			and other_box != null and other_box.targets == [boxes[index]]
			and a.pick(BOX, boxes[0]).primary == boxes[0]
			and other.pick(BOX, boxes[index]).primary == boxes[index]
			and a.pick_at(scope.at(BOX)) == null and a.pick(BOX, boxes[index]) == null
			and a.add_actor_at(scope.at(Vector2i.ZERO)) == null
			and not actor.move_to_location(scope.at(Vector2i.ZERO))
			and not actor.interact(boxes[index], &"Open")
			and not actor.interact(boxes[0], &"Open", scope.at(BOX))
			and actor.destination.key() == ground.at(goal).key(),
			"Foreign commands and targets leave the local route intact for %s" % [scope.at(START).key()])
	a.remove_actor(actor)
	var freed := a.add_actor_at(ground.at(next)) != null
	for index in range(1, worlds.size()):
		freed = worlds[index].add_actor_at(scopes[index].at(next)) == null and freed
	_record(freed, "Removing a walker releases its reservations without releasing another world's actor")


func _check_foreign_picks() -> void:
	await _mount()
	var other_map := MapInstance.new(load("res://tests/fixtures/toll_fork.tres"), &"elsewhere")
	var passable := Chest.new(Vector2i(2, 2))
	passable.solid = false
	var foreign := World.new(other_map.cells, other_map.doors, other_map.walls, [passable],
		other_map.ground.bounds, other_map.surface, other_map.ground.coverage)
	var pointer := _game.get_node("WorldPointer") as Pointer
	var local_picker := pointer.pick
	var picks: Array[WorldPick] = []
	pointer.selected.connect(func(pick: WorldPick, _point: Vector2, _context: bool) -> void: picks.append(pick))
	var chest := _game.yard.chest
	var approaching := _game.actor.interact(chest, &"Open")
	await _ticks(4)
	var ground_pick := foreign.pick(Vector2i(1, 2))
	pointer.pick = func(_point: Vector2) -> WorldPick: return ground_pick
	ViewportInput.touch(root, MENU_POINT, true)
	pointer.pick = local_picker
	await _ticks(2)
	ViewportInput.touch(root, MENU_POINT, false)
	_record(approaching and picks == [ground_pick] and _game.walk.is_moving()
		and _game.actor.destination.tile == FRONT and _events.is_empty(),
		"A retained Toll Fork ground tap leaves the yard chest approach intact")

	var foreign_pick := foreign.pick(passable.tile)
	pointer.pick = func(_point: Vector2) -> WorldPick: return foreign_pick
	ViewportInput.touch(root, MENU_POINT, true)
	pointer.pick = local_picker
	await _ticks(32)
	ViewportInput.touch(root, MENU_POINT, false)
	_record(picks == [ground_pick, foreign_pick] and not _game.hud.action_menu.visible
		and _game.actor.destination.tile == FRONT,
		"A held foreign target never opens a context menu in the yard")
	# Deliver an already built menu to exercise its delayed command boundary.
	var menu := _game.hud.action_menu
	var goals: Array[Location] = []
	menu.ground_chosen.connect(func(location: Location) -> void: goals.append(location))
	menu.show_for(foreign_pick, MENU_POINT)
	var stale_walk := await _choose_walk_here()
	_record(stale_walk and goals.size() == 1 and goals[0].key() == foreign_pick.location.key()
		and _game.actor.destination.tile == FRONT and _events.is_empty(),
		"Choosing Walk here from a retained foreign menu leaves the current action intact")
	await _ticks(200)
	_record(_at_rest(FRONT) and chest.is_open and not passable.is_open and _game.items.container == chest
		and _events == [[chest, &"Open", true, ""]],
		"The yard opens its own chest exactly once after rejecting foreign input")
	other_map.free()


func _check_removed_tap() -> void:
	await _mount()
	var chest := _game.yard.chest
	var door := _game.yard.doors[HOUSE]
	var point := _game.camera.unproject_position(Vector3(-2.5, 0.65, 4))
	var selected := _game._pick(point)
	if not _record(selected != null and selected.primary == door
			and selected.location.key() == _game.world.surface.at(HOUSE).key(),
			"The yard's physical ray hit carries the door's qualified address"):
		return
	if not _record(_game.actor.interact(chest, &"Open"), "The yard accepts the initial local chest command"):
		return
	ViewportInput.touch(root, point, true)
	await _ticks(4)
	var remaining := _game.walk.remaining_route()
	if remaining.is_empty():
		ViewportInput.touch(root, point, false)
		_record(false, "The actor begins a committed step before the tap is released")
		return
	var committed := remaining[0]
	_game.world.remove_target(door)
	ViewportInput.touch(root, point, false)
	await _ticks(200)
	_record(_at_rest(committed) and not chest.is_open and not door.is_open
		and _events == [[door, &"Open", false, "Action unavailable"]],
		"A retained local tap with a removed target stops after its committed step and refuses once")

	var valid_goal := _game.world.surface.at(Vector2i(0, 3))
	var retry := _game.actor.interact(chest, &"Open")
	await _ticks(4)
	var redirected := _game.actor.move_to_location(valid_goal)
	await _ticks(200)
	_record(retry and redirected and _at_rest(valid_goal.tile) and not chest.is_open and _events.size() == 1,
		"A valid same-surface redirect replaces the new pending chest action")


func _choose_walk_here() -> bool:
	await _ticks(2)
	var button := _game.hud.action_menu.find_child("Walk here", true, false) as Button
	if not button or not button.is_visible_in_tree():
		return false
	ViewportInput.click(root, button.get_global_rect().get_center())
	await _ticks(2)
	return not _game.hud.action_menu.visible


func _mount() -> void:
	await _unmount()
	root.size = Vector2i(1280, 720)
	_game = Main.instantiate() as Game
	YardFixture.add_unkeyed_yard(_game)
	_game.get_node("HUD").settings_path = _settings_path
	root.add_child(_game)
	current_scene = _game
	_events.clear()
	_game.actor.resolved.connect(_on_result)
	await _ticks(4)


func _unmount() -> void:
	if is_instance_valid(_game):
		current_scene = null
		_game.queue_free()
		await process_frame


func _on_result(target: Interactable, action: StringName, result: Interactable.Result) -> void:
	_events.append([target, action, result.success, result.message])


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame
	await process_frame


func _at_rest(cell: Vector2i) -> bool:
	return _game.walk.tile == cell and _game.walk.position == Vector2(cell) and not _game.walk.is_moving()


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
