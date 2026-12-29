extends Node3D
## One grid material across all terrain, with a layer index per mesh.

signal model_attached(model: Node3D)

const Ground := preload("res://game/world/ground.gd")
const Region := preload("res://game/world/map_region.gd")
const PAINT := preload("res://game/world/paint.gdshader")
const PAINT_DOUBLE := preload("res://game/world/paint_double.gdshader")
const SAMPLE_SPACING := Ground.SAMPLE_SPACING
const VIEW_LIMIT := 29.0  # Leave three tiles of headroom inside the prefetch band.
const ROOF_MARGIN := 0.1
# Fixed trunk height and bend per metre squared. The ash stays rigid through
# the rope attachment, including when nested in the church's tree scene.
const TALL_TREE_BEND := Vector2(1.2, 0.0016)
const TREE_BENDS := {
	"res://game/world/village/ash.glb": Vector2(3.9, 0.00818),
	"res://game/world/village/birch.glb": TALL_TREE_BEND,
	"res://game/world/village/blackpine.glb": TALL_TREE_BEND,
	"res://game/world/village/cedar.glb": TALL_TREE_BEND,
	"res://game/world/village/windpine.glb": TALL_TREE_BEND,
}

# Share the coverage test between a roof and all its cutaway walls. Build
# the margin once per section so the player can cross a seam without a flash.
class RoofArea:
	var sections: Array[Rect2] = []
	var open_air: bool

	func _init(roof: MapPlacement) -> void:
		open_air = roof.open_air
		var origin := Vector2(roof.tile) - Vector2.ONE * 0.5
		if roof.roof_sections.is_empty():
			sections.append(Rect2(origin, Vector2(roof.size)).grow(ROOF_MARGIN))
		for section in roof.roof_sections:
			var area := Rect2(section)
			area.position += origin
			sections.append(area.grow(ROOF_MARGIN))

	func has_point(point: Vector2) -> bool:
		for section in sections:
			if section.has_point(point):
				return true
		return false


# A cutaway is a camera aid. It still blocks daylight inside the house.
class CutawayRoof:
	var area: RoofArea
	var meshes: Array[Node]
	var cut := false

	func _init(model: Node3D, footprint: RoofArea) -> void:
		area = footprint
		meshes = model.find_children("*", "MeshInstance3D", true, false)

	func set_cut(value: bool) -> void:
		if value == cut:
			return
		cut = value
		for mesh: MeshInstance3D in meshes:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if cut \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# Cache the affected nodes once when a wall streams in. Its grid tiles or edges
# never change. Only the visible height and mouse/touch picking are adjusted.
class CutawayWall:
	var area: RoofArea
	var sides: Vector2i
	var interior := false
	var half_span := Vector2.ZERO
	var meshes: Array[Node]
	var layers: Dictionary[StaticBody3D, int] = {}
	var cut := false

	func _init(model: Node3D, footprint: RoofArea, edges: Vector2i, panel: MapPlacement) -> void:
		area = footprint
		sides = edges
		if panel:
			interior = panel.interior_wall
			if not interior and area.sections.size() > 1:
				half_span = Vector2(sides).orthogonal() * (panel.size.x * panel.size.y * 0.5)
		meshes = model.find_children("*", "MeshInstance3D", true, false)
		for body: StaticBody3D in model.find_children("*", "StaticBody3D", true, false):
			layers[body] = body.collision_layer

	func obstructs(origin: Vector3, eye: Vector3, player: Vector2) -> bool:
		var offset := eye - origin
		var near := offset.x * sides.x > 0.0 or offset.z * sides.y > 0.0
		if not interior and (near or half_span == Vector2.ZERO):
			return near
		var center := Vector2(origin.x, origin.z)
		var player_side := (player - center).dot(Vector2(sides))
		if interior:
			# Lower a partition from either room when the camera is across it.
			return player_side * Vector2(offset.x, offset.z).dot(Vector2(sides)) < 0.0
		# From the other arm of an L, a recessed outside wall can also
		# block the view from behind. Only cut the span crossing this sightline.
		return player_side > 0.0 and Geometry2D.segment_intersects_segment(
			player, Vector2(eye.x, eye.z), center - half_span, center + half_span) != null

	func set_cut(value: bool) -> void:
		if value == cut:
			return
		cut = value
		for mesh: MeshInstance3D in meshes:
			mesh.set_instance_shader_parameter(&"wall_cutaway", cut)
		for body in layers:
			body.collision_layer = 0 if cut else layers[body]

var grid := ShaderMaterial.new()
var raised: Dictionary[int, Ground] = {}
## Only resident roofs. Cutaways follow the rendered player, including after a restore.
var roofs: Dictionary[Node3D, CutawayRoof] = {}
var sheltered := false
var _walls: Dictionary[Node3D, CutawayWall] = {}
var _raised_bounds := AABB()
var _region_bounds: Dictionary[StringName, AABB] = {}
var _paint: Dictionary[Array, ShaderMaterial] = {}
var _wind_materials: Array[ShaderMaterial] = []
var _wind_phase := 0.0
var _brushwork := load("res://game/world/brushwork.png") as Texture2D
var _background: Color
var regions: Dictionary[StringName, Ground] = {}
var entries: Dictionary[StringName, Region] = {}
var coverage := Region.Index.new()
var bounds: Rect2i:
	get: return coverage.bounds


func _setup_material(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"brushwork", _brushwork)
	material.set_shader_parameter(&"view_limit", VIEW_LIMIT)
	material.set_shader_parameter(&"horizon_color", _background)


func build(layout: Array[Region], show_road: bool, streamed := false) -> String:
	if layout.is_empty():
		return "A map needs at least one terrain region."
	grid.shader = preload("res://game/world/grid.gdshader")
	_setup_material(grid)
	grid.set_shader_parameter("show_road", show_road)
	for entry in layout:
		if not entry or String(entry.id).strip_edges().is_empty():
			return "Every region needs an ID."
		if entries.has(entry.id):
			return "Duplicate region ID '%s'." % entry.id
		if not entry.bounds.has_area():
			return "Region '%s' needs positive bounds." % entry.id
		var overlaps := coverage.intersecting(entry.bounds)
		if not overlaps.is_empty():
			return "Region '%s' overlaps '%s'." % [entry.id, overlaps.front()]
		entries[entry.id] = entry
		coverage.add(entry.id, entry.bounds)
		for upper in entry.surfaces:
			var error := coverage.add_surface(entry.id, upper)
			if not error.is_empty():
				return error
		if not streamed:
			var error := load_region(entry.id)
			if not error.is_empty():
				return error
	return ""


# SceneTree pause freezes this clock. Both waves finish whole cycles in 40s.
func _process(delta: float) -> void:
	_wind_phase = fposmod(_wind_phase + delta * TAU / 40.0, TAU)
	for material in _wind_materials:
		material.set_shader_parameter(&"wind_phase", _wind_phase)


func set_background(color: Color) -> void:
	_background = color
	grid.set_shader_parameter("horizon_color", color)
	for material in _paint.values():
		material.set_shader_parameter("horizon_color", color)


func follow(pos: Vector3, layer: int) -> void:
	var point := Vector2(pos.x, pos.z)
	grid.set_shader_parameter("player_position", point)
	for key in _paint:
		_paint[key].set_shader_parameter("player_position", point)
	sheltered = false
	for model in roofs:
		var roof := roofs[model]
		roof.set_cut(layer == 0 and roof.area.has_point(point))
		if roof.cut and not roof.area.open_air:
			sheltered = true
	if _walls.is_empty() or not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var eye := camera.global_position
	for model in _walls:
		var wall := _walls[model]
		wall.set_cut(layer == 0 and wall.area.has_point(point)
			and wall.obstructs(model.global_position, eye, point))


func add_roof(model: Node3D, area: RoofArea) -> void:
	roofs[model] = CutawayRoof.new(model, area)


func add_cutaway_wall(model: Node3D, area: RoofArea, sides: Vector2i, panel: MapPlacement) -> void:
	_walls[model] = CutawayWall.new(model, area, sides, panel)


func under_visible_roof(point: Vector2) -> bool:
	for model in roofs:
		var roof := roofs[model]
		if not roof.cut and model.is_visible_in_tree() and roof.area.has_point(point):
			return true
	return false


func forget_prop(model: Node3D) -> void:
	roofs.erase(model)
	_walls.erase(model)


func apply_paint(root: Node3D) -> void:
	# Share matte material variants without retaining source meshes or scenes.
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var bend: Vector2 = TREE_BENDS.get(visual.get_parent().scene_file_path, Vector2.ZERO)
		for i in visual.mesh.get_surface_count():
			var source := visual.get_active_material(i) as StandardMaterial3D
			if not source or source.albedo_texture or source.metallic != 0.0 \
					or (source.vertex_color_use_as_albedo and (source.albedo_color != Color.WHITE or source.vertex_color_is_srgb)) \
					or source.transparency or source.emission_enabled \
					or source.normal_enabled or source.cull_mode == BaseMaterial3D.CULL_FRONT \
					or source.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
				continue
			var key := [source.cull_mode]
			if not source.vertex_color_use_as_albedo:
				key.append(source.albedo_color)
			if not _paint.has(key):
				var material := ShaderMaterial.new()
				material.shader = PAINT_DOUBLE if source.cull_mode == BaseMaterial3D.CULL_DISABLED else PAINT
				_setup_material(material)
				if not source.vertex_color_use_as_albedo:
					material.set_shader_parameter(&"base_color", source.albedo_color)
				_paint[key] = material
			visual.set_surface_override_material(i, _paint[key])
			if bend != Vector2.ZERO:
				visual.set_instance_shader_parameter(&"tree_bend", bend)
				visual.extra_cull_margin = 0.1  # The tallest windpine moves up to 9.2 cm.
				if _paint[key] not in _wind_materials:
					_wind_materials.append(_paint[key])
	model_attached.emit(root)


func terrain_paths(id: StringName) -> Array[String]:
	var paths: Array[String] = [entries[id].terrain_path]
	for upper in entries[id].surfaces:
		paths.append(upper.terrain_path)
	return paths


func load_region(id: StringName) -> String:
	var models := {}
	for path in terrain_paths(id):
		if not models.has(path) and not path.is_empty() and ResourceLoader.exists(path, "PackedScene"):
			models[path] = load(path) as PackedScene
	var error := attach(id, models.get(entries[id].terrain_path))
	if not error.is_empty():
		return error
	for offset in entries[id].surfaces.size():
		error = attach_surface(id, offset, models)
		if not error.is_empty():
			for i in offset:
				release_surface(id, i)
			release(id)
			return error
	return ""


func arrival_regions(tile: Vector2i) -> Array[StringName]:
	var result: Array[StringName] = []
	var point := Vector2(tile)
	for id: StringName in coverage.intersecting(Rect2i(tile, Vector2i.ONE).grow(ceili(VIEW_LIMIT))):
		var rect := Rect2(coverage.by_id[id])
		rect.position -= Vector2.ONE * 0.5
		if point.distance_squared_to(point.clamp(rect.position, rect.end)) < VIEW_LIMIT * VIEW_LIMIT:
			result.append(id)
	return result


func ready_for(entry: Region) -> bool:
	var piece := regions.get(entry.id) as Ground
	if not piece or not piece.visible or piece.bounds != entry.bounds \
			or piece.scene_file_path != entry.terrain_path or not _has_collision(piece):
		return false
	for index: int in coverage.layers.get(entry.id, []):
		var upper := raised.get(index) as Ground
		var data := coverage.floors[index]
		if not upper or not upper.visible or upper.scene_file_path != data.terrain_path \
				or upper.bounds != data.bounds or not _has_collision(upper):
			return false
	return true


static func _valid(piece: Ground, rect: Rect2i) -> bool:
	var samples := Vector2i(Vector2(rect.size) / SAMPLE_SPACING) + Vector2i.ONE
	return piece and piece.bounds == rect and piece.heights.size() == samples.x * samples.y \
		and piece.get_node_or_null("Terrain") is MeshInstance3D and _has_collision(piece)


func _bind_terrain(piece: Ground) -> MeshInstance3D:
	# Stage the grid before painting any auxiliary scenery in the same scene.
	piece.grid = grid
	var terrain := piece.get_node("Terrain") as MeshInstance3D
	# Table candles illuminate furnishings, even if higher terrain elsewhere
	# brings the whole region's bounds into range of the candle.
	terrain.layers = Ground.TERRAIN_MASK
	terrain.material_override = grid
	apply_paint(piece)
	return terrain


func attach(id: StringName, scene: PackedScene, staging := false) -> String:
	var piece := _instantiate(scene)
	if not piece:
		return "Select an imported terrain scene for region '%s'." % id
	var rect := piece.bounds
	if not _valid(piece, entries[id].bounds):
		piece.free()
		return "Region '%s' needs matching terrain bounds, mesh, collision and height data." % id
	for neighbor: StringName in coverage.intersecting(rect.grow(1)):
		if regions.has(neighbor) and not _joined(piece, regions[neighbor]):
			piece.free()
			return "Region '%s' has a mismatched seam with '%s'." % [id, neighbor]
	_bind_terrain(piece)
	piece.visible = not staging
	if staging:
		piece.process_mode = PROCESS_MODE_DISABLED
	regions[id] = piece
	add_child(piece)
	return ""


# Raised surfaces inherit the owning region's visibility and physics.
# A stream can assemble and retire them in bounded batches while hidden.
func attach_surface(id: StringName, offset: int, models: Dictionary) -> String:
	var index: int = coverage.layers[id][offset]
	var data := coverage.floors[index]
	var upper := _instantiate(models.get(data.terrain_path))
	var piece := regions[id]
	if not _valid(upper, data.bounds) or not _joins_match(piece, upper, data.joins):
		if upper:
			upper.free()
		return "Surface '%s' needs valid terrain matching its bounds and landings." % data.id
	upper.layer = index
	var terrain := _bind_terrain(upper)
	piece.add_child(upper)
	raised[index] = upper
	var box := terrain.get_aabb()
	_region_bounds[id] = _region_bounds[id].merge(box) if _region_bounds.has(id) else box
	_raised_bounds = _raised_bounds.merge(box) if _raised_bounds.has_surface() else box
	return ""


func release_surface(id: StringName, offset: int) -> void:
	var index: int = coverage.layers[id][offset]
	raised[index].queue_free()
	raised.erase(index)


func release(id: StringName) -> void:
	regions[id].queue_free()
	regions.erase(id)
	# Shrink the broad phase once per retirement, using cached regional boxes.
	if _region_bounds.erase(id):
		_raised_bounds = AABB()
		for owner_id in _region_bounds:
			var box := _region_bounds[owner_id]
			_raised_bounds = _raised_bounds.merge(box) if _raised_bounds.has_surface() else box


func may_hit_raised(camera: Camera3D, screen: Vector2) -> bool:
	# Check the native mesh bounds before probing a possible upper seam.
	return not raised.is_empty() and _raised_bounds.intersects_ray(
		camera.project_ray_origin(screen), camera.project_ray_normal(screen)) != null


static func _has_collision(piece: Ground) -> bool:
	# New heightmaps and earlier triangle imports both register the baked
	# collision on the static body before the scene enters the tree.
	for body: StaticBody3D in piece.get_node("Terrain").find_children("*", "StaticBody3D", true, false):
		for owner_id in body.get_shape_owners():
			if not body.is_shape_owner_disabled(owner_id) and body.shape_owner_get_shape_count(owner_id) == 1:
				var shape := body.shape_owner_get_shape(owner_id, 0)
				if shape is HeightMapShape3D or shape is ConcavePolygonShape3D:
					return true
	return false


static func _instantiate(scene: PackedScene) -> Ground:
	if not scene or not scene.can_instantiate():
		return null
	# Check the root before running any constructor. A map scene here would
	# try to load its own terrain recursively.
	var state := scene.get_state()
	for index in state.get_node_property_count(0):
		if state.get_node_property_name(0, index) == &"script":
			if state.get_node_property_value(0, index) == Ground:
				return scene.instantiate() as Ground
			break
	return null


static func _joined(a: Ground, b: Ground) -> bool:
	# A shared edge (or corner) starts half a tile before the first center.
	# Check every imported sample, including both endpoints of partial edges.
	var first := a.bounds.position.max(b.bounds.position)
	var last := a.bounds.end.min(b.bounds.end)
	var steps := Vector2i(Vector2(last - first) / SAMPLE_SPACING)
	for x in steps.x + 1:
		for y in steps.y + 1:
			var point := Vector2(first) - Vector2(0.5, 0.5) + Vector2(x, y) * SAMPLE_SPACING
			if not is_equal_approx(a.height_at(point), b.height_at(point)):
				return false
	return true


static func _joins_match(base: Ground, upper: Ground, joins: Dictionary) -> bool:
	for edge: Vector2i in joins:
		var landing: Vector2i = joins[edge]
		var middle := Vector2(edge + landing) * 0.5
		var side := Vector2(edge - landing).orthogonal() * 0.5
		for point: Vector2 in [middle - side, middle, middle + side]:
			if not is_equal_approx(base.height_at(point), upper.height_at(point)):
				return false
	return true


func height_at(point: Vector2, layer := 0) -> float:
	if layer != 0:
		return raised[layer].height_at(point) if raised.has(layer) else NAN
	var corner := point + Vector2(0.5, 0.5)
	var tile := Vector2i(corner.floor())
	var id := coverage.at(tile)
	# A wall or prop may lie exactly on the outer edge of the last tile.
	if not regions.has(id) and corner.x == tile.x:
		id = coverage.at(tile + Vector2i.LEFT)
	if not regions.has(id) and corner.y == tile.y:
		id = coverage.at(tile + Vector2i.UP)
		if not regions.has(id) and corner.x == tile.x:
			id = coverage.at(tile - Vector2i.ONE)
	return regions[id].height_at(point) if regions.has(id) else NAN
