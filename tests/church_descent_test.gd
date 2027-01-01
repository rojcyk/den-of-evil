extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- church_descent.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const Map := preload("res://game/world/map_instance.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")

const ASH := &"ashwick"
const UPPER := &"church_upper"
const LOWER := &"church_lower"
const HATCH := &"church_steps"
const UP := &"stairs_up"
const DOWN := &"stairs_down"
const CHEST := &"stores_chest"
const DOOR := &"archive_door"
const HATCH_FRONT := Vector2i(2, -13)
const UPPER_LANDING := Vector2i(-3, -3)
const LOWER_LANDING := Vector2i(3, -3)
const ARCH := Vector2i(0, 3)
const STEP := 1.0 / 60.0
const LIMIT := 1200
const VAULT_TERRAIN := "res://game/world/watch_vault.glb"
const ARCHIVE_SHELF := "res://game/world/undercroft/shelf_archive.glb"

var _game: Game
var _folder: String
var _swaps := 0
var _results: Array = []
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "read":
		_folder = args[1]
		await _mount()
		await _read_checkpoint(args[2].to_int())
		await _unmount()
	else:
		_folder = ProjectSettings.globalize_path("user://church-descent-%d-%d" % [
			OS.get_process_id(), Time.get_ticks_usec()])
		if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate church descent settings and saves"):
			await _mount()
			await _check_roof()
			await _check_interruptions()
			var saved := await _round_trip()
			await _unmount()
			if saved:
				_restart_process()
			_check_fixture_catalog()
			_clean(_folder.path_join("checkpoints"))
			_clean(_folder)
	print("Church descent tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _mount() -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	_game.saves.directory = _folder.path_join("checkpoints")
	root.add_child(_game)
	current_scene = _game
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.manager.session.resolved.connect(func(target, action, result) -> void:
		_results.append([target.placement_id if target else &"", action, result.success]))
	_game.manager.map_changed.connect(func() -> void: _swaps += 1)
	await _sync()


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	_game = null
	paused = false
	await process_frame
	await process_frame


func _check_roof() -> void:
	if not _place(Vector2i(6, -13)):
		return
	await _sync()
	var hatch := _target(HATCH)
	var pick_at := _pixel(hatch)
	var pick := _game._pick(pick_at)
	_check(root.get_visible_rect().has_point(pick_at) and _game._covered(hatch)
		and pick != null and pick.primary != hatch and hatch not in pick.targets,
		"The intact roof excludes the hatch from the exterior pointer ray")
	Inputs.click(root, pick_at, MOUSE_BUTTON_RIGHT)
	_check(not _game.hud.action_menu.visible, "Outside right-click cannot show Enter through a roof")
	Inputs.click(root, pick_at)
	_game.manager.stream()
	_check(_game.actor.passage == null and _game.manager._arrival == null
		and _game.manager.changes.run_id.is_empty(), "Outside left-click cannot stage travel or allocate a run")
	if not _place(HATCH_FRONT):
		return
	await _sync()
	hatch = _target(HATCH)
	pick_at = _pixel(hatch)
	pick = _game._pick(pick_at)
	if not _check(pick != null and pick.primary == hatch and not _game._covered(hatch),
			"The inside cutaway exposes the same hatch to picking"):
		return
	Inputs.touch(root, pick_at, true)
	var pointer := _game.get_node("WorldPointer")
	var retained: bool = pointer._target != null and pointer._target.primary == hatch
	var departed := _walk(Vector2i(6, -13))
	Inputs.touch(root, pick_at, false)
	_game.manager.stream()
	_check(retained and departed and _game._covered(hatch) and _game.actor.passage == null
		and _game.manager._arrival == null and _game.manager.changes.run_id.is_empty(),
		"Releasing a retained inside tap after the roof closes cannot enter")
	if not _place(HATCH_FRONT):
		return
	await _sync()
	hatch = _target(HATCH)
	Inputs.click(root, _pixel(hatch), MOUSE_BUTTON_RIGHT)
	var menu := _game.hud.action_menu
	var enter: Button
	for control in menu._choices.get_children():
		if control is Button and control.text == "Enter":
			enter = control
	if not _check(menu.visible and enter != null, "The real inside context menu offers Enter"):
		return
	if not _check(_walk(Vector2i(6, -13)) and _game._covered(hatch) and menu.visible,
			"The test retains the same menu choice while the traveller leaves the church"):
		return
	Inputs.click(root, enter.get_global_rect().get_center())
	_game.manager.stream()
	_check(not menu.visible and _game.actor.passage == null and _game.manager._arrival == null
		and _game.manager.changes.run_id.is_empty(), "A retained Enter menu choice is refused behind the closed roof")


func _check_interruptions() -> void:
	if not _place(Vector2i(0, -13)):
		return
	var manager := _game.manager
	var bag := _game.items.bag
	bag.add(&"coins", 3)
	var before := bag.snapshot()
	var origin := _game.yard
	var swaps := _swaps
	_results.clear()
	if not _check(_queue(HATCH, &"Enter") and _game.walk.is_moving(), "Queue Enter while still approaching the hatch"):
		return
	manager.stream()
	var in_flight := manager._arrival != null and not manager._arrival.path.is_empty()
	var redirected := _walk(Vector2i(0, -12))
	_check(in_flight and redirected and _drain() and _game.yard == origin and _swaps == swaps
		and _results.is_empty() and bag.snapshot() == before and manager.changes.run_id.is_empty(),
		"A local redirect cancels an approach and drains the in-flight destination without first-run state")
	if not _place(HATCH_FRONT):
		return
	origin = _game.yard
	swaps = _swaps
	if not _check(_queue(HATCH, &"Enter") and _prepare(), "Prepare the full first floor off-tree before allowing a tick"):
		return
	var staged: WeakRef = weakref(manager._arrival.map)
	var stage_target: WeakRef = weakref(manager._arrival.map.chest)
	_check(not manager._arrival.map.is_inside_tree() and manager.changes.run_id.is_empty(),
		"Ready destination and provisional run stay outside the active world until commit")
	var ready_cancelled := _walk(Vector2i(1, -13))
	await _sync()
	_check(ready_cancelled and _drain() and not staged.get_ref() and not stage_target.get_ref()
		and _game.yard == origin and _swaps == swaps and _results.is_empty()
		and bag.snapshot() == before and manager.changes.run_id.is_empty(),
		"Redirecting a ready trip releases its views and targets and keeps the original bag usable")
	if not _walk(HATCH_FRONT):
		return
	var floor := Map.MAPS.definition_for(UPPER)
	var obstruction := MapPlacement.new()
	obstruction.id = &"test_blocked_arrival"
	obstruction.kind = MapPlacement.Kind.ROCK
	obstruction.tile = UPPER_LANDING
	floor.placements.append(obstruction)
	var current := manager.snapshot()
	var actor := _game.actor
	var blocked := _queue(HATCH, &"Enter") and _finish()
	floor.placements.erase(obstruction)
	_check(blocked and _results == [[HATCH, &"Enter", false]] and _swaps == swaps
		and _game.actor == actor and manager.snapshot() == current and _game.items.bag == bag,
		"A blocked arrival reports one refusal with the original player and exact bag still live")
	var moved := bag.add(&"coins", 1)
	_check(moved == 1 and _game.walk.tile == HATCH_FRONT, "The failed trip leaves the departure usable")


func _round_trip() -> bool:
	if not _check(_game.yard.definition.map_id == ASH and _game.actor != null,
			"Continue from the original Ashwick world after interrupted travel"):
		return false
	if not _place(HATCH_FRONT):
		return false
	var manager := _game.manager
	var starting_coins := _game.items.bag.quantity_at(0)
	var no_menu := not _game.hud.map_menu._buttons.has(UPPER) and not _game.hud.map_menu._buttons.has(LOWER)
	_check(no_menu and not manager.visit_map(UPPER).is_empty() and not manager.replace_map(UPPER).is_empty(),
		"Neither a Maps entry nor a fresh direct map replacement can enter a run floor")
	if not _travel(HATCH, &"Enter", UPPER, UPPER_LANDING):
		return false
	var run := manager.changes.run_id
	if not _check(not run.is_empty() and _game.actor.location.surface.instance_id == run
			and manager.snapshot().return_point == [ASH, &"church_return"]
			and _target(UP).actions() == [&"Exit"] and _target(DOWN).actions() == [&"Descend"]
			and manager.visit_map(ASH) == manager.RETURN_BY_STAIRS and manager.replace_map(ASH) == manager.RETURN_BY_STAIRS,
			"The new run has both upper exits and requires a real stair to return"):
		return false
	if not _act(CHEST, &"Open") or not _check(_game.items.take_all() == 8,
			"Upper chest supplies seven coins and one rope once"):
		return false
	var drop := _game.walk.tile
	if not _check(_game.items.drop(1) and _has_rope(drop) and not _game.items.bag.has_item(&"rope"),
			"Drop the upper rope through the item session, preserving its exact floor and tile"):
		return false
	if not _act(DOOR, &"Open") or not _walk(Vector2i(1, -1)) \
			or not _act(DOOR, &"Close") or not _act(DOOR, &"Lock"):
		return false
	if not _walk(Vector2i(1, 3)) or not _walk(Vector2i(-4, 3), ARCH) \
			or not _walk(Vector2i(1, 3), ARCH) or not _walk(LOWER_LANDING):
		return false
	_check(_game.yard.doors[Vector2i(0, -1)].locked and not _game.yard.doors[Vector2i(0, -1)].is_open,
		"Arch bypass works in both directions without opening the locked archive door")
	_check_cutaway()
	var old := _retired_refs()
	var ambience: Node = _game.get_node("Ambience")
	for frame in 360:
		if ambience.has_node("Cellar"):
			break
		if frame % 20 == 0:
			# The threaded loader needs wall time under fixed-fps tests.
			OS.delay_usec(1000)
		await process_frame
	var area := ambience.get_node_or_null("Cellar")
	var music := _game.get_node("Music")
	var schedule: Variant = music.schedule
	_check(area != null and ambience.get_child_count() == 1 and schedule.score == _game.yard.definition.music,
		"The upper floor starts one cellar ambience and its authored score")
	if not _travel(DOWN, &"Descend", LOWER, LOWER_LANDING):
		return false
	await _sync()
	_check(_released(old) and not ResourceLoader.has_cached(ARCHIVE_SHELF),
		"Descending releases the previous archive map, simulation, actor, targets, terrain view and exclusive shelf")
	_check(is_instance_valid(area) and ambience.get_child_count() == 1 and ambience.get_child(0) == area,
		"Descending retains the original cellar ambience without duplicating it")
	_check(music.schedule == schedule and schedule.score == _game.yard.definition.music,
		"Descending retains the same music schedule")
	_check(_game.actor.location.surface.instance_id == run and _game.yard.chest.contents.quantity_at(0) == 13
		and _target(UP).actions() == [&"Ascend"] and manager.snapshot().return_point == [UPPER, &"lower_return"]
		and _game.items.bag.quantity_at(0) == starting_coins + 7 and not _has_rope(drop),
		"The lower floor has independent stock, a named ascent, and no copy of the upper rope")
	if not _travel(UP, &"Ascend", UPPER, LOWER_LANDING):
		return false
	if not _check(_upper_state(run, drop), "Ascending restores the exact changed upper floor"):
		return false
	_check(is_instance_valid(area) and ambience.get_child_count() == 1 and ambience.get_child(0) == area
		and music.schedule == schedule, "Ascending keeps the same original ambience and score schedule")
	old = _retired_refs()
	if not _travel(UP, &"Exit", ASH, HATCH_FRONT):
		return false
	await _sync()
	_check(_released(old) and not ResourceLoader.has_cached(VAULT_TERRAIN) and manager.changes.run_id == run,
		"Exiting releases the remaining floor terrain while retaining the run in Ashwick")
	if not _place(Vector2i(-10, 0)) or not _check(CellarFixture.reveal(_game) != null, "Reveal the cottage cellar") \
		or not _travel(&"cellar_steps", &"Enter", &"ashwick_cellar", Vector2i(0, -1)):
		return false
	_check(_game.actor.location.surface.instance_id == &"cellar_steps" and manager.changes.run_id == run
		and _game.yard.chest.contents.quantity_at(0) == 3,
		"The cottage cellar retains its permanent instance and original chest alongside the run")
	if not _travel(&"stairs", &"Exit", ASH, Vector2i(-10, 0)) or not _place(HATCH_FRONT) \
			or not _travel(HATCH, &"Enter", UPPER, UPPER_LANDING):
		return false
	if not _check(_upper_state(run, drop), "Re-entering from the church restores the same run, lock, chest and drop"):
		return false
	if not _travel(DOWN, &"Descend", LOWER, LOWER_LANDING):
		return false
	return await _save_at_boundary()


func _check_cutaway() -> void:
	var ground := _game.ground
	var panels := {}
	for group in ground._wall_groups.values():
		for model: Node3D in group.panels:
			var tile := Vector2i(roundi(model.position.x), roundi(model.position.z))
			if model.scene_file_path.ends_with("/wall_ashlar.glb") and tile.x == 0 and tile.y in [0, 1, 2]:
				panels[model] = group.panels[model]
			if model.scene_file_path.ends_with("/wall_short.glb") and tile == Vector2i(0, 4):
				panels[model] = group.panels[model]
	if not _check(panels.size() == 2, "The south divider and end panel participate in the archive cutaway"):
		return
	var seen := {}
	for tile: Vector2i in [Vector2i(-1, 0), Vector2i(-1, 4)]:
		ground.follow(Vector3(tile.x, 0.0, tile.y), 0)
		for model in panels:
			if panels[model].cut:
				seen[model] = true
	_game._place_player(_game.walk.position)
	_check(seen.size() == 2 and not _game.world.grid.has_floor(Vector2i(0, 1))
		and not _game.world.grid.has_floor(Vector2i(0, 4)) and _game.world.grid.has_floor(ARCH),
		"Both panels cut away without changing the solid divider or open arch navigation")


func _save_at_boundary() -> bool:
	var manager := _game.manager
	if not _check(_queue(UP, &"Ascend") and _prepare(), "Stage the upper floor while the player stands at the lower ascent"):
		return false
	var expected := manager.snapshot()
	var no_switch := _swaps
	_game.can_quit = false
	_game.request_save_and_exit()
	manager.advance(STEP)
	var deadline := Time.get_ticks_msec() + 5000
	while _game.phase == Game.Phase.SAVING and Time.get_ticks_msec() < deadline:
		OS.delay_usec(250)
		await process_frame
	var data := {}
	var error := Snapshot.read(_game.saves.current_path, data)
	if not _check(_game.phase == Game.Phase.SAVED and error.is_empty() and data == expected
			and _game.yard.definition.map_id == LOWER and _results.is_empty() and _swaps == no_switch,
			"Save and Exit at the stair boundary publishes only the complete lower departure"):
		return false
	return true


func _read_checkpoint(writer: int) -> void:
	var manager := _game.manager
	var data := {}
	var read := Snapshot.read(_game.saves.current_path, data)
	if not _check(writer != OS.get_process_id() and read.is_empty() and manager.snapshot() == data
			and data.location[0] == LOWER and manager._arrival == null and not _game.actor.passage,
			"Fresh process resumes the complete lower departure and forgets the staged trip"):
		return
	if not _ok(manager.load_snapshot(_game.saves.current_path), "Restore the same checkpoint a second time"):
		return
	var run: StringName = data.run_id
	var upper: Dictionary = data.changes[[UPPER, run]]
	var drops := upper.keys().filter(func(key: Variant) -> bool: return key is Array)
	if not _check(manager.snapshot() == data and drops.size() == 1 and _game.yard.chest.contents.quantity_at(0) == 13
			and data.return_point == [UPPER, &"lower_return"],
			"Repeated restore preserves all exact addresses, journals and bag slots without replay"):
		return
	if not _travel(UP, &"Ascend", UPPER, LOWER_LANDING):
		return
	_check(_upper_state(run, drops[0][1]) and _game.items.bag.snapshot() == data.bag,
		"An explicit new ascent after restart returns to the persisted lock, empty chest and rope")
	_travel(UP, &"Exit", ASH, HATCH_FRONT)


func _restart_process() -> void:
	var log_path := _folder.path_join("reader.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", "read", _folder, str(OS.get_process_id())])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Start a dedicated fresh restore process"):
		return
	var deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var outcome := SuiteResult.new(log, code)
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_check(line.begins_with("PASS "), line.substr(5))
	if not _check(not timed_out and outcome.error.is_empty(), "The restart process exits 0 with matching check counts"):
		print("Reader diagnostic: %s\n%s" % [outcome.error, log])


func _check_fixture_catalog() -> void:
	YardCatalog.install()
	_check(Map.MAPS.validation_error().is_empty()
		and Map.MAPS.definition_for(UPPER) != null and Map.MAPS.definition_for(LOWER) != null
		and Map.MAPS.floor_entry(UPPER) != null and Map.MAPS.floor_entry(LOWER) != null
		and Map.MAPS.path_for(&"watch_vault") != "" and Map.MAPS.path_for(&"ashwick_cellar") != "",
		"Installing the legacy yard fixture retains both required church floors and the cottage cellar")


func _retired_refs() -> Array[WeakRef]:
	return [weakref(_game.yard), weakref(_game.world), weakref(_game.actor),
		weakref(_game.yard.chest), weakref(_game.ground.regions.values().front())]


func _released(refs: Array[WeakRef]) -> bool:
	return refs.all(func(reference: WeakRef) -> bool: return reference.get_ref() == null)


func _upper_state(run: StringName, drop: Vector2i) -> bool:
	var door := _game.yard.doors[Vector2i(0, -1)]
	return _game.actor.location.surface.instance_id == run and door.locked and not door.is_open \
		and _game.yard.chest.contents.used() == 0 and not _game.items.container and _has_rope(drop)


func _has_rope(tile: Vector2i) -> bool:
	var pick := _game.world.pick(tile)
	return pick != null and pick.primary is Map.GroundItem and pick.primary.contents.quantity_at(0) == 1 \
		and pick.primary.contents.item_at(0) == &"rope"


func _target(id: StringName) -> Game.Interactable:
	return _game.yard.targets_by_id.get(id)


func _pixel(target: Game.Interactable) -> Vector2:
	var point := target.center
	return _game.camera.unproject_position(Vector3(point.x, _game.ground.height_at(point) + 0.4, point.y))


func _place(tile: Vector2i) -> bool:
	var data := _game.manager.snapshot()
	data.location[3] = tile
	return _ok(_game.manager.restore(data), "Place the player at %s inside the same map" % tile)


func _queue(id: StringName, action: StringName) -> bool:
	_results.clear()
	var target := _target(id)
	return target != null and _game.actor.interact(target, action)


func _act(id: StringName, action: StringName) -> bool:
	return _check(_queue(id, action) and _finish() and _results == [[id, action, true]],
		"%s %s resolves exactly once" % [action, id])


func _travel(id: StringName, action: StringName, map: StringName, pos: Vector2i) -> bool:
	var before := _swaps
	return _check(_queue(id, action) and _finish() and _results == [[id, action, true]]
		and _swaps == before + 1 and _game.yard.definition.map_id == map and _game.walk.tile == pos,
		"%s %s resolves once and switches to %s at %s" % [action, id, map, pos])


func _finish() -> bool:
	for frame in LIMIT:
		_game.manager.stream()
		_game._physics_process(STEP)
		if not _results.is_empty():
			return true
		OS.delay_usec(125)
	return false


func _prepare() -> bool:
	for frame in LIMIT:
		_game.manager.stream()
		var arrival := _game.manager._arrival
		if arrival and not arrival.error.is_empty():
			return false
		if arrival and arrival.map and not arrival.map.load_error.is_empty():
			return false
		if arrival and arrival.stream and not arrival.stream.busy():
			return true
		OS.delay_usec(125)
	return false


func _drain() -> bool:
	var manager := _game.manager
	for frame in LIMIT:
		manager.stream()
		if not manager._arrival and manager._retired.is_empty() and manager._retired_definitions.is_empty():
			return true
		OS.delay_usec(125)
	return false


func _walk(tile: Vector2i, via := Vector2i.MAX) -> bool:
	var accepted := _game.actor.move_to(tile)
	var route := _game.walk.remaining_route(true)
	for tick in LIMIT:
		_game.manager.stream()
		_game._physics_process(STEP)
		if not _game.walk.is_moving():
			break
	_game._place_player(_game.walk.position)
	return _check(accepted and _game.walk.tile == tile and not _game.walk.is_moving()
		and (via == Vector2i.MAX or via in route), "Walk to %s%s" % [tile, "" if via == Vector2i.MAX else " through " + str(via)])


func _sync() -> void:
	await process_frame
	await physics_frame
	await physics_frame
	_game._place_player(_game.walk.position)


func _clean(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)


func _ok(error: String, label: String) -> bool:
	return _check(error.is_empty(), label if error.is_empty() else label + " (" + error + ")")


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
	return condition
