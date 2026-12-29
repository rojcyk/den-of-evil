extends Node
## A single floor mask fitted to the resident furniture. Its world-space
## coordinates follow the terrain, including slopes and streamed seams.

const InteractableView := preload("res://game/world/interactable_view.gd")
const MapGround := preload("res://game/world/map_ground.gd")
const FOOTPRINT := &"_floor_contacts"
const MODELS := ["table", "table_long", "table_small", "chair", "bed", "bed_quilt",
		"hearth", "altar", "pew", "well", "abandoned_cart", "cask", "grain_sacks", "provisions"]
const DENSITY := 16.0
const MAX_SIDE := 2048
const REACH := 0.21

var _grid: ShaderMaterial
var _props: Dictionary[Node3D, bool] = {}
var _strength := 0.0
var _queued := false


func setup(ground: MapGround) -> void:
	_grid = ground.grid
	ground.model_attached.connect(_register)
	for region: Node3D in ground.regions.values():
		for model in region.get_children():
			if model is Node3D:
				_register(model)


func set_strength(value: float) -> void:
	var was_off := _strength == 0.0
	_strength = value
	if value == 0.0:
		_grid.set_shader_parameter(&"contact_mask", null)
	elif was_off:
		_rebuild()
	_grid.set_shader_parameter(&"contact_strength", value * 0.52)


func _register(root: Node3D) -> void:
	# Interactive furnishings wrap the same imported models as scenery.
	var model: Node3D = root.model if root is InteractableView else root
	var path := model.scene_file_path
	if not path.begins_with("res://game/world/village/") or path.get_file().get_basename() not in MODELS:
		return
	if _props.has(model):
		return
	_props[model] = true
	model.visibility_changed.connect(_schedule)
	model.tree_exiting.connect(_remove.bind(model), CONNECT_ONE_SHOT)
	_schedule()


func _remove(model: Node3D) -> void:
	_props.erase(model)
	_schedule()


func _schedule() -> void:
	# Regions become visible together. Combine all changes in this batch.
	if _strength > 0.0 and not _queued and is_inside_tree():
		_queued = true
		_rebuild.call_deferred()


# Sample only edges resting on the ground, including the long sill of a
# hearth. Cache these local points on the imported mesh for its lifetime.
static func _footprint(mesh: Mesh) -> PackedVector2Array:
	if not mesh.has_meta(FOOTPRINT):
		var points: Dictionary[Vector2i, bool] = {}
		var vertices := mesh.get_faces()
		for i in range(0, vertices.size(), 3):
			for j in 3:
				var a := vertices[i + j]
				var b := vertices[i + (j + 1) % 3]
				if a.y > 0.05 or b.y > 0.05:
					continue
				var steps := maxi(1, ceili(a.distance_to(b) * DENSITY))
				for step in steps + 1:
					var v := a.lerp(b, float(step) / steps)
					points[Vector2i((Vector2(v.x, v.z) * DENSITY).round())] = true
		var samples := PackedVector2Array()
		for p in points:
			samples.append(Vector2(p) / DENSITY)
		mesh.set_meta(FOOTPRINT, samples)
	return mesh.get_meta(FOOTPRINT)


func _rebuild() -> void:
	_queued = false
	if _strength == 0.0 or not is_inside_tree():
		return
	var samples := PackedVector2Array()
	var bounds := Rect2()
	for prop in _props:
		if not prop.is_visible_in_tree():
			continue
		for visual: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			var pose := visual.global_transform
			for p in _footprint(visual.mesh):
				var v := pose * Vector3(p.x, 0.0, p.y)
				var point := Vector2(v.x, v.z)
				if samples.is_empty():
					bounds.position = point
				bounds = bounds.expand(point)
				samples.append(point)
	if samples.is_empty():
		_grid.set_shader_parameter(&"contact_mask", null)
		return

	# Keep a black border for the clamped sampler. Cap memory even if
	# a sparse map stages widely separated regions at once.
	var density := minf(DENSITY, (MAX_SIDE - 4.0) / (bounds.size[bounds.size.max_axis_index()] + 2.0 * REACH))
	bounds = bounds.grow(REACH + 2.0 / density)
	var size := Vector2i((bounds.size * density).ceil())
	var pixels := PackedByteArray()
	pixels.resize(size.x * size.y)
	var radius := ceili(REACH * density)
	var kernel: Array[Vector2i] = []
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var distance := Vector2(x, y).length() / density
			if distance < REACH:
				kernel.append(Vector2i(x + size.x * y, roundi(255.0 * (1.0 - smoothstep(0.03, REACH, distance)))))
	for p in samples:
		var texel := Vector2i((p - bounds.position) * density)
		var center := texel.x + size.x * texel.y
		for tap in kernel:
			var index := center + tap.x
			pixels[index] = maxi(pixels[index], tap.y)
	var image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, pixels)
	_grid.set_shader_parameter(&"contact_bounds", Vector4(bounds.position.x, bounds.position.y,
			density / size.x, density / size.y))
	_grid.set_shader_parameter(&"contact_mask", ImageTexture.create_from_image(image))
