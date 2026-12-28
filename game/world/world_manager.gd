extends Node3D
## Own the active map subtree and its simulation. A failed replacement leaves
## the current world, actor and session untouched.

const MapInstance := preload("res://game/world/map_instance.gd")
const WorldSimulation := preload("res://game/world/world_simulation.gd")
const PlayerSession := preload("res://game/world/player_session.gd")
const Location := preload("res://game/world/world_location.gd")

signal map_changed

var session := PlayerSession.new()
var active_map: MapInstance
var world: WorldSimulation
var _busy := false


func start() -> String:
	if _busy or active_map or not is_inside_tree():
		return "Start the world once after it enters the tree."
	_busy = true
	var error := _install($Map, &"")
	_busy = false
	return error


func replace_map(map_id: StringName, entrance_id: StringName = &"") -> String:
	if _busy or not world or not is_inside_tree():
		return "Map replacement requires an active world between simulation ticks."
	if map_id.is_empty():
		return "A destination needs a map ID."
	_busy = true
	var candidate := MapInstance.new(null, Location.fresh_instance_id(), map_id)
	var error := _install(candidate, entrance_id)
	if not error.is_empty():
		candidate.free()
	_busy = false
	return error


func _install(candidate: MapInstance, entrance_id: StringName) -> String:
	if not candidate.load_error.is_empty():
		return candidate.load_error
	if entrance_id.is_empty():
		entrance_id = candidate.definition.spawn_id
	var arrival := candidate.entrance_location(entrance_id)
	if not arrival:
		return "%s: unknown entrance '%s'." % [candidate.definition.map_id, entrance_id]
	var next := WorldSimulation.new(candidate.cells, candidate.doors, candidate.walls,
		candidate.targets, candidate.ground.bounds, candidate.surface)
	if not next.placement_error.is_empty():
		return next.placement_error
	var problem := candidate.startup_error(next.grid)
	if not problem.is_empty():
		return problem
	var player := next.add_actor_at(arrival)
	if not player:
		return "%s: cannot enter at '%s'." % [candidate.definition.map_id, entrance_id]

	# Stage off-tree until both the map and its arrival tile are usable.
	# Signals from teardown or activation must not start a second replacement.
	if active_map:
		world.shutdown()
		remove_child(active_map)
		active_map.queue_free()
		candidate.name = "Map"
		add_child(candidate)
	active_map = candidate
	world = next
	session.attach(player)
	map_changed.emit()
	return ""


func advance(delta: float) -> void:
	if _busy or not world:
		return
	_busy = true
	world.advance(delta)
	session.items.check_access()
	_busy = false


func _exit_tree() -> void:
	_busy = true
	if world:
		world.shutdown()
	world = null
	active_map = null
