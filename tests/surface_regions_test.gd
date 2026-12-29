extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- surface_regions.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const MapInstance := preload("res://game/world/map_instance.gd")
const Definition := preload("res://game/world/map_definition.gd")
const Region := preload("res://game/world/map_region.gd")
const Ground := preload("res://game/world/ground.gd")
const World := preload("res://game/world/world_simulation.gd")
const Location := preload("res://game/world/world_location.gd")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const YARD_LAYOUT := "res://tests/fixtures/test_yard_layout.tres"
const APPROACH_MESH := "res://game/world/toll_approach.glb"
const WEST := &"tollhouse_west"
const EAST := &"tollhouse_east"
const STEP := 1.0 / 60.0
const EPS := 0.0001

var _game: Game
var _settings: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_settings = "user://surface-regions-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check_lazy_catalog()
	_check_invalid_regions()
	_check_sparse_navigation()
	await _check_playable_surface()
	for path in [_settings, _settings + ".doe", _settings + ".tscn"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("Surface regions tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_lazy_catalog() -> void:
	var mesh_was_unloaded := not ResourceLoader.has_cached(APPROACH_MESH)
	var layout := MapInstance.MAPS.definition_for(&"test_yard")
	_record(mesh_was_unloaded and layout and layout.regions.size() == 4
		and layout.regions[1].terrain_path == APPROACH_MESH and not ResourceLoader.has_cached(APPROACH_MESH),
		"Catalog definitions expose regional IDs and paths without loading the terrain scenes")


func _layout() -> Definition:
	return (load(YARD_LAYOUT) as Definition).duplicate_deep() as Definition


func _check_invalid_regions() -> void:
	var layout := _layout()
	layout.regions.clear()
	_reject(layout, "at least one terrain region", "A map without regions is rejected")
	layout = _layout()
	layout.regions[1].id = layout.regions[0].id
	_reject(layout, "Duplicate region ID", "Duplicate region IDs are rejected")
	layout = _layout()
	layout.regions[1].id = &"  "
	_reject(layout, "region needs an ID", "Blank region IDs are rejected")
	layout = _layout()
	layout.regions[1].terrain_path = "res://game/world/does-not-exist.glb"
	_reject(layout, "Select an imported terrain", "Missing terrain is rejected")
	layout = _layout()
	layout.regions[1].bounds.position += Vector2i.RIGHT
	_reject(layout, "matching terrain bounds", "Authored bounds must match imported geometry")
	layout = _layout()
	layout.regions[1].bounds = layout.regions[0].bounds
	layout.regions[1].terrain_path = layout.regions[0].terrain_path
	_reject(layout, "overlaps", "Distinct IDs cannot name overlapping terrain")
	layout = _layout()
	var entrance := _fixture_placement(&"gap", Placement.Kind.ENTRANCE, Vector2i(45, 0))
	layout.placements.append(entrance)
	_reject(layout, "footprint extends outside", "An entrance cannot stand in a gap within the surface bounds")
	layout = _layout()
	var wall := _fixture_placement(&"cross_gap", Placement.Kind.WALL, Vector2i(32, 0))
	wall.size = Vector2i(2, 1)
	layout.placements.append(wall)
	_reject(layout, "footprint extends outside", "A multi-tile footprint cannot start on ground and cover a gap")

	var imported := load(APPROACH_MESH) as PackedScene
	var altered := imported.instantiate() as Ground
	altered.heights[0] += 0.02
	var scene := PackedScene.new()
	var path := _settings + ".tscn"
	var stored := scene.pack(altered) == OK and ResourceSaver.save(scene, path) == OK
	altered.free()
	if _record(stored, "Build an isolated imported-height mismatch fixture"):
		layout = _layout()
		layout.regions[1].terrain_path = path
		_reject(layout, "mismatched seam", "Reject bad height samples at an endpoint of a partial shared edge")


func _fixture_placement(id: StringName, kind: Placement.Kind, tile: Vector2i) -> Placement:
	var placement := Placement.new()
	placement.id = id
	placement.kind = kind
	placement.tile = tile
	return placement


func _reject(layout: Definition, text: String, description: String) -> void:
	var map := MapInstance.new(layout)
	_record(map.load_error.contains(text) and map.get_child_count() == 0 and not map.ground, description)
	map.free()


func _check_sparse_navigation() -> void:
	var index := Region.Index.new()
	index.add(&"left", Rect2i(-4, -2, 4, 4))
	index.add(&"right", Rect2i(0, 0, 3, 4))
	var far := Vector2i(1_000_000, 1_000_000)
	index.add(&"far", Rect2i(far, Vector2i(2, 2)))
	_record(index.at(Vector2i(-1, -2)) == &"left" and index.at(Vector2i(0, -1)).is_empty()
		and index.covers(Rect2i(-1, 0, 2, 2)) and not index.covers(Rect2i(-1, -1, 2, 2))
		and index.at(far) == &"far" and index.bounds.has_point(Vector2i(1000, 1000)),
		"Signed offset regions share only their authored edge and do not fill the bounding rectangle")
	var scope := Location.Surface.new(&"fixture", &"fixture", &"ground")
	var world := World.new({}, {}, {}, [], index.bounds, scope, index)
	_record(world.grid.get_point_count() == index.tile_count and index.tile_count == 32
		and not world.grid.contains(Vector2i(1000, 1000)) and world.grid.has_floor(far),
		"Far-apart regions allocate navigation points only for authored tiles")
	_record(world.grid.connected(Vector2i(-1, 0), Vector2i(0, 0))
		and world.grid.connected(Vector2i(-1, 0), Vector2i(0, 1))
		and world.grid.connected(Vector2i(0, 1), Vector2i(-1, 0))
		and not world.grid.connected(Vector2i(-1, -1), Vector2i(0, 0))
		and world.grid.path(Vector2i(-4, 0), far).is_empty(),
		"Cardinal and legal diagonal links cross a partial edge without corner-cutting or bridging gaps")
	world.shutdown()

	var box := Chest.new(Vector2i(2, 0))
	world = World.new({}, {}, {}, [box], index.bounds, scope, index)
	var actor := world.add_actor(Vector2i(-4, -1))
	var rejected := world.add_actor(Vector2i(0, -1)) == null and world.pick_at(world.surface.at(Vector2i(0, -1))) == null
	var approached := actor.interact(box, &"Open") and actor.walk.is_moving()
	var goal := actor.destination.key()
	var ignored := not actor.move_to_location(world.surface.at(Vector2i(0, -1))) and actor.destination.key() == goal
	for tick in 220:
		world.advance(STEP)
	_record(approached and ignored and rejected and box.is_open and actor.walk.tile == Vector2i(2, 1),
		"Rejecting a destination or actor in an uncovered tile preserves the valid queued chest approach")
	world.shutdown()


func _check_playable_surface() -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _settings
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	current_scene = _game
	await _settle()
	if _record(_game.actor != null and _game.ground.regions.keys() == [&"yard"],
			"Only the original yard loads at spawn on the authored surface"):
		if _record(await _walk_to(Vector2i(30, 9)) and await _wait_for_regions(3)
				and await _walk_to(Vector2i(34, 9)) and await _wait_for_regions(4),
				"Approaching the road streams all three authored strips into the same surface"):
			await _run_traversal()
	current_scene = null
	_game.queue_free()
	await _settle()


func _wait_for_regions(count: int) -> bool:
	for frame in 600:
		if _game.ground.regions.size() == count and not _game.yard.streamer.busy():
			await _settle()
			return true
		await process_frame
	return false


func _run_traversal() -> void:
	var ground = _game.ground
	var world := _game.world
	_record(ground.coverage.tile_count == 5041 and not world.grid.contains(Vector2i(33, 1))
		and not world.grid.has_floor(Vector2i(81, 9)) and world.grid.has_floor(Vector2i(80, 9)),
		"The loaded surface keeps the original yard shape, three strips and gaps beside the road")
	var west := _game.yard.targets_by_id[WEST] as Door
	var east := _game.yard.targets_by_id[EAST] as Door
	var perimeter := 0
	var view_count := 0
	for x in range(46, 52):
		for z in range(7, 12):
			perimeter += _game.yard.walls.get(Vector2i(x, z), []).size()
	for child in _game.yard.find_children("*", "Node3D", true, false):
		if child is DoorView and child.target in [west, east]:
			view_count += 1
	_record(perimeter == 20 and view_count == 2 and world.has_target(west) and world.has_target(east)
		and _game.yard.ids_by_target[west] == WEST and _game.yard.ids_by_target[east] == EAST
		and _game.yard.placements.has(&"tollhouse"),
		"The spanning tollhouse has one authored identity, 20 wall sides and two unique interactive doors")

	var seams := [[32, &"yard", &"toll_approach"], [48, &"toll_approach", &"toll_road"],
		[64, &"toll_road", &"east_road"]]
	for seam: Array in seams:
		var x := int(seam[0])
		_record(_seam_matches(x, ground.regions[seam[1]], ground.regions[seam[2]])
			and world.grid.connected(Vector2i(x, 9), Vector2i(x + 1, 9)),
			"Every shared sample matches and the graph connects across x=%.1f" % (x + 0.5))
		_record(_rays_match(x), "Vertical and angled rays on both sides match imported heights at x=%.1f" % (x + 0.5))
	var strip: Ground = ground.regions[&"toll_approach"]
	var heightmap: HeightMapShape3D
	for collider: CollisionShape3D in strip.find_children("*", "CollisionShape3D", true, false):
		if collider.shape is HeightMapShape3D:
			heightmap = collider.shape
			break
	_record(heightmap and strip.bounds.size.x != strip.bounds.size.y
		and heightmap.map_width == strip.bounds.size.y * 2 + 1
		and heightmap.map_depth == strip.bounds.size.x * 2 + 1,
		"The non-square ramp has baked half-tile samples on the rotated native axes")

	if not _record(await _walk_to(Vector2i(31, 9)), "Reach the original yard approach"):
		return
	_game.camera._orbit(Vector2(_game.camera._yaw - 1536.0, 230.0 - _game.camera._pitch))
	await _settle()
	var before := _game.camera.unproject_position(Vector3(34, ground.height_at(Vector2(34, 9)), 9))
	Inputs.click(root, before)
	var picked := _game.walk.is_moving() and _game.walk.destination == Vector2i(34, 9) and _game.route.visible
	_record(picked and await _wait_for_walk(Vector2i(34, 9)) and await _walk_to(Vector2i(31, 9)),
		"A real viewport pick crosses the old yard edge and movement can return without a jump")
	_game.hud.grid_toggle.set_pressed_no_signal(false)
	_game._apply_preferences()
	_game._walk_to(Vector2i(45, 9))
	var route_shown := _game.route.visible
	var arrived := await _wait_for_walk(Vector2i(45, 9))
	_record(ground.grid.get_shader_parameter("show_grid") == false and route_shown and arrived,
		"Hiding the shared grid keeps the visible route across regions")
	if not _record(_game.actor.location.tile == Vector2i(45, 9), "The player is ready at the west entrance"):
		return
	var outside_east := Vector2i(52, 9)
	var direct := world.grid.path(Vector2i(45, 9), outside_east)
	_record(direct.size() == 8 and Vector2i(48, 9) in direct and Vector2i(49, 9) in direct
		and await _walk_to(outside_east) and west.is_open and east.is_open,
		"The seven-step route crosses the seam in the tollhouse and opens both doors")
	_record(await _walk_to(Vector2i(45, 9)), "The same two doors and interior seam work in reverse")
	west.perform(&"Close")
	west.locked = true
	var bypass := world.grid.path(Vector2i(45, 9), outside_east)
	_record(west.locked and bypass.size() == 14 and Vector2i(46, 9) not in bypass
		and await _walk_to(outside_east) and west.locked,
		"The locked west door forces the thirteen-step legal bypass")
	_record(await _walk_to(Vector2i(63, 9)) and await _walk_to(Vector2i(66, 9))
		and await _walk_to(Vector2i(63, 9)),
		"Walking crosses the east-road seam in both directions without resetting position")
	if _record(await _walk_to(Vector2i(49, 9)), "Reach the interior in the region on the east side of the seam"):
		_check_inside_checkpoint()


func _check_inside_checkpoint() -> void:
	var saved := _game.manager.snapshot()
	var path := _settings + ".doe"
	_record(_game.manager.write_snapshot(path).is_empty(), "Save at a legal interior tile beyond the seam")
	if not _record(_game.manager.replace_map(&"toll_fork").is_empty() and _game.ground.regions.size() == 1
			and not _game.yard.definition.show_road, "Toll Fork remains a single region with its original material"):
		return
	_record(_game.manager.load_snapshot(path).is_empty() and _game.manager.snapshot() == saved,
		"Reload the full original world location and state from the other map")
	var west := _game.yard.targets_by_id.get(WEST) as Door
	var east := _game.yard.targets_by_id.get(EAST) as Door
	_record(west and east and west.locked and east.is_open and _game.actor.location.tile == Vector2i(49, 9)
		and _game.ground.coverage.at(_game.actor.location.tile) == &"toll_road" and not _game.walk.is_moving(),
		"The same house retains its lock and open door across reload, with the player inside at rest")


func _seam_matches(x: int, left: Ground, right: Ground) -> bool:
	var start := maxi(left.bounds.position.y, right.bounds.position.y)
	var stop := mini(left.bounds.end.y, right.bounds.end.y)
	for sample in (stop - start) * 2 + 1:
		var point := Vector2(x + 0.5, start - 0.5 + sample * 0.5)
		if absf(left.height_at(point) - right.height_at(point)) >= EPS:
			return false
	return true


func _rays_match(x: int) -> bool:
	var physics := _game.get_world_3d().direct_space_state
	for offset: float in [-0.005, 0.0, 0.005]:
		var point := Vector2(x + 0.5 + offset, 9.137)
		var y := _game.ground.height_at(point)
		var center := Vector3(point.x, y, point.y)
		for slant: Vector3 in [Vector3.UP, Vector3(0.7, 1, 0.3), Vector3(-0.7, 1, -0.3)]:
			var ray := PhysicsRayQueryParameters3D.create(center + slant, center - slant)
			var hit := physics.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y - y) >= EPS:
				return false
	return true


func _walk_to(tile: Vector2i) -> bool:
	return _game.actor.move_to(tile) and await _wait_for_walk(tile)


func _wait_for_walk(tile: Vector2i) -> bool:
	var continuous := true
	var last := _game.player.position
	for tick in 780:
		if not _game.walk.is_moving():
			break
		await physics_frame
		var point := _game.player.position
		continuous = continuous and point.is_finite() and point.distance_to(last) < 0.28
		last = point
	await _settle()
	var center := Vector3(tile.x, _game.ground.height_at(Vector2(tile)), tile.y)
	return continuous and not _game.walk.is_moving() and _game.actor.location.tile == tile \
		and _game.player.position.is_equal_approx(center)


func _settle() -> void:
	for frame in 4:
		await process_frame


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
