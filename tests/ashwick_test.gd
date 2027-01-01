extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- ashwick.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Ground := preload("res://game/world/ground.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const InteractableView := preload("res://game/world/interactable_view.gd")
const RouteLine := preload("res://game/world/route_line.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const GraphicsFixture := preload("res://tests/graphics_fixture.gd")
const Traveller := preload("res://tests/traveller_fixture.gd")
const CharacterRig := preload("res://tests/character_rig_fixture.gd")
const TRAVELLER_BODY := [
	&"AshwickTraveller", &"BodyHair", &"BodyTorso", &"BodyHands", &"BodyWrap", &"BodyLegs", &"BodyFeet",
]
const GARMENT_COVERAGE := {
	&"Hood": [&"BodyHair"], &"Tunic": [&"BodyTorso"], &"Belt": [],
	&"Trousers": [&"BodyWrap", &"BodyLegs"], &"Boots": [&"BodyFeet"], &"Gloves": [&"BodyHands"],
}
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const LightFixture := preload("res://tests/village_light_fixture.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const Kind := Placement.Kind
const MAP := &"ashwick"
const INTERIOR_DOORS := [&"byre_bedroom", &"spinney_bedroom", &"priest_door"]
const SELECT := "--map=ashwick"
const STEP := 1.0 / 60.0
const WALK_LIMIT := 900
const PAVERS := ["pavers.glb", "pavers_split.glb", "pavers_worn.glb"]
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
		_check_l_shaped_houses()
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
	_check_traveller_rig()
	_record(_village_lights(), "The fresh village has sixteen local omni lights and six hooded lanterns")
	var book := _find_prop(_game.yard.placements[&"prayer_book"])
	_record(book != null and book.find_children("*", "OmniLight3D", true, false).size() == 1,
		"The church reading table contributes exactly one candle light")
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


func _check_traveller_rig() -> void:
	var model := Traveller.model(_game.figure)
	_record(CharacterRig.is_skinned_humanoid(model),
		"The traveller's body and clothing use the same weighted humanoid rig")
	if not model:
		return
	var parts := {}
	var model_meshes := model.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in model_meshes:
		parts[mesh.name] = mesh
	var garments := GARMENT_COVERAGE.keys()
	if not _record(model_meshes.size() == TRAVELLER_BODY.size() + garments.size()
			and parts.has_all(TRAVELLER_BODY + garments) and _outfit_matches(parts, []),
			"The traveller starts in the cloth wrap with each of the six garments hidden"):
		return
	if not _record(_game.figure.has_method(&"set_garment_visible"),
			"The traveller exposes a model control for separate garments"):
		return

	for garment: StringName in garments:
		_game.figure.call(&"set_garment_visible", garment, true)
		var shown := _outfit_matches(parts, [garment])
		_game.figure.call(&"set_garment_visible", garment, false)
		_record(shown and _outfit_matches(parts, []),
			"%s toggles independently and swaps only the body regions it covers" % garment)

	for garment: StringName in garments:
		_game.figure.call(&"set_garment_visible", garment, true)
	var dressed := _outfit_matches(parts, garments)
	for garment: StringName in garments:
		_game.figure.call(&"set_garment_visible", garment, false)
	_record(dressed and _outfit_matches(parts, []),
		"The full outfit can be shown together and removed to restore the cloth wrap")


func _outfit_matches(parts: Dictionary, garments: Array) -> bool:
	var covered := []
	for garment: StringName in garments:
		covered.append_array(GARMENT_COVERAGE[garment])
	for part: StringName in parts:
		var mesh := parts[part] as MeshInstance3D
		var expected := part in garments or (part in TRAVELLER_BODY and part not in covered)
		if mesh.is_visible_in_tree() != expected:
			return false
	return true


func _has_shared_finish() -> bool:
	return _all_meshes_use_pixel(_game.yard) and not Traveller.materials(_game.figure).is_empty()


func _village_lights() -> bool:
	return LightFixture.local_lights(_game, _game.yard, 16, 6)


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
	_check_floor_detail()
	_check_undulating_commons()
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
	var pavers_by_tile: Dictionary[Vector2i, Placement] = {}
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
				"shutter_wall_abandoned.glb", "croft_shutter.glb", "plank_shutter.glb", "stone_shutter.glb"]
			frame_panels += 0 if shutter else 1
			shutter_panels += 1 if shutter else 0
			var depth := bounds.size.x if Placement.DIRECTIONS[item.facing].x != 0 else bounds.size.z
			var limit := 0.36 if shutter else 0.25
			thin_panels = thin_panels and depth > 0.0 and (depth < limit or is_equal_approx(depth, limit))
		if model_file in PAVERS:
			pavers_by_tile[item.tile] = item
			var paving_meshes := model.find_children("*", "MeshInstance3D", true, false)
			if model is MeshInstance3D:
				paving_meshes.append(model)
			_record(not paving_meshes.is_empty() and paving_meshes.all(
					func(mesh: MeshInstance3D) -> bool: return mesh.get_active_material(0) == _game.ground.grid),
				"The pavers at %s share the ground grid and destination marker material" % item.tile)
		if model_file == "runner.glb" or model_file in PAVERS:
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
	_record(route_decor.has_all(PAVERS + ["runner.glb"]) and not route_decor.values().has(false),
		"The runner and three paver variants stay below the route line on walkable ground")
	for id: StringName in [&"cottage_entry", &"weaver_entry", &"croft_entry", &"byre_entry", &"spinney_entry"]:
		var door := _game.yard.targets_by_id.get(id) as Door
		var pavers := pavers_by_tile.get(door.tile + door.facing) as Placement if door else null
		_record(pavers and pavers.kind == Kind.DECORATION and Placement.DIRECTIONS[pavers.facing] == door.facing,
			"The pavers outside %s follow the door's approach" % id)
	var player_height := _mesh_bounds(_game.figure).end.y - _game.player.global_position.y
	var tall := walls.size() >= 2 and player_height > 0.0
	for top: float in walls.values():
		tall = tall and top > player_height
	_record(tall, "At least two wall models are taller than the traveller")


func _check_floor_detail() -> void:
	var commons := _game.ground.regions[&"commons"] as Ground
	var terrain := commons.get_node_or_null("Terrain") as MeshInstance3D
	var detail := commons.get_node_or_null("FloorDetail") as MeshInstance3D
	if not _record(terrain and detail and detail.mesh and detail.is_visible_in_tree(),
			"The commons includes visible paving fitted to the terrain"):
		return
	_record(detail.material_override == terrain.material_override and detail.material_override == _game.ground.grid
		and (detail.layers & terrain.layers) == terrain.layers
		and detail.get_instance_shader_parameter(&"surface_layer") == terrain.get_instance_shader_parameter(&"surface_layer")
		and detail.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"Terrain paving shares the ground's markers and surface layer without a separate collider")
	var areas: Array[Rect2] = [Rect2(-1.5, -6.5, 3.0, 2.5), Rect2(-1.2, 1.8, 2.4, 2.6)]
	var spans: Array[Rect2] = [Rect2(), Rect2()]
	var found := [false, false]
	for surface in detail.mesh.get_surface_count():
		var vertices: PackedVector3Array = detail.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var world := detail.to_global(vertex)
			var point := Vector2(world.x, world.z)
			for index in areas.size():
				if areas[index].has_point(point):
					spans[index] = spans[index].expand(point) if found[index] else Rect2(point, Vector2.ZERO)
					found[index] = true
	var grid := _game.world.grid
	_record(spans[0].size.x > 2.0 and spans[0].size.y > 1.4
		and grid.connected(Vector2i(0, -6), Vector2i(0, -5))
		and grid.connected(Vector2i(0, -5), Vector2i(0, -4)),
		"Broad paving runs along the walkable rise to the church door")
	_record(spans[1].size.x > 1.4 and spans[1].size.y > 1.1
		and grid.connected(Vector2i(0, 2), Vector2i(0, 3))
		and grid.connected(Vector2i(0, 3), Vector2i(0, 4)),
		"Paving extends beyond the waypoint's stone border along the walkable route toward the gate")


func _check_church_rise() -> void:
	var ground := _game.ground
	var square := ground.height_at(Vector2.ZERO)
	var threshold := ground.height_at(Vector2(0, -7))
	var change := threshold - square
	_record(change >= 0.75 and change <= 0.95, "The church rises visibly above the village square")
	var same_level := true
	for sample in [Vector2(-4, -8), Vector2(4, -8), Vector2(-4, -18), Vector2(4, -18), Vector2(0, -11)]:
		same_level = same_level and absf(ground.height_at(sample) - threshold) < 0.02
	_record(same_level, "The church floor and doorway share one level surface")

	var grave_count := 0
	var graves_level := true
	for p: Placement in _game.yard.definition.placements:
		if p.model_path.get_file().begins_with("headstone"):
			grave_count += 1
			graves_level = graves_level and absf(ground.height_at(Vector2(p.tile)) - threshold) < 0.02
	_record(grave_count > 0 and graves_level, "The church and its cemetery share the raised ground")

	var last := square
	var continuous := true
	for step in range(1, 29):
		var height := ground.height_at(Vector2(0, -0.25 * step))
		continuous = continuous and height - last <= 0.11 and height - last >= -0.005
		last = height
	_record(continuous and absf(last - threshold) < 0.02,
		"The main approach rises continuously from the square to the church door")


func _check_undulating_commons() -> void:
	var ground := _game.ground
	var level := true
	for door: Door in _game.yard.doors.values():
		var sill := ground.height_at(Vector2(door.tile))
		var approach := ground.height_at(Vector2(door.tile + door.facing))
		var inside := ground.height_at(Vector2(door.tile - door.facing))
		level = level and absf(sill - approach) < 0.02 and absf(sill - inside) < 0.02
	_record(level and not _game.yard.doors.is_empty(),
		"Each entrance has a level threshold and approach")

	var low := INF
	var high := -INF
	for x in range(-23, 24, 2):
		for z in range(20, 29, 2):
			var height := ground.height_at(Vector2(x, z))
			low = minf(low, height)
			high = maxf(high, height)
	_record(high - low > 0.15, "Ground beyond the house pads undulates")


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
	_check_belfry_openings(model)


func _check_belfry_openings(roof: Node3D) -> void:
	var faces := PackedVector3Array()
	var to_roof := roof.global_transform.affine_inverse()
	for part: MeshInstance3D in roof.find_children("*", "MeshInstance3D", true, false):
		faces.append_array(to_roof * part.global_transform * part.mesh.get_faces())
	var chamber := TriangleMesh.new()
	if not _record(chamber.create_from_faces(faces), "Build sightlines from the imported church roof"):
		return
	# Look across the empty bell chamber from the front and from the side.
	var center := Vector3(0, 10.0, 4.905)
	for axis: Vector3 in [Vector3.BACK, Vector3.RIGHT]:
		var along_wall := axis.cross(Vector3.UP)
		var span := axis * 2.1
		for offset: float in [-1.042, 0.0, 1.042]:
			var line := center + along_wall * offset
			_record(chamber.intersect_segment(line - span, line + span).is_empty(),
				"The belfry arch at %s has a clear view through the tower along %s" % [line, axis])
		var pier := center + along_wall * 0.72
		_record(not chamber.intersect_segment(pier - span, pier + span).is_empty(),
			"The stone between belfry arches still blocks the view along %s" % axis)


func _check_doors() -> void:
	var back_tile := Vector2i(-11, -1)
	_record(not _game.yard.placements.has(&"cottage_north_gate") and _game.world.grid.has_floor(back_tile)
		and not _game.world.grid.connected(back_tile, back_tile + Vector2i.UP),
		"The cottage's north wall closes the former back doorway")
	var tiles := _game.yard.doors.keys()
	if not _record(tiles.size() == 9,
		"All six exterior doors and the three interior doors are present"):
		return
	var edge_doors := 0
	for tile in tiles:
		var door: Door = _game.yard.doors[tile]
		if door.is_edge and not door.is_open and _game.world.grid.has_floor(door.tile):
			edge_doors += 1
	_record(edge_doors == 8, "Closed house and interior doors leave their threshold tiles usable")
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
		var door: Door = _game.yard.doors[tile]
		if door.placement_id in INTERIOR_DOORS:
			continue
		if door.placement_id == &"croft_entry" and not _record(door.perform(&"Unlock").success,
				"Unlock the abandoned croft for its door and roof round trip"):
			continue
		_check_round_trip(tile, models[tile])


func _check_l_shaped_houses() -> void:
	var door := _game.yard.targets_by_id.get(&"byre_entry") as Door
	_record(door != null and door.tile == Vector2i(-8, 14) and door.facing == Vector2i.RIGHT,
		"The rotated byre keeps its entrance and opens to the eastern footpath")
	_check_house_wing(&"byre_roof", &"byre_bedroom", Vector2i(-11, 14), Vector2i(-12, 10),
		Vector2i(-9, 10), Vector2i(-12, 12), Vector2i.UP, Vector2i(-11, 10), Vector2i.RIGHT,
		"plank_partition.glb", 2)
	_check_house_wing(&"spinney_roof", &"spinney_bedroom", Vector2i(8, 14), Vector2i(13, 15),
		Vector2i(13, 12), Vector2i(10, 15), Vector2i.RIGHT, Vector2i(12, 14), Vector2i.UP,
		"stone_partition.glb", 1)
	_check_byre_corner_view()


func _check_house_wing(id: StringName, door_id: StringName, hall: Vector2i, bedroom: Vector2i,
		notch: Vector2i, seam: Vector2i, direction: Vector2i,
		wall_inside: Vector2i, wall_direction: Vector2i,
		partition_model: String, expected_beds: int) -> void:
	var placement := _game.yard.placements.get(id) as Placement
	var roof := _find_prop(placement) if placement else null
	var door := _game.yard.targets_by_id.get(door_id) as Door
	if not _record(roof != null and door != null, "Mount the %s and its bedroom door" % id):
		return

	var grid := _game.world.grid
	var wall_outside := wall_inside + wall_direction
	_record(grid.has_floor(wall_inside) and grid.has_floor(wall_outside)
		and not grid.connected(wall_inside, wall_outside),
		"The %s outer wing wall blocks movement through its edge" % id)
	var bedroom_side := seam + direction
	_record(door.tile == seam and door.facing == direction and door.is_edge and not door.locked
		and not door.is_open and grid.gate(seam, bedroom_side) == door,
		"The bedroom of %s has a closed, unlocked door on its boundary" % id)

	var partitions := _game.yard.definition.placements.filter(func(p: Placement) -> bool:
		return p.roof_id == id and p.interior_wall)
	var solid_partition := partitions.size() == 3
	for panel: Placement in partitions:
		var outer := panel.tile + direction
		solid_partition = solid_partition and panel.kind == Kind.EDGE_WALL and panel.tile != seam \
			and Placement.DIRECTIONS[panel.facing] == direction and grid.has_floor(panel.tile) \
			and grid.has_floor(outer) and not grid.connected(panel.tile, outer)
	_record(solid_partition, "Three %s partition panels block the shared wall edges beside the door" % id)
	_record(partitions.size() == 3 and partitions.all(func(panel: Placement) -> bool:
		return panel.model_path.get_file() == partition_model),
		"The %s partition uses %s to match the house" % [id, partition_model])
	_check_bedroom_beds(placement, bedroom, expected_beds)

	var entered := _walk_to(hall) and GraphicsFixture.roof_matches(roof, true) and _game.ground.sheltered
	var explored := entered and _walk_to(bedroom) and GraphicsFixture.roof_matches(roof, true) and _game.ground.sheltered
	_record(explored and door.is_open and is_equal_approx(door.progress, 1.0),
		"Walking into the %s bedroom opens its door and keeps the roof cut away" % id)
	if explored:
		_check_bedroom_cutaway(id, partitions, direction)
		var closing := _walk_to(bedroom_side) and _game.actor.interact(door, &"Close")
		for tick in 16:
			_advance()
		var closed := closing and not door.is_open and not door.swinging()
		_record(closed and _walk_to(hall) and door.is_open and is_equal_approx(door.progress, 1.0),
			"The %s bedroom door can close behind the player and opens again on the way out" % id)

	var outside := _walk_to(notch) and GraphicsFixture.roof_matches(roof, false) and not _game.ground.sheltered
	_record(outside and _walk_to(_game.yard.spawn),
		"The exterior corner of the %s stays open to the sky and has a route to the well" % id)


func _check_bedroom_beds(roof: Placement, bedroom: Vector2i, expected: int) -> void:
	var beds_in_house := 0
	var beds_in_room := 0
	for section: Rect2i in roof.roof_sections:
		section.position += roof.tile
		for p: Placement in _game.yard.definition.placements:
			if p.model_path.get_file() in ["bed.glb", "bed_quilt.glb"] \
					and section.encloses(p.footprint()):
				beds_in_house += 1
				if section.has_point(bedroom):
					beds_in_room += 1
	_record(beds_in_house == expected and beds_in_room == expected,
		"All %d beds under the %s sit in its bedroom" % [expected, roof.id])


func _check_bedroom_cutaway(id: StringName, panels: Array[Placement], direction: Vector2i) -> void:
	var saved_camera := _game.camera.position
	var far := Vector3(direction.x * 12.0, 8.0, direction.y * 12.0)
	_game.camera.position = far
	_advance()
	var same_side := _wall_state()
	_game.camera.position = Vector3(-far.x, far.y, -far.z)
	_advance()
	var across := _wall_state()
	_game.camera.position = saved_camera
	var correctly_cut := not panels.is_empty()
	for panel in panels:
		correctly_cut = correctly_cut and same_side.get(panel.id) == false and across.get(panel.id) == true
	_record(correctly_cut, "The %s partition cuts away and stops intercepting clicks only across the room" % id)

	_game.camera.position = far
	_advance()
	var wing_view := _wall_state()
	_game.camera.position = saved_camera
	_record(_game.yard.definition.placements.any(func(panel: Placement) -> bool:
		return (panel.roof_id == id and not panel.interior_wall
			and Placement.DIRECTIONS[panel.facing] == direction and wing_view.get(panel.id, false))),
		"The camera-facing outer walls of the %s wing still cut away from inside" % id)


func _check_byre_corner_view() -> void:
	if not _record(_walk_to(Vector2i(-10, 12)), "Reach the byre hall beside its recessed exterior corner"):
		return
	var saved_camera := _game.camera.position
	_game.camera.position = Vector3(-4, 4, -8)
	_advance()
	var blocked_view := _wall_state()
	_game.camera.position = Vector3(-8, 4, -2)
	_advance()
	var clear_view := _wall_state()
	_game.camera.position = saved_camera
	_record(_game.yard.definition.placements.any(func(panel: Placement) -> bool:
		return (panel.roof_id == &"byre_roof" and panel.facing == Placement.Facing.EAST
			and panel.footprint().has_point(Vector2i(-11, 11)) and blocked_view.get(panel.id) == true
			and clear_view.get(panel.id) == false)),
		"The byre wing wall cuts away where it crosses a low view into the hall and restores after orbiting")
	_record(_walk_to(_game.yard.spawn), "The byre hall has a clear return to the well")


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
			var model: Node3D = node.model if node is InteractableView else node
			var position := Vector2(model.global_position.x, model.global_position.z)
			if model.scene_file_path == item.model_path and position.is_equal_approx(center):
				return model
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
	var sheltered := false
	for item in _game.yard.definition.placements:
		if item.kind != Kind.ROOF:
			continue
		var cut := item.footprint().has_point(tile)
		if not item.roof_sections.is_empty():
			cut = item.roof_sections.any(func(section: Rect2i) -> bool:
				return section.has_point(tile - item.tile))
		sheltered = sheltered or (cut and not item.open_air)
		if not GraphicsFixture.roof_matches(_find_prop(item), cut):
			return false
	return sheltered == inside and _game.ground.sheltered == inside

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
