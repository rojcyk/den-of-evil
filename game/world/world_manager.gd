extends Node3D
## Own the active map subtree and its simulation. A failed replacement leaves
## the current world, actor and session untouched.

const MapInstance := preload("res://game/world/map_instance.gd")
const WorldSimulation := preload("res://game/world/world_simulation.gd")
const WorldChanges := preload("res://game/world/world_changes.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const PlayerSession := preload("res://game/world/player_session.gd")
const Location := preload("res://game/world/world_location.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const RegionStream := preload("res://game/world/region_stream.gd")
const Passage := preload("res://game/world/passage.gd")
const Interactable := preload("res://game/world/interactable.gd")

signal map_changed

class Arrival:
	var stairs: Passage
	var destination: StringName
	var entrance: StringName
	var instance: StringName
	var path := ""
	var error := ""
	var map: MapInstance
	var simulation: WorldSimulation
	var stream: RegionStream

	func _init(via: Passage, leaving: bool) -> void:
		stairs = via
		destination = via.link.surface_map if leaving else via.link.dungeon_map
		instance = Location.fresh_instance_id() if leaving else via.instance_id
		entrance = via.link.return_id if leaving else &""
		error = MapInstance.MAPS.validation_error()
		if not error.is_empty():
			return
		var file := MapInstance.MAPS.path_for(destination)
		if file.is_empty() or not ResourceLoader.exists(file) \
				or ResourceLoader.load_threaded_request(file) != OK:
			error = "Cannot request map '%s'." % destination
			return
		path = file

	func prepare(changes: WorldChanges) -> void:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var definition: MapInstance.Definition
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			definition = ResourceLoader.load_threaded_get(path) as MapInstance.Definition
		path = ""
		if not definition or definition.map_id != destination:
			error = "Expected a map definition with ID '%s'." % destination
			return
		map = MapInstance.new(definition, instance, destination, changes, true)
		if not map.load_error.is_empty():
			return
		if entrance.is_empty():
			entrance = map.definition.spawn_id
		var arrival := map.entrance_location(entrance)
		if not arrival or not map.can_stand(arrival.tile):
			map.load_error = "Missing or blocked entrance '%s'." % entrance
			return
		var ids := map.ground.arrival_regions(arrival.tile)
		var capacity := 0
		for id in ids:
			capacity += map.ground.coverage.nav_tiles[id]
		simulation = map.create_simulation(capacity)
		map.track_changes(changes)
		stream = RegionStream.new(map, simulation)
		stream.request_arrival(ids)


var session := PlayerSession.new()
var changes := WorldChanges.new()
var relocated_on_load := false
var blocked_on_load := false
var active_map: MapInstance
var world: WorldSimulation
var _busy := false
var _stream: RegionStream
var _retired: Array[RegionStream] = []
var _retired_definitions: Array[String] = []
var _arrival: Arrival


func start() -> String:
	if _busy or active_map or not is_inside_tree():
		return "Start the world once after it enters the tree."
	if not session.stats:
		return "Invalid starting character statistics."
	_busy = true
	var candidate := get_node_or_null("Map") as MapInstance
	if not candidate:
		candidate = MapInstance.new(null, Location.fresh_instance_id(), &"", changes, true)
	var error := _install(candidate, &"")
	if not error.is_empty() and not candidate.get_parent():
		candidate.free()
	_busy = false
	return error


## Travel from Maps. A dungeon can only be chosen by its permanent stair link.
func visit_map(id: StringName, entrance: StringName = &"") -> String:
	if _busy or not active_map or not session.actor or not is_inside_tree():
		return "Travel is unavailable. Try again in a moment."
	var surface: MapFile = MapInstance.MAPS.surface_destinations().get(id)
	if not entrance.is_empty() and (not surface or entrance != surface.rows_entrance):
		return "Choose an available entrance."
	# A preview can jump back to either end, even after walking away or restoring.
	if active_map.destination_id() == id and (not surface or surface.rows_entrance.is_empty()):
		return "You are already here."
	var problem := active_map.departure_error(session.actor.location, session.items.bag)
	if not problem.is_empty():
		return problem
	var link := MapInstance.MAPS.dungeons.get(id) as MapInstance.Link
	if link and link.listed:
		problem = _replace_map(link.dungeon_map, &"", id)
	elif surface:
		problem = replace_map(id, entrance)
	else:
		return "Choose an available destination."
	if not problem.is_empty():
		push_warning("Travel to '%s' failed: %s" % [id, problem])
		return "Could not load this map. Try again or choose another."
	return ""


func replace_map(map_id: StringName, entrance_id: StringName = &"") -> String:
	return _replace_map(map_id, entrance_id)


func _replace_map(map_id: StringName, entrance_id: StringName, link_id: StringName = &"") -> String:
	if _busy or not world or not is_inside_tree():
		return "Map replacement requires an active world between simulation ticks."
	if map_id.is_empty():
		return "A destination needs a map ID."
	_busy = true
	var instance := Location.fresh_instance_id() if link_id.is_empty() else link_id
	var candidate := MapInstance.new(null, instance, map_id, changes, true)
	var error := candidate.load_error
	if error.is_empty() and not link_id.is_empty() and not candidate.dungeon_link:
		error = "Link '%s' must lead to a dungeon." % link_id
	if error.is_empty():
		error = _install(candidate, entrance_id)
	if not error.is_empty():
		candidate.free()
	_busy = false
	return error


static func _can_stand(grid: GridGraph, tile: Vector2i, layer: int) -> bool:
	var door = grid.doors.get(tile) if layer == 0 else null
	return grid.has_floor(tile, layer) and (not door or not door.claims_floor())


func snapshot() -> Dictionary:
	if _busy or not world or not is_inside_tree() or not session.actor:
		return {}
	# The logical tile is the last committed center, including mid-step.
	var location := session.actor.location
	if not _can_stand(world.grid, location.tile, world.surfaces.layer_for(location)):
		return {}
	return {
		"version": Snapshot.VERSION, "location": location.key().duplicate(),
		"stats": session.stats.snapshot(),
		"bag": session.items.bag.snapshot(), "changes": changes.snapshot(),
		"return_point": active_map.dungeon_link.return_point() if active_map.dungeon_link else [],
	}


func write_snapshot(path: String) -> String:
	var data := snapshot()
	if data.is_empty():
		return "Saving requires a safe standing tile between simulation ticks."
	return Snapshot.write_new(path, data)


func load_snapshot(path: String, check_only := false) -> String:
	if _busy or not is_inside_tree():
		return "Restoring requires an active world between simulation ticks."
	var data := {}
	var error := Snapshot.read(path, data)
	return error if not error.is_empty() else restore(data, check_only)


# Use the same migrated arrival for restore and backup verification.
static func _saved_map(saved: Snapshot) -> MapInstance:
	var surface := saved.location.surface
	var candidate := MapInstance.new(null, surface.instance_id, surface.map_id, saved.changes, true)
	if candidate.load_error.is_empty() and (saved.relocated or (saved.old_layout \
			and not candidate.can_stand(saved.location.tile))):
		saved.location = candidate.surface.at(candidate.spawn)
		saved.relocated = true
	return candidate


func verify_checkpoint(path: String, previous_arrival: Array = [], publishing := false) -> String:
	# Commits validate the file and authored state. Checking a recovery
	# candidate instead uses load_snapshot(path, true) to prove actual entry.
	if _busy or not world or not is_inside_tree():
		return "Cannot verify a checkpoint during a world change."
	var data := {}
	var error := Snapshot.read(path, data)
	var saved := Snapshot.new()
	if error.is_empty():
		error = saved.decode(data, session.items.bag.capacity, MapInstance.MAPS)
	if not error.is_empty():
		return error
	var candidate := _saved_map(saved)
	var location := saved.location
	error = candidate.load_error
	if error.is_empty():
		var layer := candidate.surfaces.layer_for(location)
		if not candidate.can_stand(location.tile, layer):
			error = "The arrival tile is blocked or outside the map."
		elif publishing:
			# Usually the entire visible area has already been proven usable.
			# A slow or failed request near a seam needs a real preflight of
			# that arrival before publication, never of any distant backup.
			var ready := verified_arrival()
			if ready.is_empty() or ready != candidate.arrival_signature(location):
				if not candidate.load_arrival(location.tile, layer).is_empty():
					error = "Nearby terrain is unavailable. Retry or return to game and move back."
		elif not previous_arrival.is_empty() and previous_arrival != candidate.arrival_signature(location):
			error = "The previous checkpoint's arrival area has changed."
	candidate.free()
	return error


func verified_arrival() -> Array:
	return active_map.arrival_signature(session.actor.location, true)


func restore(data: Dictionary, check_only := false) -> String:
	if _busy or not is_inside_tree():
		return "Restoring requires an active world between simulation ticks."
	_busy = true
	var saved := Snapshot.new()
	var error := saved.decode(data, session.items.bag.capacity, MapInstance.MAPS)
	if error.is_empty():
		var candidate := _saved_map(saved)
		error = _install(candidate, &"", saved, check_only)
		if check_only or not error.is_empty():
			candidate.free()
	_busy = false
	return error


func _install(candidate: MapInstance, entrance_id: StringName, saved: Snapshot = null,
		check_only := false, trip: Arrival = null) -> String:
	if not candidate.load_error.is_empty():
		return candidate.load_error
	var via := trip.stairs if trip else null
	if via and ((active_map.dungeon_link and candidate.dungeon_link) \
			or (not active_map.dungeon_link and candidate.dungeon_link != via.link)):
		return "The passage does not match the destination."
	if entrance_id.is_empty():
		entrance_id = candidate.definition.spawn_id
	var arrival := saved.location if saved else candidate.entrance_location(entrance_id)
	if not arrival:
		return "%s: unknown entrance '%s'." % [candidate.definition.map_id, entrance_id]
	var layer := candidate.surfaces.layer_for(arrival)
	if layer < 0:
		return "The saved location belongs to an unavailable surface."
	var next: WorldSimulation
	if trip:
		next = trip.simulation
		for id in candidate.ground.arrival_regions(arrival.tile):
			if not next.grid.is_region_loaded(id) or not candidate.ground.ready_for(candidate.ground.entries[id]):
				return "Arrival region '%s' is incomplete." % id
	else:
		var error := candidate.load_arrival(arrival.tile, layer)
		if not error.is_empty():
			return error
		next = candidate.create_simulation()
	if not next.placement_error.is_empty():
		return next.placement_error
	var problem := candidate.startup_error(next.grid)
	if not problem.is_empty():
		return problem
	if not _can_stand(next.grid, arrival.tile, layer):
		return "The arrival tile is blocked or outside the map."
	var player := next.add_actor_at(arrival)
	if not player:
		return "%s: cannot enter at '%s'." % [candidate.definition.map_id, entrance_id]
	if check_only:
		next.shutdown()
		return ""
	if not trip:
		_cancel_arrival()
		candidate.track_changes(saved.changes if saved else changes)
	if via:
		# The destination is ready. Report the committed action before the
		# departing controller disconnects from the persistent session.
		session.actor.resolved.emit(via, via.action, Interactable.Result.new(true))
	# Stage off-tree until both the map and its arrival tile are usable.
	# Signals from teardown or activation must not start a second replacement.
	if active_map:
		_retire_stream()
		active_map.track_changes(null)
		world.shutdown()
		if active_map:
			var departing := active_map
			remove_child(departing)
			departing.queue_free()
	elif not via and not candidate.get_parent() and has_node("Map"):
		# A resumed checkpoint takes precedence over an embedded start map.
		var initial := $Map
		remove_child(initial)
		initial.queue_free()
	# Any of the departure signals above may have torn down this manager.
	if not is_inside_tree() or (via and not active_map):
		candidate.track_changes(null)
		next.shutdown()
		return "World closed during map replacement."
	if not candidate.get_parent():
		candidate.name = "Map"
		add_child(candidate)
	if saved:
		changes = saved.changes
		relocated_on_load = saved.relocated
		blocked_on_load = saved.relocated and saved.old_layout
	active_map = candidate
	world = next
	if active_map.streamed:
		_stream = RegionStream.new(active_map, world)
		active_map.streamer = _stream
	session.attach(player, saved.stats if saved else null)
	player.request_travel = _request_travel
	if saved:
		# The bag was validated and copied before teardown. Refresh map bindings
		# with the new contents in place before notifying inventory observers.
		session.items.bag.restore(saved.bag, map_changed.emit)
	else:
		map_changed.emit()
	return ""


func advance(delta: float) -> void:
	if _busy or not world:
		return
	_busy = true
	world.advance(delta)
	session.items.check_access()
	if _arrival and not get_tree().paused:
		_finish_travel()
	_busy = false


func _request_travel(stairs: Passage) -> bool:
	return _busy and active_map.ids_by_target.has(stairs)


func _prepare_travel(frame_start: int) -> void:
	var stairs := session.actor.passage if session.actor else null
	if _arrival and _arrival.stairs != stairs:
		_cancel_arrival()
	if not stairs or not active_map.ids_by_target.has(stairs):
		return
	if not _arrival:
		_arrival = Arrival.new(stairs, active_map.dungeon_link != null)
		return
	if not _arrival.path.is_empty():
		_arrival.prepare(changes)
	if _arrival.stream and _arrival.stream.busy():
		_arrival.stream.advance_arrival(frame_start)
		_arrival.map.load_error = _arrival.stream.arrival_error


func _finish_travel() -> void:
	# Only a fixed tick can consume the action. While loading, the controller
	# still owns the original target so any local redirect can replace it.
	var trip := _arrival
	if not session.actor or session.actor.passage != trip.stairs:
		_cancel_arrival()
		return
	if not trip.path.is_empty() or (trip.stream and trip.map.load_error.is_empty() and trip.stream.busy()):
		return
	if not session.actor.take_passage(trip.stairs):
		return
	_arrival = null
	var problem := trip.error
	if problem.is_empty():
		problem = _install(trip.map, trip.entrance, null, false, trip)
	if not problem.is_empty():
		_cancel_arrival(trip)
		push_warning("Travel to '%s' failed: %s" % [trip.destination, problem])
		if session.actor:
			session.actor.resolved.emit(trip.stairs, trip.stairs.action, Interactable.Result.new(false, "Travel unavailable"))


func _cancel_arrival(trip: Arrival = _arrival) -> void:
	if not trip:
		return
	_arrival = null
	if not trip.path.is_empty():
		_retired_definitions.append(trip.path)
	if trip.stream:
		_retire_stream(trip.stream)
		trip.map.track_changes(null)
		trip.simulation.shutdown()
	if trip.map:
		trip.map.free()


func _drain_definitions(closing := false) -> void:
	for i in range(_retired_definitions.size() - 1, -1, -1):
		var path := _retired_definitions[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not closing:
			continue
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)
		_retired_definitions.remove_at(i)


func stream() -> void:
	if _busy or not world:
		return
	_busy = true
	var frame_start := Time.get_ticks_usec()
	if not _retired_definitions.is_empty():
		_drain_definitions()
	for i in range(_retired.size() - 1, -1, -1):
		if _retired[i].poll():
			_retired.remove_at(i)
	if _stream and session.actor:
		_stream.advance(session.actor.location.tile)
	if _arrival or (session.actor and session.actor.passage):
		_prepare_travel(frame_start)
	_busy = false


func _retire_stream(streamer: RegionStream = _stream) -> void:
	if streamer:
		streamer.retire()
		if not streamer.poll():
			_retired.append(streamer)
	if streamer == _stream:
		_stream = null


func _exit_tree() -> void:
	_busy = true
	_cancel_arrival()
	_retire_stream()
	# Only final shutdown may wait for a read. Replacement and traversal
	# drain obsolete loads asynchronously on subsequent frames.
	_drain_definitions(true)
	for retired in _retired:
		retired.poll(true)
	_retired.clear()
	if world:
		active_map.track_changes(null)
		world.shutdown()
	world = null
	active_map = null
