extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- dungeon_travel.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Map := preload("res://game/world/map_instance.gd")
const Manager := preload("res://game/world/world_manager.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Target := preload("res://game/world/interactable.gd")
const Door := preload("res://game/world/door.gd")
const Chest := preload("res://game/world/chest.gd")
const Pick := preload("res://game/world/world_pick.gd")
const Pointer := preload("res://game/world/world_pointer.gd")
const Stream := preload("res://game/world/region_stream.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const TerrainProbe := preload("res://tests/measure_journeys.gd").TerrainProbe
const SuiteResult := preload("res://tests/suite_result.gd")
const Traveller := preload("res://tests/traveller_fixture.gd")
const STEP := 1.0 / 60.0
const YARD := &"test_yard"
const VAULT := &"watch_vault"
const WEST := &"west_vault"
const EAST := &"east_vault"
const EXIT := &"stairs"
const CHEST := &"vault_chest"
const DOOR := &"vault_door"
const WEST_WAY := Vector2i(40, 8)
const EAST_WAY := Vector2i(71, 8)
const LANDING := Vector2i(0, 3)
const CHEST_FRONT := Vector2i(0, -2)
const CHEST_TILE := Vector2i(0, -3)
const VAULT_MODEL := "res://game/world/watch_vault.glb"
const YARD_MODEL := "res://game/world/terrain.glb"
const BRIDGE_MODEL := "res://game/world/bridge.glb"

var _passed := 0
var _failed := 0
var _folder: String
var _game: Game
var _results: Array[Array] = []
var _probe := TerrainProbe.new()


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] in ["--preview-fixture", "--resume-fixture"]:
		_folder = args[1]
		if args[0] == "--preview-fixture":
			await _check_preview()
		else:
			await _check_cold_resume()
	else:
		_folder = ProjectSettings.globalize_path("user://vault-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
		if _record(DirAccess.make_dir_absolute(_folder) == OK, "Create isolated dungeon checkpoints"):
			await _check_input()
			await _unmount()
			await _check_changes_and_restart()
			await _unmount()
			await _check_stage_removal()
			await _unmount()
			await _check_same_tick_redirect()
			await _unmount()
			await _check_travel_failures()
			await _unmount()
			await _check_pending_stream()
			await _unmount()
			await _check_history()
			await _unmount()
			_run_child("preview", "PASS Linked preview returns to its west entrance", ["--map=watch_vault"])
			_clean()
	print("Dungeon travel tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_input() -> void:
	await _mount()
	if not _place(Vector2i(37, 9)):
		return
	_game.camera._orbit(Vector2(_game.camera._yaw - 1536.0, 230.0 - _game.camera._pitch))
	await _sync()
	var enter := _pixel(WEST)
	if not _record(enter != Vector2.INF and _game._pick(enter).primary == _target(WEST),
			"The west portal's visible collider is the primary target"):
		return
	Inputs.click(root, enter)
	_tick(6)
	_record(_game.walk.is_moving() and _game.walk.destination == WEST_WAY and _results.is_empty()
		and _game.manager.snapshot().return_point == [] and _game.yard.surface.map_id == YARD,
		"Click requests an approach and an in-flight save still belongs to the surface")
	var pause_before := _game.manager.snapshot()
	var pause_position := _game.walk.position
	Inputs.click(root, _game.hud.gear.get_global_rect().get_center())
	_game.set_physics_process(true)
	for tick in 8:
		await physics_frame
	_game.set_physics_process(false)
	_record(paused and _game.walk.position == pause_position and _game.manager.snapshot() == pause_before
		and _results.is_empty(), "Settings pauses the already queued entrance without a map change")
	Inputs.click(root, _game.hud.gear.get_global_rect().get_center())
	if not _record(not paused, "Settings closes before the next ground command"):
		return
	await _sync()
	var redirect := Vector2i(38, 9)
	var y := _game.ground.height_at(Vector2(redirect))
	Inputs.click(root, _game.camera.unproject_position(Vector3(redirect.x, y, redirect.y)))
	_tick(200)
	if not _record(_at(YARD, redirect) and _results.is_empty(), "A real ground redirect wins before entry"):
		return
	await _sync()
	var target := _target(WEST)
	Inputs.click(root, _pixel(WEST))
	var pick := _game.world.pick(target.tile, target)
	var pointer := _game.get_node("WorldPointer") as Pointer
	var native_picker := pointer.pick
	var finger := Vector2(700, 500)
	pointer.pick = func(_screen: Vector2) -> Pick: return pick
	Inputs.touch(root, finger, true)
	pointer.pick = native_picker
	Inputs.click(root, _pixel(WEST), MOUSE_BUTTON_RIGHT)
	if not _record(not pointer.get_node("Hold").is_stopped() and _game.hud.action_menu.visible,
			"A live touch and context menu are pending during the entrance approach"):
		return
	var bag := _game.items.bag
	var traveller := Traveller.model(_game.figure)
	var figure_materials := Traveller.materials(_game.figure)
	if not _record(_finish(&"Enter") and _at(VAULT, LANDING, WEST), "Entry walks to its approach and arrives once"):
		return
	_record(is_instance_valid(traveller) and Traveller.model(_game.figure) == traveller
		and not figure_materials.is_empty() and Traveller.materials(_game.figure) == figure_materials,
		"Taking the stairs into the vault keeps the same Pixel traveller and materials")
	Inputs.touch(root, finger, false)
	_game._select(pick, finger, true)
	_game._select(pick, finger, false)
	_tick(100)
	_record(_at(VAULT, LANDING, WEST) and _results.size() == 1 and _game.items.bag == bag
		and pointer.get_node("Hold").is_stopped() and not _game.hud.action_menu.visible
		and not _game.route.visible and not _game.items.container,
		"Entry clears old menu, pointer, route and transfers, and cannot bounce on arrival")
	target = null
	var stairs := _target(EXIT)
	pick = _game.world.pick(stairs.tile, stairs)
	if not _record(_use(EXIT, &"Exit") and _at(YARD, WEST_WAY) and _use(WEST, &"Enter"),
			"The same stair can be used after returning and re-entering"):
		return
	_record(is_instance_valid(traveller) and Traveller.model(_game.figure) == traveller
		and not figure_materials.is_empty() and Traveller.materials(_game.figure) == figure_materials,
		"Leaving and re-entering the vault keeps the same traveller figure")
	_game._select(pick, finger, true)
	_game._select(pick, finger, false)
	_tick(8)
	_record(_at(VAULT, LANDING, WEST) and _results.size() == 3 and not _game.hud.action_menu.visible
		and pick.location.key() == _game.world.surface.at(stairs.tile).key(),
		"An old exit pick remains stale even in the same persistent vault instance")


func _check_changes_and_restart() -> void:
	await _mount("travel")
	if not _place(WEST_WAY):
		return
	var manager := _game.manager
	var before_call: Array[Dictionary] = []
	manager.session.resolved.connect(func(_target, action, result) -> void:
		if action == &"Enter" and result.success:
			before_call.append(manager.snapshot())
	, CONNECT_ONE_SHOT)
	if not _record(_use(WEST, &"Enter") and _at(VAULT, LANDING, WEST),
			"Enter west at the explicit landing from its paired surface tile"):
		return
	_record(before_call == [{}] and manager.snapshot().return_point == [YARD, &"west_return"],
		"Snapshot is unavailable inside successful handoff notification and complete at tick end")
	var door := _target(DOOR) as Door
	var chest := _game.yard.chest
	var bag := _game.items.bag
	var stop := _game.actor.location.key()
	_route_cases(door, chest)
	if not _record(_game.actor.location.key() == stop and _use(CHEST, &"Open")
			and _game.walk.tile == CHEST_FRONT and _game.items.take_all() == 61,
			"Normal five-step approach opens west chest and Take All collects 61 coins"):
		return
	_record(_game.items.take_all() == 0 and bag.quantity_at(0) == 61 and chest.contents.used() == 0,
		"Repeating Take All leaves the bag and chest unchanged")
	if not _record(_use(CHEST, &"Close") and _use(CHEST, &"Lock") and _use(DOOR, &"Close")
			and _use(DOOR, &"Lock") and chest.locked and door.locked,
			"Close and lock the looted chest and divider from inside"):
		return
	var expected := manager.snapshot()
	var layout := Map.MAPS.definition_for(VAULT)
	layout.placements.reverse()
	var reopened := manager.restore(expected).is_empty()
	layout.placements.reverse()
	if not _record(reopened and manager.snapshot() == expected and _game.yard.chest.locked
			and _game.yard.chest.contents.used() == 0 and (_target(DOOR) as Door).locked,
			"Restoring after an authored reorder applies the changed doors and contents by ID"):
		return
	chest = null
	door = null
	layout = null
	if not _record(manager.restore(expected).is_empty() and manager.snapshot() == expected,
			"Resume the original catalog order before auditing stable-layout saves"):
		return
	await _sync()
	_audit_paths()
	_probe.begin()
	var written := _game.saves.commit(manager)
	var written_paths := _probe.finish()
	print("DUNGEON SAVE error=", written, " paths=", written_paths, " unchanged=", manager.snapshot() == expected,
		" yard_cached=", ResourceLoader.has_cached(YARD_MODEL), " bridge_cached=", ResourceLoader.has_cached(BRIDGE_MODEL))
	if not _record(written.is_empty() and written_paths.is_empty() and _game.manager.snapshot() == expected
			and not ResourceLoader.has_cached(YARD_MODEL) and not ResourceLoader.has_cached(BRIDGE_MODEL),
			"Publishing an underground save never requests distant surface assets"):
		return
	var vault: WeakRef = weakref(_game.yard)
	var world: WeakRef = weakref(_game.world)
	await _unmount()
	_run_child("resume", "PASS A cold dungeon checkpoint can return to west without a surface placeholder")
	_probe.begin()
	await _mount("travel")
	var opened_paths := _probe.finish()
	manager = _game.manager
	chest = _game.yard.chest
	door = _target(DOOR) as Door
	if not _record(not vault.get_ref() and not world.get_ref() and opened_paths == [VAULT_MODEL]
			and manager.snapshot() == expected and chest.locked and chest.contents.used() == 0 and door.locked,
			"A fresh game loads only the vault, both locks, empty slots, 61 coins and the exact return position"):
		return
	var local_bag := _game.items.bag
	_record(_use(EXIT, &"Exit") and _at(YARD, WEST_WAY) and manager.snapshot().return_point == []
		and _game.items.bag == local_bag, "After resume, the west exit ends on the restored surface marker")
	chest = null
	door = null
	if not _record(_walk_to(Vector2i(71, 9)) and _use(EAST, &"Enter") and _at(VAULT, LANDING, EAST),
			"Walk the shared road and use the separate east entrance"):
		return
	chest = _game.yard.chest
	door = _target(DOOR) as Door
	_record(chest.contents.quantity_at(0) == 61 and not door.locked and not chest.locked
		and manager.snapshot().return_point == [YARD, &"east_return"], "East starts with its own loot and lock state")
	if not _record(_use(CHEST, &"Open") and _game.items.take_all() == 61 and local_bag.quantity_at(0) == 122
			and _use(EXIT, &"Exit") and _at(YARD, EAST_WAY) and not _game.items.container,
			"East clears container access on exit after one independent transfer"):
		return
	chest = null
	door = null
	_record(_use(EAST, &"Enter") and _game.yard.chest.contents.used() == 0
		and not _game.yard.chest.locked and local_bag.quantity_at(0) == 122,
		"Repeating a visit cannot regenerate the east stock or inherit west locks")


func _route_cases(door: Door, chest: Chest) -> void:
	_record(_game.world.grid.path(LANDING, CHEST_FRONT).size() == 6, "Unlocked divider gives five steps to the chest")
	door.locked = true
	var route := _game.world.grid.path(LANDING, CHEST_FRONT)
	_record(route.size() == 9 and Vector2i(3, 0) in route, "Locking the divider gives the eight-step bypass")
	var near := _game.world.add_actor(Vector2i(3, 0))
	var other := _game.world.add_actor(Vector2i(4, 0))
	if not _record(near and other, "Register both blockers in the bypass"):
		return
	_game.world.remove_actor(other)
	_record(_game.actor.interact(chest, &"Open") and _game.walk.steps_left() == 10
		and Vector3i(4, 0, 0) in _game.walk.remaining_cells(), "A blocker at x3 sends the approach through x4 in ten steps")
	_game.actor.move_to(LANDING)
	other = _game.world.add_actor(Vector2i(4, 0))
	var count := _results.size()
	_game.actor.interact(chest, &"Open")
	_tick(180)
	_record(_results.size() == count + 1 and _results.back() == [&"Open", false]
		and not chest.is_open and not _game.items.container, "Blocking both bypass lanes cannot open the chest across a locked door")
	_game.world.remove_actor(near)
	_game.world.remove_actor(other)
	door.locked = false
	_walk_to(LANDING)
	_results.clear()


func _check_stage_removal() -> void:
	for signal_name in ["resolved", "removed"]:
		await _mount()
		if not _place(WEST_WAY):
			return
		var manager := _game.manager
		var remove := func() -> void: manager.changes.remove([VAULT, WEST], CHEST)
		if signal_name == "resolved":
			_game.actor.resolved.connect(func(_target, _action, _result) -> void: remove.call(), CONNECT_ONE_SHOT)
		else:
			_game.actor.removed.connect(remove, CONNECT_ONE_SHOT)
		if not _record(_use(WEST, &"Enter") and _at(VAULT, LANDING, WEST), "Enter even when %s listener removes a staged object" % signal_name):
			return
		var state := manager.snapshot()
		_record(state.changes[[VAULT, WEST]][CHEST].removed and _chest_removed(),
			"The %s listener leaves a traversable floor without a chest, view or accessible stock" % signal_name)
		_record(manager.restore(state).is_empty() and manager.snapshot() == state and _chest_removed(),
			"The logged removal restores without reviving the chest")
		await _unmount()


func _check_same_tick_redirect() -> void:
	for command in ["move", "unavailable", "foreign"]:
		await _mount()
		if not _place(WEST_WAY):
			return
		var stale := _game.actor.location
		var stale_target := _target(WEST)
		if not _record(_use(WEST, &"Enter"), "Open a fresh dungeon for the %s callback test" % command):
			return
		_results.clear()
		var player := _game.actor
		var npc := _game.world.add_actor(CHEST_FRONT)
		var chest := _game.yard.chest
		var tick_effect: Array[bool] = []
		npc.resolved.connect(func(_target, _action, result) -> void:
			tick_effect.append(result.success)
			match command:
				"move":
					tick_effect.append(player.move_to(LANDING))
				"unavailable":
					tick_effect.append(not player.interact(chest, &"Unlock"))
				"foreign":
					tick_effect.append(not player.move_to_location(stale))
					tick_effect.append(not player.interact(stale_target, &"Enter"))
		, CONNECT_ONE_SHOT)
		if not _record(player.interact(_target(EXIT), &"Exit") and _prepare_arrival()
				and _game.actor == player and npc.interact(chest, &"Open"),
				"Prepare the destination without committing, then queue the other actor's same-tick action"):
			return
		_tick(1)
		if command == "foreign":
			_record(tick_effect == [true, true, true] and _at(YARD, WEST_WAY) and _results == [[&"Exit", true]],
				"Foreign commands cannot supersede the pending exit")
		else:
			var expected: Array = [] if command == "move" else [[&"Unlock", false]]
			_record(tick_effect == [true, true] and _game.actor == player and _at(VAULT, LANDING, WEST, 2)
				and _results == expected, "The newer local %s command suppresses the deferred exit" % command)
			_record(_use(EXIT, &"Exit") and _at(YARD, WEST_WAY), "Explicit retry after %s exits once" % command)
		await _unmount()


func _check_travel_failures() -> void:
	await _mount()
	if not _place(WEST_WAY):
		return
	var manager := _game.manager
	var npc := _game.world.add_actor(WEST_WAY, true)
	var npc_results: Array[bool] = []
	npc.resolved.connect(func(_target, _action, result) -> void: npc_results.append(result.success))
	npc.interact(_target(WEST), &"Enter")
	_tick(1)
	_record(npc_results == [false] and _results.is_empty() and _at(YARD, WEST_WAY, &"", 2),
		"An NPC cannot take the persistent player through a stair")
	_game.world.remove_actor(npc)
	var vault := Map.MAPS.definition_for(VAULT)
	var ground_path := vault.regions[0].terrain_path
	var old_actor := _game.actor
	var before := manager.snapshot()
	vault.regions[0].terrain_path = "res://game/world/absent-vault-fixture.glb"
	var failed_enter := _use(WEST, &"Enter", false)
	vault.regions[0].terrain_path = ground_path
	if not _record(failed_enter and _game.actor == old_actor and manager.snapshot() == before
			and _use(WEST, &"Enter"), "Failed dungeon load leaves a good departure and allows retry"):
		return
	var valid := manager.snapshot()
	var file := _folder.path_join("valid-return.doe")
	if not _record(manager.write_snapshot(file).is_empty(), "Save valid return before introducing blocked surface metadata"):
		return
	var surface := Map.MAPS.definition_for(YARD)
	var portal: Placement
	var marker: Placement
	for placement in surface.placements:
		if placement.id == WEST:
			portal = placement
		elif placement.id == &"west_return":
			marker = placement
	var blocked := Placement.new()
	blocked.id = &"blocked_return"
	blocked.kind = Map.Kind.ROCK
	blocked.tile = marker.tile
	surface.placements.append(blocked)
	var failed_return := _use(EXIT, &"Exit", false)
	var invalid_return := (not manager.restore(valid, true).is_empty()
		and not manager.verify_checkpoint(file, [], true).is_empty() and manager.snapshot() == valid)
	surface.placements.erase(blocked)
	_record(failed_return and invalid_return, "Blocked return fails exit, recovery preflight and publication without changing the saved vault")
	var placed := [portal.tile, portal.facing, marker.tile]
	for arrival in [[Vector2i(58, 3), Placement.Facing.NORTH, Vector2i(58, 2)],
			[Vector2i.ZERO, Placement.Facing.SOUTH, Vector2i.DOWN]]:
		portal.tile = arrival[0]
		portal.facing = arrival[1]
		marker.tile = arrival[2]
		_record(not manager.restore(valid, true).is_empty() and not manager.verify_checkpoint(file, [], true).is_empty()
			and manager.snapshot() == valid and not ResourceLoader.has_cached(YARD_MODEL),
			"Reject a return stair claiming a bridge join or map spawn at %s without loading the surface" % portal.tile)
	portal.tile = placed[0]
	portal.facing = placed[1]
	marker.tile = placed[2]
	_record(manager.verify_checkpoint(file, [], true).is_empty() and _use(EXIT, &"Exit") and _at(YARD, WEST_WAY),
		"Repairing the authored return makes the same save and exit usable")


func _check_pending_stream() -> void:
	await _mount()
	if not _place(EAST_WAY) or not _walk_to(Vector2i(64, 8)):
		return
	var manager := _game.manager
	var key := &"yard"
	manager.stream()
	var stream := _game.yard.streamer as Stream
	var old_map: WeakRef = weakref(_game.yard)
	var old_world: WeakRef = weakref(_game.world)
	var old_actor: WeakRef = weakref(_game.actor)
	if not _record(stream.phase == Stream.Phase.REQUESTED and stream.region == key
			and not stream._paths.is_empty() and not _game.ground.regions.has(key),
			"The distant yard has an outstanding native request before East approach"):
		return
	stream = null
	if not _record(_use(EAST, &"Enter") and _at(VAULT, LANDING, EAST),
			"Entering while a different region is pending replaces the whole surface"):
		return
	for frame in 360:
		manager.stream()
		await process_frame
		if manager._retired.is_empty() and not old_map.get_ref():
			break
	_record(manager._retired.is_empty() and not old_world.get_ref() and not old_map.get_ref() and not old_actor.get_ref()
		and not ResourceLoader.has_cached(YARD_MODEL) and not ResourceLoader.has_cached(BRIDGE_MODEL)
		and _game.ground.regions.keys() == [&"vault"] and _game.manager.snapshot().return_point == [YARD, &"east_return"],
		"Draining the old loader result cannot revive terrain, actors or change the arrival")


func _check_history() -> void:
	await _mount()
	var manager := _game.manager
	var old := manager.snapshot()
	var old_file := _folder.path_join("v1.doe")
	old.version = 1
	old.erase("stats")
	old.erase("stash")
	old.erase("run_id")
	old.erase("routes")
	old.erase("pools")
	old.erase("combat")
	old.erase("return_point")
	old.location[3] = WEST_WAY
	var previous := old.duplicate(true)
	var restored := manager.restore(old)
	_record(restored.is_empty() and old == previous and manager.snapshot().version == Snapshot.VERSION
		and manager.snapshot().return_point == [],
		"Read a v1 surface snapshot on a copy without changing the input")
	for address in [[&"toll_fork", &"fixture", &"ground", Vector2i(1, 2)],
			[YARD, &"fixture", &"bridge", Vector2i(58, 9)]]:
		old.location = address
		if not _record(Snapshot.write_new(old_file, old).is_empty(), "Write legacy address %s" % [address]):
			return
		var before := FileAccess.get_file_as_bytes(old_file)
		_record(manager.load_snapshot(old_file).is_empty() and manager.snapshot().location == address
			and manager.snapshot().version == Snapshot.VERSION and FileAccess.get_file_as_bytes(old_file) == before,
			"Legacy preview and bridge load with the original file unchanged")
		DirAccess.remove_absolute(old_file)
	if not _place(WEST_WAY) or not _use(WEST, &"Enter"):
		return
	var valid := manager.snapshot()
	var bad_version := valid.duplicate(true)
	bad_version.version = Snapshot.VERSION + 1
	var wrong_link := valid.duplicate(true)
	wrong_link.return_point = [YARD, &"east_return"]
	var wrong_instance := valid.duplicate(true)
	wrong_instance.location[1] = &"not_in_catalog"
	wrong_instance.return_point = []
	var no_return := valid.duplicate(true)
	no_return.return_point = []
	var old_dungeon := valid.duplicate(true)
	old_dungeon.version = 1
	old_dungeon.erase("stats")
	old_dungeon.erase("stash")
	old_dungeon.erase("run_id")
	old_dungeon.erase("routes")
	old_dungeon.erase("pools")
	old_dungeon.erase("combat")
	old_dungeon.erase("return_point")
	var invalid_saves := [bad_version, wrong_link, wrong_instance, no_return, old_dungeon]
	for tile in [Vector2i(40, 7), Vector2i(71, 7)]:
		var legacy_stairs := old.duplicate(true)
		legacy_stairs.location = [YARD, &"fixture", &"ground", tile]
		invalid_saves.append(legacy_stairs)
	for invalid: Dictionary in invalid_saves:
		_record(Snapshot.write_new(old_file, invalid).is_empty()
			and not manager.load_snapshot(old_file).is_empty()
			and not manager.verify_checkpoint(old_file, [], true).is_empty() and manager.snapshot() == valid,
			"File with incompatible version, location or return fails restore and publication: %s %s" % [invalid.version, invalid.location])
		DirAccess.remove_absolute(old_file)
	var folder := _folder.path_join("recovery")
	DirAccess.make_dir_absolute(folder)
	var good := folder.path_join("checkpoint-0000000000000001.save")
	var bad := folder.path_join("checkpoint-0000000000000002.save")
	if not _record(Snapshot.write_new(good, valid).is_empty() and Snapshot.write_new(bad, wrong_link).is_empty(),
			"Create a valid predecessor and a newer mismatched-return checkpoint"):
		return
	var bytes := FileAccess.get_file_as_bytes(bad)
	await _unmount()
	await _mount("recovery")
	_record(_game.phase == Game.Phase.LOAD_FAILED and _game.saves.recovery_path == good
		and FileAccess.get_file_as_bytes(bad) == bytes, "Offer explicit recovery and keep the incompatible file")
	_game._resume_game(true)
	_record(_game.phase == Game.Phase.PLAYING and _game.manager.snapshot() == valid
		and FileAccess.get_file_as_bytes(bad) == bytes and _use(EXIT, &"Exit") and _at(YARD, WEST_WAY),
		"Explicit recovery restores the complete dungeon snapshot and valid return")


func _run_child(role: String, expected: String, extra: Array[String] = []) -> void:
	var log_path := _folder.path_join(role + ".log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", "--" + role + "-fixture", _folder])
	args.append_array(PackedStringArray(extra))
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _record(pid > 0, "Start a separate %s process" % role):
		return
	var end := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < end:
		OS.delay_msec(10)
	var running := OS.is_process_running(pid)
	if running:
		OS.kill(pid)
	var code := -1 if running else OS.get_process_exit_code(pid)
	var log_text := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var outcome := SuiteResult.new(log_text, code)
	_record(not running and outcome.error.is_empty() and log_text.contains(expected),
		"Separate %s process completed the expected route (%s)" % [role, outcome.error])
	if not outcome.error.is_empty():
		print(log_text)


func _check_preview() -> void:
	await _mount("map-preview")
	_record(_at(VAULT, LANDING, WEST) and _game.manager.snapshot().return_point == [YARD, &"west_return"]
		and _use(EXIT, &"Exit") and _at(YARD, WEST_WAY), "Linked preview returns to its west entrance")
	await _unmount()


func _check_cold_resume() -> void:
	_audit_paths()
	_probe.begin()
	await _mount("travel")
	var loaded := _probe.finish()
	var traveller := Traveller.model(_game.figure)
	var figure_materials := Traveller.materials(_game.figure)
	_record(_game.phase == Game.Phase.PLAYING and _at(VAULT, Vector2i(0, -1), WEST)
		and loaded == [VAULT_MODEL] and _game.yard.chest.contents.used() == 0 and _game.yard.chest.locked
		and (_target(DOOR) as Door).locked and _game.items.bag.quantity_at(0) == 61
		and _use(EXIT, &"Exit") and _at(YARD, WEST_WAY),
		"A cold dungeon checkpoint can return to west without a surface placeholder")
	_record(is_instance_valid(traveller) and Traveller.model(_game.figure) == traveller
		and not figure_materials.is_empty() and Traveller.materials(_game.figure) == figure_materials,
		"Cold resume inside a vault starts with the Pixel traveller and keeps it on return to the surface")
	await _unmount()


func _chest_removed() -> bool:
	for region in _game.yard.content.values():
		for view in region.views:
			if view is Map.ChestView:
				return false
	return (not _game.yard.chest and not _game.yard.targets_by_id.has(CHEST) and _game.world.grid.has_floor(CHEST_TILE)
		and not _game.world.pick(CHEST_TILE).primary and not _game.items.container and _game.items.take_all() == 0)


func _audit_paths() -> void:
	for id in [YARD, VAULT]:
		var layout := Map.MAPS.definition_for(id)
		for region in layout.regions:
			_probe.paths[region.terrain_path] = true
			for floor in region.surfaces:
				_probe.paths[floor.terrain_path] = true


func _mount(folder := "normal") -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join("preferences.cfg")
	_game.saves.directory = _folder.path_join(folder)
	root.add_child(_game)
	_game.set_physics_process(false)
	_results.clear()
	_game.manager.session.resolved.connect(func(_target: Target, action: StringName, result: Target.Result) -> void:
		_results.append([action, result.success]))
	await _sync()


func _unmount() -> void:
	if _game:
		_game.queue_free()
		_game = null
	paused = false
	await process_frame
	await process_frame


func _place(tile: Vector2i) -> bool:
	var state := _game.manager.snapshot()
	if state.is_empty():
		return _record(false, "Cannot prepare a fixture without a valid map")
	state.location[0] = YARD
	state.location[2] = &"ground"
	state.location[3] = tile
	state.return_point = []
	return _record(_game.manager.restore(state).is_empty(), "Prepare surface fixture at %s" % tile)


func _target(id: StringName) -> Target:
	return _game.yard.targets_by_id.get(id)


func _pixel(id: StringName) -> Vector2:
	var target := _target(id)
	if not target:
		return Vector2.INF
	var point := Vector3(target.center.x, _game.ground.height_at(target.center) + 0.55, target.center.y)
	var screen := _game.camera.unproject_position(point)
	return screen if root.get_visible_rect().has_point(screen) else Vector2.INF


func _at(map: StringName, tile: Vector2i, instance: StringName = &"", actors := 1) -> bool:
	var location := _game.actor.location
	return (location.surface.map_id == map and (instance.is_empty() or location.surface.instance_id == instance)
		and location.tile == tile and not _game.walk.is_moving() and _game.world._actors.size() == actors
		and _game.manager.get_child_count() == 1)


func _use(id: StringName, action: StringName, success := true) -> bool:
	var target := _target(id)
	if not target:
		return false
	var count := _results.size()
	_game.actor.interact(target, action)
	return _finish(action, success, count)


func _finish(action: StringName, success := true, count := 0) -> bool:
	for tick in 1200:
		if _results.size() != count:
			break
		_game.manager.stream()
		_tick(1)
		_yield_if_loading()
	return _results.size() == count + 1 and _results.back() == [action, success]


func _prepare_arrival() -> bool:
	var manager := _game.manager
	for frame in 1200:
		manager.stream()
		if manager._arrival and manager._arrival.stream and not manager._arrival.stream.busy():
			return manager._arrival.map.load_error.is_empty()
		_yield_if_loading()
	return false


func _yield_if_loading() -> void:
	var arrival := _game.manager._arrival
	if arrival and (not arrival.stream or arrival.stream.phase == Stream.Phase.REQUESTED):
		OS.delay_usec(125)


func _walk_to(tile: Vector2i) -> bool:
	if not _game.actor.move_to(tile):
		return false
	for tick in 1200:
		if not _game.walk.is_moving():
			return _game.walk.tile == tile
		_tick(1)
	return false


func _tick(count: int) -> void:
	for tick in count:
		_game._physics_process(STEP)


func _sync() -> void:
	for tick in 3:
		await physics_frame
		await process_frame


func _clean() -> void:
	for name in ["travel", "recovery"]:
		var path := _folder.path_join(name)
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(file))
		if DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func _record(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return condition
