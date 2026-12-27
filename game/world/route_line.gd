extends MeshInstance3D
## An unlit ground ribbon follows the actual remaining steps, including redirects.

const HALF_WIDTH := 0.045
const HEIGHT := 0.015

var _ribbon := ImmediateMesh.new()


func _ready() -> void:
	mesh = _ribbon
	var amber := StandardMaterial3D.new()
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber.cull_mode = BaseMaterial3D.CULL_DISABLED
	amber.albedo_color = Color("ffc879")
	material_override = amber


func trace(start: Vector2, steps: Array[Vector2i]) -> void:
	_ribbon.clear_surfaces()
	visible = not steps.is_empty()
	if not visible:
		return
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var point := start
	var normal := point.direction_to(Vector2(steps[0])).orthogonal()
	_add_pair(point, normal * HALF_WIDTH)
	for i in steps.size():
		point = Vector2(steps[i])
		var next := normal
		if i + 1 < steps.size():
			next = point.direction_to(Vector2(steps[i + 1])).orthogonal()
		# Join consecutive edges without leaving a gap on the outside of a turn.
		var join := (normal + next).normalized()
		_add_pair(point, join * HALF_WIDTH / maxf(join.dot(next), 0.25))
		normal = next
	_ribbon.surface_end()


func _add_pair(point: Vector2, offset: Vector2) -> void:
	_ribbon.surface_add_vertex(Vector3(point.x + offset.x, HEIGHT, point.y + offset.y))
	_ribbon.surface_add_vertex(Vector3(point.x - offset.x, HEIGHT, point.y - offset.y))
