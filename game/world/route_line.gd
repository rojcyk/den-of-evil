extends MeshInstance3D
## An unlit ground ribbon follows the actual remaining steps, including redirects.

const Cell := preload("res://game/world/nav_cell.gd")
const Ground := preload("res://game/world/map_ground.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const HALF_WIDTH := 0.045
const HEIGHT := 0.015

var _amber := ShaderMaterial.new()
var _ribbon: ImmediateMesh
var _steps: Array[Vector3i] = []
var _walk_id := 0
var _ground_id := 0
var _revision := -1
var _last_start: Vector2
var _last_step := -1


func _ready() -> void:
	_amber.shader = preload("res://game/world/route_line.gdshader")
	_amber.set_shader_parameter("tint", Color("ffc879"))
	_amber.set_shader_parameter("view_limit", Ground.VIEW_LIMIT)
	material_override = _amber


func set_background(color: Color) -> void:
	_amber.set_shader_parameter("horizon_color", color)


func trace(start: Vector2, walk: GridWalk, ground: Ground) -> void:
	visible = walk.is_moving()
	if not visible:
		return

	var new_ground := _ground_id != ground.get_instance_id()
	if new_ground or _revision != walk.route_revision or _walk_id != walk.get_instance_id():
		# Include the origin even on a mid-step reversal. The shader trims the partial step.
		var plan := walk.remaining_cells(true)
		if new_ground or plan != _steps:
			_steps = plan
			_build(ground)
		_walk_id = walk.get_instance_id()
		_ground_id = ground.get_instance_id()
		_revision = walk.route_revision
		_last_step = -1

	var next := _steps.size() - walk.steps_left()
	if next == _last_step and start == _last_start:
		return
	_last_step = next
	_last_start = start
	# The simulation may have turned one tick before the visible player.
	# Choose the nearer leg at the corner, preferring the outgoing one on a reversal.
	if next > 1:
		var corner := _point(next - 1)
		var back := corner.direction_to(_point(next - 2))
		var forward := corner.direction_to(_point(next))
		if (start - corner).dot(back - forward) > 0.0:
			next -= 1
	var delta := _point(next) - start
	# A reversal on the first tick can send us back to the tile still on screen.
	if delta == Vector2.ZERO and next + 1 < _steps.size():
		next += 1
		delta = _point(next) - start
	# Both cardinal and diagonal steps span one tile along their longest axis.
	var remaining := minf(1.0, maxf(absf(delta.x), absf(delta.y)))
	var offset := delta.normalized().orthogonal() * HALF_WIDTH
	_amber.set_shader_parameter("progress", next - remaining)
	var layer := walk.layer_at(start)
	var height := ground.height_at(start, layer)
	_amber.set_shader_parameter("head", Vector3(start.x, height + HEIGHT, start.y))
	_amber.set_shader_parameter("offset", _banked_offset(start, offset, ground, layer))


func _point(index: int) -> Vector2:
	return Vector2(Cell.tile(_steps[index]))


func _build(ground: Ground) -> void:
	_ribbon = ImmediateMesh.new()
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var point := _point(0)
	var normal := point.direction_to(_point(1)).orthogonal()
	_add_pair(point, normal * HALF_WIDTH, ground, 0.0)
	for i in range(1, _steps.size()):
		var previous := point
		point = _point(i)
		_trace_slope(previous, point, normal * HALF_WIDTH, ground, i)
		var next := normal
		if i + 1 < _steps.size():
			next = point.direction_to(_point(i + 1)).orthogonal()
		if normal.is_equal_approx(-next):
			# A reversal has no bisector. Restart the strip with the edges swapped.
			_add_pair(point, normal * HALF_WIDTH, ground, i)
			_add_pair(point, next * HALF_WIDTH, ground, i)
		else:
			# Join consecutive edges without leaving a gap on the outside of a turn.
			var join := (normal + next).normalized()
			_add_pair(point, join * HALF_WIDTH / maxf(join.dot(next), 0.25), ground, i)
		normal = next
	_ribbon.surface_end()
	mesh = _ribbon


func _trace_slope(start: Vector2, end: Vector2, offset: Vector2, ground: Ground, step: int) -> void:
	# Cardinal and diagonal steps cross triangle edges at most every half sample.
	var interval := Ground.SAMPLE_SPACING * 0.5
	var a := ground.height_at(start, _steps[step - 1].z)
	var b := ground.height_at(end, _steps[step].z)
	for i in range(1, ceili(1.0 / interval)):
		var t := i * interval
		var point := start.lerp(end, t)
		var layer := _steps[step - 1 + roundi(t)].z
		if not is_equal_approx(ground.height_at(point, layer), lerpf(a, b, t)):
			_add_pair(point, offset, ground, step - 1 + t)


func _banked_offset(point: Vector2, offset: Vector2, ground: Ground, layer: int) -> Vector3:
	var bank := (ground.height_at(point + offset, layer) - ground.height_at(point - offset, layer)) * 0.5
	return Vector3(offset.x, bank, offset.y)


func _add_pair(point: Vector2, offset: Vector2, ground: Ground, progress: float) -> void:
	var layer := _steps[roundi(progress)].z
	var center := Vector3(point.x, ground.height_at(point, layer) + HEIGHT, point.y)
	var side := _banked_offset(point, offset, ground, layer)
	_ribbon.surface_set_uv(Vector2(progress, 1.0))
	_ribbon.surface_add_vertex(center + side)
	_ribbon.surface_set_uv(Vector2(progress, -1.0))
	_ribbon.surface_add_vertex(center - side)
