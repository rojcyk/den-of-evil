extends MeshInstance3D
## Compare the flat yard with the Blender height field on the same logical grid.

const TERRAIN := preload("res://game/world/terrain.glb")
const SAMPLE_SPACING := 0.5

var uneven := false
var _terrain: Mesh
var _heights := PackedFloat32Array()
var _origin: Vector2
var _stride: int
var _last_cell: Vector2i

@onready var _plane := mesh
@onready var _hills: StaticBody3D = $Hills
@onready var _flat: StaticBody3D = $Flat


func _ready() -> void:
	var source := TERRAIN.instantiate()
	_terrain = source.get_node("Terrain").mesh
	source.free()
	$Hills/CollisionShape3D.shape = _terrain.create_trimesh_shape()
	$Flat/CollisionShape3D.shape = _plane.create_trimesh_shape()

	# Importers can reorder vertices. Index the samples by their actual XZ positions.
	var bounds := _terrain.get_aabb()
	_origin = Vector2(bounds.position.x, bounds.position.z)
	_stride = roundi(bounds.size.x / SAMPLE_SPACING) + 1
	var rows := roundi(bounds.size.z / SAMPLE_SPACING) + 1
	_last_cell = Vector2i(_stride - 2, rows - 2)
	_heights.resize(_stride * rows)
	var vertices: PackedVector3Array = _terrain.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		var sample := ((Vector2(vertex.x, vertex.z) - _origin) / SAMPLE_SPACING).round()
		_heights[int(sample.y) * _stride + int(sample.x)] = vertex.y


func set_uneven(enabled: bool) -> void:
	uneven = enabled
	mesh = _terrain if enabled else _plane
	# Replacing a shape while paused leaves a gap until the next physics step.
	_hills.set_collision_layer_value(1, enabled)
	_flat.set_collision_layer_value(1, not enabled)
	material_override.set_shader_parameter("uneven", enabled)


func height_at(point: Vector2) -> float:
	if not uneven:
		return 0.0
	var sample := (point - _origin) / SAMPLE_SPACING
	var cell := Vector2i(sample.floor()).clamp(Vector2i.ZERO, _last_cell)
	var uv := sample - Vector2(cell)
	var i := cell.y * _stride + cell.x
	# Each quad splits along the +X, +Z diagonal. Use its actual triangle plane.
	var a := _heights[i]
	var d := _heights[i + _stride + 1]
	if uv.x >= uv.y:
		return a * (1.0 - uv.x) + _heights[i + 1] * (uv.x - uv.y) + d * uv.y
	return a * (1.0 - uv.y) + _heights[i + _stride] * (uv.y - uv.x) + d * uv.x
