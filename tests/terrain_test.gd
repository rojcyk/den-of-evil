extends SceneTree
## Run with Godot --headless --path . --script res://tests/terrain_test.gd after importing the project.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const MainScene := preload("res://game/main.tscn")
const Ground := preload("res://game/world/ground.gd")
const Terrain := preload("res://game/world/terrain.glb")
const MapInstance := preload("res://game/world/map_instance.gd")
const YardScene := preload("res://tests/fixtures/test_yard.tscn")
const Inventory := preload("res://game/items/inventory.gd")
const World := preload("res://game/world/world_simulation.gd")
const Chest := preload("res://game/world/chest.gd")
const ViewportInput := preload("res://tests/viewport_input.gd")

const YARD_BOUNDS := Rect2i(-32, -32, 65, 65)
const TRIANGLE_POINTS := [Vector2(-7.625, -4.875), Vector2(-7.875, -4.625)]
const TRIANGLE_HEIGHTS := [0.1517228, 0.1433197]
const HEIGHT_TOLERANCE := 0.0001
const VERTEX_TOLERANCE := 0.000001
const STEP := 1.0 / 60.0

var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_check_imported_terrain()
	_check_yard_instances()
	_check_yard_spawn()
	_check_offset_map_bounds()
	await _check_playable_yard()
	print("Terrain tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_imported_terrain() -> void:
	var imported := Terrain.instantiate()
	var ground := imported as Ground
	_record(ground != null and ground.bounds == YARD_BOUNDS,
		"The imported terrain declares the 65 by 65 yard footprint before entering the scene tree")
	var shape := _terrain_shape(imported)
	_record(shape != null and shape.map_width == 131 and shape.map_depth == 131,
		"The imported terrain already carries the baked half-tile heightmap collider")

	if ground and ground.bounds == YARD_BOUNDS:
		var matches := true
		for i in TRIANGLE_POINTS.size():
			matches = matches and absf(ground.height_at(TRIANGLE_POINTS[i]) - TRIANGLE_HEIGHTS[i]) < HEIGHT_TOLERANCE
		_record(matches, "Heights on both authored triangle planes are available before entering the scene tree")
		var rendered := ground.get_node("Terrain") as MeshInstance3D
		var vertices: PackedVector3Array = rendered.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var matching_vertices := 0
		for vertex in vertices:
			if absf(ground.height_at(Vector2(vertex.x, vertex.z)) - vertex.y) < VERTEX_TOLERANCE:
				matching_vertices += 1
		_record(not vertices.is_empty() and matching_vertices == vertices.size(),
			"Imported heights match the render mesh at full precision (%d of %d vertices)" %
			[matching_vertices, vertices.size()])
	imported.free()


func _check_yard_instances() -> void:
	var first := YardScene.instantiate() as MapInstance
	var second := YardScene.instantiate() as MapInstance
	var first_ground := first.ground.regions[&"yard"]
	var second_ground := second.ground.regions[&"yard"]
	var first_shape := _terrain_shape(first_ground)
	_record(first_shape != null and first_shape == _terrain_shape(second_ground),
		"Two yard instances share the imported terrain collision resource")

	var stock := second.chest.contents.quantity_at(0)
	first.chest.contents.add(&"coins", 25)
	var keys := Inventory.new(1)
	keys.add(&"chest_key", 1)
	var unlocked := first.chest.perform_for(&"Unlock", keys).success
	first.chest.perform(&"Open")
	second_ground.grid.set_shader_parameter("show_grid", true)
	first_ground.grid.set_shader_parameter("show_grid", false)
	_record(unlocked and first.chest.is_open and not second.chest.is_open and second.chest.locked
		and first.chest.contents.quantity_at(0) == stock + 25 and second.chest.contents.quantity_at(0) == stock
		and first_ground.grid.get_shader_parameter("show_grid") == false
		and second_ground.grid.get_shader_parameter("show_grid") == true,
		"Each yard instance has independent chest and grid settings")
	first.free()
	second.free()


func _terrain_shape(terrain: Node) -> HeightMapShape3D:
	for shape: CollisionShape3D in terrain.find_children("*", "CollisionShape3D", true, false):
		if shape.get_parent() is StaticBody3D and shape.shape is HeightMapShape3D and not shape.disabled:
			return shape.shape as HeightMapShape3D
	return null


func _check_yard_spawn() -> void:
	var yard := YardScene.instantiate() as MapInstance
	var ground := yard.ground.regions[&"yard"]
	var world := yard.create_simulation()
	_record(yard.startup_error(world.grid).is_empty(), "The authored yard spawn passes validation")
	for sample: Array in [
		[ground.bounds.end, "outside the map"],
		[yard.placements[&"east_rock"].tile, "on a rock"],
		[yard.chest.tile, "on the chest"],
		[yard.placements[&"stone_door"].tile, "in the closed stone doorway"],
	]:
		yard.spawn = sample[0]
		_record(yard.startup_error(world.grid).contains("spawn"),
			"Yard validation rejects a spawn %s" % sample[1])
	yard.spawn = yard.placements[&"house_door"].tile
	_record(yard.startup_error(world.grid).is_empty(), "A thin house door leaves its tile available for spawning")
	yard.free()


func _check_offset_map_bounds() -> void:
	var bounds := Rect2i(31, -2, 4, 3)
	var chest := Chest.new(Vector2i(34, -2))
	var world := World.new({}, {}, {}, [chest], bounds)
	var walker := world.add_actor(bounds.position)
	var far_corner := bounds.end - Vector2i.ONE
	var exterior := bounds.position + Vector2i.LEFT
	var requested := walker.move_to(far_corner)
	for tick in 120:
		world.advance(STEP)
	_record(requested and walker.walk.tile == far_corner and not walker.walk.is_moving()
		and world.pick(far_corner).ground and not world.pick(exterior).ground,
		"An offset map reaches its own last tile and excludes floor beyond its edges")

	var approaching := walker.interact(chest, &"Open") and walker.walk.is_moving()
	var ignored := not walker.move_to(exterior)
	for tick in 120:
		world.advance(STEP)
	_record(approaching and ignored and chest.is_open and walker.walk.tile == chest.tile + chest.facing,
		"A point outside the current map leaves the queued chest approach intact")


func _check_playable_yard() -> void:
	var game := MainScene.instantiate() as Game
	var hud := game.get_node("HUD")
	var settings_path := "user://den-of-evil-terrain-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	hud.settings_path = settings_path
	root.size = Vector2i(1280, 720)
	root.add_child(game)
	current_scene = game
	await physics_frame
	await process_frame

	_record(game.yard.is_ancestor_of(game.ground) and game.ground.regions[&"yard"].bounds == YARD_BOUNDS
		and game.walk.tile == game.yard.spawn and game.world.grid.has_floor(Vector2i(32, 32))
		and not game.world.grid.has_floor(Vector2i(33, 32)),
		"The playable yard owns its terrain and supplies its spawn and map boundary")
	_record(game.hud.get_node_or_null("%UnevenTerrain") == null and game.elevation.is_visible_in_tree(),
		"Elevation stays visible on the authored map without a terrain settings switch")

	var matches := true
	for point: Vector2 in TRIANGLE_POINTS + [Vector2(0, 9), Vector2(0, 16), Vector2(32.49, 0), Vector2(-32.49, 0)]:
		var hit := _ground_ray(game, point)
		var collider := hit.get("collider") as Node
		if not collider or not game.ground.is_ancestor_of(collider):
			matches = false
			continue
		matches = matches and absf(hit.position.y - game.ground.height_at(point)) < HEIGHT_TOLERANCE
	_record(matches and _ground_ray(game, Vector2(32.51, 0)).is_empty(),
		"Ground rays match baked slope heights up to the map edge and miss beyond it")

	var low := Vector2i(0, 9)
	var high := Vector2i(0, 16)
	var crossed_slope := await _walk_to(game, low)
	crossed_slope = crossed_slope and game.player.position.y < -0.5
	var near := Vector2i(0, 10)
	var near_height := game.ground.height_at(Vector2(near))
	var screen := game.camera.unproject_position(Vector3(near.x, near_height, near.y))
	ViewportInput.touch(root, screen, true)
	ViewportInput.touch(root, screen, false)
	var tapped := root.get_visible_rect().has_point(screen) and game.walk.destination == near
	var arrived := await _wait_for_walk(game, near)
	_record(crossed_slope and tapped and arrived,
		"The avatar follows the baked slope and touching a nearby slope tile selects and reaches it")
	var reached_high := await _walk_to(game, high)
	reached_high = reached_high and game.player.position.y > 0.5
	var returned := await _walk_to(game, game.yard.spawn)
	_record(reached_high and returned, "The avatar follows the rise and can walk back to the authored spawn")

	current_scene = null
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(settings_path)


func _ground_ray(game: Game, point: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, 8, point.y), Vector3(point.x, -8, point.y))
	return game.get_world_3d().direct_space_state.intersect_ray(query)


func _walk_to(game: Game, tile: Vector2i) -> bool:
	var requested := game.actor.move_to(tile)
	var arrived := await _wait_for_walk(game, tile)
	return requested and arrived


func _wait_for_walk(game: Game, tile: Vector2i) -> bool:
	for tick in 300:
		if not game.walk.is_moving():
			break
		await physics_frame
	await physics_frame
	await process_frame
	await process_frame
	var expected := Vector3(tile.x, game.ground.height_at(Vector2(tile)), tile.y)
	return game.walk.tile == tile and not game.walk.is_moving() and game.player.position.is_equal_approx(expected)


func _record(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
