extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- dungeon_preparation.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const TerrainProbe := preload("res://tests/measure_journeys.gd").TerrainProbe
const Stream := preload("res://game/world/region_stream.gd")
const West := &"west_vault"
const Yard := &"test_yard"
const Vault := &"watch_vault"
const Exit := &"stairs"
const WestReturn := Vector2i(40, 8)
const Landing := Vector2i(0, 3)
const ChestTile := Vector2i(0, -6)
const STEP := 1.0 / 60.0
const TERRAIN_PATHS := ["terrain", "toll_approach", "toll_road", "bridge", "east_road", "watch_vault"]

var _game: Game
var _folder: String
var _events: Array[Array] = []
var _probe := TerrainProbe.new()
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_folder = ProjectSettings.globalize_path("user://vault-preparation-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _record(DirAccess.make_dir_absolute(_folder) == OK, "Isolate staging and checkpoint fixtures"):
		for model in TERRAIN_PATHS:
			_probe.paths["res://game/world/" + model + ".glb"] = true
		await _accepted_and_repeated_commands()
		await _unmount()
		await _cancel_pending_return()
		await _unmount()
		await _remove_cancel_activate()
		await _unmount()
		await _save_during_preparation()
		await _unmount()
		await _replace_and_shutdown()
		await _unmount()
		_clean()
	print("Dungeon preparation tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _accepted_and_repeated_commands() -> void:
	await _mount()
	var start := Vector2i(40, 10)
	if not _place(start):
		return
	var manager := _game.manager
	var stairs := _game.yard.targets_by_id[West]
	_game.actor.move_to(Vector2i(40, 9))
	manager.stream()
	_record(not manager._arrival and _game.walk.is_moving(),
		"Ordinary movement near a stair cannot stage a destination")
	_record(not _game.actor.interact(stairs, &"Exit") and _events == [[&"Exit", false]],
		"A mismatched stair action is rejected")
	manager.stream()
	_record(not manager._arrival, "A rejected action cannot start loading")
	_events.clear()
	var original := _game.yard
	var before := manager.snapshot()
	if not _record(_game.actor.interact(stairs, &"Enter") and _prepare(false),
			"An accepted Enter starts preparation while the player is still walking"):
		return
	var candidate: WeakRef = weakref(manager._arrival.map)
	_record(manager._arrival.map != original and not manager._arrival.map.is_inside_tree()
		and _game.walk.is_moving() and _game.walk.destination == WestReturn and manager.snapshot() == before,
		"The live world and snapshot still describe departure while the hidden candidate loads")
	_game.actor.move_to(start)
	manager.stream()
	if not _record(not manager._arrival and not candidate.get_ref() and _game.yard == original and _events.is_empty(),
			"A movement command cancels the pending approach and releases its candidate"):
		return
	if not _record(_game.actor.interact(stairs, &"Enter") and _prepare(true), "Retry prepares a complete candidate"):
		return
	var staged := manager._arrival.map
	for frame in 5:
		_game.actor.interact(stairs, &"Enter")
		manager.stream()
	_record(manager._arrival.map == staged and manager.active_map == original and _game.actor.location.tile == start
		and _events.is_empty(), "Repeated requests reuse the prepared map. Rendering alone cannot publish while walking")
	_record(_finish(&"Enter") and _game.yard == staged and _at(Vault, Landing) and _events == [[&"Enter", true]],
		"Physical arrival installs the original prepared map exactly once")


func _remove_cancel_activate() -> void:
	await _mount()
	if not _enter():
		return
	var manager := _game.manager
	var chest_id := &"courtyard_chest"
	if not _record(_queue(Exit, &"Exit") and _prepare(false, chest_id),
			"Prepare the destination chest while the rest of the West return is still pending"):
		return
	var candidate: WeakRef = weakref(manager._arrival.map)
	var world: WeakRef = weakref(manager._arrival.simulation)
	var views: WeakRef = weakref(manager._arrival.map.ground.regions[&"yard"])
	manager.changes.remove([Yard, &""], chest_id)
	var journal := manager.snapshot()
	_record(journal.changes[[Yard, &""]][chest_id].removed
		and not manager._arrival.map.targets_by_id.has(chest_id)
		and _at(Vault, Landing), "A late removal changes the staged map and the durable journal, without replacing the departure")
	_game.actor.move_to(Landing)
	manager.advance(STEP)
	if not _record(not manager._arrival and not candidate.get_ref() and not world.get_ref() and not views.get_ref()
			and _events.is_empty() and manager.snapshot() == journal and _at(Vault, Landing),
			"Canceling after construction releases the candidate but preserves the removal"):
		return
	if not _record(_queue(Exit, &"Exit") and _prepare(true), "Retry builds the changed return from its journal"):
		return
	var ready_map := manager._arrival.map
	var ready_world := manager._arrival.simulation
	var ready_regions := ready_map.ground.regions.duplicate()
	_probe.begin()
	manager.advance(STEP)
	var requests := _probe.finish()
	if not _record(_events == [[&"Exit", true]] and _at(Yard, WestReturn) and _game.yard == ready_map
			and _game.world == ready_world and _game.ground.regions == ready_regions and requests.is_empty(),
			"Publication installs the staged map, graph and region nodes without new terrain requests"):
		return
	ready_regions.clear()
	ready_map = null
	ready_world = null
	var graph := _topology()
	var saved := manager.snapshot()
	if not _record(graph.seams == [true, true, true] and graph.joins == [true, true]
			and _game.world.grid.has_floor(ChestTile) and not _game.world.pick(ChestTile).primary,
			"The async arrival preserves all road seams, both bridge joins and the cleared floor"):
		return
	_record(manager.restore(saved).is_empty() and _topology() == graph,
		"An ordinary restore builds the same navigation counts, seams, joins and routes as async arrival")


func _cancel_pending_return() -> void:
	await _mount()
	if not _enter():
		return
	var manager := _game.manager
	var departure := manager.snapshot()
	var actor := _game.actor
	if not _record(_queue(Exit, &"Exit"), "Request a return from the vault landing"):
		return
	manager.stream()
	if not _record(manager._arrival and not manager._arrival.path.is_empty() and not manager._arrival.map
			and manager.snapshot() == departure
			and _events.is_empty(), "Reading the destination definition leaves the current map and save active"):
		return
	actor.move_to(Landing)
	manager.advance(STEP)
	if not _record(not manager._arrival and _game.actor == actor and manager.snapshot() == departure
			and _events.is_empty(), "Canceling a pending destination read keeps the departure in play"):
		return
	if not _record(_queue(Exit, &"Exit") and _prepare_with_requests_pending(),
			"Immediate retry reaches the surface asset requests without another command"):
		return
	var candidate: WeakRef = weakref(manager._arrival.map)
	var world: WeakRef = weakref(manager._arrival.simulation)
	actor.move_to(Landing)
	manager.advance(STEP)
	if not _record(not manager._arrival and not candidate.get_ref() and not world.get_ref()
			and manager.snapshot() == departure and _events.is_empty(),
			"Canceling during asset requests discards the destination and keeps the original save"):
		return
	_record(_queue(Exit, &"Exit") and _finish(&"Exit") and _at(Yard, WestReturn)
		and _drain() and _events == [[&"Exit", true]],
		"Retrying while canceled requests drain installs the correct surface once")


func _prepare_with_requests_pending() -> bool:
	var manager := _game.manager
	for pump in 1200:
		manager.stream()
		var arrival := manager._arrival
		if arrival and arrival.stream and arrival.stream.phase == Stream.Phase.REQUESTED \
				and not arrival.stream._paths.is_empty():
			return true
		OS.delay_usec(125)
	return false


func _save_during_preparation() -> void:
	await _mount("pending-save")
	if not _enter():
		return
	if not _record(_queue(&"vault_chest", &"Open") and _finish(&"Open") and _game.items.take_all() == 61,
			"Change vault stock before taking a checkpoint"):
		return
	_game.items.close()
	if not _record(_game.actor.move_to(Landing), "Return to the interior stair landing"):
		return
	for tick in 240:
		if not _game.walk.is_moving():
			break
		_game.manager.advance(STEP)
	if not _record(_at(Vault, Landing) and _queue(Exit, &"Exit") and _prepare(false), "Start preparing an immediate Exit"):
		return
	var manager := _game.manager
	var vault_snapshot := manager.snapshot()
	_press(_game.hud.gear)
	if not _record(paused and _prepare(true), "A finished destination can wait behind Settings"):
		return
	manager.advance(STEP)
	if not _record(_at(Vault, Landing) and _events.is_empty() and manager.snapshot() == vault_snapshot,
			"A ready destination cannot take over while paused"):
		return
	var candidate: WeakRef = weakref(manager._arrival.map)
	_game.can_quit = false
	_probe.begin()
	_press(_game.hud.save_exit)
	for frame in 10:
		if _game.phase != Game.Phase.SAVING:
			break
		await process_frame
	var requested := _probe.finish()
	var data := {}
	var error := Snapshot.read(_game.saves.current_path, data)
	if not _record(_game.phase == Game.Phase.SAVED and paused and error.is_empty() and data == vault_snapshot
			and requested.is_empty() and _at(Vault, Landing),
			"Save and Exit publishes only the complete vault departure and reads no terrain"):
		return
	await _unmount()
	_probe.begin()
	await _mount("pending-save")
	var mounted := _probe.finish()
	_record(not candidate.get_ref() and _at(Vault, Landing) and _game.manager.snapshot() == vault_snapshot
		and mounted == ["res://game/world/watch_vault.glb"] and not _game.manager._arrival and not _game.actor.passage
		and _game.items.bag.quantity_at(0) == 61 and _game.yard.chest.contents.used() == 0,
		"Restart loads only the saved departure, retains loot, and forgets the staged trip")
	_record(_queue(Exit, &"Exit") and _finish(&"Exit") and _at(Yard, WestReturn),
		"An explicit new Exit still returns to the paired surface tile")


func _replace_and_shutdown() -> void:
	await _mount()
	if not _enter():
		return
	var manager := _game.manager
	if not _record(_queue(Exit, &"Exit") and _prepare(false), "Start a second return before an explicit map replacement"):
		return
	var pending: WeakRef = weakref(manager._arrival.map)
	var old_world: WeakRef = weakref(_game.world)
	var actor := _game.actor
	if not _record(manager.replace_map(&"toll_fork").is_empty() and not pending.get_ref()
			and not manager._arrival and _events.is_empty() and not actor.move_to(Landing),
			"Direct replacement cancels staging and disables the old actor"):
		return
	await process_frame
	await process_frame
	if not _record(_drain() and not old_world.get_ref() and _game.yard.surface.map_id == &"toll_fork",
			"Draining old requests cannot replace the explicitly selected map"):
		return
	actor = null
	if not _enter() or not _record(_queue(Exit, &"Exit") and _prepare(false), "Start pending return before teardown"):
		return
	pending = weakref(manager._arrival.map)
	var pending_world: WeakRef = weakref(manager._arrival.simulation)
	await _unmount()
	_record(not pending.get_ref() and not pending_world.get_ref()
		and not ResourceLoader.has_cached("res://game/world/watch_vault.glb")
		and not ResourceLoader.has_cached("res://game/world/terrain.glb")
		and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0,
		"Shutting down drains pending assets, worlds and scene nodes")


func _topology() -> Dictionary:
	var graph := _game.world.grid
	var seams: Array[bool] = []
	for x in [32, 48, 64]:
		seams.append(graph.connected(Vector2i(x, 6), Vector2i(x + 1, 6)))
	return {"points": graph.get_point_count(), "seams": seams,
		"joins": [graph.linked(Vector3i(58, 3, 0), Vector3i(58, 4, 1)),
			graph.linked(Vector3i(58, 17, 0), Vector3i(58, 16, 1))],
		"underpass_steps": graph.path(Vector2i(52, 9), Vector2i(71, 9)).size(),
		"ramp_steps": graph.path_cells(Vector3i(58, 3, 0), Vector3i(58, 9, 1)).size()}


func _enter() -> bool:
	return _place(WestReturn) and _record(_queue(West, &"Enter") and _finish(&"Enter") and _at(Vault, Landing),
		"Enter at the vault landing from the west return marker")


func _mount(slot := "default") -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join("preferences.cfg")
	_game.saves.directory = _folder.path_join(slot)
	root.add_child(_game)
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.manager.session.resolved.connect(func(_target, action, result) -> void:
		_events.append([action, result.success]))
	_events.clear()
	await process_frame
	await physics_frame


func _unmount() -> void:
	if _game:
		_game.queue_free()
		_game = null
	paused = false
	await process_frame
	await process_frame


func _place(tile: Vector2i) -> bool:
	var state := _game.manager.snapshot()
	state.location = [Yard, &"preparation_fixture", &"ground", tile]
	state.return_point = []
	return _record(_game.manager.restore(state).is_empty(), "Start at surface fixture %s" % tile)


func _queue(id: StringName, action: StringName) -> bool:
	_events.clear()
	return _game.actor.interact(_game.yard.targets_by_id.get(id), action)


func _prepare(ready: bool, staged_target: StringName = &"") -> bool:
	var manager := _game.manager
	for pump in 1200:
		manager.stream()
		var arrival := manager._arrival
		if arrival and arrival.stream and arrival.map.load_error.is_empty():
			if ready and not arrival.stream.busy():
				return true
			if not ready and (staged_target.is_empty()
					or (arrival.stream.busy() and arrival.map.targets_by_id.has(staged_target))):
				return true
		if arrival and arrival.map and not arrival.map.load_error.is_empty():
			return false
		OS.delay_usec(125)
	return false


func _finish(action: StringName) -> bool:
	var manager := _game.manager
	for tick in 1200:
		manager.stream()
		manager.advance(STEP)
		if not _events.is_empty():
			return _events == [[action, true]]
		var arrival := manager._arrival
		if arrival and (not arrival.stream or arrival.stream.phase == Stream.Phase.REQUESTED):
			OS.delay_usec(125)
	return false


func _drain() -> bool:
	var manager := _game.manager
	for pump in 1200:
		manager.stream()
		if manager._retired.is_empty() and manager._retired_definitions.is_empty():
			return true
		OS.delay_usec(125)
	return false


func _at(map_id: StringName, tile: Vector2i) -> bool:
	return _game.yard.surface.map_id == map_id and _game.walk.tile == tile and not _game.walk.is_moving()


func _press(button: Button) -> void:
	ViewportInput.click(root, button.get_global_rect().get_center())


func _clean() -> void:
	var checkpoint_folder := _folder.path_join("pending-save")
	for file in DirAccess.get_files_at(checkpoint_folder):
		DirAccess.remove_absolute(checkpoint_folder.path_join(file))
	if DirAccess.dir_exists_absolute(checkpoint_folder):
		DirAccess.remove_absolute(checkpoint_folder)
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func _record(value: bool, label: String) -> bool:
	if value:
		_passed += 1
		print("PASS " + label)
	else:
		_failed += 1
		printerr("FAIL " + label)
	return value
