extends Node
## A single floor mask fitted to the resident furniture. Its world-space
## coordinates follow the terrain, including slopes and streamed seams.

const InteractableView := preload("res://game/world/interactable_view.gd")
const MapGround := preload("res://game/world/map_ground.gd")
const FOOTPRINT := &"_floor_contacts"
const MODELS := ["table", "table_abandoned", "table_long", "table_small", "chair", "bed", "bed_quilt",
		"hearth", "altar", "pew", "well", "abandoned_cart", "cask", "grain_sacks", "provisions",
		"marian_shrine", "proving_tree"]
const DENSITY := 16.0
const MAX_SIDE := 2048
const REACH := 0.21
const FLOOR_HEIGHT := 0.05
const FACE_STEP := 0.0001

# The Graphics plugin outlives individual maps. Keep only numeric samples and
# R8 pixels here, never a mesh, scene, GPU texture or other regional asset.
class Cache:
	const MAX_ENTRY_BYTES := 512 * 1024
	var footprints: Dictionary[String, PackedVector2Array] = {}
	var masks: Dictionary[PackedVector2Array, PackedByteArray] = {}


var _cache: Cache
var _grid: ShaderMaterial
var _props: Dictionary[Node3D, bool] = {}
var _strength := 0.0
var _queued := false


func setup(ground: MapGround, cache: Cache) -> void:
	_cache = cache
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


# Reuse immutable imported geometry after a region unloads. The full path
# distinguishes submeshes in the same model. Keep runtime meshes local.
func _local_samples(mesh: Mesh, scene: String) -> PackedVector2Array:
	var path := mesh.resource_path
	if mesh is ArrayMesh and scene.ends_with(".glb") and path.begins_with(scene + "::"):
		if not _cache.footprints.has(path):
			_cache.footprints[path] = _footprint(_floor_faces(mesh))
		return _cache.footprints[path]
	if not mesh.has_meta(FOOTPRINT):
		mesh.set_meta(FOOTPRINT, _footprint(mesh.get_faces()))
	return mesh.get_meta(FOOTPRINT)


# Read indexed triangles directly to avoid building an entire TriangleMesh.
# Match get_faces() vertex snapping before sampling the edges.
static func _floor_faces(mesh: ArrayMesh) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for surface in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			return mesh.get_faces()
		var arrays := mesh.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_INDEX] == null:
			return mesh.get_faces()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i + 1]]
			# Two high vertices rule out all ground edges in this triangle.
			if a.y > FLOOR_HEIGHT + FACE_STEP and b.y > FLOOR_HEIGHT + FACE_STEP:
				continue
			faces.append(a.snappedf(FACE_STEP))
			faces.append(b.snappedf(FACE_STEP))
			faces.append(vertices[indices[i + 2]].snappedf(FACE_STEP))
	return faces


# Sample only edges resting on the ground, including the long sill of a hearth.
static func _footprint(vertices: PackedVector3Array) -> PackedVector2Array:
	var points: Dictionary[Vector2i, bool] = {}
	for i in range(0, vertices.size(), 3):
		for j in 3:
			var a := vertices[i + j]
			var b := vertices[i + (j + 1) % 3]
			if a.y > FLOOR_HEIGHT or b.y > FLOOR_HEIGHT:
				continue
			var steps := maxi(1, ceili(a.distance_to(b) * DENSITY))
			for step in steps + 1:
				var v := a.lerp(b, float(step) / steps)
				points[Vector2i((Vector2(v.x, v.z) * DENSITY).round())] = true
	var samples := PackedVector2Array()
	for p in points:
		samples.append(Vector2(p) / DENSITY)
	return samples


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
			for p in _local_samples(visual.mesh, prop.scene_file_path):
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
	var pixels := _pixels(samples, bounds, density, size)
	var image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, pixels)
	_grid.set_shader_parameter(&"contact_bounds", Vector4(bounds.position.x, bounds.position.y,
			density / size.x, density / size.y))
	_grid.set_shader_parameter(&"contact_mask", ImageTexture.create_from_image(image))


func _pixels(samples: PackedVector2Array, bounds: Rect2, density: float, size: Vector2i) -> PackedByteArray:
	# Exact world samples determine both the raster and its bounds. A changed
	# placement or visibility therefore misses, even on the same map.
	var masks := _cache.masks
	if masks.has(samples):
		var previous := masks[samples]
		masks.erase(samples)
		masks[samples] = previous
		return previous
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
	# Keep the two most recent layouts for return trips. Each point is two
	# floats in the standard engine build. Larger masks remain map-local.
	if pixels.size() + samples.size() * 8 <= Cache.MAX_ENTRY_BYTES:
		if masks.size() == 2:
			masks.erase(masks.keys().front())
		masks[samples] = pixels
	return pixels
