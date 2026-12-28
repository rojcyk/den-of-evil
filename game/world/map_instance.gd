extends Node3D
## A loaded map owns its live objects and views. Its authored resources can be shared.

const Definition := preload("res://game/world/map_definition.gd")
const Location := preload("res://game/world/world_location.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Kind := Placement.Kind
const Catalog := preload("res://game/world/map_catalog.gd")
const MAPS: Catalog = preload("res://game/world/maps.tres")
const Ground := preload("res://game/world/ground.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Chest := preload("res://game/world/chest.gd")
const ChestView := preload("res://game/world/chest_view.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")

var definition: Definition
var surface: Location.Surface:
	get: return _surface
var _surface: Location.Surface
var load_error := ""
var ground: Ground
var spawn: Vector2i
var placements: Dictionary[StringName, Placement] = {}
var entrances: Dictionary[StringName, Vector2i] = {}
var targets_by_id: Dictionary[StringName, Interactable] = {}
var ids_by_target: Dictionary[Interactable, StringName] = {}

var cells: Dictionary[Vector2i, StringName] = {}
var walls: Dictionary[Vector2i, Array] = {}
var ground_items: Dictionary[Vector2i, Node3D] = {}
var doors: Dictionary[Vector2i, Door] = {}
var targets: Array[Interactable] = []
# Available for layouts with exactly one authored chest.
var chest: Chest


func _init(source: Definition = null, instance_id := Location.fresh_instance_id(),
		map_id: StringName = &"") -> void:
	if String(instance_id).strip_edges().is_empty():
		load_error = "A map instance needs an ID."
		return
	definition = source
	if not definition:
		load_error = _select_map(map_id)
		if not load_error.is_empty():
			return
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
		return
	_surface = Location.Surface.new(definition.map_id, instance_id, definition.surface_id)
	cells.make_read_only()
	placements.make_read_only()
	entrances.make_read_only()
	if targets.size() == 1:
		chest = targets[0] as Chest
	for target in targets_by_id.values():
		_watch_removal(target)
	ground.name = "Ground"
	ground.grid = ShaderMaterial.new()
	ground.grid.shader = preload("res://game/world/grid.gdshader")
	add_child(ground)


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
	var path := MAPS.path_for(id)
	if path.is_empty():
		return "Unknown map ID '%s'." % id
	if ResourceLoader.exists(path):
		definition = load(path) as Definition
	if not definition or definition.map_id != id:
		return "Expected a map definition with ID '%s' at %s." % [id, path]
	return ""


func _is_ground_scene() -> bool:
	# Check the root before running any constructor. A map scene here would
	# try to load its own terrain recursively.
	if not definition.terrain or not definition.terrain.can_instantiate():
		return false
	var state := definition.terrain.get_state()
	for index in state.get_node_property_count(0):
		if state.get_node_property_name(0, index) == &"script":
			return state.get_node_property_value(0, index) == Ground
	return false


func _build() -> String:
	if not _is_ground_scene():
		return "Select an imported terrain scene using the ground importer."
	var scene := definition.terrain.instantiate()
	ground = scene as Ground
	if not ground:
		if scene:
			scene.free()
		return "Terrain must use the ground importer."
	var samples := Vector2i(Vector2(ground.bounds.size) / Ground.SAMPLE_SPACING) + Vector2i.ONE
	if not ground.bounds.has_area() or ground.heights.size() != samples.x * samples.y \
			or not ground.get_node_or_null("Terrain") is MeshInstance3D:
		return "Terrain is missing its imported mesh, bounds or height data."
	var error := definition.validation_error(ground.bounds)
	if not error.is_empty():
		return error

	# Build the static footprint before cutting doors, regardless of authoring order.
	var items: Dictionary[Vector2i, bool] = {}
	var occupied: Dictionary[Vector2i, StringName] = {}
	for p in definition.placements:
		placements[p.id] = p
		match p.kind:
			Kind.ENTRANCE:
				entrances[p.id] = p.tile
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
	for p in definition.placements:
		if p.kind in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.CHEST]:
			if occupied.has(p.tile):
				return "'%s' and '%s' overlap at %s." % [p.id, occupied[p.tile], p.tile]
			occupied[p.tile] = p.id
			if p.kind != Kind.STONE_DOOR and cells.has(p.tile):
				return "'%s' is blocked at %s." % [p.id, p.tile]
			error = _add_target(p)
			if not error.is_empty():
				return "%s: %s" % [p.id, error]
	# Check both ends of each gate once all authored openings have been cut.
	for tile in doors:
		for approach in doors[tile].approaches:
			var axis := approach - tile
			if axis in walls.get(tile, []) or -axis in walls.get(approach, []):
				return "Door '%s' crosses a house wall at %s." % [occupied[tile], approach]
	spawn = entrances[definition.spawn_id]
	for id in entrances:
		var tile := entrances[id]
		if cells.has(tile) or (occupied.has(tile) and (not doors.has(tile) or doors[tile].claims_floor())):
			return "Entrance '%s' is blocked at %s." % [id, tile]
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


func _add_target(p: Placement) -> String:
	var axis := Placement.DIRECTIONS[p.facing]
	var target: Interactable
	if p.kind == Kind.CHEST:
		var box := Chest.new(p.tile, axis)
		if p.starting_coins < 0 or box.contents.add(&"coins", p.starting_coins) != p.starting_coins:
			return "The chest cannot hold %d starting_coins." % p.starting_coins
		target = box
		targets.append(box)
	else:
		if p.kind == Kind.EDGE_DOOR:
			if not walls.has(p.tile) or axis not in walls[p.tile]:
				return "Place an edge door on a house perimeter facing out."
			walls[p.tile].erase(axis)
			if walls[p.tile].is_empty():
				walls.erase(p.tile)
		else:
			if cells.get(p.tile) != &"wall":
				return "Place a stone door on a wall."
			cells.erase(p.tile)
		var door := Door.new(p.tile, axis, p.kind == Kind.EDGE_DOOR)
		doors[p.tile] = door
		target = door
	targets_by_id[p.id] = target
	ids_by_target[target] = p.id
	return ""


func startup_error(grid: GridGraph) -> String:
	if not load_error.is_empty():
		return load_error
	var door: Door = grid.doors.get(spawn)
	if not grid.has_floor(spawn) or (door and door.claims_floor()):
		return "%s: move spawn %s to a clear floor tile inside the map." % [definition.map_id, spawn]
	for id in entrances:
		if not grid.has_floor(entrances[id]):
			return "%s: entrance '%s' is blocked." % [definition.map_id, id]
	return ""


func _watch_removal(target: Interactable) -> void:
	target.removed.connect(_forget, CONNECT_ONE_SHOT | CONNECT_APPEND_SOURCE_OBJECT)


func _forget(target: Interactable) -> void:
	if ids_by_target.has(target):
		targets_by_id.erase(ids_by_target[target])
		ids_by_target.erase(target)
	if doors.get(target.tile) == target:
		doors.erase(target.tile)
	else:
		targets.erase(target)
		if target == chest:
			chest = null


func _ready() -> void:
	if not load_error.is_empty():
		return
	for target in targets:
		if not ids_by_target.has(target):
			_watch_removal(target)
		elif target is Chest:
			_place(ChestView.new(target), target.center)
	for tile in doors:
		_place(DoorView.new(doors[tile]), doors[tile].center)
	# Keep one PackedScene per used model only while placing its instances.
	var models: Dictionary[StringName, PackedScene] = {}
	for tile in cells:
		var kind := cells[tile]
		if not models.has(kind):
			models[kind] = load("res://game/world/obstacles/%s.glb" % kind)
		_place(models[kind].instantiate(), Vector2(tile))
	var side: PackedScene = load("res://game/world/obstacles/house_wall.glb") if not walls.is_empty() else null
	for tile in walls:
		for facing: Vector2i in walls[tile]:
			var model := side.instantiate() as Node3D
			model.rotation.y = atan2(facing.x, facing.y)
			_place(model, Vector2(tile) + Vector2(facing) * 0.5)
	var rope: PackedScene
	for p in definition.placements:
		if p.kind == Kind.ROPE:
			if not rope:
				rope = load("res://game/world/obstacles/rope.glb")
			var item := rope.instantiate() as Node3D
			ground_items[p.tile] = item
			_place(item, Vector2(p.tile) + p.offset)


func _place(model: Node3D, center: Vector2) -> void:
	model.position = Vector3(center.x, ground.height_at(center), center.y)
	add_child(model)
