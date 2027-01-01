extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- layered_world.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Map := preload("res://game/world/map_instance.gd")
const World := preload("res://game/world/world_simulation.gd")
const Actor := preload("res://game/world/interaction_controller.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Chest := preload("res://game/world/chest.gd")
const Location := preload("res://game/world/world_location.gd")
const Region := preload("res://game/world/map_region.gd")
const Surface := preload("res://game/world/map_surface.gd")
const Stream := preload("res://game/world/region_stream.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Layout := preload("res://game/world/map_definition.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const RouteLine := preload("res://game/world/route_line.gd")
const STEP := 1.0 / 60.0
const CENTER := Vector2i(58, 9)
const NORTH := Vector2i(58, 3)
const SOUTH := Vector2i(58, 17)
const ROAD := &"toll_road"
const DECK := &"bridge"
const DECK_MODEL := "res://game/world/bridge.glb"

var _passed := 0
var _failed := 0
var _game: Game
var _folder: String


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_check_definition()
	_check_paths()
	_check_step()
	_check_fallback()
	_check_house_fallback()
	_check_interaction()
	_folder = ProjectSettings.globalize_path("user://layers-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _record(DirAccess.make_dir_absolute(_folder) == OK, "Isolate checkpoint and settings files"):
		root.size = Vector2i(1280, 720)
		await _check_viewport_and_restore()
		await _unmount()
		await _check_stream()
		for file in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(file))
		DirAccess.remove_absolute(_folder)
	print("Layered world tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_definition() -> void:
	var index := Region.Index.new(Rect2i(-3, -3, 7, 7))
	var top := Surface.new()
	top.id = DECK
	top.bounds = Rect2i(0, -1, 1, 3)
	var owner := &"standalone"
	_record(not index.add_surface(owner, top).is_empty(), "A layer without a legal join is rejected")
	top.joins[Vector2i.ZERO] = Vector2i(1, 1)
	_record(not index.add_surface(owner, top).is_empty(), "A diagonal join cannot connect layers")
	top.joins = {Vector2i(0, -1): Vector2i(0, -2)}
	top.supports = [Vector2i.RIGHT]
	_record(not index.add_surface(owner, top).is_empty(), "An off-layer support is rejected")
	top.supports = [Vector2i.ZERO]
	_record(index.add_surface(owner, top).is_empty() and not index.add_surface(owner, top).is_empty()
		and index.floors.size() == 2 and index.nav_tiles[owner] == 52,
		"Only accepted distinct layers increase floor count and navigation capacity")
	var data := _yard_layout()
	var floor: Surface = _floor_data(data)
	floor.id = data.surface_id
	_rejected_map(data, "A raised floor cannot reuse the base surface ID")
	floor.id = DECK
	data.placements.append(_placement(&"blocked_support", Placement.Kind.CHEST, Vector2i(58, 7)))
	_rejected_map(data, "A ground chest footprint cannot occupy bridge masonry")


func _check_paths() -> void:
	var map := Map.new()
	var world := map.create_simulation()
	var grid := world.grid
	var down := Vector3i(58, 9, 0)
	var up := Vector3i(58, 9, 1)
	var road := grid.path_cells(Vector3i(54, 9, 0), Vector3i(62, 9, 0))
	_record(road.size() == 9 and down in road and up not in road and not grid.linked(down, up),
		"Underpass stays direct and stacked tiles have no vertical shortcut")
	for landing in [NORTH, SOUTH]:
		var ground := Vector3i(landing.x, landing.y, 0)
		var ramp := Vector3i(58, 4 if landing == NORTH else 16, 1)
		var ascent := grid.path_cells(ground, up)
		var descent := grid.path_cells(up, ground)
		_record(grid.linked(ground, ramp) and grid.linked(ramp, ground)
			and ascent.size() > 2 and ascent[1] == ramp and ascent.back() == up
			and descent.size() > 2 and descent[-2] == ramp and descent.back() == ground,
			"Use the authored ramp to climb and leave at landing %s" % landing)
	var before := grid.get_point_count()
	var near := world.add_actor(Vector2i(30, 9))
	var deck := world.surfaces.get_surface(DECK)
	_record(world.detach_region(&"toll_approach") and near.move_to_location(deck.at(CENTER))
		and near.destination.key() == world.surface.at(Vector2i(32, 9)).key(),
		"An unloaded intermediate strip prevents routing through the gap")
	_arrive(world, near)
	_record(world.attach_region(&"toll_approach") and grid.get_point_count() == before
		and near.move_to_location(deck.at(CENTER)) and _arrive(world, near)
		and near.location.key() == deck.at(CENTER).key(),
		"Reconnecting the middle strip restores the actual bridge route")
	world.shutdown()
	map.free()


func _check_step() -> void:
	var map := Map.new()
	var world := map.create_simulation()
	var deck := world.surfaces.get_surface(DECK)
	var upper := Vector2i(58, 4)
	var below := world.add_actor(CENTER)
	var above := world.add_actor_at(deck.at(CENTER))
	_record(below and above and below.walk.occupies(CENTER, 0) and above.walk.occupies(CENTER, 1)
		and not world.add_actor(CENTER) and not world.add_actor_at(deck.at(CENTER)),
		"At the same X/Z, each actor excludes another body on its own surface only")
	world.remove_actor(below)
	world.remove_actor(above)
	for climbing: bool in [true, false]:
		var start := world.surface.at(NORTH) if climbing else deck.at(upper)
		var goal := deck.at(upper) if climbing else world.surface.at(NORTH)
		var walker := world.add_actor_at(start)
		if not _record(walker and walker.move_to_location(goal), "Queue the join from layer %d" % int(not climbing)):
			world.remove_actor(walker)
			continue
		_ticks(world, 9)
		_record(walker.location.key() == start.key() and walker.walk.layer_at(walker.walk.position) == int(climbing)
			and walker.walk.occupies(NORTH, 0) and walker.walk.occupies(upper, 1)
			and not world.add_actor(NORTH) and not world.add_actor_at(deck.at(upper))
			and not world.detach_region(ROAD),
			"Before a join commits, both floor-specific endpoints stay reserved and pin the region")
		_record(walker.move_to_location(start) and _arrive(world, walker) and walker.location.key() == start.key()
			and not walker.walk.occupies(goal.tile, int(climbing)),
			"Reversing mid-join returns to the previous center and releases the abandoned floor")
		_record(walker.move_to_location(goal) and _arrive(world, walker) and walker.location.key() == goal.key()
			and not walker.walk.occupies(start.tile, int(not climbing)),
			"Retry commits exactly the chosen floor and releases the origin")
		world.remove_actor(walker)
	_record(world.detach_region(ROAD) and not world.grid.is_loaded(CENTER, 1),
		"Detaching an unoccupied owning region removes its upper navigation")
	world.shutdown()
	map.free()


func _check_fallback() -> void:
	var map := Map.new()
	var world := map.create_simulation()
	var deck := world.surfaces.get_surface(DECK)
	var ground := world.surface.at(CENTER)
	var raised := deck.at(CENTER)
	var north := world.add_actor(NORTH)
	var south := world.add_actor(SOUTH)
	var lower := world.add_actor(Vector2i(54, 9))
	_record(lower.move_to_location(raised) and _arrive(world, lower) and lower.location.key() == ground.key(),
		"With both landings occupied, a deck request from below stays on the accessible ground")
	world.remove_actor(lower)
	var upper := world.add_actor_at(deck.at(Vector2i(58, 15)))
	_record(upper.move_to_location(ground) and _arrive(world, upper) and upper.location.key() == raised.key(),
		"With both landings occupied, a ground request from above stays on the accessible deck")
	_record(upper.move_to_location(ground) and not upper.walk.is_moving() and upper.location.key() == raised.key(),
		"Repeating an unreachable cross-floor request at matching X/Z cannot snap layers")
	world.remove_actor(north)
	_record(upper.move_to_location(ground) and _arrive(world, upper) and upper.location.key() == ground.key()
		and south.location.tile == SOUTH, "Freeing only one landing restores the correct-floor route")
	world.shutdown()
	map.free()


func _check_house_fallback() -> void:
	var data := _yard_layout()
	var house := _placement(&"fallback_house", Placement.Kind.HOUSE, Vector2i(61, 5))
	house.size = Vector2i(9, 9)
	var chest := _placement(&"blocked_rear", Placement.Kind.CHEST, Vector2i(61, 6))
	chest.facing = Placement.Facing.EAST
	data.placements.append_array([house,
		_placement(&"fallback_door", Placement.Kind.EDGE_DOOR, Vector2i(61, 5)), chest])
	var map := Map.new(data)
	if not _record(map.load_error.is_empty(), "Build the projected door swing fixture"):
		map.free()
		return
	var world := map.create_simulation()
	var goal := Vector2i(65, 9)
	var outside := world.surface.at(Vector2i(60, 9))
	var start := Vector3i(58, 9, 0)
	var actor := world.add_actor(CENTER)
	var flood := world.grid.reachable_cells(start)
	_record(not flood.has(Vector3i(65, 9, 0)) and flood.has(Vector3i(60, 9, 0))
		and actor.move_to(goal) and _arrive(world, actor) and actor.location.key() == outside.key(),
		"A lone walker approaches the sealed house on ground despite a deck at the same X/Z")
	world.remove_actor(actor)
	# The actor-specific query must neither return the cached static reachability
	# nor poison it when this occupant leaves.
	var blocker := world.add_actor(outside.tile)
	actor = world.add_actor(CENTER)
	_record(blocker and actor.move_to(goal) and _arrive(world, actor) and actor.walk.layer == 0
		and actor.location.tile != outside.tile, "An actor blocks only the matching ground fallback")
	world.remove_actor(blocker)
	world.remove_actor(actor)
	actor = world.add_actor(CENTER)
	_record(actor.move_to(goal) and _arrive(world, actor) and actor.location.key() == outside.key(),
		"Clearing the occupant restores the same fallback from the original approach (tile %s)" % actor.location.tile)
	world.shutdown()
	map.free()


func _check_interaction() -> void:
	var data := _yard_layout()
	var placement := _placement(&"under_deck", Placement.Kind.CHEST, CENTER + Vector2i.RIGHT)
	placement.facing = Placement.Facing.WEST
	data.placements.append(placement)
	var map := Map.new(data)
	if not _record(map.load_error.is_empty(), "Place an interaction under the span"):
		map.free()
		return
	var world := map.create_simulation()
	var chest := map.targets_by_id[placement.id] as Chest
	var actor := world.add_actor_at(world.surfaces.get_surface(DECK).at(CENTER))
	var resolution: Array[bool] = []
	actor.resolved.connect(func(_target: Interactable, _action: StringName, result: Interactable.Result) -> void:
		resolution.append(result.success))
	_record(not actor.in_reach(chest, &"Open") and actor.interact(chest, &"Open") and not chest.is_open
		and actor.walk.destination_layer == 0 and resolution.is_empty(),
		"Matching X/Z on the deck queues a route to the chest instead of remote access")
	_record(_arrive(world, actor) and chest.is_open and resolution == [true] and actor.walk.layer == 0
		and actor.location.tile == CENTER,
		"The ground chest opens exactly once after walking down and reaching it")
	world.shutdown()
	map.free()


func _check_viewport_and_restore() -> void:
	_mount()
	var data := _game.manager.snapshot()
	data.location[3] = Vector2i(57, 7)
	if not _record(_game.manager.restore(data).is_empty(), "Restore near close-up masonry"):
		return
	_game.camera._orbit(Vector2(_game.camera._yaw - 512.0, 216.0 - _game.camera._pitch))
	await _settle()
	var cap := _game.camera.unproject_position(Vector3(58.5, 3.4, 7.38))
	var capped := _game._pick(cap)
	Inputs.click(root, cap)
	_record(capped and capped.surface == _game.world.surface
		and not capped.ground and capped.tile == Vector2i(58, 7)
		and not _game.walk.is_moving() and _game.walk.tile == data.location[3],
		"The visible bridge cap selects the blocked ground tile at its support")
	var face := cap + Vector2(-4, 0)
	var support := _game._pick(face)
	Inputs.click(root, face)
	_record(support and support.surface == _game.world.surface
		and not support.ground and support.tile == Vector2i(58, 7)
		and not _game.walk.is_moving() and _game.walk.tile == data.location[3],
		"Clicking the masonry face beside the cap stops at the blocked support")
	var open_road := cap + Vector2(-16, 0)
	var road_pick := _game._pick(open_road)
	Inputs.click(root, open_road)
	_record(road_pick and road_pick.surface == _game.world.surface
		and road_pick.ground and road_pick.tile == Vector2i(56, 8)
		and _arrive(_game.world, _game.actor) and _game.walk.tile == road_pick.tile,
		"A click beside the support reaches the exposed road")
	data.location[3] = CENTER
	if not _record(_game.manager.restore(data).is_empty(), "Restore the road beneath the span"):
		return
	_game.camera._orbit(Vector2(_game.camera._yaw, 256.0 - _game.camera._pitch))
	await _settle()
	var oblique := _game._pick(_game.camera.unproject_position(Vector3(58.0, 4.0, 9.0)))
	_record(oblique and oblique.surface.surface_id == DECK and oblique.tile == CENTER,
		"An oblique view picks the foreground deck above the standing tile")
	_game.camera._orbit(Vector2(0, 512.0 - _game.camera._pitch))
	await _settle()
	var click := _game.camera.unproject_position(Vector3(58.0, 4.0, 9.0))
	var deck_pick := _game._pick(click)
	_game.hud.player_outline.button_pressed = false
	var no_outline := _game._pick(click)
	_record(no_outline and no_outline.surface.surface_id == DECK and no_outline.tile == CENTER,
		"Disabling the player outline keeps the opaque deck as the foreground target")
	_game.hud.player_outline.button_pressed = true
	Inputs.click(root, click)
	_game._update_grid(deck_pick)
	var route_mat := _game.route.material_override as ShaderMaterial
	var first_mesh := _game.route.mesh
	var slope_height_changed := false
	for tick in 240:
		if not _game.walk.is_moving():
			break
		_game.world.advance(STEP)
		_game._place_player(_game.walk.position)
		_game._update_route()
		if _game.player.position.y > 1.55 and _game.player.position.y < 3.95:
			var head: Vector3 = route_mat.get_shader_parameter("head")
			slope_height_changed = slope_height_changed or (
				is_equal_approx(head.y, _game.player.position.y + RouteLine.HEIGHT) and _game.route.mesh == first_mesh)
	_record(deck_pick and deck_pick.surface.surface_id == DECK and deck_pick.tile == CENTER
		and _game.grid.get_shader_parameter("destination_layer") == 1
		and _game.grid.get_shader_parameter("hover_layer") == 1
		and first_mesh and slope_height_changed and _game.walk.tile == CENTER and _game.walk.layer == 1
		and not _game.route.visible, "An overhead click above the outlined player selects the deck and follows the ramp")
	var top := _game.manager.snapshot()
	var floor_path := _folder.path_join("deck.snapshot")
	_record(top.location[2] == DECK and _game.manager.write_snapshot(floor_path).is_empty(),
		"Save the stable raised surface ID on disk at the same tile as the road")
	var blocked := data.duplicate(true)
	blocked.version = 1
	blocked.erase("stats")
	blocked.erase("stash")
	blocked.erase("run_id")
	blocked.erase("routes")
	blocked.erase("pools")
	blocked.erase("combat")
	blocked.erase("return_point")
	blocked.location[3] = Vector2i(58, 7)
	_record(blocked.version == 1 and not _game.manager.restore(blocked).is_empty()
		and _game.manager.snapshot() == top, "A v1 ground save now on a support fails without replacing live state")
	if not _record(_game.manager.restore(data).is_empty(), "Re-enter at the saved ground location"):
		return
	_game._select(deck_pick, click, false)
	_game._select(deck_pick, click, true)
	_record(not _game.walk.is_moving() and not _game.hud.action_menu.visible and _game.manager.snapshot() == data,
		"Old raised picks cannot walk or open a menu after map replacement")
	_record(_game.manager.load_snapshot(floor_path).is_empty() and _game.manager.snapshot() == top
		and _game.walk.layer == 1 and is_equal_approx(_game.player.position.y, 4.0) and not _game.walk.is_moving(),
		"Reading the saved address reinstates the deck at rest")
	for landing: Vector2i in [NORTH, SOUTH]:
		var rise := 1 if landing == NORTH else -1
		var upper := landing + Vector2i(0, rise)
		for climbing: bool in [true, false]:
			var before := data.duplicate(true)
			before.location[2] = _game.world.surface.surface_id if climbing else DECK
			before.location[3] = landing if climbing else upper
			if not _record(_game.manager.restore(before).is_empty(), "Mount the join endpoint before a mid-step save"):
				return
			var goal := _game.world.surfaces.get_surface(DECK).at(upper) if climbing \
				else _game.world.surface.at(landing)
			var moving := _game.actor.move_to_location(goal)
			_ticks(_game.world, 6 if climbing else 9)
			_game._place_player(_game.walk.position)
			_record(_game.walk.layer_at(_game.walk.position) == 0 and _outline_slope_matches(rise),
				"The outline uses the ramp slope while a step at %s still overlaps the join" % landing)
			if climbing:
				_ticks(_game.world, 3)
				_game._place_player(_game.walk.position)
			var snapshot := _game.manager.snapshot()
			var visual_layer := _game.walk.layer_at(_game.walk.position)
			_record(moving and _game.walk.is_moving() and _game.walk.position != Vector2(before.location[3])
				and visual_layer == (1 if climbing else 0) and snapshot == before
				and _game.manager.restore(snapshot).is_empty() and _game.manager.snapshot() == before
				and _game.walk.position == Vector2(before.location[3]) and not _game.walk.is_moving(),
				"Restore from an in-flight join commits only the previous center and surface")
			if climbing:
				_record(_game.walk.layer == 0 and _outline_slope_matches(0),
					"Restoring to the ground landing at %s clears the raised floor slope" % landing)
			else:
				var arrived := _game.actor.move_to_location(goal) and _arrive(_game.world, _game.actor)
				_game._place_player(_game.walk.position)
				_record(arrived and _game.walk.layer == 0 and _outline_slope_matches(0),
					"Finishing the descent at %s clears the raised floor slope" % landing)


func _outline_slope_matches(direction: int) -> bool:
	var parts := _game.figure.find_children("*", "MeshInstance3D", true, false)
	if parts.is_empty():
		return false
	for part: MeshInstance3D in parts:
		var slope = part.get_instance_shader_parameter(&"floor_slope")
		if not slope is Vector2 or not is_zero_approx(slope.x) or signf(slope.y) != float(direction):
			return false
	return true


func _check_stream() -> void:
	await process_frame
	var map := Map.new(null, &"streaming_bridge", &"", null, true)
	if not _record(map.load_error.is_empty() and map.load_arrival(Vector2i.ZERO).is_empty(),
			"Prepare a streamed yard with the marked layer initially absent"):
		map.free()
		return
	root.add_child(map)
	var world := map.create_simulation()
	var stream := Stream.new(map, world)
	var shore := Vector2i(17, 9)
	var far := Vector2i.ZERO
	var deck := world.surfaces.get_surface(DECK)
	var absent := not world.grid.is_loaded(CENTER, 1) and not map.ground.raised.has(1)
	var staged := await _stream_until(stream, shore, func() -> bool:
		return stream.region == ROAD and stream.phase == Stream.Phase.LINKING)
	_record(absent and staged and not world.grid.is_loaded(CENTER, 1)
		and not map.ground.regions[ROAD].is_visible_in_tree() and map.ground.raised.has(1),
		"An in-flight layer has neither published navigation nor visible terrain")
	var canceled: WeakRef = weakref(map.ground.raised[1]) if staged else null
	var rolled_back := await _stream_until(stream, far, func() -> bool:
		return not stream.busy() and not map.ground.regions.has(ROAD))
	await process_frame
	_record(rolled_back and canceled and not canceled.get_ref()
		and not world.grid.is_loaded(CENTER, 1) and not map.ground.raised.has(1),
		"Reversing during publication discards the staged bridge and its navigation")
	var published := await _stream_until(stream, shore, func() -> bool:
		return world.grid.is_loaded(CENTER, 1) and map.ground.ready_for(map.ground.entries[ROAD]))
	var terrain := map.ground.raised.get(1) as Node3D
	if _record(published and terrain and world.pick_at(deck.at(CENTER)),
			"Returning publishes raised picking, navigation and regional geometry together"):
		var mesh := terrain.get_node("Terrain") as MeshInstance3D
		var released: WeakRef = weakref(terrain)
		terrain = null
		_record(mesh.material_override == map.ground.grid and mesh.get_instance_shader_parameter(&"surface_layer") == 1,
			"The raised mesh shares the grid while retaining a per-instance layer")
		mesh = null
		var walker := world.add_actor_at(deck.at(CENTER))
		for tick in 24:
			stream.advance(far)
			await process_frame
		_record(walker and world.grid.is_loaded(CENTER, 1) and released.get_ref(),
			"A live actor on the upper floor pins the region outside the retention radius")
		world.remove_actor(walker)
		var retired := await _stream_until(stream, far, func() -> bool:
			return not stream.busy() and not map.ground.regions.has(ROAD))
		await process_frame
		_record(retired and not released.get_ref() and not world.grid.is_loaded(CENTER, 1)
			and not world.pick_at(deck.at(CENTER)) and not ResourceLoader.has_cached(DECK_MODEL),
			"Retirement clears elevated picking, topology, node and scene cache after the actor leaves")
	world.shutdown()
	map.queue_free()
	await process_frame


func _stream_until(stream: Stream, tile: Vector2i, condition: Callable) -> bool:
	for frame in 720:
		stream.advance(tile)
		if condition.call():
			return true
		await process_frame
	return false


func _mount() -> void:
	_game = Main.instantiate() as Game
	_game.saves.directory = _folder
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	root.add_child(_game)
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.hud.grid_toggle.set_pressed_no_signal(true)
	_game.hud.route_line.set_pressed_no_signal(true)
	_game._apply_preferences()


func _unmount() -> void:
	if _game:
		_game.queue_free()
		_game = null
	await process_frame
	await process_frame


func _settle() -> void:
	for tick in 12:
		await physics_frame
		await process_frame


func _yard_layout() -> Layout:
	return Map.MAPS.definition_for(&"test_yard").duplicate(true) as Layout


func _floor_data(data: Layout) -> Surface:
	for region in data.regions:
		if region.id == ROAD:
			return region.surfaces[0]
	return null


func _placement(id: StringName, kind: int, tile: Vector2i) -> Placement:
	var p := Placement.new()
	p.id = id
	p.kind = kind
	p.tile = tile
	p.facing = Placement.Facing.NORTH
	return p


func _rejected_map(data: Layout, label: String) -> void:
	var map := Map.new(data, &"bad_bridge", &"", null, true)
	_record(not map.load_error.is_empty() and not map.ground, label)
	map.free()


func _arrive(world: World, actor: Actor) -> bool:
	for tick in 900:
		if not actor.walk.is_moving():
			world.advance(STEP)
			return true
		world.advance(STEP)
	return false


func _ticks(world: World, count: int) -> void:
	for tick in count:
		world.advance(STEP)


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
