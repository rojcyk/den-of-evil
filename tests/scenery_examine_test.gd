extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- scenery_examine.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const View := preload("res://game/world/interactable_view.gd")
const Target := preload("res://game/world/interactable.gd")
const Scenery := preload("res://game/world/examinable_scenery.gd")
const Map := preload("res://game/world/map_instance.gd")
const Layout := preload("res://game/world/map_definition.gd")
const Placement := preload("res://game/world/map_placement.gd")
const MapGround := preload("res://game/world/map_ground.gd")
const InputScript := preload("res://tests/viewport_input.gd")
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const MARKED := &"birch_-1_27_3"
const STREAMED := &"yard_examine_fixture"
const BIRCH := preload("res://game/world/village/trailside_birch.tres")
const MESSAGE := "Two low branches cut to stubs."

var _game: Game
var _settings := "user://scenery-examine-%d.cfg" % OS.get_process_id()
var _events: Array = []
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _mount()
	await _check_viewport(false)
	await _check_viewport(true)
	await _check_map_return()
	await _check_overlap()
	await _unmount()
	YardCatalog.install()
	await _check_region_return()
	await _unmount()
	if FileAccess.file_exists(_settings):
		DirAccess.remove_absolute(_settings)
	print("Scenery examine tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_viewport(touch: bool) -> void:
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(320, 568) if touch else Vector2i(1280, 720)
	var start := Vector2i(-2, 25) if touch else Vector2i(-3, 28)
	var snapshot := _game.manager.snapshot()
	snapshot.location[3] = start
	if not _record(_game.manager.restore(snapshot).is_empty(), "Start on the trail outside Examine reach"):
		return
	await _ticks(8)
	var tree := _target(MARKED)
	if not _record(tree != null and tree.tile == Vector2i(-1, 27) and _game.walk.tile == start
			and start not in tree.action_cells(&"Examine"), "Find the authored birch from outside its approach cells"):
		return
	var trunk := _point(tree.center, 0.45)
	var canopy_tile := Vector2i(0, 27)
	var canopy := _point(Vector2(canopy_tile), 0.02)
	var picked := _game._pick(trunk)
	var floor_pick := _game._pick(canopy)
	_record(picked != null and picked.primary == tree and not picked.ground
		and floor_pick != null and floor_pick.ground and floor_pick.tile == canopy_tile and floor_pick.targets.is_empty(),
		"The trunk picks Examine and the ground beneath the canopy remains selectable")
	picked = null
	if not touch:
		var count := 0
		var inert := 0
		for p in _game.yard.placements.values():
			if p.model_path != "res://game/world/village/birch.glb":
				continue
			if p.scenery_definition:
				count += 1
			elif _game.world.grid.is_loaded(p.tile) and not _game.world.grid.has_floor(p.tile) \
					and not _game.yard.targets_by_id.has(p.id):
				inert += 1
		_record(count == 1 and inert > 0 and _model_count(tree) == 1,
			"One authored birch opts in, another loaded copy still blocks inertly, and the marked model appears once")

	_observe()
	var before := _game.manager.snapshot()
	if touch:
		InputScript.touch(root, trunk, true)
		await _ticks(12)
		_record(not _game.hud.action_menu.visible and not _game.walk.is_moving() and _events.is_empty(),
			"A short touch press leaves the menu closed and issues no action")
		await _ticks(25)
		InputScript.touch(root, trunk, false)
	else:
		InputScript.click(root, trunk, MOUSE_BUTTON_RIGHT)
	await _ticks(4)
	var menu := _game.hud.action_menu
	var choices := menu.find_children("*", "Button", true, false)
	var gesture := "Portrait hold" if touch else "Desktop right-click"
	if not _record(menu.visible and menu.get_node("Rows/Title").text == "Trailside birch"
			and choices.size() == 1 and choices[0].text == "Examine" and not paused
			and root.get_visible_rect().encloses(menu.get_global_rect())
			and not _game.walk.is_moving() and _events.is_empty() and _game.manager.snapshot() == before,
			gesture + " opens only Examine, fits the screen and leaves gameplay state unchanged"):
		return
	var button := choices[0] as Button
	if touch:
		# Parse the contact so Godot supplies the button's emulated mouse events.
		for down in [true, false]:
			var tap := InputEventScreenTouch.new()
			tap.position = button.get_global_rect().get_center()
			tap.pressed = down
			Input.parse_input_event(tap)
			await _ticks(1)
	else:
		_click(button)
	await _ticks(2)
	_record(_game.walk.is_moving() and _events.is_empty() and not menu.visible,
		gesture + " Examine starts an approach before producing feedback")
	if not touch:
		# Interrupt between centers with a real floor click and let its route finish.
		InputScript.click(root, _point(Vector2(canopy_tile), 0.02))
		var reached := await _wait_at(canopy_tile)
		_record(reached and _events.is_empty() and _game.manager.changes.snapshot() == before.changes,
			"A canopy floor click interrupts the pending Examine and arrives without feedback or mutation")
		if not _game.actor.move_to(start) or not await _wait_at(start):
			_record(false, "Return to the original starting tile for a fresh Examine")
			return
		InputScript.click(root, _point(tree.center, 0.45))
	await _wait_at_rest()
	await _ticks(4)
	_record(_examined_once(tree) and _game.hud.action_hint.visible and _game.hud.action_hint.text == MESSAGE
		and _game.manager.changes.snapshot() == before.changes and _game.items.bag.snapshot() == before.bag,
		gesture + " path resolves Examine once on a clear approach facing the birch with no lasting change")


func _check_map_return() -> void:
	root.size = Vector2i(1280, 720)
	await _ticks(4)
	var old := _target(MARKED)
	if not _record(old != null, "The birch is resident before changing maps"):
		return
	var old_id := old.get_instance_id()
	var old_actor := _game.actor
	var stale := _game.world.pick(old.tile)
	var retained: WeakRef = weakref(old)
	if not _record(await _choose_map(&"asset_map") and await _choose_map(&"ashwick"),
			"The Maps menu visits the Asset Map and returns to Ashwick"):
		return
	var current := _target(MARKED)
	_observe()
	_game._select(stale, Vector2.ZERO, false)
	var refused := not old_actor.interact(old, &"Examine")
	await _ticks(3)
	_record(current != null and current.get_instance_id() != old_id and refused
		and not _game.walk.is_moving() and _events.is_empty(),
		"The old Maps visit cannot route input or use its detached actor on return")
	stale = null
	old = null
	old_actor = null
	await _ticks(3)
	_record(retained.get_ref() == null, "Changing maps releases the old birch once the old pick is discarded")
	var accepted := current != null and _game.actor.interact(current, &"Examine")
	await _wait_at_rest()
	_record(accepted and _examined_once(current) and _model_count(current) == 1,
		"A fresh command examines the sole birch on the new Maps visit exactly once")


func _check_overlap() -> void:
	var door := _game.yard.doors.get(Vector2i(-8, 1)) as Map.Door
	if not _record(door != null and door.is_edge and _game.actor.interact(door, &"Open"),
			"Request the standard cottage edge door action"):
		return
	await _wait_at_rest()
	if not _record(door.is_open and _game.actor.move_to(door.tile) and await _wait_at(door.tile),
			"An open cottage edge door still lets the player stand on its threshold"):
		return
	var bag := _game.items.bag
	bag.add(&"coins", 3)
	var dropped := _game.items.drop(0)
	var floor_pick := _game.world.pick(door.tile)
	var door_pick := _game.world.pick(door.tile, door)
	if not _record(dropped and floor_pick.primary is Map.GroundItem and floor_pick.ground
			and door in floor_pick.targets and door_pick.primary == door and floor_pick.primary in door_pick.targets,
			"Overlapping ground coins and the open door remain individually selectable by floor or door hit"):
		return
	var coins := floor_pick.primary
	var took := _game.actor.interact(coins, coins.primary_action(), floor_pick.location)
	await _ticks(3)
	_record(took and bag.quantity_at(0) == 3 and door.is_open and not _game.world.has_target(coins),
		"The overlapping floor action takes the coins without operating the door")


func _check_region_return() -> void:
	var layout := Map.MAPS.definition_for(&"test_yard").duplicate() as Layout
	var p := Placement.new()
	p.id = STREAMED
	p.kind = Placement.Kind.SCENERY
	p.tile = Vector2i(2, 1)
	p.model_path = "res://game/world/village/birch.glb"
	p.scenery_definition = BIRCH
	var placements := layout.placements.duplicate()
	placements.append(p)
	layout.placements = placements
	await _mount(layout)
	var old := _target(STREAMED)
	var view := _view(old)
	if not _record(old != null and view != null and _model_count(old) == 1,
			"The streamable yard mounts one target and one view for its marked scenery"):
		return
	var layer := view.collision_layer
	var cut := MapGround.CutawayWall.new(view, null, Vector2i.LEFT, null)
	cut.set_cut(true)
	var disabled := view.collision_layer == 0 and not _game.world.grid.has_floor(p.tile)
	cut.set_cut(false)
	_record(layer != 0 and disabled and view.collision_layer == layer,
		"Wall cutaway disables and restores a wrapped prop's picking collider while its footprint stays blocked")
	cut = null
	var view_ref: WeakRef = weakref(view)
	view = null
	var target_ref: WeakRef = weakref(old)
	var old_id := old.get_instance_id()
	var stale := _game.world.pick(p.tile)
	_game._select(stale, _point(old.center, 0.45), true)
	var open := _game.hud.action_menu.visible
	if not _record(await _walk_to(Vector2i(30, 9)) and await _walk_to(Vector2i(45, 9))
			and await _walk_to(Vector2i(75, 9)) and await _wait_for_region(false),
			"Walking East Road retires the yard in the same live map"):
		return
	_record(open and not _game.hud.action_menu.visible and view_ref.get_ref() == null
		and _target(STREAMED) == null and not _game.world.has_target(old),
		"Region retirement closes the old menu and removes both the view and interactive registration")
	if not _record(await _walk_to(Vector2i(64, 9)) and await _wait_for_region(true)
			and await _walk_to(Vector2i(30, 9)) and await _walk_to(Vector2i(1, 1)),
			"Returning on foot reattaches the yard and its scenery"):
		return
	var current := _target(STREAMED)
	_observe()
	var rejected := not _game.actor.interact(stale.primary, &"Examine", stale.location)
	await _ticks(3)
	_record(rejected and current != null and current.get_instance_id() != old_id
		and _events == [[old_id, &"Examine", false, "Action unavailable", _game.walk.tile, _game.walk.direction]],
		"A held pre-stream pick reports Action unavailable once and cannot examine the replacement")
	old = null
	stale = null
	await _ticks(3)
	_record(target_ref.get_ref() == null, "Retired scenery is released after dropping the test's stale reference")
	var before := _game.manager.changes.snapshot()
	_observe()
	var accepted := current != null and _game.actor.interact(current, &"Examine")
	await _ticks(5)
	_record(accepted and _examined_once(current) and _model_count(current) == 1
		and _game.manager.changes.snapshot() == before,
		"One current target examines once after region reload without any new world record")


func _mount(layout: Layout = null) -> void:
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _settings
	if layout:
		var map := Map.new(layout, &"scenery_stream_fixture", &"", null, true)
		map.name = "Map"
		_game.get_node("WorldManager").add_child(map)
	root.add_child(_game)
	current_scene = _game
	await _ticks(6)


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	await process_frame
	_game = null
	paused = false


func _target(id: StringName) -> Scenery:
	return _game.yard.targets_by_id.get(id) as Scenery


func _view(tree: Scenery) -> View:
	for view in _game.yard.find_children("*", "StaticBody3D", true, false):
		if view is View and view.target == tree:
			return view
	return null


func _model_count(tree: Scenery) -> int:
	var p: Placement = _game.yard.placements[_game.yard.ids_by_target[tree]]
	var count := 0
	for region in _game.ground.regions.values():
		for node: Node3D in region.get_children():
			var model: Node3D = node.model if node is View else node
			if model.scene_file_path == p.model_path and Vector2(model.global_position.x, model.global_position.z) == tree.center:
				count += 1
	return count


func _observe() -> void:
	_events.clear()
	if not _game.actor.resolved.is_connected(_on_result):
		_game.actor.resolved.connect(_on_result)


func _on_result(target: Target, action: StringName, result: Target.Result) -> void:
	_events.append([target.get_instance_id() if target else 0, action, result.success,
		result.message, _game.walk.tile, _game.walk.direction])


func _examined_once(tree: Scenery) -> bool:
	var tile := _game.walk.tile
	return tree != null and tile in tree.action_cells(&"Examine") and _game.world.grid.has_floor(tile) \
		and _events == [[tree.get_instance_id(), &"Examine", true, MESSAGE, tile, tree.face_from(tile)]]


func _point(world: Vector2, height: float) -> Vector2:
	return _game.camera.unproject_position(Vector3(world.x, _game.ground.height_at(world) + height, world.y))


func _click(control: Control) -> void:
	InputScript.click(root, control.get_global_rect().get_center())


func _choose_map(id: StringName) -> bool:
	_click(_game.hud.maps)
	await _ticks(4)
	var menu := _game.hud.map_menu
	var button := menu.get_node_or_null("Rows/Scroll/Choices/" + String(id)) as Button
	if not menu.visible or not button or button.disabled:
		return false
	_click(button)
	await _ticks(6)
	return not menu.visible and _game.yard.destination_id() == id


func _wait_for_region(resident: bool) -> bool:
	for tick in 600:
		await process_frame
		if _game.ground.regions.has(&"yard") == resident and not _game.yard.streamer.busy():
			await process_frame
			return true
	return false


func _walk_to(tile: Vector2i) -> bool:
	return _game.actor.move_to(tile) and await _wait_at(tile)


func _wait_at(tile: Vector2i) -> bool:
	await _wait_at_rest()
	return not _game.walk.is_moving() and _game.walk.tile == tile


func _wait_at_rest() -> void:
	await physics_frame
	for tick in 1000:
		if not _game.walk.is_moving():
			break
		await physics_frame
	await process_frame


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
