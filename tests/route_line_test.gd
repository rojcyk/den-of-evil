extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- route_line.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const MainScene := preload("res://game/main.tscn")
const RouteLine := preload("res://game/world/route_line.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")
const STEP := 1.0 / 60.0

var _game: Game
var _settings_path: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://den-of-evil-route-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(1280, 720)
	await _check_travel_and_preferences()
	_check_turn_and_redirect()
	_check_reverse_at_departure()
	_check_door_wait()
	_check_replan_to_same_destination()
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("Route line tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_travel_and_preferences() -> void:
	_mount()
	var goal := Vector2i(0, 16)
	_game._walk_to(goal)
	var mesh := _game.route.mesh
	var vertices := _vertices(mesh)
	_record(_game.route.visible and _end_center(vertices).is_equal_approx(Vector2(goal)),
		"The yard builds a route ribbon that reaches the chosen destination")

	var initial_progress := _progress()
	_advance(8)
	_record(_game.walk.tile == Vector2i.ZERO and _progress() > initial_progress
		and _head_at(_game.walk.position) and _mesh_is_unchanged(mesh, vertices),
		"Movement within a step advances the head and reuses the full mesh")

	_advance(150)
	_record(_game.walk.tile.y > 1 and _game.player.position.y < -0.5
		and _progress() > 1.0 and _head_at(_game.walk.position) and _mesh_is_unchanged(mesh, vertices),
		"Crossing tile centers and slopes advances clipping without rebuilding the mesh")

	await process_frame
	ViewportInput.click(root, _game.hud.gear.get_global_rect().get_center())
	await process_frame
	var stopped_at := _game.walk.position
	var saved_progress := _progress()
	var toggle := _game.hud.route_line.get_global_rect().get_center()
	ViewportInput.click(root, toggle)
	var hidden := paused and not _game.route.visible
	ViewportInput.click(root, toggle)
	_record(hidden and paused and _game.route.visible and _game.walk.position == stopped_at
		and is_equal_approx(_progress(), saved_progress) and _mesh_is_unchanged(mesh, vertices),
		"Route visibility toggles while paused preserve the current route mesh and its progress")
	ViewportInput.click(root, _game.hud.gear.get_global_rect().get_center())

	_advance(120)
	_record(not paused and _game.walk.tile == goal and not _game.route.visible,
		"Completing a route clears its line")
	_unmount()


func _check_turn_and_redirect() -> void:
	_mount()
	var goal := Vector2i(2, -1)
	var spawn := _game.walk.position
	_game._walk_to(goal)
	var steps := _game.walk.remaining_route()
	if steps.size() != 2:
		_record(false, "The fixture plans a two-step route with a turn")
		_unmount()
		return
	var corner := Vector2(steps[0])
	var mesh := _game.route.mesh
	var vertices := _vertices(mesh)
	for tick in 24:
		if _game.walk.tile == steps[0]:
			break
		_game.world.advance(STEP)
	var approaching_corner := corner.move_toward(spawn, 0.02)
	_draw_at(approaching_corner)
	_record(_game.walk.tile == steps[0] and _progress() > 0.5 and _progress() < 1.0
		and _head_at(approaching_corner) and _mesh_is_unchanged(mesh, vertices),
		"The interpolated head stays on the incoming step until the displayed player reaches the turn")

	_advance(3)
	var redirect_position := _game.walk.position
	_game._walk_to(Vector2i(spawn))
	_draw_at(redirect_position)
	_record(_game.walk.remaining_route() == [steps[0], Vector2i(spawn)]
		and _game.route.visible and _head_at(redirect_position)
		and _end_center(_vertices(_game.route.mesh)).is_equal_approx(spawn),
		"Reversing mid-step draws from the displayed player to the replacement destination")

	_game.walk.stop()
	_draw_at(redirect_position)
	_record(_game.walk.destination == steps[0] and _game.route.visible
		and _end_center(_vertices(_game.route.mesh)).is_equal_approx(corner),
		"Stopping mid-step trims the line to the step still being finished")
	_advance(30)
	_record(_game.walk.tile == steps[0] and not _game.route.visible,
		"The truncated route disappears after the current step")
	_unmount()


func _check_door_wait() -> void:
	_mount()
	var door = _game.yard.doors[Vector2i(1, -3)]
	var approach: Vector2i = door.approaches[0]
	_game._walk_to(approach)
	_advance(60)
	_game._walk_to(Vector2i(1, -5))
	var mesh := _game.route.mesh
	var vertices := _vertices(mesh)
	var stopped_at := _game.walk.position
	var progress := _progress()
	var changes := [0]
	if mesh:
		mesh.changed.connect(func() -> void: changes[0] += 1)
	_advance(6)
	_record(stopped_at.is_equal_approx(Vector2(approach)) and door.swinging()
		and _game.walk.position == stopped_at and _game.route.visible and changes[0] == 0
		and is_equal_approx(_progress(), progress) and _mesh_is_unchanged(mesh, vertices),
		"Waiting for a stone door keeps the same visible route mesh and progress")
	# Allow the rest of the swing and all three steps through the doorway.
	_advance(65)
	_record(_game.walk.tile == Vector2i(1, -5) and not _game.route.visible,
		"The line clears after crossing the opened door and arriving")
	_unmount()


func _check_reverse_at_departure() -> void:
	_mount()
	var spawn := _game.walk.position
	var old_goal := Vector2i(0, 5)
	var new_goal := Vector2i(0, -2)
	_game._walk_to(old_goal)
	_game.world.advance(STEP)
	var first_tick := _game.walk.position.y > spawn.y and _game.player.position.z == spawn.y
	_game._walk_to(new_goal)
	_draw_at(spawn)
	var material := _game.route.material_override as ShaderMaterial
	var offset: Variant = material.get_shader_parameter("offset") if material else null
	var facing_offset := Vector2.UP.orthogonal() * RouteLine.HALF_WIDTH
	_record(first_tick and _game.walk.destination == new_goal and _game.route.visible and _head_at(spawn)
		and offset is Vector3 and facing_offset.is_equal_approx(Vector2(offset.x, offset.z))
		and _end_center(_vertices(_game.route.mesh)).is_equal_approx(Vector2(new_goal)),
		"Reversing on the first tick draws a full-width line toward the new destination at the displayed spawn")
	_unmount()


func _check_replan_to_same_destination() -> void:
	_mount()
	var goal := Vector2i(0, 6)
	_game._walk_to(goal)
	var before := _game.walk.remaining_route()
	var vertices := _vertices(_game.route.mesh)
	var blocked := Vector2i(0, 1)
	var other := _game.world.add_actor(blocked)
	_advance(1)
	var after := _game.walk.remaining_route()
	var detour := _vertices(_game.route.mesh)
	_record(other != null and blocked in before and blocked not in after and not after.is_empty()
		and _game.walk.destination == goal and _game.route.visible and vertices != detour
		and _contains_center(vertices, Vector2(blocked)) and not _contains_center(detour, Vector2(blocked))
		and _contains_center(detour, Vector2(after[0]))
		and _end_center(detour).is_equal_approx(Vector2(goal)),
		"An actor blocking the next step replaces the line with a detour to the same destination")
	_unmount()


func _mount() -> void:
	_game = MainScene.instantiate() as Game
	_game.get_node("HUD").settings_path = _settings_path
	root.add_child(_game)
	_game.set_physics_process(false)
	_game.set_process(false)


func _unmount() -> void:
	_game.free()
	_game = null
	paused = false


func _advance(ticks: int) -> void:
	for tick in ticks:
		_game.world.advance(STEP)
		_draw_at(_game.walk.position)


func _draw_at(position: Vector2) -> void:
	_game._place_player(position)
	_game._update_route()


func _head_at(position: Vector2) -> bool:
	var material := _game.route.material_override as ShaderMaterial
	var head: Variant = material.get_shader_parameter("head") if material else null
	var expected := Vector3(position.x, _game.ground.height_at(position) + RouteLine.HEIGHT, position.y)
	return head is Vector3 and expected.is_equal_approx(head)


func _progress() -> float:
	var material := _game.route.material_override as ShaderMaterial
	var progress: Variant = material.get_shader_parameter("progress") if material else null
	return float(progress) if progress is float or progress is int else -1.0


func _vertices(mesh: Mesh) -> PackedVector3Array:
	if not mesh or mesh.get_surface_count() != 1:
		return PackedVector3Array()
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func _mesh_is_unchanged(mesh: Mesh, vertices: PackedVector3Array) -> bool:
	return not vertices.is_empty() and _game.route.mesh == mesh and _vertices(mesh) == vertices


func _end_center(vertices: PackedVector3Array) -> Vector2:
	if vertices.size() < 2:
		return Vector2.INF
	var center := vertices[-1].lerp(vertices[-2], 0.5)
	return Vector2(center.x, center.z)


func _contains_center(vertices: PackedVector3Array, point: Vector2) -> bool:
	for i in range(0, vertices.size() - 1, 2):
		var center := vertices[i].lerp(vertices[i + 1], 0.5)
		if Vector2(center.x, center.z).is_equal_approx(point):
			return true
	return false


func _record(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
