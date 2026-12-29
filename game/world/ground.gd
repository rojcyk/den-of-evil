@tool
extends Node3D
## The imported map owns both its picking mesh and its row-major height samples.

const SAMPLE_SPACING := 0.5
const TERRAIN_MASK := 1 << 1

var layer := 0
@export var grid: ShaderMaterial
@export_storage var heights: PackedFloat32Array
@export_storage var bounds: Rect2i:
	set(value):
		bounds = value
		_origin = Vector2(value.position) - Vector2.ONE * 0.5
		_last_cell = Vector2i(Vector2(value.size) / SAMPLE_SPACING) - Vector2i.ONE
		_stride = _last_cell.x + 2

var _origin: Vector2
var _stride: int
var _last_cell: Vector2i


func _ready() -> void:
	$Terrain.material_override = grid
	$Terrain.set_instance_shader_parameter(&"surface_layer", layer)


func tile_slope(tile: Vector2i) -> Vector2:
	var center := Vector2(tile.clamp(bounds.position, bounds.end - Vector2i.ONE))
	return Vector2(
		height_at(center + Vector2(0.5, 0)) - height_at(center - Vector2(0.5, 0)),
		height_at(center + Vector2(0, 0.5)) - height_at(center - Vector2(0, 0.5)))


func height_at(point: Vector2) -> float:
	var sample := (point - _origin) / SAMPLE_SPACING
	var cell := Vector2i(sample.floor()).clamp(Vector2i.ZERO, _last_cell)
	var uv := sample - Vector2(cell)
	var i := cell.y * _stride + cell.x
	# Each quad splits along the +X, +Z diagonal. Use its actual triangle plane.
	var a := heights[i]
	var d := heights[i + _stride + 1]
	if uv.x >= uv.y:
		return a * (1.0 - uv.x) + heights[i + 1] * (uv.x - uv.y) + d * uv.y
	return a * (1.0 - uv.y) + heights[i + _stride] * (uv.y - uv.x) + d * uv.x
