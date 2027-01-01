extends Node3D
## A loaded map owns its live objects and views. Its authored resources can be shared.

const Definition := preload("res://game/world/map_definition.gd")
const WorldChanges := preload("res://game/world/world_changes.gd")
const Pools := preload("res://game/characters/resource_pools.gd")
const Location := preload("res://game/world/world_location.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Kind := Placement.Kind
const Catalog := preload("res://game/world/map_catalog.gd")
const MAPS: Catalog = preload("res://game/world/maps.tres")
const MapGround := preload("res://game/world/map_ground.gd")
const Ground := preload("res://game/world/ground.gd")
const WorldSimulation := preload("res://game/world/world_simulation.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const Interactable := preload("res://game/world/interactable.gd")
const InteractableView := preload("res://game/world/interactable_view.gd")
const PracticeTarget := preload("res://game/combat/practice_target.gd")
const Passage := preload("res://game/world/passage.gd")
const Waypoint := preload("res://game/world/waypoint.gd")
const Link := preload("res://game/world/dungeon_link.gd")
const Chest := preload("res://game/world/chest.gd")
const Stash := preload("res://game/world/stash.gd")
const ChestView := preload("res://game/world/chest_view.gd")
const LiddedContainer := preload("res://game/world/lidded_container.gd")
const Furniture := preload("res://game/world/furniture.gd")
const ExaminableScenery := preload("res://game/world/examinable_scenery.gd")
const FittingStation := preload("res://game/world/previews/fitting_station.gd")
const LightFixture := preload("res://game/world/light_fixture.gd")
const LightFixtureView := preload("res://game/world/light_fixture_view.gd")
const Door := preload("res://game/world/door.gd")
const LeverGate := preload("res://game/world/lever_gate.gd")
const DoorView := preload("res://game/world/door_view.gd")
const Items := preload("res://game/items/catalog.gd")
const Inventory := preload("res://game/items/inventory.gd")
const GroundItem := preload("res://game/world/ground_item.gd")

# Immutable placement data split by owner. A spanning house still has one
# placement ID, with each wall segment owned by its interior floor tile.
class Prop:
	var path: String
	var center: Vector2
	var axis: Vector2i
	var align_to_ground := false
	var floor_finish := false
	var roof_area: MapGround.RoofArea
	var wall_sides: Vector2i
	var edge_panel: Placement

	func _init(model: String, point: Vector2, facing := Vector2i.DOWN) -> void:
		path = model
		center = point
		axis = facing


# Keep the prepared stair scene with its region, never with a saved target.
# Only the cover is instantiated before the lever is pulled.
class StairCover extends Node3D:
	var stairs: PackedScene


class Content:
	var models: Dictionary[String, int] = {}
	var prepared: Dictionary[String, PackedScene] = {}
	var props: Array[Prop] = []
	var interactive_props: Dictionary[StringName, Prop] = {}
	var objects: Array[Placement] = []
	var views: Array[Node3D] = []
	var drops: Array[GroundItem.Entry] = []
	var live_drops: Array[GroundItem] = []

	func add(prop: Prop) -> void:
		props.append(prop)
		models[prop.path] = 1

	func add_drop(entry: GroundItem.Entry) -> void:
		drops.append(entry)
		var path := entry.model()
		models[path] = models.get(path, 0) + 1

	func remove_drop(entry: GroundItem.Entry) -> void:
		drops.erase(entry)
		var path := entry.model()
		models[path] -= 1
		if not models[path]:
			models.erase(path)


var definition: Definition
var surface: Location.Surface:
	get: return _surface
var _surface: Location.Surface
var surfaces: Location.Surfaces
var _scope: Array
var _changes: WorldChanges
var _pools: Dictionary[StringName, Pools] = {}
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
var ground_items: Dictionary[Vector3i, InteractableView] = {}
var doors: Dictionary[Vector2i, Door] = {}
var targets: Array[Interactable] = []
# Available for layouts with exactly one authored chest.
var chest: Chest
var practice_target: PracticeTarget
var streamed := false
var streamer: RefCounted
var content: Dictionary[StringName, Content] = {}
var _world: WorldSimulation
var _occupied: Dictionary[Vector2i, StringName] = {}
var _authored_chests := 0
var _staged := false


func _init(source: Definition = null, instance_id := Location.fresh_instance_id(),
		map_id: StringName = &"", changes: WorldChanges = null, stream := false, metadata_only := false) -> void:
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
	if definition.kind == Definition.Kind.RUN_FLOOR:
		# Only the registered layout and the world's active run own this floor.
		# In particular, a fresh visit ID from --map or replace_map cannot enter.
		if not changes or changes.run_id != instance_id \
				or (source and MAPS.definition_for(definition.map_id) != source):
			load_error = "Unknown dungeon run for floor '%s'." % definition.map_id
			return
		dungeon_link = MAPS.floor_entry(definition.map_id)
		if dungeon_link and not MAPS.has_floor_return(dungeon_link):
			load_error = "Missing return route from '%s'." % definition.map_id
			return
	elif WorldChanges.is_run_id(instance_id):
		load_error = "A dungeon run cannot own map '%s'." % definition.map_id
		return
	elif definition.kind == Definition.Kind.DUNGEON:
		dungeon_link = MAPS.dungeons.get(instance_id)
		# A catalog map loaded in the background still needs the same return link.
		if (not source or not map_id.is_empty()) and (not dungeon_link or dungeon_link.dungeon_map != definition.map_id \
				or not dungeon_link.has_return(MAPS.definition_for(dungeon_link.surface_map), instance_id)):
			load_error = "Unknown dungeon instance '%s'." % instance_id
			return
	_scope = WorldChanges.scope(definition, instance_id)
	_changes = changes
	streamed = stream
	load_error = _build(metadata_only)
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
	world.ground_spawned.connect(_on_ground_spawned, CONNECT_APPEND_SOURCE_OBJECT)
	if streamed:
		_world = world
	return world


func entrance_location(id: StringName) -> Location:
	return surface.at(entrances[id]) if entrances.has(id) else null


func destination_id() -> StringName:
	return surface.instance_id if dungeon_link else surface.map_id


func departure_error(location: Location, bag: Inventory) -> String:
	# A menu return starts outside the house. Don't strand a dropped key
	# behind its own lock when leaving from the inside.
	if location.surface != surface:
		return ""
	for door in doors.values():
		if not door.is_edge or not door.locked or not door.required_key or bag.has_item(door.required_key.id):
			continue
		for p in definition.placements:
			if p.kind == Kind.HOUSE and p.footprint().has_point(location.tile) and p.footprint().has_point(door.tile):
				return tr("Pick up the {key} before leaving this locked house.").format({
					"key": Interactable.in_sentence(tr(door.required_key.name))})
	return ""


func _select_map(id: StringName) -> String:
	var catalog: Catalog = MAPS
	var error := catalog.validation_error()
	if not error.is_empty():
		return error
	if id.is_empty():
		id = catalog.default_id
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--map="):
				id = StringName(arg.trim_prefix("--map="))
	definition = catalog.definition_for(id)
	if not definition:
		var path := catalog.path_for(id)
		if path.is_empty():
			return "Unknown map ID '%s'." % id
		return "Expected a map definition with ID '%s' at %s." % [id, path]
	return ""


func _build(metadata_only: bool) -> String:
	ground = MapGround.new(metadata_only)
	var error := ground.build(definition.regions, definition.show_road, streamed)
	if not error.is_empty():
		return error
	error = definition.validation_error(ground.coverage)
	if not error.is_empty():
		return error

	# Build the static footprint before cutting doors, regardless of authoring order.
	var items: Dictionary[Vector2i, bool] = {}
	var posted: Dictionary[StringName, bool] = {}
	var roofs: Dictionary[StringName, MapGround.RoofArea] = {}
	for id in ground.entries:
		content[id] = Content.new()
		for upper in ground.entries[id].surfaces:
			for tile in upper.supports:
				if cells.has(tile):
					return "Overlapping supports at %s." % tile
				cells[tile] = &"support"
	# Standalone layouts also need a journal for persistent simulation owners.
	if not _changes and not definition.npcs.is_empty():
		_changes = WorldChanges.new()
	for p in definition.placements:
		placements[p.id] = p
		if not _changes and (p.lever or p.destructible()):
			_changes = WorldChanges.new()
		match p.kind:
			Kind.ROOF:
				roofs[p.id] = MapGround.RoofArea.new(p)
			Kind.ENTRANCE:
				entrances[p.id] = p.tile
			Kind.PRACTICE_TARGET:
				if not definition.npcs.has(p.npc_id) or posted.has(p.npc_id) or not definition.practice_hit \
						or not ResourceLoader.exists(p.model_path, "PackedScene"):
					return "Missing practice target data for '%s'." % p.id
				posted[p.npc_id] = true
				var owner := content[ground.coverage.at(p.tile)]
				owner.objects.append(p)
				owner.models[p.model_path] = 1
			Kind.CHEST:
				_authored_chests += 1
				# Saved slots (including explicit empties) and removal records
				# replace authored stock, even after a stack limit reduction.
				if not (_changes and _changes.lookup(_scope, p.id)) and not _stock_fits(p):
					return "Chest '%s' cannot hold its starting contents." % p.id
			Kind.WALL, Kind.HOUSE, Kind.SCENERY:
				if not _structure(p):
					return "Structure '%s' overlaps another structure or blocker." % p.id
			Kind.PILLAR, Kind.ROCK:
				if cells.has(p.tile) or walls.has(p.tile):
					return "Blocker '%s' overlaps another placement at %s." % [p.id, p.tile]
				cells[p.tile] = &"pillar" if p.kind == Kind.PILLAR else &"rock"
			Kind.GROUND_ITEM:
				if items.has(p.tile):
					return "Two ground items occupy %s." % p.tile
				items[p.tile] = true
				var owner := content[ground.coverage.at(p.tile)]
				owner.objects.append(p)
				owner.models[_model_path(p)] = 1
	var has_exit := false
	var edge_walls: Array[Placement] = []
	for p in definition.placements:
		if p.is_prop():
			error = _add_prop(p, roofs)
			if not error.is_empty():
				return error
			if p.kind == Kind.EDGE_WALL:
				edge_walls.append(p)
		elif p.kind in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.CHEST, Kind.STAIRS] or p.is_furnishing():
			var rect := p.footprint()
			for x in range(rect.position.x, rect.end.x):
				for z in range(rect.position.y, rect.end.y):
					var tile := Vector2i(x, z)
					if _occupied.has(tile):
						return "'%s' and '%s' overlap at %s." % [p.id, _occupied[tile], tile]
					_occupied[tile] = p.id
					if p.kind != Kind.STONE_DOOR and cells.has(tile):
						return "'%s' is blocked at %s." % [p.id, tile]
			if p.kind == Kind.STAIRS:
				var link := _stair_link(p)
				if definition.kind == Definition.Kind.DUNGEON or (link and link == dungeon_link):
					if not link or link.dungeon_map != definition.map_id or has_exit:
						return "A dungeon needs one exit to a known surface entrance."
					has_exit = true
				elif not link or link.surface_map != definition.map_id:
					return "Unknown dungeon link for '%s'." % p.id
				var marker := definition.spawn_id if link == dungeon_link else link.return_id
				if entrances.get(marker) != p.tile + Placement.DIRECTIONS[p.facing]:
					return "Stairs '%s' need entrance '%s' directly in front." % [p.id, marker]
			var owner := content[ground.coverage.at(p.tile)]
			owner.objects.append(p)
			owner.models[_model_path(p)] = 1
			if not p.cover_path.is_empty():
				owner.models[p.cover_path] = 1
			if p.kind == Kind.EDGE_DOOR:
				var axis := Placement.DIRECTIONS[p.facing]
				if axis in walls.get(p.tile, []):
					walls[p.tile].erase(axis)
					if walls[p.tile].is_empty():
						walls.erase(p.tile)
				elif p.model_path.is_empty():
					return "%s: Place an edge door on a house perimeter facing out." % p.id
			elif p.kind == Kind.STONE_DOOR:
				if cells.get(p.tile) != &"wall":
					return "%s: Place a stone door on a wall." % p.id
				cells.erase(p.tile)
	# Only HOUSE needs generated wall pieces. Authored panels already have
	# one model for the entire span. Register their edges before checking gates.
	for tile in walls:
		for facing: Vector2i in walls[tile]:
			var point := Vector2(tile) + Vector2(facing) * 0.5
			content[ground.coverage.at(tile)].add(Prop.new("res://game/world/obstacles/house_wall.glb", point, facing))
	for panel in edge_walls:
		var normal := Placement.DIRECTIONS[panel.facing]
		var step := Vector2i(absi(normal.y), absi(normal.x))
		for i in panel.footprint().get_area():
			if not _add_edge(panel.tile + step * i, normal):
				return "Panel '%s' overlaps another wall edge." % panel.id
	for tile in items:
		if cells.has(tile) or (_occupied.has(tile) and placements[_occupied[tile]].kind != Kind.EDGE_DOOR):
			return "Ground item at %s needs a free tile." % tile
	if dungeon_link and not has_exit:
		return "Missing dungeon exit."
	for id in MAPS.dungeons:
		if MAPS.dungeons[id].surface_map == definition.map_id \
				and (not placements.has(id) or placements[id].kind != Kind.STAIRS):
			return "Missing dungeon stairs '%s'." % id
	# Check both ends of each gate once all authored openings have been cut.
	for tile in _occupied:
		var placement := placements[_occupied[tile]]
		if placement.kind == Kind.CHEST or placement.is_furnishing():
			continue
		var facing := Placement.DIRECTIONS[placement.facing]
		if placement.kind == Kind.STAIRS and _occupied.has(tile + facing):
			return "Stairs '%s' require a clear landing." % placement.id
		var custom_edge := placement.kind == Kind.EDGE_DOOR and not placement.model_path.is_empty()
		var both_sides := placement.kind == Kind.STONE_DOOR or custom_edge
		for axis: Vector2i in [facing, -facing] if both_sides else [facing]:
			var approach := tile + axis
			# The inside position for opening an edge door is one tile back from the leaf.
			if custom_edge and (not ground.coverage.has_point(approach) or cells.has(approach) or _occupied.has(approach)):
				return "Door '%s' needs clear approach tiles on both sides." % placement.id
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
		if cells[tile] in [&"support", &"scenery"]:
			continue  # These tiles already share one imported model.
		var path := "res://game/world/obstacles/%s.glb" % cells[tile]
		content[ground.coverage.at(tile)].add(Prop.new(path, Vector2(tile)))
	if _changes:
		for entry: GroundItem.Entry in _changes.drops_for(_scope):
			var owner := ground.coverage.at(entry.address[1])
			if owner.is_empty():
				return "Ground item outside the map."
			content[owner].add_drop(entry)
	for id in ground.regions:
		error = _populate(id)
		if not error.is_empty():
			return error
	return ""


func _add_prop(p: Placement, roofs: Dictionary[StringName, MapGround.RoofArea]) -> String:
	var prop := Prop.new(p.model_path, p.footprint_center(), Placement.DIRECTIONS[p.facing])
	prop.align_to_ground = p.align_to_ground
	prop.floor_finish = p.floor_finish or p.kind == Kind.WAYPOINT
	if p.kind == Kind.EDGE_WALL:
		prop.center += Vector2(prop.axis) * 0.5
	if p.kind == Kind.ROOF:
		prop.roof_area = roofs[p.id]
	elif not p.roof_id.is_empty():
		prop.roof_area = roofs.get(p.roof_id)
		for x in range(p.tile.x, p.tile.x + p.size.x):
			for z in range(p.tile.y, p.tile.y + p.size.y):
				var tile := Vector2(x, z)
				if not prop.roof_area or not prop.roof_area.has_point(tile):
					return "Wall '%s' needs a roof covering its entire footprint." % p.id
				if p.interior_wall:
					# An edge panel stands between its tile and the facing tile.
					# A solid partition occupies its tile and has two neighbors.
					if not prop.roof_area.has_point(tile + Vector2(prop.axis)) \
							or (p.kind == Kind.SCENERY and not prop.roof_area.has_point(tile - Vector2(prop.axis))):
						return "Partition '%s' needs roof coverage on both sides." % p.id
				elif p.kind == Kind.EDGE_WALL and prop.roof_area.has_point(tile + Vector2(prop.axis)):
					return "Panel '%s' must face outward from the roof perimeter." % p.id
		if p.kind == Kind.EDGE_WALL or p.interior_wall:
			prop.wall_sides = prop.axis
			prop.edge_panel = p
		else:
			# A thick wall occupies the outside row. Corner posts belong to both sides.
			var inner := Rect2(placements[p.roof_id].footprint()).grow(-1.0)
			inner.position -= Vector2.ONE * 0.5
			prop.wall_sides = Vector2i((prop.center - prop.center.clamp(inner.position, inner.end)).sign())
			if prop.wall_sides == Vector2i.ZERO:
				return "Wall '%s' must sit on the roof perimeter." % p.id
	if p.kind in [Kind.SCENERY, Kind.DECORATION]:
		prop.center += p.offset
	var owner := content[ground.coverage.at(p.tile)]
	if p.scenery_definition or p.kind == Kind.WAYPOINT:
		# Count and stage the target and its prop as one streamed object.
		owner.objects.append(p)
		owner.interactive_props[p.id] = prop
		owner.models[prop.path] = 1
	else:
		owner.add(prop)
	return ""


func _add_edge(tile: Vector2i, axis: Vector2i) -> bool:
	var sides: Array = walls.get_or_add(tile, [])
	if axis in sides or -axis in walls.get(tile + axis, []):
		return false
	sides.append(axis)
	return true


func _structure(placement: Placement) -> bool:
	var rect := placement.footprint()
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var tile := Vector2i(x, z)
			if placement.kind != Kind.HOUSE:
				if cells.has(tile) or walls.has(tile):
					return false
				cells[tile] = &"wall" if placement.kind == Kind.WALL else &"scenery"
				continue
			for axis in Placement.DIRECTIONS:
				if rect.has_point(tile + axis):
					continue
				if cells.has(tile) or not _add_edge(tile, axis):
					return false
	return true


func _stair_link(p: Placement) -> Link:
	if definition.kind == Definition.Kind.DUNGEON or (dungeon_link and p.id == dungeon_link.run_exit):
		return dungeon_link
	return MAPS.dungeons.get(p.id)


func _model_path(p: Placement) -> String:
	if p.kind == Kind.PRACTICE_TARGET or p.is_furnishing() or (p.kind in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.STAIRS] \
			and not p.model_path.is_empty()):
		return p.model_path
	if p.kind == Kind.GROUND_ITEM:
		return Items.items[p.item_id].ground_model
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
	for entry in content[id].drops:
		_add_drop(id, entry)
	return ""


static func _stock_fits(p: Placement) -> bool:
	# Preflight covers distant regions too. Only mixed stock needs the
	# inventory's full stacking rules before the chest becomes resident.
	if p.starting_items.is_empty():
		# Reading through the preload constant would fold in the old limit.
		var coins := Items.COINS
		return p.starting_coins >= 0 and p.starting_coins <= Chest.SLOTS * coins.stack_limit
	return _fill_chest(Inventory.new(Chest.SLOTS), p)


static func _fill_chest(contents: Inventory, p: Placement) -> bool:
	if p.starting_coins < 0 or contents.add(&"coins", p.starting_coins) != p.starting_coins:
		return false
	for item in p.starting_items:
		if contents.add(item, 1) != 1:
			return false
	return true


func _add_target(p: Placement) -> String:
	var axis := Placement.DIRECTIONS[p.facing]
	var state := _changes.lookup(_scope, p.id) if _changes else null
	if state and state.removed:
		return ""
	var target: Interactable
	if p.kind == Kind.PRACTICE_TARGET:
		var owner := pools_for(p.npc_id)
		if not owner:
			return "Cannot bind practice target '%s'." % p.id
		practice_target = PracticeTarget.new(p.id, p.tile, axis, owner)
		target = practice_target
		targets.append(target)
	elif p.kind == Kind.GROUND_ITEM:
		var data := GroundItem.Entry.new(definition.surface_id, p.tile, [[p.item_id, 1]])
		target = GroundItem.new(data, 0, p.offset)
		targets.append(target)
	elif p.kind == Kind.STAIRS:
		var link := _stair_link(p)
		var instance: StringName = _scope[1] if dungeon_link else p.id
		var stairs := Passage.new(p.tile, axis, link, instance, link == dungeon_link,
			MAPS.floor_entry(link.surface_map) != null)
		stairs.concealed = p.lever != null and state == null
		target = stairs
		targets.append(target)
	elif p.kind == Kind.WAYPOINT:
		target = Waypoint.new(p)
		targets.append(target)
	elif p.scenery_definition:
		target = ExaminableScenery.new(p, walls, state != null and p.key_discovery != null
			and state.discovery_id == p.key_discovery.id)
		targets.append(target)
	elif p.is_furnishing():
		if p.kind in Placement.LIGHT_KINDS:
			var fixture := LightFixture.new(p, walls, state.lit if state else p.starts_lit)
			if p.lever:
				fixture.discovered = state != null and state.discovery_id == p.lever.id
				fixture.operated = _changes.lookup(_scope, p.lever.gate_id) != null
				fixture.request_pull = _pull_lever
			target = fixture
		elif p.kind == Kind.FITTING_STATION:
			target = FittingStation.new(p, walls)
		elif p.kind in [Kind.STASH, Kind.STASH_PREVIEW]:
			var stash := Stash.new(p, walls)
			if state and (not stash.preview or not stash.contents.restore(state.slots)):
				return "Invalid display chest contents."
			target = stash
		else:
			target = Furniture.new(p, walls)
		targets.append(target)
	elif p.kind == Kind.CHEST:
		var box := Chest.new(p.tile, axis, Items.items.get(p.required_key),
			state.locked if state else p.starts_locked, p)
		if state:
			if not box.contents.restore(state.slots):
				return "Invalid chest contents."
		elif not _fill_chest(box.contents, p):
			return "The chest cannot hold its starting contents."
		elif definition.kind == Definition.Kind.RUN_FLOOR:
			box.record_first_open = true
		target = box
		targets.append(box)
		if _authored_chests == 1:
			chest = box
	elif p.lever:
		target = LeverGate.new(p, state != null and state.is_open)
		doors[p.tile] = target
	else:
		var door := Door.new(p.tile, axis, p.kind == Kind.EDGE_DOOR, Items.items.get(p.required_key),
			state.locked if state else p.starts_locked)
		if state:
			door.is_open = state.is_open
			door.progress = 1.0 if state.is_open else 0.0
		doors[p.tile] = door
		target = door
	target.placement_id = p.id
	if definition.encounter and p.destructible():
		target.damage_owner = pools_for(p.id)
	targets_by_id[p.id] = target
	ids_by_target[target] = p.id
	_watch_removal(target)
	target.state_changed.connect(_record, CONNECT_APPEND_SOURCE_OBJECT)
	return ""


func _pull_lever(hearth: LightFixture) -> Interactable.Result:
	var link := hearth.lever
	if not _changes or not link or targets_by_id.get(link.hearth_id) != hearth \
			or not hearth.allows(LightFixture.PULL) or (_world and _world._retiring_tile(hearth.tile)):
		return Interactable.Result.new(false, tr("Action unavailable"))
	var gate := targets_by_id.get(link.gate_id) as Interactable
	if gate is LeverGate and gate.occupied.is_valid() and gate.occupied.call(gate.tile):
		return Interactable.Result.new(false, tr("Doorway occupied"))
	if not _changes._release_gate(_scope, placements[link.gate_id]):
		return Interactable.Result.new(false, tr("Action unavailable"))
	# All persistent and live decisions precede the first topology or menu signal.
	hearth.operated = true
	if gate is LeverGate:
		gate._release()
	elif gate is Passage:
		gate._reveal()
	hearth.actions_changed.emit()
	return Interactable.Result.new(true, tr(link.pulled))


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


## Copy the live arrival's geometry and paths without touching the filesystem.
func arrival_manifest(location: Location, require_ready := false) -> Array:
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
		paths.sort()
		signature.append_array(paths)
	return signature


static func asset_signature(manifest: Array) -> Array:
	# Check the revision of each asset without loading terrain or models.
	var signature := []
	for item in manifest:
		if item is String:
			if not ResourceLoader.exists(item, "PackedScene"):
				return []
			signature.append([item, FileAccess.get_modified_time(item)])
		else:
			signature.append(item)
	return signature


func arrival_signature(location: Location, require_ready := false) -> Array:
	return asset_signature(arrival_manifest(location, require_ready))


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


func can_track_changes(changes: WorldChanges) -> bool:
	# Only a staged first descent can exchange its private journal for the
	# live one. A retired floor must stay detached even after a later visit.
	return definition.kind != Definition.Kind.RUN_FLOOR \
		or (changes and (changes == _changes or (_staged and not _changes)) and changes.run_id == surface.instance_id)


func track_changes(changes: WorldChanges) -> void:
	if changes and not can_track_changes(changes):
		return
	if _changes and _changes.placement_removed.is_connected(_on_removed):
		_changes.placement_removed.disconnect(_on_removed)
	if changes != _changes:
		for id in _pools.keys():
			_release_pools(id)
	_changes = changes
	if _changes and _world:
		_changes.placement_removed.connect(_on_removed)


## A region can lose its view without losing the simulation owner. A new
## map instance, on the other hand, must reconstruct it from the journal.
func pools_for(id: StringName) -> Pools:
	if not _changes or not load_error.is_empty() or not _changes._accepts_write(_scope):
		return null
	var state := _changes.lookup(_scope, id)
	if state and state.removed:
		_release_pools(id)
		return null
	if _pools.has(id):
		return _pools[id]
	var owner := _changes._load_pools(_scope, id, definition, placements.get(id))
	if owner:
		owner._owner_id = id
		_pools[id] = owner
		owner.changed.connect(_record_pools.bind(id))
	return owner


## Check the live instance without creating another owner for a stale request.
func owns_pools(owner: Pools) -> bool:
	return owner and _pools.get(owner.owner_id) == owner and pools_for(owner.owner_id) == owner


func _record_pools(id: StringName) -> void:
	_changes._record_pools(_scope, id, _pools[id])


func _release_pools(id: StringName) -> void:
	if _pools.has(id):
		_pools[id].changed.disconnect(_record_pools)
		_pools.erase(id)


func _on_removed(key: Array, id: StringName) -> void:
	# A removal by ID may arrive after the target was staged but before
	# navigation was published. Never let a late load restore it.
	if key == _scope:
		_release_pools(id)
		if targets_by_id.has(id):
			_world.remove_target(targets_by_id[id])


func _record(target: Interactable) -> void:
	# Lever gates commit by placement ID before any live door signals.
	if not _changes or target is LeverGate or (_world and _world._retiring_tile(target.tile)):
		return
	if target is GroundItem and target.contents.used():
		target.entry.slots = target.contents.snapshot()
	elif ids_by_target.has(target):
		var id := ids_by_target[target]
		_changes.record(_scope, id, target, placements[id].starts_locked)


func _watch_removal(target: Interactable) -> void:
	target.removed.connect(_forget, CONNECT_ONE_SHOT | CONNECT_APPEND_SOURCE_OBJECT)


func _forget(target: Interactable) -> void:
	var id: StringName = ids_by_target.get(target, &"")
	if target is GroundItem and id.is_empty():
		content[ground.coverage.at(target.tile)].remove_drop(target.entry)
		if _changes:
			_changes.remove_drop(_scope, target.entry)
	elif _staged and not is_inside_tree():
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
	if target == practice_target:
		practice_target = null
	if target is LightFixture:
		target.request_pull = Callable()
	if target is GroundItem:
		var view := ground_items.get(target.cell) as InteractableView
		if view:
			ground_items.erase(target.cell)
			if view.is_inside_tree():
				view.collision_layer = 0
				view.queue_free()
			else:
				view.free()
		if not ids_by_target.has(target):
			target.state_changed.disconnect(_record)
			var live := content[ground.coverage.at(target.tile)].live_drops
			if live.back() == target:
				live.pop_back()
			else:
				live.erase(target)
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
		if not target.removed.is_connected(_forget):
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
	for target in section.live_drops:
		_show_ground(id, target, models[target.entry.model()])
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
	if p.is_prop():
		_show_prop(id, content[id].interactive_props[p.id], models, target)
		return
	var model: PackedScene = models[_model_path(p)]
	if target is GroundItem:
		_show_ground(id, target, model)
		return
	if target is Passage and target.concealed:
		var cover := StairCover.new()
		cover.stairs = model
		cover.add_child(models[p.cover_path].instantiate())
		cover.rotation.y = atan2(target.facing.x, target.facing.y)
		target.changed.connect(_uncover.bind(id, p, cover), CONNECT_ONE_SHOT)
		_place(id, cover, target.center)
		return
	var view: InteractableView
	if target is PracticeTarget:
		var shape := CylinderShape3D.new()
		shape.radius = 0.4
		shape.height = 1.82
		view = InteractableView.new(target, model, shape)
	elif target is LightFixture:
		view = LightFixtureView.new(target, model)
	elif target is LiddedContainer:
		view = ChestView.new(target, model)
	elif target is Door:
		view = DoorView.new(target, model)
	else:
		view = InteractableView.new(target, model)
	if not p.light_terrain:
		for light: Light3D in view.model.find_children("*", "Light3D", true, false):
			light.light_cull_mask &= ~Ground.TERRAIN_MASK
	_place(id, view, target.center)


func _uncover(id: StringName, p: Placement, cover: StairCover) -> void:
	if not is_instance_valid(cover) or cover.is_queued_for_deletion():
		return
	content[id].views.erase(cover)
	cover.hide()
	cover.queue_free()
	_show_target(id, p, {_model_path(p): cover.stairs})


func _show_prop(id: StringName, prop: Prop, models: Dictionary, target: Interactable = null) -> void:
	var scene: PackedScene = models[prop.path]
	var model: Node3D
	if target is ExaminableScenery and target.definition.pick_base:
		model = InteractableView.new(target, scene, target.definition.pick_base)
	else:
		model = scene.instantiate()
	model.rotation.y = atan2(prop.axis.x, prop.axis.y)
	if prop.align_to_ground:
		model.quaternion = _ground_tilt(_ground_slope(ground.regions[id], prop.center)) * model.quaternion
	if prop.floor_finish:
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = ground.grid
	_place(id, model, prop.center, true)
	if target is Waypoint:
		# Pick the ground underneath, including drops on top of the stone.
		target.activation_changed.connect(model.set_active)
		model.set_active(target.active, true)
	if prop.wall_sides != Vector2i.ZERO:
		ground.add_cutaway_wall(model, prop.roof_area, prop.wall_sides, prop.edge_panel)
	elif prop.roof_area:
		ground.add_roof(model, prop.roof_area)


func _place(id: StringName, model: Node3D, center: Vector2, static_prop := false) -> void:
	var owner := ground.regions[id]
	model.position = Vector3(center.x, owner.height_at(center), center.y)
	content[id].views.append(model)
	owner.add_child(model)
	ground.apply_paint(model, static_prop)


func _retire_object(p: Placement) -> void:
	var target := targets_by_id.get(p.id) as Interactable
	if target:
		_retire_target(target)


func _retire_view(id: StringName) -> void:
	var view: Variant = content[id].views.pop_back()
	if is_instance_valid(view) and not view.is_queued_for_deletion():
		ground.forget_prop(view)
		view.queue_free()


func _add_drop(id: StringName, entry: GroundItem.Entry) -> GroundItem:
	var layer := 0 if entry.address[0] == definition.surface_id else ground.coverage.layer_of(entry.address[0])
	var target := GroundItem.new(entry, layer)
	_bind_drop(id, target)
	return target


func _bind_drop(id: StringName, target: GroundItem) -> void:
	content[id].live_drops.append(target)
	targets.append(target)
	_watch_removal(target)
	target.state_changed.connect(_record, CONNECT_APPEND_SOURCE_OBJECT)


func _on_ground_spawned(target: GroundItem, source: WorldSimulation) -> void:
	# Only a new, resident drop may create an entry. Replaying a notification
	# after pickup, retirement or shutdown must not bring the old slots back.
	if not source.has_target(target) or not target.contents.used():
		return
	var id := ground.coverage.at(target.tile)
	if target in content[id].live_drops:
		return
	content[id].add_drop(target.entry)
	if _changes:
		_changes.add_drop(_scope, target.entry)
	_bind_drop(id, target)
	if is_node_ready():
		_show_ground(id, target, load(target.entry.model()) as PackedScene)


func _stage_drop(id: StringName, entry: GroundItem.Entry, models: Dictionary) -> void:
	var target := _add_drop(id, entry)
	_world._stage_target(target)
	_show_ground(id, target, models[entry.model()])


func _retire_target(target: Interactable) -> void:
	# This ends a residency, not the object's lifetime in the save.
	target.removed.disconnect(_forget)
	_drop(target)
	_world._unregister(target)


func _show_ground(id: StringName, target: GroundItem, scene: PackedScene) -> void:
	var view := InteractableView.new(target, scene)
	var point := target.center
	var floor_piece := ground.regions[id] if target.layer == 0 else ground.raised[target.layer]
	var height := floor_piece.height_at(point)
	var slope := _ground_slope(floor_piece, point)
	if target.item:
		view.model.transform = target.item.ground_transform * view.model.transform
		var span := target.item.ground_span
		if span.y > span.x:
			# The grip and tip can rest on different terrain triangles.
			# Fit the length across them while retaining the local cross slope.
			var axis := view.model.basis.y
			var direction := Vector2(axis.x, axis.z).normalized()
			var start := floor_piece.height_at(point + direction * span.x)
			var end := floor_piece.height_at(point + direction * span.y)
			var rise := (end - start) / (span.y - span.x)
			slope += direction * (rise - slope.dot(direction))
			var middle := Vector2(target.tile)
			height = maxf(height, start - rise * span.x)
			height = maxf(height, floor_piece.height_at(middle) - rise * (middle - point).dot(direction))
	view.quaternion = _ground_tilt(slope)
	view.position = Vector3(point.x, height, point.y)
	ground_items[target.cell] = view
	ground.regions[id].add_child(view)
	ground.apply_paint(view)


# Props and drops can sit between tile centres, including on bridge ramps.
static func _ground_tilt(slope: Vector2) -> Quaternion:
	return Quaternion(Vector3.UP, Vector3(-slope.x, 1, -slope.y).normalized())


static func _ground_slope(floor_piece: Ground, point: Vector2) -> Vector2:
	var dx := floor_piece.height_at(point + Vector2(0.1, 0)) - floor_piece.height_at(point - Vector2(0.1, 0))
	var dz := floor_piece.height_at(point + Vector2(0, 0.1)) - floor_piece.height_at(point - Vector2(0, 0.1))
	return Vector2(dx, dz) / 0.2
