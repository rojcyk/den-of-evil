extends SceneTree
## Run with Godot --headless --path . --script res://tests/scaffold_test.gd.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const GraphicsFixture := preload("res://tests/graphics_fixture.gd")
const GridWalk := preload("res://game/world/grid_walk.gd")
const GridGraph := preload("res://game/world/grid_graph.gd")
const Game := preload("res://game/main.gd")
const MainScene := preload("res://game/main.tscn")
const ViewportInput := preload("res://tests/viewport_input.gd")
const DEGREES_PER_CAMERA_UNIT := 360.0 / 2048.0
const MIN_PITCH := 128.0 * DEGREES_PER_CAMERA_UNIT
const GRID_OPACITY_RATIO := 0.45

var _passed := 0
var _failed := 0
var _settings_path: String


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_check_eight_directions()
	_check_mid_step_redirect()
	_check_grid_boundary()
	await _check_scene_input()
	await _check_yard_and_settings()
	print("Scaffold tests: %d passed, %d failed" % [_passed, _failed])
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	quit(1 if _failed else 0)


func _check_eight_directions() -> void:
	const CASE := "Eight directions travel at the same speed and finish on tile centers"
	const DELTA := 0.4
	for x in range(-1, 2):
		for y in range(-1, 2):
			var step := Vector2i(x, y)
			if step == Vector2i.ZERO:
				continue
			var walk := _solo_walk()
			walk.move_to(step * 2)
			walk.advance(DELTA)
			var expected := Vector2(step).normalized() * GridWalk.SPEED * DELTA
			if not walk.position.is_equal_approx(expected) or walk.tile != step:
				_record(false, "%s (step %s, expected %s, got %s)" % [
					CASE, step, expected, walk.position,
				])
				return
			walk.advance(2.0)
			if not _at_rest(walk, step * 2):
				_record(false, "%s (failed to arrive in direction %s)" % [CASE, step])
				return
	_record(true, CASE)


func _check_mid_step_redirect() -> void:
	var walk := _solo_walk()
	walk.move_to(Vector2i(3, 3))
	walk.advance(0.1)
	var before := walk.position
	var redirect := Vector2i(-2, -2)
	walk.move_to(redirect)
	var continuous := before.x > 0.0 and before.x < 1.0 and walk.position == before
	walk.advance(0.05)
	var reversed := walk.position.is_equal_approx(before * 0.5)
	walk.advance(2.0)
	var reached_redirect := _at_rest(walk, redirect)
	var recovery := Vector2i(0, -2)
	walk.move_to(recovery)
	walk.advance(1.0)
	_record(continuous and reversed and reached_redirect and _at_rest(walk, recovery),
		"Mid-step redirect reverses without snapping and accepts the next walk")


func _check_grid_boundary() -> void:
	var walk := _solo_walk()
	var corner := Vector2i(32, -32)
	walk.move_to(corner)
	walk.advance(0.1)
	walk.move_to(Vector2i(33, -32))
	walk.move_to(Vector2i(32, -33))
	var kept_destination := walk.destination == corner and walk.is_moving()
	walk.advance(20.0)
	_record(kept_destination and _at_rest(walk, corner),
		"The corner tile is reachable and clicks beyond either edge preserve the route")


func _mount_game() -> Game:
	var game := MainScene.instantiate() as Game
	game.get_node("HUD").settings_path = _settings_path
	root.add_child(game)
	current_scene = game
	return game


func _reload_game() -> Game:
	var old_scene := current_scene
	current_scene = null
	old_scene.queue_free()
	await process_frame
	var game := _mount_game()
	await physics_frame
	return game


func _check_scene_input() -> void:
	var directory := OS.get_environment("TEMP")
	if directory.is_empty():
		directory = OS.get_environment("TMPDIR")
	if directory.is_empty():
		directory = "user://"
	_settings_path = directory.path_join("den-of-evil-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	var game := _mount_game()
	await physics_frame
	var target := Vector2i(2, -1)
	var screen := game.camera.unproject_position(Vector3(target.x, 0, target.y))
	_mouse_event(screen, MOUSE_BUTTON_RIGHT, true)
	_mouse_event(screen, MOUSE_BUTTON_RIGHT, false)
	_mouse_event(screen, MOUSE_BUTTON_LEFT, false)
	_record(_at_rest(game.walk, Vector2i.ZERO), "Right click and left release leave the player idle")

	_mouse_event(screen, MOUSE_BUTTON_LEFT, true)
	_mouse_event(screen, MOUSE_BUTTON_LEFT, false)
	var accepted := game.walk.destination == target and game.walk.is_moving()
	await _wait_for_walk(game)
	var expected := Vector3(target.x, 0, target.y)
	_record(root.get_visible_rect().has_point(screen) and accepted and _at_rest(game.walk, target)
		and game.player.position.is_equal_approx(expected),
		"Left click through the main viewport moves the figure to the selected tile")
	await _check_camera_input(game)
	await _check_orbit_input(game)
	await _check_remapped_orbit(game)


func _check_camera_input(game: Game) -> void:
	# The headless display can start at the window minimum.
	root.size = Vector2i(1280, 720)
	await process_frame
	var original_size := root.get_visible_rect().size
	var base_pixels := _camera_scale(game.camera)
	var hud_transform := game.fps_label.get_global_transform_with_canvas()
	var hud_font_size := game.fps_label.get_theme_font_size("font_size")
	root.size = Vector2i(600, 400)
	await process_frame
	var small_area := root.get_visible_rect()
	var small_pixels := _camera_scale(game.camera)
	_record(original_size == Vector2(1280, 720) and small_area.size == Vector2(600, 400)
		and is_equal_approx(base_pixels, 72.0) and is_equal_approx(small_pixels, base_pixels),
		"Resizing changes the visible extent at constant world scale (%s to %s, %s to %s px/unit)"
		% [original_size, small_area.size, base_pixels, small_pixels])

	var first_target := Vector2i(0, -2)
	var first_screen := game.camera.unproject_position(Vector3(first_target.x, 0, first_target.y))
	_mouse_event(first_screen, MOUSE_BUTTON_LEFT, true)
	_mouse_event(first_screen, MOUSE_BUTTON_LEFT, false)
	var pointer := small_area.get_center()
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, true, 0.5)
	var zoomed_pixels := _camera_scale(game.camera)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, false, 0.5)
	var release_preserved_zoom := is_equal_approx(_camera_scale(game.camera), zoomed_pixels)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_DOWN, true, 0.5)
	var reversed_zoom := is_equal_approx(_camera_scale(game.camera), base_pixels)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, true)
	var increased_pixels := _camera_scale(game.camera)
	root.size = Vector2i(900, 540)
	await process_frame
	_record(is_equal_approx(zoomed_pixels, base_pixels * (1.0 + 12.5 / 512.0))
		and is_equal_approx(increased_pixels, base_pixels * (1.0 + 25.0 / 512.0))
		and release_preserved_zoom and reversed_zoom and root.get_visible_rect().size.y == 540
		and is_equal_approx(_camera_scale(game.camera), increased_pixels)
		and game.walk.destination == first_target and game.walk.is_moving()
		and game.fps_label.get_global_transform_with_canvas().is_equal_approx(hud_transform)
		and game.fps_label.get_theme_font_size("font_size") == hud_font_size,
		"Wheel zoom adds 25/512 of default scale per notch, persists through resize, and leaves HUD and walk intact")

	var redirect := Vector2i(2, 1)
	var next_screen := game.camera.unproject_position(Vector3(redirect.x, 0, redirect.y))
	_mouse_event(next_screen, MOUSE_BUTTON_LEFT, true)
	_mouse_event(next_screen, MOUSE_BUTTON_LEFT, false)
	await _wait_for_walk(game)
	_record(root.get_visible_rect().has_point(next_screen) and _at_rest(game.walk, redirect),
		"Tile picking uses the resized and zoomed camera")

	await _check_close_zoom(game, base_pixels)


func _check_close_zoom(game: Game, base_pixels: float) -> void:
	const TICKS_TO_OLD_LIMIT := (896.0 - 512.0) / 25.0
	root.size = Vector2i(1280, 720)
	await process_frame
	var pointer := root.get_visible_rect().get_center()
	var camera := game.camera
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_DOWN, true)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, true, TICKS_TO_OLD_LIMIT)
	var old_limit_pixels := _camera_scale(camera)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, true, 0.25)
	var closer_pixels := _camera_scale(camera)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_DOWN, true, 0.5)
	var below_limit_pixels := _camera_scale(camera)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, true, 0.5)
	var crossed_back := is_equal_approx(_camera_scale(camera), closer_pixels)
	_record(is_equal_approx(old_limit_pixels, base_pixels * 896.0 / 512.0)
		and closer_pixels > old_limit_pixels and below_limit_pixels < old_limit_pixels and crossed_back,
		"Fractional wheel input crosses the previous zoom limit in either direction")

	for tick in range(12):
		_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, true)
	var max_pixels := _camera_scale(camera)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, true, 100.0)
	_record(is_equal_approx(max_pixels, base_pixels * 4.0)
		and is_equal_approx(_camera_scale(camera), max_pixels),
		"Twelve extra wheel notches reach the closest view and more scrolling leaves it there")

	var nearby := game.walk.tile + Vector2i.UP
	var selected := _click_tile(game, nearby)
	await _wait_for_walk(game)
	_record(selected and _at_rest(game.walk, nearby) and is_equal_approx(_camera_scale(camera), max_pixels),
		"A nearby tile stays selectable at maximum zoom and the camera follows the walk")

	var tilt_to_low := (MIN_PITCH - _camera_angles(camera).y) / DEGREES_PER_CAMERA_UNIT
	_drag(pointer, Vector2(0, tilt_to_low))
	root.size = Vector2i(600, 400)
	await process_frame
	var short_view := root.get_visible_rect()
	var short_scale := _camera_scale(camera)
	var feet := game.player.global_position
	var head := feet + Vector3.UP * 1.8
	var fits := short_view.has_point(camera.unproject_position(feet)) \
		and short_view.has_point(camera.unproject_position(head))
	root.size = Vector2i(1280, 720)
	await process_frame
	var regained_close_up := is_equal_approx(_camera_scale(camera), max_pixels)
	root.size = Vector2i(600, 400)
	await process_frame
	_mouse_event(short_view.get_center(), MOUSE_BUTTON_WHEEL_DOWN, true)
	var backed_out := _camera_scale(camera) < short_scale
	root.size = Vector2i(1280, 720)
	await process_frame
	_drag(pointer, Vector2(0, -tilt_to_low))
	_record(short_view.size == Vector2(600, 400) and fits and backed_out and regained_close_up
		and short_scale > old_limit_pixels and short_scale < max_pixels,
		"The short window frames the hero, scrolls out immediately, and restores the close-up on resize")

	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_DOWN, true, 100.0)
	var min_pixels := _camera_scale(camera)
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_UP, true, (512.0 - 128.0) / 25.0)
	_record(is_equal_approx(min_pixels, base_pixels * 128.0 / 512.0)
		and is_equal_approx(_camera_scale(camera), base_pixels),
		"Zooming back out still reaches the previous wide limit and default scale")


func _check_orbit_input(game: Game) -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	var pointer := root.get_visible_rect().get_center()
	var camera := game.camera
	var mode := Input.mouse_mode
	var start := _camera_angles(camera)
	var first := game.walk.tile + Vector2i.ONE
	var first_selected := _click_tile(game, first)
	_mouse_event(pointer, MOUSE_BUTTON_MIDDLE, true)
	_mouse_motion(Vector2(360, 100))
	_click_tile(game, game.walk.tile)
	var dragged := _camera_angles(camera)
	_record(first_selected and game.walk.destination == first and game.walk.is_moving()
		and camera.dragging
		and dragged.distance_to(start + Vector2(-360, 100) * DEGREES_PER_CAMERA_UNIT) < 0.01,
		"Rightward drag decreases yaw, downward drag increases tilt, and drag preserves the walk")
	_mouse_event(pointer, MOUSE_BUTTON_MIDDLE, false)
	_mouse_motion(Vector2(20, 20))
	_record(not camera.dragging and Input.mouse_mode == mode and game.walk.destination == first
		and _camera_angles(camera).distance_to(dragged) < 0.01,
		"Middle release restores the input mode and motion without a drag does not orbit")

	var scale := _camera_scale(camera)
	_drag(pointer, Vector2(0, -1000))
	var low := Vector2i(0, 2)
	var low_ok := absf(_camera_angles(camera).y - MIN_PITCH) < 0.01
	var low_selected := _click_tile(game, low)
	var sky := Vector2(pointer.x, 8.0)
	_mouse_event(sky, MOUSE_BUTTON_LEFT, true)
	_mouse_event(sky, MOUSE_BUTTON_LEFT, false)
	_record(low_ok and low_selected and camera.projection == Camera3D.PROJECTION_PERSPECTIVE
		and is_equal_approx(_camera_scale(camera), scale)
		and root.get_visible_rect().size == Vector2(1280, 720) and camera.project_ray_normal(sky).y > 0.0
		and game.walk.destination == low and game.walk.is_moving(),
		"22.5° tilt retains perspective scale and the walk survives a click above the horizon")

	_drag(pointer, Vector2(0, 1000))
	var before := camera.global_basis.x
	var full_turn_ok := true
	for quarter in range(1, 5):
		_drag(pointer, Vector2(512, 0))
		full_turn_ok = full_turn_ok and camera.global_basis.x.distance_to(
			before.rotated(Vector3.UP, -quarter * PI / 2.0)) < 0.001
	var high := game.walk.tile + Vector2i(-1, -1)
	var high_ok := (camera.global_basis.z.distance_to(Vector3.UP) < 0.001
		and full_turn_ok and camera.projection == Camera3D.PROJECTION_PERSPECTIVE
		and is_equal_approx(_camera_scale(camera), scale) and game.walk.destination == low)
	var high_selected := _click_tile(game, high)
	await _wait_for_walk(game)
	_record(high_ok and high_selected and _at_rest(game.walk, high),
		"Straight-down view accepts a full turn at constant perspective scale and picks a new tile")

	var overhead_heading := camera.global_basis.x
	_drag(pointer, Vector2(0, -150))
	var kept_heading := camera.global_basis.x.distance_to(overhead_heading) < 0.001
	var before_keys := _camera_angles(camera)
	_key_event(KEY_RIGHT, true)
	_key_event(KEY_DOWN, true)
	for tick in range(8):
		await physics_frame
	var after_keys := _camera_angles(camera)
	_key_event(KEY_RIGHT, false)
	_key_event(KEY_DOWN, false)
	for tick in range(24):
		await physics_frame
	var after_coast := _camera_angles(camera)
	for tick in range(4):
		await physics_frame
	_record(kept_heading and absf(before_keys.y - (90.0 - 150.0 * DEGREES_PER_CAMERA_UNIT)) < 0.01
		and wrapf(after_keys.x - before_keys.x, -180.0, 180.0) < -3.0
		and after_keys.y > before_keys.y + 2.0 and _at_rest(game.walk, high)
		and _camera_angles(camera).distance_to(after_coast) < 0.01,
		"Tilting back preserves heading, and arrow motion settles on release without walking")

	_key_event(KEY_RIGHT, true)
	_key_event(KEY_DOWN, true)
	_mouse_event(pointer, MOUSE_BUTTON_MIDDLE, true)
	root.focus_exited.emit()
	for tick in range(3):
		await physics_frame
	_key_event(KEY_RIGHT, false)
	_key_event(KEY_DOWN, false)
	_record(_at_rest(game.walk, high)
		and _camera_angles(camera).distance_to(after_coast) < 0.01 and not camera.dragging
		and Input.mouse_mode == mode,
		"Focus loss clears held keys and restores the pointer mode")


func _check_remapped_orbit(game: Game) -> void:
	const ACTION := &"camera_orbit_right"
	if not InputMap.has_action(ACTION):
		_record(false, "Right orbit is available for remapping in InputMap")
		return
	var camera := game.camera
	var start := _camera_angles(camera)
	var original := InputMap.action_get_events(ACTION)
	var binding := InputEventKey.new()
	binding.keycode = KEY_K
	InputMap.action_erase_events(ACTION)
	InputMap.action_add_event(ACTION, binding)
	_key_event(KEY_RIGHT, true)
	for tick in range(8):
		await physics_frame
	_key_event(KEY_RIGHT, false)
	var unbound := _camera_angles(camera).distance_to(start) < 0.01

	var sink := Control.new()
	sink.focus_mode = Control.FOCUS_ALL
	game.hud.add_child(sink)
	sink.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey:
			sink.accept_event())
	sink.grab_focus()
	_key_event(KEY_K, true)
	for tick in range(8):
		await physics_frame
	_key_event(KEY_K, false)
	var consumed := _camera_angles(camera).distance_to(start) < 0.01

	sink.release_focus()
	_key_event(KEY_K, true)
	for tick in range(8):
		await physics_frame
	var moved := wrapf(_camera_angles(camera).x - start.x, -180.0, 180.0) < -3.0
	sink.grab_focus()
	_key_event(KEY_K, false)
	for tick in range(22):
		await physics_frame
	var stopped := _camera_angles(camera)
	for tick in range(8):
		await physics_frame
	var settled := _camera_angles(camera).distance_to(stopped) < 0.01

	sink.queue_free()
	InputMap.action_erase_events(ACTION)
	for event in original:
		InputMap.action_add_event(ACTION, event)
	_record(unbound and consumed and moved and settled and not game.walk.is_moving(),
		"Remapped orbit starts only with an unhandled press and stops even when GUI consumes release")


func _check_yard_and_settings() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("display", "debug_overlay", false)
	var legacy_saved := legacy.save(_settings_path) == OK
	var game := await _reload_game()
	_record(legacy_saved and not game.hud.grid_toggle.button_pressed
		and game.grid.get_shader_parameter("show_grid") == false,
		"Grid honors a legacy Debug overlay preference")
	_record(game.hud.grid_opacity.value == 100.0 and game.grid.get_shader_parameter("grid_opacity") == 1.0,
		"Profiles without a grid opacity preference keep the original grid strength")
	var blockers := game.yard.cells
	_check_route_cost(blockers, Vector2i(-5, 0), Vector2i(-5, -4), 10.0 + 2.0 * sqrt(2.0),
		"H bays connect by a shortest detour around the crossbar")
	_check_route_cost(blockers, Vector2i.ZERO, Vector2i(0, 4), 4.0, "One-tile pillar gap stays open")
	_check_route_cost(blockers, Vector2i(3, 0), Vector2i(4, -1), 6.0,
		"Touching rocks do not admit a diagonal")
	var one_side := {Vector2i(1, 0): true}
	_check_route_cost(one_side, Vector2i.ZERO, Vector2i.ONE, 2.0,
		"Even a blocker on one side prevents a diagonal cut")

	var walk := _solo_walk(one_side)
	walk.move_to(Vector2i(1, 0))
	var stayed := _at_rest(walk, Vector2i.ZERO)
	walk.move_to(Vector2i(0, 2))
	walk.advance(2.0)
	walk.move_to(Vector2i.ZERO)
	walk.advance(0.025)
	var before := walk.position
	walk.move_to(Vector2i(1, 0))
	var reversed := walk.destination == Vector2i(1, 1) and walk.position == before
	walk.advance(0.013)
	reversed = reversed and walk.position.y > before.y
	walk.advance(2.0)
	_record(stayed and reversed and _at_rest(walk, Vector2i(1, 1)),
		"Blocked clicks can stay put, and a mid-step fallback pays the partial cost without snapping")

	var sealed := blockers.duplicate()
	sealed[Vector2i(1, -3)] = &"wall"
	var sealed_walk := _solo_walk(sealed)
	var near := Vector2i(1, -2)
	sealed_walk.move_to(Vector2i(1, -5))
	sealed_walk.advance(10.0)
	_record(_at_rest(sealed_walk, near), "Sealed center picks the nearest exterior by distance and shortest walk")
	sealed_walk.move_to(Vector2i(1, -3))
	_record(_at_rest(sealed_walk, near), "Clicking the wall while at its nearest tile stays put")

	var far := Vector2i(1, -8)
	var far_interior := Vector2i(1, -6)
	var from_spawn := _solo_walk(sealed)
	from_spawn.move_to(far_interior)
	from_spawn.advance(10.0)
	sealed_walk.move_to(far_interior)
	var cost := _route_cost(near, sealed_walk.remaining_route(), sealed)
	sealed_walk.advance(10.0)
	_record(_at_rest(from_spawn, far) and is_equal_approx(cost, 12.0) and _at_rest(sealed_walk, far),
		"Far interior click favors the closer opposite edge even though it requires a longer walk")

	root.size = Vector2i(600, 400)
	await process_frame
	var pointer := root.get_visible_rect().get_center()
	_drag(pointer, Vector2(0, 1000))
	_mouse_event(pointer, MOUSE_BUTTON_WHEEL_DOWN, true, 9.0)
	var target := Vector2i(2, -1)
	var accepted := _click_tile(game, target)
	_record(accepted and game.route.visible and _ribbon_matches_route(game),
		"Ground click starts a route with matching ribbon geometry")
	await _check_escape_settings(game)
	await _check_settings(game, target)
	await _wait_for_walk(game)
	_record(_at_rest(game.walk, target) and not game.route.visible,
		"Resumed walk arrives at its destination and clears the route ribbon")

	game = await _reload_game()
	_record(legacy.load(_settings_path) == OK and legacy.get_value("display", "debug_overlay") == false
		and legacy.get_value("display", "grid") == true and game.hud.grid_toggle.button_pressed
		and game.hud.fps_counter.button_pressed and not game.hud.route_line.button_pressed
		and _displays_match(game, true, true, false),
		"Saved Grid preference takes precedence over the legacy value and other toggles reload independently")
	_record(game.hud.grid_opacity.value == GRID_OPACITY_RATIO * 100.0
		and _grid_opacity_matches(game, GRID_OPACITY_RATIO),
		"Reloading Settings restores the saved Grid opacity and applies it to the terrain")
	if OS.is_debug_build():
		var collision := game.hud.get_node_or_null("%ActorCollision") as CheckButton
		_record(collision != null and collision.button_pressed and game.walk.block_actors,
			"Reloading the game restores actor collision for the new session")
	_record(legacy.get_value("display", "player_outline", true) == false
		and not game.hud.player_outline.button_pressed and _outline_matches(game, false),
		"Reloading preferences keeps the player outline off")
	_record(legacy.get_value("display", "pixel_textures", true) == false
		and not GraphicsFixture.plugin(game.hud.settings_tabs).pixel_textures.button_pressed,
		"Reloading preferences keeps Pixel textures off")
	var yard_grid := game.grid
	var village := game.manager.visit_map(&"ashwick").is_empty()
	var village_preference := not GraphicsFixture.plugin(game.hud.settings_tabs).pixel_textures.button_pressed
	var village_grid := game.grid
	var village_opacity := village_grid != yard_grid and _grid_opacity_matches(game, GRID_OPACITY_RATIO)
	var yard := game.manager.visit_map(&"test_yard").is_empty()
	_record(village and yard and village_preference and not GraphicsFixture.plugin(game.hud.settings_tabs).pixel_textures.button_pressed,
		"Travelling to Ashwick and back preserves the Pixel textures preference")
	_record(village and yard and village_opacity and game.grid != village_grid
		and _grid_opacity_matches(game, GRID_OPACITY_RATIO),
		"Travelling to Ashwick and back applies the saved opacity to each map's grid material")
	await _check_outline_after_restore(game)


func _check_escape_settings(game: Game) -> void:
	var position := game.walk.position
	var destination := game.walk.destination
	var route_revision := game.walk.route_revision
	var moving := game.walk.is_moving()
	_key_event(KEY_ESCAPE, true)
	await physics_frame
	await physics_frame
	_record(moving and _settings_state_matches(game, true) and game.hud.settings_tabs.current_tab == 0
		and game.walk.position == position and game.walk.destination == destination
		and game.walk.route_revision == route_revision,
		"Escape opens General settings, pauses the walk and keeps the original route")

	_key_event(KEY_ESCAPE, true, true)
	_key_event(KEY_ESCAPE, false)
	_record(_settings_state_matches(game, true) and game.walk.position == position,
		"Holding and releasing Escape leaves Settings open")

	_key_event(KEY_ESCAPE, true)
	_key_event(KEY_ESCAPE, false)
	await physics_frame
	await physics_frame
	_record(_settings_state_matches(game, false) and game.walk.position != position
		and game.walk.destination == destination and game.walk.route_revision == route_revision,
		"The next Escape closes Settings and resumes the original route")


func _check_settings(game: Game, destination: Vector2i) -> void:
	_click_control(game.hud.gear)
	await process_frame
	await process_frame
	var stopped_at := game.walk.position
	var viewport := root.get_visible_rect()
	var dialog := game.hud.panel.get_global_rect()
	var backdrop_point := Vector2((dialog.end.x + viewport.end.x) * 0.5, viewport.get_center().y)
	var backdrop: Control = game.hud.get_node("Backdrop")
	var backdrop_received_click := [false]
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			backdrop_received_click[0] = true)
	_mouse_event(backdrop_point, MOUSE_BUTTON_LEFT, true)
	_mouse_event(backdrop_point, MOUSE_BUTTON_LEFT, false)
	for tick in range(4):
		await physics_frame
	_record(_settings_state_matches(game, true) and root.min_size == Vector2i(600, 400)
		and _settings_centered(game.hud.panel) and dialog.size.x > viewport.size.x * 0.5
		and viewport.has_point(backdrop_point) and not dialog.has_point(backdrop_point)
		and backdrop_received_click[0]
		and game.walk.position == stopped_at and game.walk.destination == destination,
		"Settings opens as a broad centered dialog and the backdrop intercepts clicks during the pause")

	await _reveal_setting(game, game.hud.player_outline)
	_record(game.hud.player_outline.button_pressed and _outline_matches(game, true),
		"The player outline defaults to on with other preferences already stored")
	_click_control(game.hud.player_outline)
	_record(not game.hud.player_outline.button_pressed and _outline_matches(game, false)
		and _displays_match(game, false, true, true) and _settings_state_matches(game, true)
		and game.walk.position == stopped_at and game.walk.destination == destination,
		"Clicking Player outline removes the effect immediately while Settings keeps the walk paused")

	var tabs := game.hud.settings_tabs
	GraphicsFixture.click_tab(root, tabs, 1)
	await process_frame
	await process_frame
	var pixel := GraphicsFixture.plugin(tabs).pixel_textures
	_record(pixel.is_visible_in_tree() and pixel.button_pressed,
		"Pixel textures defaults to on with other preferences already stored")
	var before := game.manager.snapshot()
	var collision_before := game.walk.block_actors
	_click_control(pixel)
	var preferences := ConfigFile.new()
	_record(not pixel.button_pressed and preferences.load(_settings_path) == OK
		and preferences.get_value("display", "pixel_textures", true) == false
		and _displays_match(game, false, true, true) and _outline_matches(game, false)
		and game.walk.block_actors == collision_before and _settings_state_matches(game, true)
		and game.manager.snapshot() == before and game.walk.position == stopped_at
		and game.walk.destination == destination,
		"Disabling Pixel textures saves the preference immediately and leaves the paused route and other settings alone")

	GraphicsFixture.click_tab(root, tabs, 0)
	await _reveal_setting(game, game.hud.grid_toggle)
	_click_control(game.hud.grid_toggle)
	var grid_on := _displays_match(game, true, true, true)
	await _check_grid_opacity(game)
	_click_control(game.hud.grid_toggle)
	var grid_off := _displays_match(game, false, true, true)
	var opacity_hidden := not game.hud.grid_opacity.is_visible_in_tree()
	_click_control(game.hud.grid_toggle)
	await _reveal_setting(game, game.hud.fps_counter)
	_record(opacity_hidden and game.hud.grid_opacity.is_visible_in_tree()
		and game.hud.grid_opacity.value == GRID_OPACITY_RATIO * 100.0
		and _grid_opacity_matches(game, GRID_OPACITY_RATIO),
		"Turning Grid off hides opacity and turning it back on restores the selected strength")
	_click_control(game.hud.fps_counter)
	var fps_independent := _displays_match(game, true, false, true)
	_click_control(game.hud.route_line)
	var route_independent := _displays_match(game, true, false, false)
	_click_control(game.hud.route_line)
	var route_reenabled := _displays_match(game, true, false, true)
	_click_control(game.hud.route_line)
	_click_control(game.hud.fps_counter)
	_record(grid_on and grid_off and fps_independent and route_independent and route_reenabled
		and _displays_match(game, true, true, false) and _outline_matches(game, false) and not pixel.button_pressed,
		"Grid, FPS counter, Route line, Player outline and Pixel textures act independently")

	if OS.is_debug_build():
		var collision := game.hud.get_node_or_null("%ActorCollision") as CheckButton
		var enabled := collision != null and collision.is_visible_in_tree() and collision.button_pressed \
			and game.walk.block_actors
		if enabled:
			await _reveal_setting(game, collision)
			_click_control(collision)
			var disabled := not collision.button_pressed and not game.walk.block_actors \
				and _displays_match(game, true, true, false)
			await _reveal_setting(game, game.hud.grid_toggle)
			_click_control(game.hud.grid_toggle)
			var grid_independent := _displays_match(game, false, true, false) and not game.walk.block_actors
			_click_control(game.hud.grid_toggle)
			_record(disabled and grid_independent and _displays_match(game, true, true, false),
				"The debug Actor collision switch and Grid act independently")
		else:
			_record(false, "The debug Actor collision switch is visible and enabled at first use")

	var desktop_size := root.size
	var desktop_min := root.min_size
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(390, 844)
	await process_frame
	await process_frame
	var close: Button = game.hud.get_node("%Close")
	_record(root.size == Vector2i(390, 844) and _settings_centered(game.hud.panel)
		and game.hud.panel.get_global_rect().encloses(close.get_global_rect())
		and _settings_state_matches(game, true) and game.walk.position == stopped_at,
		"Resizing to portrait recenters the open dialog with Close available")
	_click_control(close)
	root.size = desktop_size
	root.min_size = desktop_min
	for tick in range(4):
		await physics_frame
	_record(_settings_state_matches(game, false) and game.walk.position != stopped_at
		and game.walk.destination == destination, "Close dismisses Settings and resumes the same route")

	_click_control(game.hud.gear)
	await process_frame
	await process_frame
	_click_control(game.hud.fps_counter)
	_click_control(game.hud.fps_counter)
	var focused := root.gui_get_focus_owner() == game.hud.fps_counter
	_key_event(KEY_ESCAPE, true)
	_key_event(KEY_ESCAPE, false)
	_record(focused and _settings_state_matches(game, false), "Escape dismisses Settings from a focused toggle")

	_click_control(game.hud.gear)
	var reopened := _settings_state_matches(game, true)
	_click_control(game.hud.gear)
	_record(reopened and _settings_state_matches(game, false), "Gear still opens and closes Settings")


func _check_grid_opacity(game: Game) -> void:
	var slider := game.hud.grid_opacity
	await _reveal_setting(game, slider)
	var level: Label = game.hud.get_node("%GridOpacity/Level")
	var snapshot := game.manager.snapshot()
	var route_revision := game.walk.route_revision
	var collision := game.walk.block_actors
	var bounds := slider.get_global_rect()
	var inset := slider.get_theme_icon("grabber").get_width() * 0.5
	var saved := ConfigFile.new()
	for ratio: float in [0.0, GRID_OPACITY_RATIO]:
		var x := lerpf(bounds.position.x + inset, bounds.end.x - inset, ratio)
		var point := Vector2(x, bounds.get_center().y)
		ViewportInput.hover(root, point)
		ViewportInput.click(root, point)
		var percentage := roundi(ratio * 100.0)
		_record(slider.value == percentage and level.text == "%d%%" % percentage
			and _grid_opacity_matches(game, ratio) and game.grid.get_shader_parameter("show_grid") == true
			and saved.load(_settings_path) == OK and saved.get_value("display", "grid_opacity", -1.0) == slider.value,
			"Clicking Grid opacity at %d%% previews and saves it without switching Grid off" % percentage)
	_record(_settings_state_matches(game, true) and game.manager.snapshot() == snapshot
		and game.walk.route_revision == route_revision and game.walk.block_actors == collision,
		"Changing Grid opacity leaves the paused checkpoint, route and actor collision alone")


func _grid_opacity_matches(game: Game, expected: float) -> bool:
	return is_equal_approx(game.grid.get_shader_parameter("grid_opacity"), expected)


func _settings_centered(panel: Control) -> bool:
	var viewport := root.get_visible_rect()
	var dialog := panel.get_global_rect()
	return viewport.encloses(dialog) and viewport.get_center().distance_to(dialog.get_center()) <= 1.0


func _check_outline_after_restore(game: Game) -> void:
	var saved := game.manager.snapshot()
	saved.location[2] = &"bridge"
	saved.location[3] = Vector2i(58, 5)
	var restored := game.manager.restore(saved).is_empty()
	_record(restored and _outline_matches(game, false),
		"Restoring on the raised bridge retains the disabled outline")
	if not restored:
		return
	var desktop_size := root.size
	var desktop_min := root.min_size
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(568, 320)
	await process_frame
	_click_control(game.hud.gear)
	await process_frame
	await process_frame
	var option := game.hud.player_outline
	var pixel := GraphicsFixture.plugin(game.hud.settings_tabs).pixel_textures
	var scroll := game.hud.settings_scroll
	var frame := game.hud.panel.get_global_rect()
	var footer := game.hud.save_exit.get_global_rect()
	_record(root.size == Vector2i(568, 320) and root.get_visible_rect().encloses(frame)
		and frame.encloses(footer) and frame.encloses(scroll.get_global_rect()) and _settings_state_matches(game, true),
		"The short landscape Settings dialog contains a scroll pane and fixed Save and Exit button")
	var music_volume := game.hud.music_volume.value
	var effects_volume := game.hud.effects_volume.value
	var scrolled := await _wheel_to_setting(scroll, game.hud.effects_volume)
	_record(scrolled and scroll.scroll_vertical > 0
		and game.hud.music_volume.value == music_volume and game.hud.effects_volume.value == effects_volume,
		"A mouse wheel reveals the lower Settings rows without changing either volume")
	var outline_revealed := await _wheel_to_setting(scroll, option)
	var point := option.get_global_rect().get_center()
	ViewportInput.touch(root, point, true)
	ViewportInput.touch(root, point, false)
	_record(outline_revealed and option.button_pressed and _outline_matches(game, true)
		and _settings_state_matches(game, true) and game.walk.layer == 1
		and _at_rest(game.walk, Vector2i(58, 5)),
		"A touch restores the material on the raised floor without moving the player")
	GraphicsFixture.click_tab(root, game.hud.settings_tabs, 1)
	await process_frame
	await process_frame
	var graphics_scroll := game.hud.settings_tabs.get_current_tab_control() as ScrollContainer
	var pixel_revealed := await _wheel_to_setting(graphics_scroll, pixel)
	point = pixel.get_global_rect().get_center()
	ViewportInput.touch(root, point, true)
	ViewportInput.touch(root, point, false)
	var preferences := ConfigFile.new()
	_record(pixel_revealed and pixel.button_pressed and preferences.load(_settings_path) == OK
		and preferences.get_value("display", "pixel_textures", false) == true
		and option.button_pressed and _outline_matches(game, true)
		and footer == game.hud.save_exit.get_global_rect()
		and _settings_state_matches(game, true) and _at_rest(game.walk, Vector2i(58, 5)),
		"On Graphics, tapping Pixel textures saves it with Save and Exit fixed and the player still paused")
	_click_control(game.hud.gear)
	root.size = desktop_size
	root.min_size = desktop_min


func _reveal_setting(game: Game, option: Control) -> void:
	game.hud.settings_scroll.ensure_control_visible(option)
	await process_frame
	await process_frame


func _wheel_to_setting(scroll: ScrollContainer, option: Control) -> bool:
	var clip := scroll.get_global_rect()
	for step in 16:
		var bounds := option.get_global_rect()
		if clip.encloses(bounds):
			return option.is_visible_in_tree()
		var direction := MOUSE_BUTTON_WHEEL_UP if bounds.position.y < clip.position.y else MOUSE_BUTTON_WHEEL_DOWN
		var pointer := clip.get_center()
		_mouse_event(pointer, direction, true)
		_mouse_event(pointer, direction, false)
		await process_frame
		await process_frame
	return false


func _outline_matches(game: Game, enabled: bool) -> bool:
	var parts := game.figure.find_children("*", "MeshInstance3D", true, false)
	if parts.is_empty():
		return false
	for part: MeshInstance3D in parts:
		if (part.material_overlay != null) != enabled:
			return false
	return true


func _settings_state_matches(game: Game, open: bool) -> bool:
	return paused == open and game.hud.panel.visible == open and game.hud.gear.button_pressed == open \
		and game.hud.get_node("Backdrop").visible == open


func _displays_match(game: Game, grid: bool, fps: bool, line: bool) -> bool:
	return (game.grid.get_shader_parameter("show_grid") == grid
		and game.fps_label.visible == fps and game.route.visible == line)


func _click_control(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	_mouse_event(point, MOUSE_BUTTON_LEFT, true)
	_mouse_event(point, MOUSE_BUTTON_LEFT, false)


func _ribbon_matches_route(game: Game) -> bool:
	if game.route.mesh.get_surface_count() != 1:
		return false
	var steps := game.walk.remaining_route()
	var vertices: PackedVector3Array = game.route.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if vertices.size() != 2 * (steps.size() + 1):
		return false
	for index in range(steps.size()):
		var center := (vertices[2 * index + 2] + vertices[2 * index + 3]) / 2.0
		if not Vector2(center.x, center.z).is_equal_approx(Vector2(steps[index])):
			return false
	return true


func _check_route_cost(blockers: Dictionary, start: Vector2i, end: Vector2i,
		expected: float, label: String) -> void:
	var walk := _solo_walk(blockers)
	walk.move_to(start)
	walk.advance(40.0)
	var reached_start := _at_rest(walk, start)
	walk.move_to(end)
	var cost := _route_cost(start, walk.remaining_route(), blockers)
	walk.advance(40.0)
	_record(reached_start and is_equal_approx(cost, expected) and _at_rest(walk, end), label)


func _route_cost(start: Vector2i, route: Array[Vector2i], blockers: Dictionary) -> float:
	var previous := start
	var cost := 0.0
	for tile in route:
		var step := tile - previous
		if blockers.has(tile) or maxi(absi(step.x), absi(step.y)) != 1:
			return INF
		if step.x != 0 and step.y != 0:
			if blockers.has(previous + Vector2i(step.x, 0)) or blockers.has(previous + Vector2i(0, step.y)):
				return INF
		cost += step.length()
		previous = tile
	return cost


func _camera_angles(camera: Camera3D) -> Vector2:
	var right := camera.global_basis.x
	var rear := camera.global_basis.z
	return Vector2(rad_to_deg(atan2(-right.z, right.x)), rad_to_deg(asin(clampf(rear.y, -1.0, 1.0))))


func _click_tile(game: Game, tile: Vector2i) -> bool:
	var screen := game.camera.unproject_position(Vector3(tile.x, 0, tile.y))
	_mouse_event(screen, MOUSE_BUTTON_LEFT, true)
	_mouse_event(screen, MOUSE_BUTTON_LEFT, false)
	return root.get_visible_rect().has_point(screen) and game.walk.destination == tile


func _drag(pointer: Vector2, relative: Vector2) -> void:
	_mouse_event(pointer, MOUSE_BUTTON_MIDDLE, true)
	_mouse_motion(relative)
	_mouse_event(pointer, MOUSE_BUTTON_MIDDLE, false)


func _mouse_motion(relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = relative
	root.push_input(event, true)


func _key_event(keycode: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = pressed
	event.echo = echo
	root.push_input(event)


func _wait_for_walk(game: Game) -> void:
	for tick in range(360):
		if not game.walk.is_moving():
			break
		await physics_frame
	await process_frame
	await process_frame


func _camera_scale(camera: Camera3D) -> float:
	var pivot := (camera.get_parent() as Node3D).global_position + Vector3(0, 0.9, 0)
	var origin := camera.unproject_position(pivot)
	return origin.distance_to(camera.unproject_position(pivot + camera.global_basis.x))


func _mouse_event(screen: Vector2, button: MouseButton, pressed: bool, factor := 1.0) -> void:
	ViewportInput.mouse_button(root, screen, button, pressed, factor)


func _solo_walk(blockers: Dictionary = {}) -> GridWalk:
	return GridWalk.new(GridGraph.new(blockers, {}, {}))


func _at_rest(walk: GridWalk, tile: Vector2i) -> bool:
	return walk.tile == tile and walk.position == Vector2(tile) and not walk.is_moving()


func _record(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
