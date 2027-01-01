extends Node3D
## Own the active map subtree and its simulation. A failed replacement leaves
## the current world, actor and session untouched.

const MapInstance := preload("res://game/world/map_instance.gd")
const WorldSimulation := preload("res://game/world/world_simulation.gd")
const WorldChanges := preload("res://game/world/world_changes.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const PlayerSession := preload("res://game/world/player_session.gd")
const Hit := preload("res://game/combat/damage_hit.gd")
const Encounter := preload("res://game/combat/melee_encounter.gd")
const Pools := preload("res://game/characters/resource_pools.gd")
const Location := preload("res://game/world/world_location.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const RegionStream := preload("res://game/world/region_stream.gd")
const Passage := preload("res://game/world/passage.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Smithy := preload("res://game/world/village/smithy_gear.gd")
const CHURCH_STEPS := MapInstance.Catalog.CHURCH_STEPS
const RETURN_BY_STAIRS := "Use the stairs to return to Ashwick."

signal map_changed
signal run_replaced(run_id: StringName)
## A safe capture point after the complete travel or replacement callback.
signal expedition_committed


## A worker receives only detached values. It cannot reach the live world,
## even if the player changes floors before publication.
class Checkpoint:
	var data: Dictionary
	var manifest: Array
	var _signature: Array

	func write_snapshot(path: String) -> String:
		return Snapshot.write_new(path, data)

	func verified_arrival() -> Array:
		if _signature.is_empty():
			_signature = MapInstance.asset_signature(manifest)
		return _signature

	func verify_checkpoint(path: String, previous: Array = [], publishing := false) -> String:
		return _verify_saved(path, previous, publishing, data.bag.size(), data.stash.size(),
			verified_arrival() if publishing else [], true)

	# Use the same migrated arrival for restore and backup verification.
	static func _saved_map(saved: Snapshot, metadata_only := false) -> MapInstance:
		var surface := saved.location.surface
		var candidate := MapInstance.new(null, surface.instance_id, surface.map_id, saved.changes, true, metadata_only)
		if candidate.load_error.is_empty() and candidate.definition.encounter and saved.melee.is_empty():
			candidate.load_error = "Missing melee state."
		if candidate.load_error.is_empty() and (saved.relocated or (saved.old_layout \
				and not candidate.can_stand(saved.location.tile))):
			saved.location = candidate.surface.at(candidate.spawn)
			saved.relocated = true
		return candidate

	static func _verify_saved(path: String, previous_arrival: Array, publishing: bool,
			bag_capacity: int, stash_capacity: int, ready: Array, metadata_only: bool) -> String:
		var data := {}
		var error := Snapshot.read(path, data)
		var saved := Snapshot.new()
		if error.is_empty():
			error = saved.decode(data, bag_capacity, MapInstance.MAPS, stash_capacity)
		if not error.is_empty():
			return error
		var candidate := _saved_map(saved, metadata_only)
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
				if ready.is_empty() or ready != candidate.arrival_signature(location):
					# Only manual saves can do a synchronous terrain preflight.
					if metadata_only or not candidate.load_arrival(location.tile, layer).is_empty():
						error = "Nearby terrain is unavailable. Retry or return to game and move back."
			elif not previous_arrival.is_empty() and previous_arrival != candidate.arrival_signature(location):
				error = "The previous checkpoint's arrival area has changed."
		candidate.free()
		return error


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
	var first_run: WorldChanges

	func _init(via: Passage, changes: WorldChanges) -> void:
		stairs = via
		destination = via.link.surface_map if via.ascending else via.link.dungeon_map
		entrance = via.link.return_id if via.ascending else &""
		error = MapInstance.MAPS.validation_error()
		if not error.is_empty():
			return
		if MapInstance.MAPS.floor_entry(destination):
			instance = changes.run_id
			if instance.is_empty():
				if via.placement_id != CHURCH_STEPS:
					error = "No active run for these stairs."
					return
				first_run = WorldChanges.new()
				instance = first_run._ensure_run()
		else:
			instance = Location.fresh_instance_id() if via.ascending else via.instance_id
		var file := MapInstance.MAPS.path_for(destination)
		if file.is_empty() or not ResourceLoader.exists(file) \
				or ResourceLoader.load_threaded_request(file) != OK:
			error = "Cannot request map '%s'." % destination
			return
		path = file

	func prepare(changes: WorldChanges) -> void:
		if first_run:
			changes = first_run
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

	# Check both endpoints again at the moment of handoff. The upstairs
	# marker can be a different entrance from that map's default spawn.
	func matches(origin: MapInstance) -> bool:
		var parent := map if stairs.ascending else origin
		var child := origin if stairs.ascending else map
		var link := stairs.link
		var id: Variant = MapInstance.MAPS.dungeons.find_key(link)
		if id == null:
			return false
		var down := parent.targets_by_id.get(id) as Passage
		return origin.ids_by_target.has(stairs) and child.dungeon_link == link \
			and link.dungeon_map == child.definition.map_id and link.surface_map == parent.definition.map_id \
			and down and down.link == link and parent.entrances.get(link.return_id) == down.tile + down.facing \
			and entrance == (link.return_id if stairs.ascending else child.definition.spawn_id)


var session := PlayerSession.new()
var changes := WorldChanges.new()
var relocated_on_load := false
var blocked_on_load := false
var active_map: MapInstance
var world: WorldSimulation
var patrol: Encounter.Patrol
var _busy := false
var _changing_equipment := false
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
	if error.is_empty():
		error = _starting_loot()
	_busy = false
	return error


## Map replacements, resumed checkpoints and recovery use the saved owners.
func _starting_loot() -> String:
	if active_map.definition.map_id == &"ashwick" and not world.spawn_loot(
			active_map.surface.at(Smithy.TILE), Smithy.CONTENTS):
		return "Cannot place the smithy equipment."
	return ""


## Travel from Maps. A dungeon can only be chosen by its permanent stair link.
func visit_map(id: StringName, entrance: StringName = &"") -> String:
	if _busy or not active_map or not session.actor or not is_inside_tree():
		return "Travel is unavailable. Try again in a moment."
	if active_map.definition.kind == MapDefinition.Kind.RUN_FLOOR and active_map.dungeon_link:
		return RETURN_BY_STAIRS
	var surface: MapFile = MapInstance.MAPS.surface_destinations().get(id)
	var named := surface and not entrance.is_empty() and surface.destinations.has(entrance)
	if not named and not entrance.is_empty() and (not surface or entrance != surface.rows_entrance):
		return "Choose an available entrance."
	# A preview can jump back to either end, even after walking away or restoring.
	if not named and active_map.destination_id() == id and (not surface or surface.rows_entrance.is_empty()):
		return "You are already here."
	if active_map.definition.practice_hit and session.actor.melee.cooldown > 0.0:
		return "Move to stop attacking, then wait for the swing to finish."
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


## Resolve the permanent church entrance without loading or replacing a floor.
func ensure_run(entrance: StringName) -> StringName:
	if _busy or not active_map or not session.actor or not is_inside_tree() \
			or active_map.definition.map_id != &"ashwick" or entrance != CHURCH_STEPS \
			or (_arrival and _arrival.first_run):
		return &""
	return changes._ensure_run()


func _can_change_run(expected: StringName) -> bool:
	return not _busy and is_inside_tree() and not is_queued_for_deletion() and active_map \
		and session.actor and not session.actor.passage and not _arrival \
		and not expected.is_empty() and expected == changes.run_id


## Permanent progress is keyed by catalog ID. A late award from a previous
## run must not become a discovery in the current one.
func unlock_route(expected_run: StringName, route_id: StringName) -> bool:
	if not _can_change_run(expected_run) or changes.has_route(route_id) \
			or not MapInstance.MAPS.defines_route(route_id):
		return false
	if active_map.definition.map_id != &"ashwick" and active_map.surface.instance_id != expected_run:
		return false
	changes._unlock_route(route_id)
	return true


## Close the entire dungeon while its floors are unloaded. Validate the
## entrance and new landing from definitions alone before retiring anything.
func replace_run(expected_run: StringName) -> String:
	if not _can_change_run(expected_run) or active_map.definition.map_id != &"ashwick":
		return "Replacing the current run requires a return to Ashwick between trips."
	_busy = true
	var error := _replacement_error()
	if error.is_empty():
		if changes._replace_run(expected_run, MapInstance.MAPS):
			run_replaced.emit(changes.run_id)
		else:
			error = "Could not start a fresh dungeon run."
	_busy = false
	if error.is_empty() and is_inside_tree():
		expedition_committed.emit()
	return error


func _replacement_error() -> String:
	var catalog := MapInstance.MAPS
	var error := catalog.validation_error()
	if not error.is_empty():
		return error
	if not catalog.routes.has_all(changes.unlocked_routes()):
		return "An earned route is missing from the catalog."
	var link := catalog.dungeons.get(CHURCH_STEPS) as DungeonLink
	if not link or link.run_exit.is_empty() or not link.has_return(active_map.definition, CHURCH_STEPS):
		return "The church descent is unavailable."
	# Empty and removed chests can mask invalid starting stock until their
	# records retire. Check the fresh defaults on each linked run floor.
	for entry: DungeonLink in catalog.dungeons.values():
		if entry.run_exit.is_empty():
			continue
		var layout := catalog.definition_for(entry.dungeon_map)
		if not layout or layout.kind != MapDefinition.Kind.RUN_FLOOR \
				or not DungeonLink.has_landing(layout, entry.run_exit, layout.spawn_id):
			return "The dungeon landing on '%s' is unavailable." % entry.dungeon_map
		for p in layout.placements:
			if p.kind == MapPlacement.Kind.CHEST and not MapInstance._stock_fits(p):
				return "Chest '%s' on '%s' cannot hold its starting contents." % [p.id, layout.map_id]
	return ""


func _replace_map(map_id: StringName, entrance_id: StringName, link_id: StringName = &"") -> String:
	if _busy or not world or not is_inside_tree():
		return "Map replacement requires an active world between simulation ticks."
	if map_id.is_empty():
		return "A destination needs a map ID."
	if active_map.definition.kind == MapDefinition.Kind.RUN_FLOOR and active_map.dungeon_link:
		return RETURN_BY_STAIRS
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
	var sequence := session.combat.snapshot()
	var attack := session.actor.melee
	if patrol:
		sequence.melee = patrol.snapshot(session.actor)
	elif active_map.definition.practice_hit and (attack.target or attack.cooldown > 0.0 or attack.restricted):
		sequence.attack = attack.snapshot()
	return {
		"version": Snapshot.VERSION, "location": location.key().duplicate(),
		"stats": session.stats.snapshot(),
		"combat": sequence,
		"pools": {"player": session.pools.snapshot(), "world": changes.pool_snapshot()},
		"bag": session.items.bag.snapshot(), "stash": session.items.stash.snapshot(),
		"run_id": changes.run_id, "routes": changes.unlocked_routes(), "changes": changes.snapshot(),
		"return_point": active_map.dungeon_link.return_point() if active_map.dungeon_link else [],
	}


func write_snapshot(path: String) -> String:
	var data := snapshot()
	if data.is_empty():
		return "Saving requires a safe standing tile between simulation ticks."
	return Snapshot.write_new(path, data)


func capture_checkpoint() -> Checkpoint:
	var data := snapshot()
	if data.is_empty():
		return null
	var capture := Checkpoint.new()
	capture.data = data
	capture.manifest = active_map.arrival_manifest(session.actor.location, true)
	return capture


func load_snapshot(path: String, check_only := false) -> String:
	if _busy or not is_inside_tree():
		return "Restoring requires an active world between simulation ticks."
	var data := {}
	var error := Snapshot.read(path, data)
	return error if not error.is_empty() else restore(data, check_only)


func verify_checkpoint(path: String, previous_arrival: Array = [], publishing := false) -> String:
	# Commits validate the file and authored state. Checking a recovery
	# candidate instead uses load_snapshot(path, true) to prove actual entry.
	if _busy or not world or not is_inside_tree():
		return "Cannot verify a checkpoint during a world change."
	return Checkpoint._verify_saved(path, previous_arrival, publishing, session.items.bag.capacity,
		session.items.stash.capacity, verified_arrival() if publishing else [], false)


func verified_arrival() -> Array:
	return active_map.arrival_signature(session.actor.location, true)


func restore(data: Dictionary, check_only := false) -> String:
	if _busy or _changing_equipment or not is_inside_tree():
		return "Restoring requires an active world between simulation ticks."
	_busy = true
	var saved := Snapshot.new()
	var error := saved.decode(data, session.items.bag.capacity, MapInstance.MAPS, session.items.stash.capacity)
	if error.is_empty():
		var candidate := Checkpoint._saved_map(saved)
		error = _install(candidate, &"", saved, check_only)
		if check_only or not error.is_empty():
			candidate.free()
	_busy = false
	return error


func _install(candidate: MapInstance, entrance_id: StringName, saved: Snapshot = null,
		check_only := false, trip: Arrival = null) -> String:
	if not candidate.load_error.is_empty():
		return candidate.load_error
	var journal := saved.changes if saved else changes
	if trip and trip.first_run:
		if not changes.run_id.is_empty():
			return "Another dungeon run is already active."
		journal = trip.first_run
	if not candidate.can_track_changes(journal):
		return "The floor belongs to a different dungeon run."
	var via := trip.stairs if trip else null
	if via and not trip.matches(active_map):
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
	# The graveyard was open ground in older saves. Allow the same overlap
	# a player can create with debug collision off, only at the saved cell.
	var opponent := candidate.practice_target
	var overlap := saved and opponent and layer == opponent.layer and arrival.tile == opponent.tile
	var player := next.add_actor_at(arrival, overlap)
	if not player:
		return "%s: cannot enter at '%s'." % [candidate.definition.map_id, entrance_id]
	var encounter := candidate.definition.encounter
	var pending: Encounter.Patrol
	if candidate.definition.practice_hit:
		player.melee.hit = candidate.definition.practice_hit
		player.melee.period = 1.0 / 1.2
		player.melee.commit = _strike
		if not saved and candidate.practice_target and candidate.definition.practice_area.has_point(arrival.tile):
			player.walk.direction = (candidate.practice_target.tile - arrival.tile).sign()
		if saved and not saved.attack.is_empty() and not player.melee.restore(saved.attack, saved.pools):
			next.shutdown()
			return "Cannot restore the practice attack."
	if encounter:
		player.pools = saved.pools if saved else session.pools
		pending = encounter.bind(next, player, candidate.pools_for(encounter.id),
			candidate.definition.npcs.get(encounter.id), _strike, saved.melee if saved else {})
		if not pending:
			next.shutdown()
			return "Cannot restore the melee encounter."
	if check_only:
		next.shutdown()
		return ""
	if not trip:
		_cancel_arrival()
		candidate.track_changes(journal)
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
	if trip and trip.first_run:
		candidate.track_changes(null)
		changes._commit_first_run(trip.first_run)
		candidate.track_changes(changes)
	if not candidate.get_parent():
		candidate.name = "Map"
		add_child(candidate)
	if saved:
		changes = saved.changes
		session.combat = saved.combat
		relocated_on_load = saved.relocated
		blocked_on_load = saved.relocated and saved.old_layout
	active_map = candidate
	world = next
	patrol = pending
	if patrol and not saved:
		session.combat.rng.seed = encounter.seed
	if active_map.streamed:
		_stream = RegionStream.new(active_map, world)
		active_map.streamer = _stream
	session.attach(player, saved.pools if saved else null)
	player.request_travel = _request_travel
	if saved:
		# Refresh map bindings with both inventories in place before notifying the UI.
		session.items.bag._restore_validated_pair(saved.bag, session.items.stash, saved.stash, map_changed.emit)
	else:
		map_changed.emit()
	return ""


## Capture the source instance ID at selection, before a menu or drag can go stale.
func equip(index: int, slot: StringName, expected_id: StringName) -> String:
	if index < 0:
		return tr("Choose an item in Bag.")
	return _exchange_equipment(index, slot, expected_id)


func unequip(slot: StringName, expected_id: StringName) -> String:
	return _exchange_equipment(PlayerSession.Inventory.AUTO, slot, expected_id)


func _exchange_equipment(index: int, slot: StringName, expected_id: StringName) -> String:
	if _busy or _changing_equipment or not is_inside_tree() or get_tree().paused or not session.actor:
		return "Cannot change equipment now."
	# Keep snapshots available to listeners, but refuse nested exchanges.
	_changing_equipment = true
	var error := session._exchange_equipment(index, slot, expected_id)
	_changing_equipment = false
	return error


## Single and area hits use the same validation, roll order and HP commit.
func resolve_hit(source: Pools, target: Pools, hit: Hit, contact: Hit.Contact = null) -> Hit.Result:
	var results := resolve_hits(source, hit, {target: contact if contact else Hit.Contact.new()})
	return null if results.is_empty() else results[0]


## Each live victim occurs once. Validate every contact before rolling and
## calculate the whole action before notifying the first HP listener.
func resolve_hits(source: Pools, hit: Hit, contacts: Dictionary) -> Array[Hit.Result]:
	if _busy:
		return []
	_busy = true
	var results := _commit_hits(source, hit, contacts)
	_busy = false
	return results


func _strike(target: Pools, hit: Hit, contact: Hit.Contact) -> Hit.Result:
	if not _busy:
		return null
	var results := _commit_hits(session.pools, hit, {target: contact})
	return null if results.is_empty() else results[0]


func _commit_hits(source: Pools, hit: Hit, contacts: Dictionary) -> Array[Hit.Result]:
	if not world or not is_inside_tree() or get_tree().paused or not hit or contacts.is_empty() \
			or not session.actor or not world.has_actor(session.actor) or session.actor.pools != session.pools \
			or not _live_owner(source) or not hit.valid_for(source == session.pools) \
			or session.combat.origin >= Hit.Rolls.LAST_ORIGIN:
		return []
	var targets: Array[Pools] = []
	for target in contacts:
		if not target is Pools or not _live_owner(target) or not contacts[target] is Hit.Contact or not contacts[target].valid():
			return []
		targets.append(target)
	targets.sort_custom(func(a: Pools, b: Pools) -> bool: return String(a.owner_id) < String(b.owner_id))

	var rolls := session.combat
	var before := rolls.rng.state
	var results: Array[Hit.Result] = []
	for target in targets:
		var result := hit._resolve(source == session.pools, target.stats, active_map.placements.get(target.owner_id),
			contacts[target], rolls, source.stats)
		if not result:
			# Even an overflow in the last contribution must leave the next roll intact.
			rolls.rng.state = before
			return []
		result.source_id = source.owner_id
		result.target_id = target.owner_id
		result.map_id = active_map.surface.map_id
		result.instance_id = active_map.surface.instance_id
		results.append(result)

	rolls.origin += 1
	for i in results.size():
		var result := results[i]
		var target := targets[i]
		result.origin = rolls.origin
		if result.miss == Hit.Miss.NONE:
			var previous := target.health
			result.removed = target.damage(result.total)
			result.depleted = previous > 0.0 and result.removed == previous
	return results


func _live_owner(owner: Pools) -> bool:
	return owner and owner.health > 0.0 and (owner == session.pools or active_map.owns_pools(owner))


func advance(delta: float) -> void:
	if _busy or not world or get_tree().paused:
		return
	_busy = true
	if patrol:
		patrol.prepare(delta, active_map.definition.encounter)
	world.advance(delta)
	session.items.check_access()
	var crossed := _arrival != null and not get_tree().paused and _finish_travel()
	_busy = false
	if crossed and is_inside_tree():
		expedition_committed.emit()


func _request_travel(stairs: Passage) -> bool:
	return _busy and active_map.ids_by_target.has(stairs)


func _prepare_travel(frame_start: int) -> void:
	var stairs := session.actor.passage if session.actor else null
	if _arrival and _arrival.stairs != stairs:
		_cancel_arrival()
	if not stairs or not active_map.ids_by_target.has(stairs):
		return
	if not _arrival:
		_arrival = Arrival.new(stairs, changes)
		return
	if not _arrival.path.is_empty():
		_arrival.prepare(changes)
	if _arrival.stream and _arrival.stream.busy():
		_arrival.stream.advance_arrival(frame_start)
		_arrival.map.load_error = _arrival.stream.arrival_error


func _finish_travel() -> bool:
	# Only a fixed tick can consume the action. While loading, the controller
	# still owns the original target so any local redirect can replace it.
	var trip := _arrival
	if not session.actor or session.actor.passage != trip.stairs:
		_cancel_arrival()
		return false
	if not trip.path.is_empty() or (trip.stream and trip.map.load_error.is_empty() and trip.stream.busy()):
		return false
	if not session.actor.take_passage(trip.stairs):
		return false
	_arrival = null
	var problem := trip.error
	if problem.is_empty():
		problem = _install(trip.map, trip.entrance, null, false, trip)
	if not problem.is_empty():
		_cancel_arrival(trip)
		push_warning("Travel to '%s' failed: %s" % [trip.destination, problem])
		if session.actor:
			session.actor.resolved.emit(trip.stairs, trip.stairs.action, Interactable.Result.new(false, "Travel unavailable"))
		return false
	return not trip.stairs.link.run_exit.is_empty()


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
	patrol = null
	active_map = null
