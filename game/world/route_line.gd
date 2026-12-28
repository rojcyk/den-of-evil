extends MeshInstance3D
## An unlit ground ribbon follows the actual remaining steps, including redirects.

const Ground := preload("res://game/world/ground.gd")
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


func trace(start: Vector2, steps: Array[Vector2i], ground: Ground) -> void:
	_ribbon.clear_surfaces()
	visible = not steps.is_empty()
	if not visible:
		return
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var point := start
	var normal := point.direction_to(Vector2(steps[0])).orthogonal()
	_add_pair(point, normal * HALF_WIDTH, ground)
	for i in steps.size():
		var previous := point
		point = Vector2(steps[i])
		if ground.uneven:
			_trace_slope(previous, point, normal * HALF_WIDTH, ground)
		var next := normal
		if i + 1 < steps.size():
			next = point.direction_to(Vector2(steps[i + 1])).orthogonal()
		if normal.is_equal_approx(-next):
			# A reversal has no bisector. Restart the strip with the edges swapped.
			_add_pair(point, normal * HALF_WIDTH, ground)
			_add_pair(point, next * HALF_WIDTH, ground)
		else:
			# Join consecutive edges without leaving a gap on the outside of a turn.
			var join := (normal + next).normalized()
			_add_pair(point, join * HALF_WIDTH / maxf(join.dot(next), 0.25), ground)
		normal = next
	_ribbon.surface_end()


func _trace_slope(start: Vector2, end: Vector2, offset: Vector2, ground: Ground) -> void:
	# Cardinal and diagonal steps cross triangle edges at most every half sample.
	# Measure from the next tile center so a partial first step stays aligned.
	var interval := Ground.SAMPLE_SPACING * 0.5
	var delta := (end - start).abs()
	var span := maxf(delta.x, delta.y)
	var a := ground.height_at(start)
	var b := ground.height_at(end)
	for i in range(ceili(span / interval) - 1, 0, -1):
		var t := 1.0 - i * interval / span
		var point := start.lerp(end, t)
		if not is_equal_approx(ground.height_at(point), lerpf(a, b, t)):
			_add_pair(point, offset, ground)


func _add_pair(point: Vector2, offset: Vector2, ground: Ground) -> void:
	var y := ground.height_at(point) + HEIGHT
	var bank := (ground.height_at(point + offset) - ground.height_at(point - offset)) * 0.5
	_ribbon.surface_add_vertex(Vector3(point.x + offset.x, y + bank, point.y + offset.y))
	_ribbon.surface_add_vertex(Vector3(point.x - offset.x, y - bank, point.y - offset.y))
