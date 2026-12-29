extends SceneTree
## Opt in with --script res://tests/measure_journeys.gd -- 3
## Use --headless --fixed-fps 60 for a quick lifecycle check, never for FPS claims.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Stream := preload("res://game/world/region_stream.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const WEST := Vector2i(-5, 9)
const EAST := Vector2i(75, 9)
const ROADS := [&"toll_approach", &"toll_road", &"east_road"]
const CHEST_MODEL := "res://game/world/obstacles/chest.glb"

# During the untimed pass only, observe actual load requests, including
# off-tree preflights that free their entire scene before commit returns.
# Decline each request so the usual importer still supplies the resource.
class TerrainProbe extends ResourceFormatLoader:
	var paths := {}
	var requested := {}

	func _recognize_path(path: String, _type: StringName) -> bool:
		return paths.has(path)

	func _load(path: String, _original: String, _threads: bool, _mode: int) -> Variant:
		requested[path] = true
		return ERR_FILE_UNRECOGNIZED

	func begin() -> void:
		requested.clear()
		ResourceLoader.add_resource_format_loader(self, true)

	func finish() -> Array:
		ResourceLoader.remove_resource_format_loader(self)
		return requested.keys()


var _game: Game
var _folder: String
var _probe := TerrainProbe.new()
var _saved := {}
var _lap := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1 or (args.size() == 1 and (not args[0].is_valid_int() or args[0].to_int() < 1)):
		printerr("Expected a positive number of measured round trips.")
		quit(2)
		return
	var count := 3 if args.is_empty() else args[0].to_int()
	_folder = ProjectSettings.globalize_path("user://journeys-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_absolute(_folder) != OK:
		printerr("Cannot create isolated journey profile.")
		quit(1)
		return
	root.gui_disable_input = true
	_report("setup", {"trips": count, "godot": Engine.get_version_info().string,
		"platform": OS.get_name(), "cpu": OS.get_processor_name(), "gpu": RenderingServer.get_video_adapter_name(),
		"display": DisplayServer.get_name(), "refresh_hz": DisplayServer.screen_get_refresh_rate(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"mode": "headless_lifecycle_only" if DisplayServer.get_name() == "headless" else "rendered",
		"vsync": DisplayServer.window_get_vsync_mode(), "size": str(root.size), "max_fps": Engine.max_fps,
		"physics_hz": Engine.physics_ticks_per_second})
	_report("before", _memory())
	var ok := await _journeys(count)
	var released := await _unmount()
	var cleaned := _clean()
	_saved.clear()
	_probe.paths.clear()
	_report("cleanup", _memory())
	if not ok or not released or not cleaned:
		printerr("Journey measurement failed. Scenario=%s, released=%s, cleaned=%s" % [ok, released, cleaned])
		quit(1)
		return
	print("Journey measurement complete.")
	quit(0)


func _journeys(count: int) -> bool:
	_report("startup", {"mount_us": _mount()})
	if _game.phase != Game.Phase.PLAYING or _game.ground.regions.keys() != [&"yard"]:
		return _fail("Expected the default yard start.")
	for id in _game.ground.entries:
		for path in _game.ground.terrain_paths(id):
			_probe.paths[path] = true
	if not await _loot() or not await _walk([WEST.x]) or not _check(WEST):
		return _fail("Could not loot and lock the yard chest, then reach the west endpoint.")
	# Seed a distant backup before the first audited commit.
	if not _commit(WEST, false):
		return false
	for lap in count + 1:
		_lap = lap
		for end in [EAST, WEST]:
			if not await _travel(end) or not _commit(end, lap == 0):
				return false
	# Keep one live world for every measured walk. Only now remount from
	# the latest generation and then from its distant predecessor.
	if not await _unmount():
		return _fail("Original scene retained after shutdown.")
	for end in [WEST, EAST]:
		for sample in count + 1:
			_lap = sample
			if sample == 0:
				_probe.begin()
			var elapsed := _mount()
			var loads := _probe.finish() if sample == 0 else []
			_report("resume", {"tile": str(end), "mount_us": elapsed, "audited": sample == 0, "audit_loads": loads})
			if _game.phase != Game.Phase.PLAYING or _game.manager.snapshot() != _saved[end]:
				return _fail("Resume changed the saved state.")
			if sample == 0 and not _matches_loads(loads, end):
				return _fail("Resume must request only local terrain.")
			await physics_frame
			await process_frame
			if not _check(end):
				return false
			var generation := _game.saves.current_path.get_file()
			if not await _unmount():
				return _fail("Resumed scene retained after shutdown.")
			var released := _memory()
			released["tile"] = str(end)
			_report("after_resume_teardown", released)
			if end == WEST and sample == count and DirAccess.remove_absolute(_folder.path_join(generation)) != OK:
				return _fail("Could not expose the previous generation.")
	return true


func _mount() -> int:
	var start := Time.get_ticks_usec()
	_game = Main.instantiate() as Game
	_game.can_quit = false
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	_game.saves.directory = _folder
	root.add_child(_game)
	current_scene = _game
	return Time.get_ticks_usec() - start


func _unmount() -> bool:
	if not _game:
		return true
	var old_scene: WeakRef = weakref(_game)
	var old_world: WeakRef = weakref(_game.world) if _game.world else null
	current_scene = null
	_game.queue_free()
	_game = null
	paused = false
	await process_frame
	await process_frame
	for path in _probe.paths:
		if ResourceLoader.has_cached(path):
			return _fail("Terrain resource retained after shutdown.")
	return not old_scene.get_ref() and (not old_world or not old_world.get_ref())


func _loot() -> bool:
	await physics_frame
	var chest := _game.yard.chest
	if not YardFixture.open_yard_chest(_game) or _game.items.take_all() != 101:
		return false
	return YardFixture.resolve(_game, chest, &"Close") and YardFixture.resolve(_game, chest, &"Lock")


func _travel(end: Vector2i) -> bool:
	var departing: Array[WeakRef] = []
	for piece in _game.ground.regions.values():
		departing.append(weakref(piece))
	for piece in _game.ground.raised.values():
		departing.append(weakref(piece))
	if _game.yard.chest:
		departing.append(weakref(_game.yard.chest))
	var route := [12, 30, 45, 52, EAST.x] if end == EAST else [52, 45, 30, 12, WEST.x]
	if not await _walk(route):
		return false
	for ref in departing:
		if ref.get_ref():
			return _fail("A departed region or chest is still alive.")
	if not _check(end):
		return false
	_report("arrival", _memory())
	return true


func _walk(route: Array) -> bool:
	var frames := PackedInt64Array()
	var worst := 0
	var where := ""
	var rendered := DisplayServer.get_name() != "headless"
	var peaks := []
	# Godot publishes maxima about once a second. Skip the first two
	# seconds so the sampled windows exclude startup and checkpoint work.
	var next_sample := 2100000
	await process_frame
	var pointer_inside := root.get_visible_rect().has_point(root.get_mouse_position())
	var first_tick := Engine.get_physics_frames()
	var start := Time.get_ticks_usec()
	var last := start
	for x in route:
		var goal := Vector2i(x, 9)
		if not _game.actor.move_to(goal):
			return _fail("Route rejected to %s." % goal)
		var settled := 0
		while settled < 2:
			var tile := _game.walk.tile
			var phase: int = _game.yard.streamer.phase
			await process_frame
			var now := Time.get_ticks_usec()
			var interval := now - last
			frames.append(interval)
			if interval > worst:
				worst = interval
				var phases := Stream.Phase.keys()
				where = "%s %s -> %s %s" % [tile, phases[phase], _game.walk.tile, phases[_game.yard.streamer.phase]]
			if rendered and now - start >= next_sample:
				peaks.append({"elapsed_us": now - start,
					"process_us": roundi(Performance.get_monitor(Performance.TIME_PROCESS) * 1000000.0),
					"physics_us": roundi(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000000.0)})
				next_sample = now - start + 1000000
			last = now
			if now - start > 90000000 or _game.phase != Game.Phase.PLAYING:
				return _fail("Walk timed out or interrupted at %s." % tile)
			settled = settled + 1 if not _game.walk.is_moving() and not _game.yard.streamer.busy() else 0
		if _game.walk.tile != goal:
			return _fail("Stopped short of %s." % goal)
	if route.size() > 1:
		var ticks := Engine.get_physics_frames() - first_tick
		var pointer_end := root.get_visible_rect().has_point(root.get_mouse_position())
		var stats := _intervals(frames)
		# Godot consumes --fixed-fps before exposing command line arguments.
		# Suppress monitor samples when simulation has outrun wall time.
		if rendered and ticks <= ceili((last - start) * Engine.physics_ticks_per_second / 1000000.0) + 1:
			stats["sampled_monitor_peaks"] = peaks
		stats.merge({"duration_us": last - start, "worst_at": where, "physics_ticks": ticks,
			"pointer_inside_start": pointer_inside, "pointer_inside_end": pointer_end})
		_report("walk", stats)
	await physics_frame
	await process_frame
	return true


static func _intervals(frames: PackedInt64Array) -> Dictionary:
	var n := frames.size()
	var stats := {"frames": n}
	for hz in [60, 120]:
		var missed := 0
		var consecutive := 0
		var longest := 0
		for us in frames:
			if us * hz > 1000000:
				missed += 1
				consecutive += 1
				longest = maxi(longest, consecutive)
			else:
				consecutive = 0
		stats["missed_%d" % hz] = missed
		stats["streak_%d" % hz] = longest
	frames.sort()
	stats.merge({"min_us": frames[0], "median_us": frames[ceili(n * 0.5) - 1],
		"p95_us": frames[ceili(n * 0.95) - 1], "p99_us": frames[ceili(n * 0.99) - 1],
		"max_us": frames[-1]})
	return stats


func _commit(end: Vector2i, audit: bool) -> bool:
	_saved[end] = _game.manager.snapshot()
	if audit:
		_probe.begin()
	var start := Time.get_ticks_usec()
	var problem := _game.saves.commit(_game.manager)
	var elapsed := Time.get_ticks_usec() - start
	var loads := _probe.finish() if audit else []
	if not problem.is_empty() or not loads.is_empty():
		return _fail("Checkpoint failed or loaded terrain. %s %s" % [problem, loads])
	var file := FileAccess.open(_game.saves.current_path, FileAccess.READ)
	if not file:
		return _fail("Checkpoint missing.")
	_report("commit", {"commit_us": elapsed, "bytes": file.get_length(), "generation": file.get_path().get_file(),
		"audited": audit, "audit_loads": loads})
	return true


func _check(end: Vector2i) -> bool:
	if _game.walk.tile != end or _game.walk.is_moving() or not _matches(_game.ground.regions.keys(), end):
		return _fail("Unexpected residency or position at %s." % end)
	for id in _game.ground.entries:
		var entry := _game.ground.entries[id]
		if _game.ground.regions.has(id):
			if not _game.ground.ready_for(entry) or not _game.world.grid.is_region_loaded(id):
				return _fail("Terrain and navigation disagree for %s." % id)
		elif _game.world.grid.is_region_loaded(id) or _game.ground.terrain_paths(id).any(ResourceLoader.has_cached):
			return _fail("Distant region %s retained." % id)
	var chest := _game.yard.chest
	var bag := _game.items.bag
	if (bag.used() != 3 or bag.item_at(0) != &"coins" or bag.quantity_at(0) != 100
			or bag.item_at(1) != YardFixture.HOUSE_KEY or bag.quantity_at(1) != 1
			or bag.item_at(bag.capacity - 1) != YardFixture.CHEST_KEY or bag.quantity_at(bag.capacity - 1) != 1
			or _game.items.container):
		return _fail("Expected the 100 looted coins, both keys in their exact slots and no open container.")
	if end == WEST and (not chest or not chest.locked or chest.is_open or chest.contents.used() != 0):
		return _fail("Chest state changed.")
	if end == EAST and (chest or ResourceLoader.has_cached(CHEST_MODEL)):
		return _fail("Distant chest retained.")
	var pos := Vector3(end.x, _game.ground.height_at(Vector2(end)), end.y)
	var pick := _game._pick(_game.camera.unproject_position(pos))
	return (pick and pick.ground and pick.tile == end and pick.surface == _game.world.surface) \
		or _fail("Terrain pick disagrees with player position.")


func _matches_loads(loads: Array, end: Vector2i) -> bool:
	var expected := {}
	var ids: Array = [&"yard"] if end == WEST else ROADS
	for id: StringName in ids:
		for path in _game.ground.terrain_paths(id):
			expected[path] = true
	return loads.size() == expected.size() and loads.all(func(path: String) -> bool: return expected.has(path))


static func _matches(ids: Array, end: Vector2i) -> bool:
	return ids == [&"yard"] if end == WEST else ids.size() == ROADS.size() and ids.all(ROADS.has)


func _memory() -> Dictionary:
	return {"static_bytes": OS.get_static_memory_usage(), "peak_bytes": OS.get_static_memory_peak_usage(),
		"video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"nodes": get_node_count(), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"targets": _game.yard.targets_by_id.size() if _game else 0,
		"points": _game.world.grid.get_point_count() if _game else 0,
		"regions": _game.ground.regions.keys() if _game else []}


func _report(stage: String, fields: Dictionary) -> void:
	fields.merge({"stage": stage, "lap": _lap})
	if _game and _game.walk:
		fields["tile"] = str(_game.walk.tile)
	print("JOURNEY ", JSON.stringify(fields))


func _clean() -> bool:
	var folder := DirAccess.open(_folder)
	if not folder:
		return false
	for file in folder.get_files():
		if folder.remove(file) != OK:
			return false
	return DirAccess.remove_absolute(_folder) == OK


func _fail(reason: String) -> bool:
	printerr("Lap %d failed. %s" % [_lap, reason])
	return false
