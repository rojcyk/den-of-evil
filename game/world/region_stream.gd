extends RefCounted
## One stream per loaded map. Asset requests run in Godot's loader. Only
## this main-thread pump can attach nodes or publish a navigation border.

const Map := preload("res://game/world/map_instance.gd")
const World := preload("res://game/world/world_simulation.gd")
const PREFETCH := 32
const RETAIN := 36
# At four tiles per second and 60 Hz a 1,024-object section needs more
# than the normal three-tile lead for both its views and its navigation.
const DENSE_OBJECTS := 128
const DENSE_PREFETCH := 38
const DENSE_RETAIN := 40
const OBJECT_BATCH := 16
const TILE_BATCH := 192
# The three-tile lead is 45 frames at 60 Hz. Leave time for the request
# and object batches even when most of a region's work is navigation.
const DENSE_TILES := 32 * TILE_BATCH
const WORK_USEC := 1250
const ARRIVAL_USEC := 4450
const ARRIVAL_MAX_USEC := 9800
# Cap the initial burst and pace subsequent requests by elapsed time. At
# high frame rates native work can otherwise pile up between physics ticks.
const ARRIVAL_MAX_IN_FLIGHT := 20
const ARRIVAL_REQUEST_USEC := 340
const ARRIVAL_MIN_BATCH := 2
const RETRY_MSEC := 2000

enum Phase { IDLE, REQUESTED, CREATING, LINKING, UNLINKING, RELEASING }

var phase := Phase.IDLE
var region: StringName
var _map: Map
var _world: World
var _paths: Array[String] = []
var _pending_paths: Array[String] = []
var _last_advance := 0
var _models: Dictionary[String, PackedScene] = {}
var _load_error := ""
var _retry_at: Dictionary[StringName, int] = {}
var _center := Vector2i.MAX
var _nearby: Array = []
var _cursor := 0
var _surface_count := 0
var _arrival: Array[StringName] = []
var arrival_error := ""


func _init(owner: Map, simulation: World) -> void:
	_map = owner
	_world = simulation


func busy() -> bool:
	return phase != Phase.IDLE


## Between two requests the stream can be idle for a frame. Wait for the
## next visible piece, but let a known loading failure reach the save UI.
func preparing_arrival(tile: Vector2i) -> bool:
	if busy():
		return true
	for id in _map.ground.arrival_regions(tile):
		if not _map.ground.regions.has(id) and not _retry_at.has(id):
			return true
	return false


# Collect unique paths across the entire visible destination. This stream
# is off-tree and never competes with the current world's residency rules.
func request_arrival(ids: Array[StringName]) -> void:
	_arrival = ids
	var paths := {}
	for id in ids:
		_collect(id, paths)
	_pending_paths.assign(paths.keys())
	# Preserve discovery order for scenes and shared dependencies when popping from the back.
	_pending_paths.reverse()
	phase = Phase.REQUESTED


func advance_arrival(frame_start: int) -> void:
	if not busy() or not arrival_error.is_empty():
		return
	# Longer frames allow more work per pump. Keep a smaller budget at high
	# refresh rates. These limits are soft because each piece must finish.
	var elapsed := frame_start - _last_advance if _last_advance else ARRIVAL_MAX_IN_FLIGHT * ARRIVAL_REQUEST_USEC
	_last_advance = frame_start
	var deadline := frame_start + clampi(int(elapsed * 0.6), ARRIVAL_USEC, ARRIVAL_MAX_USEC)
	if Time.get_ticks_usec() >= deadline:
		return
	if phase == Phase.REQUESTED:
		poll()
		if not _load_error.is_empty():
			arrival_error = _load_error
			return
		@warning_ignore("integer_division")
		var batch := clampi(elapsed / ARRIVAL_REQUEST_USEC, ARRIVAL_MIN_BATCH, ARRIVAL_MAX_IN_FLIGHT)
		batch = mini(batch, ARRIVAL_MAX_IN_FLIGHT - _paths.size())
		for i in mini(_pending_paths.size(), batch):
			if Time.get_ticks_usec() >= deadline:
				break
			_request_scene(_pending_paths.pop_back())
		if not _pending_paths.is_empty() or not _paths.is_empty() or not _load_error.is_empty():
			return
	# Do several short pieces per frame, including crossing phase and
	# region boundaries. Never block waiting for a background load.
	while Time.get_ticks_usec() < deadline:
		match phase:
			Phase.REQUESTED:
				region = _arrival.front()
				arrival_error = _attach()
			Phase.CREATING:
				_create(deadline)
			Phase.LINKING:
				if _link(TILE_BATCH / 2):
					_arrival.pop_front()
					if _arrival.is_empty():
						_reset()
						return
					_cursor = 0
					_surface_count = 0
					phase = Phase.REQUESTED
		if not arrival_error.is_empty():
			return


func advance(tile: Vector2i) -> void:
	if tile != _center:
		_center = tile
		_nearby = _map.ground.coverage.intersecting(Rect2i(tile, Vector2i.ONE).grow(DENSE_PREFETCH))
		for id in _retry_at.keys():
			if not _keep(id):
				_retry_at.erase(id)
	if not busy():
		_choose()
		return
	if phase == Phase.REQUESTED:
		if not poll():
			return
		if not _keep(region):
			_reset()
			return
		if not _load_error.is_empty():
			_fail(_load_error)
			_reset()
			return
		var problem := _attach()
		if not problem.is_empty():
			_fail(problem)
			_reset()
		return

	if phase in [Phase.CREATING, Phase.LINKING] and not _keep(region):
		_cancel()
	match phase:
		Phase.CREATING:
			_create()
		Phase.LINKING:
			if _link(TILE_BATCH):
				_reset()
		Phase.UNLINKING:
			if _world._step_stream(TILE_BATCH * 2):
				phase = Phase.RELEASING
		Phase.RELEASING:
			_release()


func _dense(id: StringName) -> bool:
	var section := _map.content[id]
	var scenes := section.objects.size() + section.props.size() + section.drops.size() + _map.ground.entries[id].surfaces.size()
	return scenes > DENSE_OBJECTS or _map.ground.coverage.nav_tiles[id] > DENSE_TILES


func _keep(id: StringName) -> bool:
	return _map.ground.coverage.by_id[id].grow(DENSE_RETAIN if _dense(id) else RETAIN).has_point(_center)


func _choose() -> void:
	# Query the small spatial window only when the player changes tiles.
	var nearest := INF
	var wanted: StringName
	for id: StringName in _nearby:
		if _map.ground.regions.has(id) or _retry_at.get(id, 0) > Time.get_ticks_msec():
			continue
		var rect := _map.ground.coverage.by_id[id]
		if not rect.grow(DENSE_PREFETCH if _dense(id) else PREFETCH).has_point(_center):
			continue
		var distance := _center.distance_squared_to(_center.clamp(rect.position, rect.end - Vector2i.ONE))
		if distance < nearest:
			nearest = distance
			wanted = id
	if not wanted.is_empty():
		_request(wanted)
		return
	for id in _map.ground.regions:
		if not _keep(id) and _world._begin_stream(id, false):
			region = id
			var piece := _map.ground.regions[id]
			piece.hide()
			piece.process_mode = Node.PROCESS_MODE_DISABLED
			_cursor = _map.content[id].objects.size()
			_surface_count = _map.ground.entries[id].surfaces.size()
			phase = Phase.UNLINKING
			return


func _request(id: StringName) -> void:
	region = id
	_retry_at.erase(id)
	var paths := {}
	_collect(id, paths)
	phase = Phase.REQUESTED
	for path: String in paths:
		_request_scene(path)


func _collect(id: StringName, paths: Dictionary) -> void:
	paths.merge(_map.content[id].models)
	for path in _map.ground.terrain_paths(id):
		paths[path] = true


func _request_scene(path: String) -> void:
	if not path.is_empty() and ResourceLoader.exists(path, "PackedScene") \
			and ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
		_paths.append(path)
	else:
		_load_error = "Cannot request asset '%s'." % path


# Godot holds each request until get(). A retired map leaves only path
# strings with the manager, never an old callback, asset or scene node.
func poll(closing := false) -> bool:
	for i in range(_paths.size() - 1, -1, -1):
		var path := _paths[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not closing:
			continue
		_paths.remove_at(i)
		if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_load_error = "Invalid asset '%s'." % path
			continue
		var scene := ResourceLoader.load_threaded_get(path) as PackedScene
		if not scene or not scene.can_instantiate():
			_load_error = "Cannot instantiate '%s'." % path
		elif _map:
			_models[path] = scene
	return _paths.is_empty()


func retire() -> void:
	_map = null
	_world = null
	_pending_paths.clear()
	_models.clear()


func _attach() -> String:
	var path := _map.ground.entries[region].terrain_path
	var problem := _map.ground.attach(region, _models.get(path), true)
	if not problem.is_empty():
		return problem
	if not _world._begin_stream(region, true):
		_map.ground.release(region)
		return "Cannot attach navigation for '%s'." % region
	phase = Phase.CREATING
	return ""


func _link(limit: int) -> bool:
	if not _world._step_stream(limit):
		return false
	var piece := _map.ground.regions[region]
	piece.process_mode = Node.PROCESS_MODE_INHERIT
	piece.show()
	_world._finish_stream()
	return true


func _create(deadline := Time.get_ticks_usec() + WORK_USEC) -> void:
	var section := _map.content[region]
	var surface_start := section.objects.size() + section.props.size()
	# Upper floor heights must be ready before positioning dropped models.
	var drop_start := surface_start + _map.ground.entries[region].surfaces.size()
	var end := drop_start + section.drops.size()
	var stop := mini(end, _cursor + OBJECT_BATCH)
	while _cursor < stop:
		var error := ""
		if _cursor < section.objects.size():
			error = _map._stage_object(region, section.objects[_cursor], _models)
		elif _cursor < surface_start:
			_map._show_prop(region, section.props[_cursor - section.objects.size()], _models)
		elif _cursor < drop_start:
			error = _map.ground.attach_surface(region, _surface_count, _models)
			if error.is_empty():
				_surface_count += 1
		else:
			_map._stage_drop(region, section.drops[_cursor - drop_start], _models)
		if not error.is_empty():
			if not _arrival.is_empty():
				arrival_error = error
				return
			_fail(error)
			_cancel()
			return
		_cursor += 1
		if Time.get_ticks_usec() >= deadline:
			break
	if _cursor == end:
		if _arrival.is_empty():
			_models.clear()
		phase = Phase.LINKING


func _cancel() -> void:
	_models.clear()
	_world._cancel_stream()
	_cursor = mini(_cursor, _map.content[region].objects.size())
	phase = Phase.UNLINKING


func _release() -> void:
	var section := _map.content[region]
	var deadline := Time.get_ticks_usec() + WORK_USEC
	# Release headroom for an immediate reversal while the area drains.
	for i in OBJECT_BATCH * 2:
		if not section.live_drops.is_empty():
			_map._retire_target(section.live_drops.back())
		elif _surface_count > 0:
			_surface_count -= 1
			_map.ground.release_surface(region, _surface_count)
		else:
			if _cursor > 0:
				_cursor -= 1
				_map._retire_object(section.objects[_cursor])
			if not section.views.is_empty():
				_map._retire_view(region)
		if section.live_drops.is_empty() and _surface_count == 0 and _cursor == 0 and section.views.is_empty():
			_map.ground.release(region)
			_world._finish_stream()
			_reset()
			return
		if Time.get_ticks_usec() >= deadline:
			break


func _fail(reason: String) -> void:
	push_warning("%s: %s" % [region, reason])
	_retry_at[region] = Time.get_ticks_msec() + RETRY_MSEC


func _reset() -> void:
	region = &""
	_cursor = 0
	_surface_count = 0
	_models.clear()
	_load_error = ""
	phase = Phase.IDLE
