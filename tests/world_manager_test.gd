extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- world_manager.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const Interactable := preload("res://game/world/interactable.gd")
const WorldPick := preload("res://game/world/world_pick.gd")
const Pointer := preload("res://game/world/world_pointer.gd")
const InputFixture := preload("res://tests/viewport_input.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const YARD := &"test_yard"
const FORK := &"toll_fork"
const SOUTH := Vector2i(1, 2)
const NORTH := Vector2i(1, -4)

var _game: Game
var _settings_path: String
var _results: Array[Array] = []
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://den-of-evil-manager-test-%d.cfg" % OS.get_process_id()
	await _check_bag_and_replacement()
	await _check_interrupted_input()
	await _unmount()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("World manager tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_bag_and_replacement() -> void:
	await _mount()
	var manager := _game.manager
	var session := manager.session
	var items := _game.items
	var bag := items.bag
	var old_actor := _game.actor
	var old_world := _game.world
	var old_map := _game.yard
	var old_chest := old_map.chest
	if not _record(YardFixture.carry_yard_chest_key(_game) and YardFixture.resolve(_game, old_chest, &"Unlock"),
			"Take the courtyard key and unlock the real yard chest before the Open checks"):
		return
	_results.clear()
	var tick_errors: Array[String] = []
	old_actor.resolved.connect(func(_target, _action, _result) -> void:
		tick_errors.append(manager.replace_map(FORK)), CONNECT_ONE_SHOT)
	if not _record(await _open(old_chest), "The starting yard actor opens the courtyard chest"):
		return
	_record(tick_errors.size() == 1 and not tick_errors[0].is_empty() and _game.actor == old_actor
		and _game.yard == old_map,
		"A replacement from an action result during a simulation tick is rejected")
	_record(items.take_all() == 101 and bag.quantity_at(0) == 100 and bag.has_item(YardFixture.HOUSE_KEY),
		"Take All puts 100 coins and the house key in the session bag")

	var unknown_map := manager.replace_map(&"missing_map")
	var unknown_entrance := manager.replace_map(FORK, &"missing_entrance")
	_record(unknown_map.contains("Unknown map") and unknown_entrance.contains("unknown entrance")
		and manager.active_map == old_map and manager.world == old_world and session.actor == old_actor
		and items.container == old_chest and _game.hud.items.container.visible and bag.quantity_at(0) == 100,
		"Unknown map or entrance leaves the old world and open chest access intact")

	# Leave a stack behind and begin dragging it before departing.
	old_chest.contents.add(&"coins", 9)
	var inventory := _game.hud.items
	var source := inventory.container.slot_rect(0).get_center()
	var drop := inventory.bag.slot_rect(2).get_center()
	InputFixture.mouse_button(root, source, MOUSE_BUTTON_LEFT, true)
	InputFixture.hover(root, drop)
	var preview := inventory.get_node("Preview") as TextureRect
	_record(preview.visible, "The old chest has an unfinished drag before replacement")

	var teardown_errors: Array[String] = []
	old_actor.removed.connect(func() -> void: teardown_errors.append(manager.replace_map(YARD)), CONNECT_ONE_SHOT)
	var change_errors: Array[String] = []
	manager.map_changed.connect(func() -> void: change_errors.append(manager.replace_map(YARD)), CONNECT_ONE_SHOT)
	var weak_objects: Array[WeakRef] = [weakref(old_world), weakref(old_map), weakref(old_actor),
		weakref(old_map.ground), weakref(old_chest)]
	var error := manager.replace_map(FORK)
	InputFixture.mouse_button(root, drop, MOUSE_BUTTON_LEFT, false)
	if not _record(error.is_empty() and _arrived(FORK, SOUTH), "The same scene has one map and player at south road"):
		print("Replacement error ", error)
		return
	_record(teardown_errors.size() == 1 and not teardown_errors[0].is_empty()
		and change_errors.size() == 1 and not change_errors[0].is_empty(),
		"Replacement rejects overlapping calls during removal and map activation")
	_record(manager.session == session and _game.items == items and items.bag == bag
		and inventory.bag.storage == bag and bag.quantity_at(0) == 100,
		"The session, item session, bag and inventory binding survive together")
	_record(not preview.visible and inventory.container.storage == null and not inventory.container.visible
		and items.container == null and items.take_all() == 0
		and items.transfer(old_chest.contents, 0, bag) == 0
		and old_chest.contents.quantity_at(0) == 9 and bag.quantity_at(2) == 0,
		"Departure cancels an unfinished drag and revokes transfers against the old chest")
	_record(not old_world.has_actor(old_actor) and not old_world.has_target(old_chest)
		and not old_actor.move_to(Vector2i.ZERO) and old_world.add_actor() == null,
		"Retired simulation and controller can no longer accept commands")
	old_world = null
	old_map = null
	old_actor = null
	old_chest = null
	await _ticks(3)
	_record(_all_released(weak_objects), "Map, ground, simulation, controller and chest release after queued frees")

	var roadside := _game.yard.targets_by_id.get(&"road_box") as Chest
	if not _record(await _open(roadside), "The new actor can open Toll Fork's road chest"):
		return
	_record(items.take_all() == 17 and bag.quantity_at(0) == 117 and _results.size() == 2,
		"A fresh transfer adds 17 coins to the same stack with one reported Open per chest")
	roadside = null
	_record(manager.replace_map(YARD, &"crossroads").is_empty() and _arrived(YARD, Vector2i.ZERO)
		and bag.quantity_at(0) == 117, "Returning through a named entrance keeps 117 coins and one player")
	if not _record(await _open(_game.yard.chest) and _results.size() == 3,
			"The returning actor delivers the next result once to the persistent session"):
		return
	weak_objects = [weakref(_game.world), weakref(_game.yard), weakref(_game.actor),
		weakref(_game.ground), weakref(_game.yard.chest)]
	await _unmount()
	_record(session.actor == null and items.container == null and bag.quantity_at(0) == 117
		and _all_released(weak_objects), "Freeing Main with a chest open detaches and releases all map state")


func _check_interrupted_input() -> void:
	await _mount(true)
	var manager := _game.manager
	var old_world := _game.world
	var old_actor := _game.actor
	var chest := _game.yard.chest
	var gate := _game.yard.targets_by_id[&"stone_door"] as Door
	var npc := old_world.add_actor(Vector2i(-2, 1))
	var started := old_actor.interact(chest, &"Open") and npc.move_to(Vector2i(-2, 5))
	await _ticks(5)
	var held_pick := old_world.pick(chest.tile, chest)
	var point := Vector2(700, 500)
	var pointer := _game.get_node("WorldPointer") as Pointer
	var native_picker := pointer.pick
	var delivered: Array[bool] = []
	pointer.selected.connect(func(_pick, _screen, _context) -> void: delivered.append(true))
	pointer.pick = func(_screen: Vector2) -> WorldPick: return held_pick
	InputFixture.touch(root, point, true)
	pointer.pick = native_picker
	_record(started and _game.route.visible and npc.walk.is_moving() and old_actor.walk.is_moving()
		and not chest.is_open and not pointer.get_node("Hold").is_stopped(),
		"A chest approach, another walking actor and a held touch are active before replacing")

	var error := manager.replace_map(FORK, &"north_road")
	InputFixture.touch(root, point, false)
	if not _record(error.is_empty() and _arrived(FORK, NORTH) and not _game.route.visible
			and pointer.get_node("Hold").is_stopped(), "Named replacement clears motion, the route and the hold timer"):
		return
	_record(not old_world.has_actor(old_actor) and not old_world.has_actor(npc)
		and not npc.walk.occupies(Vector2i(-2, 1)) and not npc.walk.occupies(Vector2i(-2, 2))
		and not gate.occupied.is_valid(),
		"Teardown unregisters player and NPC and releases step reservations and door callbacks")

	var road := _game.yard.targets_by_id.get(&"road_box") as Chest
	var immediate_chest := _pick_point(road) != Vector2.INF
	await _ticks(3)
	var local_chest := _pick_point(road) != Vector2.INF
	print("Picking at replacement return and after three ticks: ", immediate_chest, " / ", local_chest)
	_record(local_chest, "Physics picking reaches only the active layout after the next update")
	_game._select(held_pick, point, false)
	_game._select(held_pick, point, true)
	await _ticks(40)
	_record(delivered.is_empty() and _arrived(FORK, NORTH) and _results.is_empty()
		and not chest.is_open and not _game.hud.action_menu.visible,
		"Held release and retired picks cannot move the new actor or resolve the old chest")

	# The next legitimate context gesture still works, then another replacement dismisses it.
	var road_point := _pick_point(road)
	if not _record(road_point != Vector2.INF, "The active road chest is ready for new input"):
		return
	InputFixture.click(root, road_point, MOUSE_BUTTON_RIGHT)
	await _ticks(2)
	var had_menu := _game.hud.action_menu.visible
	_record(manager.replace_map(YARD).is_empty() and had_menu and _arrived(YARD, Vector2i.ZERO)
		and not _game.hud.action_menu.visible, "Replacement dismisses a real context menu from the departing map")
	var held_again := _game.yard.definition.map_id == YARD and _game.yard.chest != chest
	_game._select(held_pick, point, false)
	await _ticks(3)
	_record(held_again and _arrived(YARD, Vector2i.ZERO) and _results.is_empty(),
		"A pick from an earlier instance stays retired after returning to the same map ID")


func _arrived(map: StringName, tile: Vector2i) -> bool:
	return (_game.yard.definition.map_id == map and _game.actor.location.tile == tile
		and not _game.walk.is_moving() and _game.world.has_actor(_game.actor)
		and _game.world._actors.size() == 1 and _game.manager.get_child_count() == 1
		and _game.manager.get_child(0) == _game.yard)


func _all_released(objects: Array[WeakRef]) -> bool:
	for object in objects:
		if object.get_ref() != null:
			return false
	return true


func _pick_point(chest: Chest) -> Vector2:
	var point := Vector3(chest.center.x, _game.ground.height_at(chest.center) + 0.45, chest.center.y)
	var screen := _game.camera.unproject_position(point)
	var hit := _game._pick(screen)
	return screen if root.get_visible_rect().has_point(screen) and hit and hit.primary == chest else Vector2.INF


func _open(chest: Chest) -> bool:
	if not chest or not _game.actor.interact(chest, &"Open"):
		return false
	for tick in 240:
		await physics_frame
		if _game.items.container == chest:
			return true
	return false


func _mount(unkeyed := false) -> void:
	await _unmount()
	_game = Main.instantiate() as Game
	if unkeyed:
		YardFixture.add_unkeyed_yard(_game)
	_game.get_node("HUD").settings_path = _settings_path
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	current_scene = _game
	_results.clear()
	_game.manager.session.resolved.connect(_on_result)
	await _ticks(4)


func _unmount() -> void:
	if is_instance_valid(_game):
		current_scene = null
		_game.queue_free()
		await _ticks(2)


func _on_result(target: Interactable, action: StringName, result: Interactable.Result) -> void:
	_results.append([target.get_instance_id() if target else 0, action, result.success])


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame
	await process_frame


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
