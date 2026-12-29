extends Node3D
## A loaded map owns its live objects and views. Its authored resources can be shared.

const Definition := preload("res://game/world/map_definition.gd")
const WorldChanges := preload("res://game/world/world_changes.gd")
const Location := preload("res://game/world/world_location.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Kind := Placement.Kind
const Catalog := preload("res://game/world/map_catalog.gd")
const MAPS: Catalog = preload("res://game/world/maps.tres")
const MapGround := preload("res://game/world/map_ground.gd")
const WorldSimulation := preload("res://game/world/world_simulation.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractableView := preload("res://game/world/interactable_view.gd")
const Passage := preload("res://game/world/passage.gd")
const Link := preload("res://game/world/dungeon_link.gd")
const Chest := preload("res://game/world/chest.gd")
const ChestView := preload("res://game/world/chest_view.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const Items := preload("res://game/items/catalog.gd")
const ROPE_MODEL := "res://game/world/obstacles/rope.glb"

# Immutable placement data split by owner. A spanning house still has one
# placement ID, with each wall segment owned by its interior floor tile.
class Prop:
	var path: String
	var center: Vector2
	var axis: Vector2i

	func _init(model: String, point: Vector2, facing := Vector2i.DOWN) -> void:
		path = model
		center = point
		axis = facing


class Content:
	var models: Dictionary[String, bool] = {}
	var prepared: Dictionary[String, PackedScene] = {}
	var props: Array[Prop] = []
	var objects: Array[Placement] = []
	var views: Array[Node3D] = []

	func add(prop: Prop) -> void:
		props.append(prop)
		models[prop.path] = true


var definition: Definition
var surface: Location.Surface:
	get: return _surface
var _surface: Location.Surface
var surfaces: Location.Surfaces
var _scope: Array
var _changes: WorldChanges
var load_error := ""
var ground: MapGround
var spawn: Vector2i
var placements: Dictionary[StringName, Placement] = {}
var entrances: Dictionary[StringName, Vector2i] = {}
var dungeon_link: Link
var targets_by_id: Dictionary[StringName, Interactable] = {}
var ids_by_target: Dictionary[Interactable, StringName] = {}

var cells: Dictionary[Vector2i, StringName] = {}
var walls: Dictionary[Vector2i, Array] = {}
var ground_items: Dictionary[Vector2i, Node3D] = {}
var doors: Dictionary[Vector2i, Door] = {}
var targets: Array[Interactable] = []
# Available for layouts with exactly one authored chest.
var chest: Chest
var streamed := false
var streamer: RefCounted
var content: Dictionary[StringName, Content] = {}
var _world: WorldSimulation
var _occupied: Dictionary[Vector2i, StringName] = {}
var _authored_chests := 0
var _staged := false


func _init(source: Definition = null, instance_id := Location.fresh_instance_id(),
		map_id: StringName = &"", changes: WorldChanges = null, stream := false) -> void:
	if String(instance_id).strip_edges().is_empty():
		load_error = "A map instance needs an ID."
		return
	definition = source
	if not definition:
		load_error = _select_map(map_id)
		if not load_error.is_empty():
			return
		if map_id.is_empty() and definition.kind == Definition.Kind.DUNGEON:
			# Direct startup (--map) has no departing actor to identify the stairs.
			instance_id = definition.preview_instance
	if definition.kind == Definition.Kind.DUNGEON:
		dungeon_link = MAPS.dungeons.get(instance_id)
		if not source and (not dungeon_link or dungeon_link.dungeon_map != definition.map_id \
				or not dungeon_link.has_return(MAPS.definition_for(dungeon_link.surface_map), instance_id)):
			load_error = "Unknown dungeon instance '%s'." % instance_id
			return
	_scope = WorldChanges.scope(definition, instance_id)
	_changes = changes
	streamed = stream
	load_error = _build()
	if not load_error.is_empty():
		load_error = "%s: %s" % [definition.map_id, load_error]
		if ground:
			ground.free()
			ground = null
		placements.clear()
		entrances.clear()
		cells.clear()
		walls.clear()
		doors.clear()
		targets.clear()
		targets_by_id.clear()
		ids_by_target.clear()
		content.clear()
		chest = null
		return
	_surface = Location.Surface.new(definition.map_id, instance_id, definition.surface_id)
	surfaces = Location.Surfaces.new(_surface, ground.coverage.floors)
	cells.make_read_only()
	placements.make_read_only()
	entrances.make_read_only()
	ground.name = "Ground"
	add_child(ground)


func create_simulation(staged_capacity := 0) -> WorldSimulation:
	_staged = staged_capacity > 0
	var world := WorldSimulation.new(cells, doors, walls, targets, ground.bounds, surface, ground.coverage,
		ground.regions.keys() if streamed else [], surfaces, staged_capacity)
	if streamed:
		_world = world
	return world


func entrance_location(id: StringName) -> Location:
	return surface.at(entrances[id]) if entrances.has(id) else null


func _select_map(id: StringName) -> String:
	var error := MAPS.validation_error()
	if not error.is_empty():
		return error
	if id.is_empty():
		id = MAPS.default_id
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--map="):
				id = StringName(arg.trim_prefix("--map="))
	definition = MAPS.definition_for(id)
	if not definition:
		var path := MAPS.path_for(id)
		if path.is_empty():
			return "Unknown map ID '%s'." % id
		return "Expected a map definition with ID '%s' at %s." % [id, path]
	return ""


func _build() -> String:
	ground = MapGround.new()
	var error := ground.build(definition.regions, definition.show_road, streamed)
	if not error.is_empty():
		return error
	error = definition.validation_error(ground.coverage)
	if not error.is_empty():
		return error

	# Build the static footprint before cutting doors, regardless of authoring order.
	var items: Dictionary[Vector2i, bool] = {}
	for id in ground.entries:
		content[id] = Content.new()
		for upper in ground.entries[id].surfaces:
			for tile in upper.supports:
				if cells.has(tile):
					return "Overlapping supports at %s." % tile
				cells[tile] = &"support"
	for p in definition.placements:
		placements[p.id] = p
		match p.kind:
			Kind.ENTRANCE:
				entrances[p.id] = p.tile
			Kind.CHEST:
				_authored_chests += 1
				# Saved slots (including explicit empties) and removal records
				# replace authored stock, even after a stack limit reduction.
				if not (_changes and _changes.lookup(_scope, p.id)) \
						and (p.starting_coins < 0 or p.starting_coins > Chest.SLOTS * Items.COINS.stack_limit):
					return "The chest cannot hold %d starting_coins." % p.starting_coins
			Kind.WALL, Kind.HOUSE:
				if not _structure(Rect2i(p.tile, p.size), p.kind == Kind.HOUSE):
					return "Structure '%s' overlaps another structure or blocker." % p.id
			Kind.PILLAR, Kind.ROCK:
				if cells.has(p.tile) or walls.has(p.tile):
					return "Blocker '%s' overlaps another placement at %s." % [p.id, p.tile]
				cells[p.tile] = &"pillar" if p.kind == Kind.PILLAR else &"rock"
			Kind.ROPE:
				if items.has(p.tile):
					return "Two ground items occupy %s." % p.tile
				items[p.tile] = true
				content[ground.coverage.at(p.tile)].add(Prop.new(ROPE_MODEL, Vector2(p.tile) + p.offset))
	var has_exit := false
	for p in definition.placements:
		if p.kind in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.CHEST, Kind.STAIRS]:
			if _occupied.has(p.tile):
				return "'%s' and '%s' overlap at %s." % [p.id, _occupied[p.tile], p.tile]
			_occupied[p.tile] = p.id
			if p.kind != Kind.STONE_DOOR and cells.has(p.tile):
				return "'%s' is blocked at %s." % [p.id, p.tile]
			if p.kind == Kind.STAIRS:
				var link := _stair_link(p)
				if definition.kind == Definition.Kind.DUNGEON:
					if not link or link.dungeon_map != definition.map_id or has_exit:
						return "A dungeon needs one exit to a known surface entrance."
					has_exit = true
				elif not link or link.surface_map != definition.map_id:
					return "Unknown dungeon link for '%s'." % p.id
				var marker := definition.spawn_id if dungeon_link else link.return_id
				if entrances.get(marker) != p.tile + Placement.DIRECTIONS[p.facing]:
					return "Stairs '%s' need entrance '%s' directly in front." % [p.id, marker]
			var owner := content[ground.coverage.at(p.tile)]
			owner.objects.append(p)
			owner.models[_model_path(p)] = true
			if p.kind == Kind.EDGE_DOOR:
				var axis := Placement.DIRECTIONS[p.facing]
				if not walls.has(p.tile) or axis not in walls[p.tile]:
					return "%s: Place an edge door on a house perimeter facing out." % p.id
				walls[p.tile].erase(axis)
				if walls[p.tile].is_empty():
					walls.erase(p.tile)
			elif p.kind == Kind.STONE_DOOR:
				if cells.get(p.tile) != &"wall":
					return "%s: Place a stone door on a wall." % p.id
				cells.erase(p.tile)
	if dungeon_link and not has_exit:
		return "Missing dungeon exit."
	for id in MAPS.dungeons:
		if MAPS.dungeons[id].surface_map == definition.map_id \
				and (not placements.has(id) or placements[id].kind != Kind.STAIRS):
			return "Missing dungeon stairs '%s'." % id
	# Check both ends of each gate once all authored openings have been cut.
	for tile in _occupied:
		var placement := placements[_occupied[tile]]
		if placement.kind == Kind.CHEST:
			continue
		var facing := Placement.DIRECTIONS[placement.facing]
		if placement.kind == Kind.STAIRS and _occupied.has(tile + facing):
			return "Stairs '%s' require a clear landing." % placement.id
		for axis: Vector2i in [facing, -facing] if placement.kind == Kind.STONE_DOOR else [facing]:
			var approach := tile + axis
			if axis in walls.get(tile, []) or -axis in walls.get(approach, []):
				return "Passage '%s' crosses a house wall at %s." % [placement.id, approach]
	for upper in ground.coverage.floors:
		if not upper:
			continue
		for edge in upper.joins:
			var tile := upper.joins[edge]
			if cells.has(tile) or _occupied.has(tile) or edge - tile in walls.get(tile, []) \
					or tile - edge in walls.get(edge, []):
				return "Surface '%s' has a blocked landing at %s." % [upper.id, tile]
	spawn = entrances[definition.spawn_id]
	for id in entrances:
		var tile := entrances[id]
		if cells.has(tile) or (_occupied.has(tile) and placements[_occupied[tile]].kind != Kind.EDGE_DOOR):
			return "Entrance '%s' is blocked at %s." % [id, tile]
	for tile in cells:
		if cells[tile] == &"support":
			continue  # Its structure is part of the imported surface.
		var path := "res://game/world/obstacles/%s.glb" % cells[tile]
		content[ground.coverage.at(tile)].add(Prop.new(path, Vector2(tile)))
	for tile in walls:
		for facing: Vector2i in walls[tile]:
			var point := Vector2(tile) + Vector2(facing) * 0.5
			content[ground.coverage.at(tile)].add(Prop.new("res://game/world/obstacles/house_wall.glb", point, facing))
	for id in ground.regions:
		error = _populate(id)
		if not error.is_empty():
			return error
	return ""


func _structure(rect: Rect2i, house: bool) -> bool:
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var tile := Vector2i(x, z)
			if not house:
				if cells.has(tile) or walls.has(tile):
					return false
				cells[tile] = &"wall"
				continue
			for axis in Placement.DIRECTIONS:
				if rect.has_point(tile + axis):
					continue
				var sides: Array = walls.get_or_add(tile, [])
				if cells.has(tile) or axis in sides or -axis in walls.get(tile + axis, []):
					return false
				sides.append(axis)
	return true


func _stair_link(p: Placement) -> Link:
	return dungeon_link if definition.kind == Definition.Kind.DUNGEON else MAPS.dungeons.get(p.id)


func _model_path(p: Placement) -> String:
	if p.kind == Kind.STAIRS:
		return _stair_link(p).model_path
	if p.kind == Kind.CHEST:
		return ChestView.MODEL
	return DoorView.HOUSE_MODEL if p.kind == Kind.EDGE_DOOR else DoorView.MODEL


func _populate(id: StringName) -> String:
	for p in content[id].objects:
		var error := _add_target(p)
		if not error.is_empty():
			return "%s: %s" % [p.id, error]
	return ""


func _add_target(p: Placement) -> String:
	var axis := Placement.DIRECTIONS[p.facing]
	var state := _changes.lookup(_scope, p.id) if _changes else null
	if state and state.removed:
		return ""
	var target: Interactable
	if p.kind == Kind.STAIRS:
		var instance: StringName = _scope[1] if dungeon_link else p.id
		target = Passage.new(p.tile, axis, _stair_link(p), instance, dungeon_link != null)
		targets.append(target)
	elif p.kind == Kind.CHEST:
		var box := Chest.new(p.tile, axis)
		if state:
			if not box.contents.restore(state.slots):
				return "Invalid chest contents."
			box.locked = state.locked
		elif p.starting_coins < 0 or box.contents.add(&"coins", p.starting_coins) != p.starting_coins:
			return "The chest cannot hold %d starting_coins." % p.starting_coins
		target = box
		targets.append(box)
		if _authored_chests == 1:
			chest = box
	else:
		var door := Door.new(p.tile, axis, p.kind == Kind.EDGE_DOOR)
		if state:
			door.locked = state.locked
			door.is_open = state.is_open
			door.progress = 1.0 if state.is_open else 0.0
		doors[p.tile] = door
		target = door
	targets_by_id[p.id] = target
	ids_by_target[target] = p.id
	_watch_removal(target)
	target.state_changed.connect(_record, CONNECT_APPEND_SOURCE_OBJECT)
	return ""


func can_stand(tile: Vector2i, layer := 0) -> bool:
	# Check the authored floor and saved changes without rebuilding a graph.
	if layer != 0:
		return ground.coverage.on_layer(tile, layer)
	if not ground.coverage.has_point(tile) or cells.has(tile):
		return false
	if not _occupied.has(tile):
		return true
	var p := placements[_occupied[tile]]
	var state := _changes.lookup(_scope, p.id) if _changes else null
	return p.kind == Kind.EDGE_DOOR or (state != null and (state.removed or state.is_open))


func load_arrival(tile: Vector2i, layer := 0) -> String:
	if not can_stand(tile, layer):
		return "The arrival tile is blocked or outside the map."
	# A player restored beside a seam must see and be able to use both
	# halves before the first command. Prefetch beyond sight remains async.
	for id in ground.arrival_regions(tile):
		if ground.regions.has(id):
			continue
		var error := ground.load_region(id)
		if not error.is_empty():
			return error
		error = _populate(id)
		if not error.is_empty():
			return error
		for path in content[id].models:
			var scene := load(path) as PackedScene if ResourceLoader.exists(path, "PackedScene") else null
			if not scene or not scene.can_instantiate():
				return "Missing model in region '%s'." % id
			content[id].prepared[path] = scene
		if is_node_ready():
			_show_region(id)
	return ""


func arrival_signature(location: Location, require_ready := false) -> Array:
	# Remember only the identity and revision of assets proven usable at
	# this arrival. A later commit can recheck them without reloading them.
	var signature := [location.key()]
	for id in ground.arrival_regions(location.tile):
		var entry := ground.entries[id]
		if require_ready and not ground.ready_for(entry):
			return []
		signature.append([id, entry.bounds])
		for upper in entry.surfaces:
			signature.append([upper.id, upper.bounds, upper.joins.duplicate(), upper.supports.duplicate()])
		var paths := content[id].models.keys()
		paths.append_array(ground.terrain_paths(id))
		for path: String in paths:
			if not ResourceLoader.exists(path, "PackedScene"):
				return []
			signature.append([path, FileAccess.get_modified_time(path)])
	return signature


func startup_error(grid: GridGraph) -> String:
	if not load_error.is_empty():
		return load_error
	var door: Door = grid.doors.get(spawn)
	if not can_stand(spawn) or (grid.is_loaded(spawn) and (not grid.has_floor(spawn) or (door and door.claims_floor()))):
		return "%s: move spawn %s to a clear floor tile inside the map." % [definition.map_id, spawn]
	for id in entrances:
		if grid.is_loaded(entrances[id]) and not grid.has_floor(entrances[id]):
			return "%s: entrance '%s' is blocked." % [definition.map_id, id]
	return ""


func track_changes(changes: WorldChanges) -> void:
	if _changes and _changes.placement_removed.is_connected(_on_removed):
		_changes.placement_removed.disconnect(_on_removed)
	_changes = changes
	if _changes and _world:
		_changes.placement_removed.connect(_on_removed)


func _on_removed(key: Array, id: StringName) -> void:
	# A removal by ID may arrive after the target was staged but before
	# navigation was published. Never let a late load restore it.
	if key == _scope and targets_by_id.has(id):
		_world.remove_target(targets_by_id[id])


func _record(target: Interactable) -> void:
	if _changes and ids_by_target.has(target):
		if _world and _world._retiring_tile(target.tile):
			return
		_changes.record(_scope, ids_by_target[target], target)


func _watch_removal(target: Interactable) -> void:
	target.removed.connect(_forget, CONNECT_ONE_SHOT | CONNECT_APPEND_SOURCE_OBJECT)


func _forget(target: Interactable) -> void:
	var id: StringName = ids_by_target.get(target, &"")
	if _staged and not is_inside_tree():
		# The view only subscribes to removals once it enters the tree.
		var views := content[ground.coverage.at(target.tile)].views
		for view in views:
			if view is InteractableView and view.target == target:
				views.erase(view)
				view.free()
				break
	_drop(target)
	if _changes and not id.is_empty():
		var state := _changes.lookup(_scope, id)
		if not state or not state.removed:
			_changes._remove(_scope, id, placements[id].kind)


func _drop(target: Interactable) -> void:
	if ids_by_target.has(target):
		target.state_changed.disconnect(_record)
		targets_by_id.erase(ids_by_target[target])
		ids_by_target.erase(target)
	if doors.get(target.tile) == target:
		doors.erase(target.tile)
	else:
		if not targets.is_empty() and targets.back() == target:
			targets.pop_back()
		else:
			targets.erase(target)
		if target == chest:
			chest = null


func _ready() -> void:
	if _staged:
		_staged = false  # The arrival stream already built every visible view.
		return
	if not load_error.is_empty():
		return
	for target in targets:
		if not ids_by_target.has(target):
			_watch_removal(target)
	for id in ground.regions:
		_show_region(id)


func _show_region(id: StringName) -> void:
	var section := content[id]
	var models := section.prepared
	for path in section.models:
		if not models.has(path):
			models[path] = load(path) as PackedScene
	for p in section.objects:
		_show_target(id, p, models)
	for prop in section.props:
		_show_prop(id, prop, models)
	models.clear()


func _stage_object(id: StringName, p: Placement, models: Dictionary) -> String:
	var error := _add_target(p)
	if error.is_empty() and targets_by_id.has(p.id):
		_world._stage_target(targets_by_id[p.id])
		_show_target(id, p, models)
	return error


func _show_target(id: StringName, p: Placement, models: Dictionary) -> void:
	var target := targets_by_id.get(p.id) as Interactable
	if not target:
		return
	var model: PackedScene = models[_model_path(p)]
	var view: InteractableView
	if target is Passage:
		view = InteractableView.new(target, model)
	elif target is Chest:
		view = ChestView.new(target, model)
	else:
		view = DoorView.new(target, model)
	_place(id, view, target.center)


func _show_prop(id: StringName, prop: Prop, models: Dictionary) -> void:
	var model := (models[prop.path] as PackedScene).instantiate() as Node3D
	model.rotation.y = atan2(prop.axis.x, prop.axis.y)
	if prop.path == ROPE_MODEL:
		ground_items[Vector2i(prop.center.round())] = model
	_place(id, model, prop.center)


func _place(id: StringName, model: Node3D, center: Vector2) -> void:
	var owner := ground.regions[id]
	model.position = Vector3(center.x, owner.height_at(center), center.y)
	content[id].views.append(model)
	owner.add_child(model)
	ground.apply_paint(model)


func _retire_object(p: Placement) -> void:
	var target := targets_by_id.get(p.id) as Interactable
	if target:
		# This ends a residency, not the placement's lifetime in the save.
		target.removed.disconnect(_forget)
		_drop(target)
		_world._unregister(target)


func _retire_view(id: StringName) -> void:
	var view: Variant = content[id].views.pop_back()
	if is_instance_valid(view) and not view.is_queued_for_deletion():
		var tile := Vector2i(roundi(view.position.x), roundi(view.position.z))
		if ground_items.get(tile) == view:
			ground_items.erase(tile)
		view.queue_free()
