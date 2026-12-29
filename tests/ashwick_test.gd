extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- ashwick.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const RouteLine := preload("res://game/world/route_line.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const GraphicsFixture := preload("res://tests/graphics_fixture.gd")
const Traveller := preload("res://tests/traveller_fixture.gd")
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const LightFixture := preload("res://tests/village_light_fixture.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const Kind := Placement.Kind
const MAP := &"ashwick"
const SELECT := "--map=ashwick"
const STEP := 1.0 / 60.0
const WALK_LIMIT := 900
const GRID_SHADER := "res://game/world/grid.gdshader"
const PAINT_SHADERS := ["res://game/world/paint.gdshader", "res://game/world/paint_double.gdshader"]

var _game: Game
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if SELECT in OS.get_cmdline_user_args():
		await _check_village()
	else:
		_record(MapInstance.MAPS.default_id == MAP
			and MapInstance.MAPS.path_for(MAP) == "res://game/world/ashwick.tres",
			"Ashwick is registered as the default world")
		await _check_default_game()
		_check_preview_process()
	_record(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE),
		"Unloading Ashwick releases the ambient recordings")
	print("Ashwick tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_preview_process() -> void:
	# Run the real selector with a clean resource cache and isolated settings.
	var capture := FileAccess.create_temp(FileAccess.WRITE, "den-ashwick-preview", ".log", true)
	if not capture:
		_record(false, "Could not create an isolated log for the preview process")
		return
	var log_path := capture.get_path_absolute()
	capture.close()
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
		"--log-file", log_path,
		"--quit-after", "1000", "--script", "res://tests/ashwick_test.gd", "--", SELECT,
	], output, true)
	DirAccess.remove_absolute(log_path)
	var log := String(output[0]) if not output.is_empty() else ""
	var result := SuiteResult.new(log, code)
	if result.error.is_empty():
		_passed += result.passed
		for line in log.split("\n", false):
			if line.begins_with("PASS "):
				print(line.strip_edges())
	else:
		_record(false, "Ashwick preview process completed its checks (%s)" % result.error)
		for line in log.strip_edges().split("\n"):
			print("Child ", line)


func _check_village() -> void:
	var settings := _mount()
	if _record(_game.phase == Game.Phase.PLAYING and _game.yard.definition.map_id == MAP
			and _game.walk.tile == _game.yard.spawn
			and not ResourceLoader.has_cached(MapInstance.MAPS.path_for(&"asset_map")),
			"The Ashwick preview starts at the village spawn without loading the Asset Map"):
		await _check_permanent_pixel()
		_check_terrain_and_props()
		_check_doors()
		await _check_shared_finish()
	await _unmount(settings)
	# Manual simulation can finish four door swings before the dummy mixer
	# advances. Let it release the voices after the scene has gone away.
	var latch := "res://game/audio/ashwick/oak_latch.ogg"
	for frame in 200:
		if not ResourceLoader.has_cached(latch):
			break
		OS.delay_usec(1000)
		await process_frame
	_record(not ResourceLoader.has_cached(latch), "Unloading the village releases the latch recording")


func _check_default_game() -> void:
	var settings := _mount()
	_record(_game.phase == Game.Phase.PLAYING and _game.yard.definition.map_id == MapInstance.MAPS.default_id
		and _game.figure.get_parent() == _game.player and _has_shared_finish(),
		"A fresh default game loads the Pixel traveller under the player")
	_record(_village_lights(), "The fresh village has eight local flame lights and eight hooded lanterns")
	await _unmount(settings)


func _mount() -> String:
	var settings := "user://den-ashwick-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = settings
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	_game.set_physics_process(false)
	_game.set_process(false)
	return settings


func _unmount(settings: String) -> void:
	_game.queue_free()
	await process_frame
	_game = null
	if FileAccess.file_exists(settings):
		DirAccess.remove_absolute(settings)


func _check_permanent_pixel() -> void:
	var absent := true
	for size: Vector2i in [Vector2i(600, 400), Vector2i(1280, 720)]:
		root.size = size
		await process_frame
		absent = absent and Vector2i(root.get_visible_rect().size) == size
		for button: Button in _game.hud.find_children("*", "Button", true, false):
			absent = absent and button.text not in ["1 Plain", "2 Painted", "3 Pixel"]
	_record(absent, "Ashwick has no finish switcher at either desktop size")

	var initial := _game.manager.snapshot()
	var materials := Traveller.materials(_game.figure)
	var textures := GraphicsFixture.plugin(_game.hud.settings_tabs).pixel_textures
	var pixel := textures.button_pressed
	var unchanged := _has_shared_finish()
	var same_lights := _village_lights()
	for key: Key in [KEY_1, KEY_2, KEY_3]:
		_press_key(key)
		unchanged = unchanged and _has_shared_finish() and Traveller.materials(_game.figure) == materials
		unchanged = unchanged and textures.button_pressed == pixel
		same_lights = _village_lights() and same_lights
	_record(unchanged and _game.manager.snapshot() == initial
		and _game.walk.destination == _game.yard.spawn and not _game.walk.is_moving(),
		"The old 1, 2 and 3 shortcuts leave Pixel and the player's state unchanged")
	_record(same_lights, "The old shortcuts do not change Ashwick model lights")


func _check_shared_finish() -> void:
	YardCatalog.install()
	var model := Traveller.model(_game.figure)
	var materials := Traveller.materials(_game.figure)
	var shadows := GraphicsFixture.plugin(_game.hud.settings_tabs).shadows
	shadows.button_pressed = false
	var left := _game.manager.replace_map(&"test_yard", &"west_return").is_empty()
	await process_frame
	var unlit := _no_lights()
	if not _record(left and not _game.ground.raised.is_empty() and _has_shared_finish()
			and _same_traveller(model, materials),
			"The yard keeps the same traveller and uses Pixel on terrain, bridge and props"):
		return
	var deck_boards := _terrain_finish_u(_game.ground.raised.values()[0], 1.0)

	var coins := _game.world._place_stack(&"coins", 1, _game.actor.location)
	var key := _game.world._place_stack(&"house_key", 1, _game.actor.location)
	var loot := _game.world.spawn_loot(_game.actor.location, [[&"coins", 2], [&"rope", 1]])
	_record(coins and key and loot != null and _game.yard.ground_items.size() >= 3
		and _all_meshes_use_pixel(_game.yard), "Dropped coins, a key and a loot bag use Pixel alongside authored ground items")

	var fork := _game.manager.visit_map(&"toll_fork").is_empty()
	await process_frame
	unlit = _no_lights() and unlit
	_record(fork and _has_shared_finish() and _same_traveller(model, materials),
		"Toll Fork uses Pixel and keeps the player's model and materials")

	var data := _game.manager.snapshot()
	data.location = [&"watch_vault", &"west_vault", &"ground", Vector2i(0, 3)]
	data.return_point = [&"test_yard", &"west_return"]
	var vault := _game.manager.restore(data).is_empty()
	await process_frame
	unlit = _no_lights() and unlit
	_record(vault and _has_shared_finish() and _same_traveller(model, materials),
		"Restoring into the watch vault keeps the same Pixel traveller beside Pixel terrain and props")
	_record(deck_boards and vault and _terrain_finish_u(_game.ground.regions.values()[0], 0.5),
		"The imported bridge deck and vault floor select boards and paving respectively")
	var back := _game.manager.visit_map(MAP).is_empty()
	await process_frame
	_record(back and _has_shared_finish() and _same_traveller(model, materials),
		"Returning to Ashwick still uses the original player model and its materials")
	shadows.button_pressed = true
	_record(unlit and _village_lights(),
		"The older fixtures keep unlit materials and Ashwick restores its local model lights on return")


func _has_shared_finish() -> bool:
	return _all_meshes_use_pixel(_game.yard) and not Traveller.materials(_game.figure).is_empty()


func _village_lights() -> bool:
	return LightFixture.local_lights(_game, _game.yard, 8, 8)


func _no_lights() -> bool:
	return _game.find_children("*", "Light3D", true, false).all(
		func(light: Light3D) -> bool: return not light.is_visible_in_tree())


func _same_traveller(model: Node3D, materials: Array[ShaderMaterial]) -> bool:
	return is_instance_valid(model) and Traveller.model(_game.figure) == model \
		and not materials.is_empty() and Traveller.materials(_game.figure) == materials


func _terrain_finish_u(piece: Node3D, expected: float) -> bool:
	var visual := piece.get_node_or_null("Terrain") as MeshInstance3D
	if not visual:
		return false
	var uvs: Variant = visual.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	if not uvs is PackedVector2Array or uvs.is_empty():
		return false
	for uv: Vector2 in uvs:
		if not is_equal_approx(uv.x, expected):
			return false
	return true


func _all_meshes_use_pixel(model: Node3D) -> bool:
	var surfaces := 0
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var material := part.get_active_material(i) as ShaderMaterial
			if not material or not material.shader or material.shader.resource_path not in PAINT_SHADERS + [GRID_SHADER] \
					or material.get_shader_parameter(&"finish") != null:
				print("Unexpected Pixel material on ", part.get_path(), " surface ", i)
				return false
			var brushwork := material.get_shader_parameter(&"brushwork") as Texture2D
			if not brushwork or brushwork.resource_path != Traveller.BRUSHWORK:
				print("Missing shared brushwork on ", part.get_path(), " surface ", i)
				return false
			surfaces += 1
	return surfaces > 0


func _press_key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		root.push_input(event)


func _check_terrain_and_props() -> void:
	var valid_heights := not _game.ground.regions.is_empty()
	for region in _game.ground.regions.values():
		valid_heights = valid_heights and not region.heights.is_empty()
		for height: float in region.heights:
			valid_heights = valid_heights and is_finite(height)
	_record(valid_heights and _game.world.grid.has_floor(_game.yard.spawn),
		"Village terrain has finite height samples and a walkable square")
	_check_church_rise()
	_check_church_silhouette()
	var blocked := 0
	var passable := false
	var placed := true
	var walls: Dictionary[String, float] = {}
	var open_wall_edges := 0
	var closed_wall_edges := true
	var frame_panels := 0
	var shutter_panels := 0
	var thin_panels := true
	var route_decor: Dictionary[String, bool] = {}
	for item in _game.yard.definition.placements:
		if not item.is_prop() or not _game.world.grid.is_region_loaded(_game.ground.coverage.at(item.tile)):
			continue
		var model := _find_prop(item)
		placed = placed and model != null
		if item.kind == Kind.SCENERY:
			var rect := item.footprint()
			for x in range(rect.position.x, rect.end.x):
				for z in range(rect.position.y, rect.end.y):
					if not _game.world.grid.has_floor(Vector2i(x, z)):
						blocked += 1
					else:
						placed = false
		elif item.kind == Kind.DECORATION and _game.world.grid.has_floor(item.tile):
			passable = true
		elif item.kind == Kind.EDGE_WALL:
			var axis := Placement.DIRECTIONS[item.facing]
			var stride := Vector2i(absi(axis.y), absi(axis.x))
			for index in item.footprint().get_area():
				var inner := item.tile + stride * index
				var outer := inner + axis
				if _game.world.grid.has_floor(inner) and _game.world.grid.has_floor(outer):
					open_wall_edges += 1
					closed_wall_edges = closed_wall_edges and not _game.world.grid.connected(inner, outer)
		if not model:
			continue
		var model_file := item.model_path.get_file()
		if "wall" in model_file:
			walls[item.model_path] = _mesh_bounds(model).end.y
		if item.kind == Kind.EDGE_WALL and item.roof_id != &"belfry":
			var bounds := _mesh_bounds(model)
			var shutter := model_file in ["shutter_wall.glb", "shutter_wall_boarded.glb",
				"plank_shutter.glb", "stone_shutter.glb"]
			frame_panels += 0 if shutter else 1
			shutter_panels += 1 if shutter else 0
			var depth := bounds.size.x if Placement.DIRECTIONS[item.facing].x != 0 else bounds.size.z
			var limit := 0.36 if shutter else 0.25
			thin_panels = thin_panels and depth > 0.0 and (depth < limit or is_equal_approx(depth, limit))
		if model_file in ["runner.glb", "pavers.glb"]:
			var bounds := _mesh_bounds(model)
			var width := bounds.size.z if Placement.DIRECTIONS[item.facing].x != 0 else bounds.size.x
			var top := bounds.end.y - _game.ground.height_at(Vector2(model.global_position.x, model.global_position.z))
			var clears_route := width > 0.0 and top < RouteLine.HEIGHT and _game.world.grid.has_floor(item.tile)
			route_decor[model_file] = (route_decor.get(model_file, true) and clears_route
				and (model_file != "runner.glb" or width <= 0.65))
	_record(placed and blocked > 0 and passable, "Village scenery occupies its footprint and passable decor leaves floor open")
	_record(open_wall_edges > 0 and closed_wall_edges,
		"The cottages' thin walls leave floor tiles free while blocking passage through their edges")
	_record(frame_panels > 0 and shutter_panels > 0 and thin_panels,
		"Ordinary cottage panels are at most 0.25 m deep and shutters at most 0.36 m")
	_record(route_decor.size() == 2 and not route_decor.values().has(false),
		"The runner stays at most 0.65 m wide and both it and the pavers lie below the route line on walkable floor")
	var player_height := _mesh_bounds(_game.figure).end.y - _game.player.global_position.y
	var tall := walls.size() >= 2 and player_height > 0.0
	for top: float in walls.values():
		tall = tall and top > player_height
	_record(tall, "At least two wall models are taller than the traveller")


func _check_church_rise() -> void:
	var ground := _game.ground
	var square := ground.height_at(Vector2.ZERO)
	var threshold := ground.height_at(Vector2(0, -7))
	var change := threshold - square
	_record(change >= 0.20 and change <= 0.55, "The church rises a small distance above the village square")
	var same_level := true
	for sample in [Vector2(-4, -8), Vector2(4, -8), Vector2(-4, -18), Vector2(4, -18), Vector2(0, -11)]:
		same_level = same_level and absf(ground.height_at(sample) - threshold) < 0.02
	_record(same_level, "The church floor and doorway share one level surface")

	var last := square
	var continuous := true
	for step in range(1, 29):
		var height := ground.height_at(Vector2(0, -0.25 * step))
		continuous = continuous and height - last <= 0.08 and height - last >= -0.005
		last = height
	_record(continuous and absf(last - threshold) < 0.02,
		"The main approach rises continuously from the square to the church door")


func _check_church_silhouette() -> void:
	var placement := _game.yard.placements.get(&"belfry") as Placement
	var model := _find_prop(placement) if placement else null
	if not _record(model != null, "The church has a mounted roof and steeple model"):
		return
	var nave := Vector2(INF, -INF)
	var tower := Vector2(INF, -INF)
	var top := 0.0
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for index in part.mesh.get_surface_count():
			var points: PackedVector3Array = part.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
			for point in points:
				var rendered := part.to_global(point) - model.global_position
				top = maxf(top, rendered.y)
				if rendered.y > 9.0:
					tower.x = minf(tower.x, rendered.x)
					tower.y = maxf(tower.y, rendered.x)
				elif rendered.y >= 3.0:
					nave.x = minf(nave.x, rendered.x)
					nave.y = maxf(nave.y, rendered.x)
	var nave_width := nave.y - nave.x
	var tower_width := tower.y - tower.x
	_record(top > 15.0 and nave_width > 8.0 and tower_width > 0.0 and tower_width < nave_width * 0.6,
		"The church has a tall central steeple above a substantially wider nave")


func _check_doors() -> void:
	var tiles := _game.yard.doors.keys()
	if not _record(tiles.size() == 6, "The church and each of the five cottages have a door"):
		return
	var edge_doors := 0
	for door in _game.yard.doors.values():
		if door.is_edge and not door.is_open and _game.world.grid.has_floor(door.tile):
			edge_doors += 1
	_record(edge_doors == 5, "All five closed cottage doors leave their threshold tiles usable")
	var models := {}
	for view in _game.yard.find_children("*", "StaticBody3D", true, false):
		if view is DoorView:
			models[view.target.tile] = view.model
	var distinct := true
	var known := {}
	for entrance in [&"chapel_entry", &"cottage_entry", &"byre_entry", &"spinney_entry"]:
		var door := _game.yard.targets_by_id.get(entrance) as Door
		if not door or not models.has(door.tile):
			distinct = false
			continue
		var path: String = models[door.tile].scene_file_path
		distinct = distinct and not known.has(path)
		known[path] = true
	if not _record(models.size() == tiles.size() and distinct,
			"The church, plaster cottage, timber cottage and stone cottage have distinct door models"):
		return
	for tile in tiles:
		_check_round_trip(tile, models[tile])


func _check_round_trip(tile: Vector2i, model: Node3D) -> void:
	var door: Door = _game.yard.doors[tile]
	var outside := tile + door.facing
	var inside := tile - door.facing
	var leaf := model.get_node_or_null("Leaf") as Node3D
	if not _record(leaf != null and _walk_to(outside) and not door.is_open and _roofs_at(outside, false),
			"Door at %s is reachable with its exterior roof visible" % tile):
		return
	var closed_pose := leaf.transform
	var exterior_walls := _wall_state()
	if not _record(_walk_to(inside) and door.is_open and is_equal_approx(door.progress, 1.0)
			and not leaf.transform.is_equal_approx(closed_pose) and _roofs_at(inside, true),
			"Entering at %s swings the door open and hides only the roof overhead" % tile):
		return
	if door.placement_id == &"chapel_entry":
		_record(absf(_game.player.position.y - _game.ground.height_at(Vector2(inside))) < 0.005
			and _game.player.position.y > _game.ground.height_at(Vector2.ZERO),
			"The player follows the rise and stands on the higher nave floor after entering")
	var camera_position := _game.camera.position
	_game.camera.position = Vector3(12, 8, 0)
	_advance()
	var east_view := _wall_state()
	_game.camera.position = Vector3(-12, 8, 0)
	_advance()
	var west_view := _wall_state()
	_game.camera.position = camera_position
	var closing := _game.actor.interact(door, &"Close")
	for tick in 16:
		_advance()
	var closed_inside := closing and _game.walk.tile == inside and not door.is_open and not door.swinging()
	_record(closed_inside and _walk_to(outside) and door.is_open and _roofs_at(outside, false)
		and _walk_to(_game.yard.spawn), "Door at %s can close from inside and opens on the way out" % tile)
	_record(not exterior_walls.is_empty() and not exterior_walls.values().has(true)
		and east_view.values().has(true) and west_view.values().has(true) and east_view != west_view
		and _wall_state() == exterior_walls,
		"Walls near the camera lower and stop intercepting clicks inside %s, then restore outside" % tile)


func _wall_state() -> Dictionary[StringName, bool]:
	var state: Dictionary[StringName, bool] = {}
	for item in _game.yard.definition.placements:
		if item.roof_id.is_empty():
			continue
		var model := _find_prop(item)
		if not model:
			return {}
		var meshes := model.find_children("*", "MeshInstance3D", true, false)
		var colliders := model.find_children("*", "StaticBody3D", true, false)
		if meshes.is_empty() or colliders.is_empty():
			return {}
		var cut: bool = meshes[0].get_instance_shader_parameter(&"wall_cutaway") == true
		for body: StaticBody3D in colliders:
			if (body.collision_layer == 0) != cut:
				return {}
		state[item.id] = cut
	return state


func _find_prop(item: Placement) -> Node3D:
	var center := Vector2(item.tile) + Vector2(item.size - Vector2i.ONE) * 0.5
	if item.kind == Kind.DECORATION:
		center += item.offset
	elif item.kind == Kind.EDGE_WALL:
		center += Vector2(Placement.DIRECTIONS[item.facing]) * 0.5
	for region in _game.ground.regions.values():
		for node: Node3D in region.get_children():
			var position := Vector2(node.global_position.x, node.global_position.z)
			if node.scene_file_path == item.model_path and position.is_equal_approx(center):
				return node
	return null


func _mesh_bounds(model: Node3D) -> AABB:
	var bounds := AABB()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	var first := true
	for visual: MeshInstance3D in meshes:
		var mesh_bounds := visual.global_transform * visual.get_aabb()
		bounds = mesh_bounds if first else bounds.merge(mesh_bounds)
		first = false
	return bounds


func _roofs_at(tile: Vector2i, inside: bool) -> bool:
	var under_roof := false
	for item in _game.yard.definition.placements:
		if item.kind != Kind.ROOF:
			continue
		var hide := item.footprint().has_point(tile)
		under_roof = under_roof or hide
		var model := _find_prop(item)
		if not model or not model.is_visible_in_tree():
			return false
		var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hide \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var meshes := model.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty() or not meshes.all(func(mesh: MeshInstance3D) -> bool:
				return mesh.cast_shadow == mode):
			return false
	return under_roof == inside


func _walk_to(tile: Vector2i) -> bool:
	if not _game.actor.move_to(tile):
		return false
	for tick in WALK_LIMIT:
		_advance()
		if not _game.walk.is_moving():
			return _game.walk.tile == tile
	return false


func _advance() -> void:
	_game.manager.advance(STEP)
	_game._place_player(_game.walk.position)


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
