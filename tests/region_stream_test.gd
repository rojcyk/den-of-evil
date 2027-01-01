extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- region_stream.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Map := preload("res://game/world/map_instance.gd")
const Layout := preload("res://game/world/map_definition.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const LightFixture := preload("res://game/world/light_fixture.gd")
const Stream := preload("res://game/world/region_stream.gd")
const Changes := preload("res://game/world/world_changes.gd")
const Items := preload("res://game/items/catalog.gd")
const Graph := preload("res://game/world/grid_graph.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const YARD := &"yard"
const ROAD := &"toll_road"
const APPROACH := &"toll_approach"
const EAST := &"east_road"
const CHEST := &"courtyard_chest"
const GONE := &"house_door"
const EAST_DOOR := &"tollhouse_east"
const LEVER_HEARTH := &"east_road_hearth"
const LEVER_GATE := &"yard_lever_gate"
const LEVER_EDGE := Vector2i(2, 8)
const MAP_ID := &"test_yard"
const STORED_PATH := "res://game/world/terrain.glb"
const CHEST_MODEL := "res://game/world/obstacles/chest.glb"
const ROCK_MODEL := "res://game/world/obstacles/rock.glb"
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_folder = ProjectSettings.globalize_path("user://region-stream-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _record(DirAccess.make_dir_absolute(_folder) == OK, "Create isolated streaming profile"):
		await _round_trip()
		await _unmount()
		await _visible_arrivals()
		await _unmount()
		await _staging()
		await _unmount()
		await _request_retry()
		await _unmount()
		await _remote_lever()
		await _unmount()
		_check_default_stock_replaced_by_records()
		_clean()
	print("Region stream tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _round_trip() -> void:
	_mount("journey")
	if not _record(_game.ground.regions.keys() == [YARD] and _game.walk.tile == Vector2i.ZERO
			and _game.world.grid.tile_state(Vector2i(33, 9)) == Graph.TileState.UNLOADED
			and _game.world.grid.tile_state(Vector2i(33, 1)) == Graph.TileState.OUTSIDE,
			"Only the yard is resident at spawn, and unavailable floor keeps its authored identity"):
		return
	var chest := _game.yard.chest
	var old_chest: WeakRef = weakref(chest)
	var old_piece: WeakRef = weakref(_game.ground.regions[YARD])
	var rock := _road_rock()
	if not _record(rock != null and rock.layers != 0,
			"The yard rock has its normal render layers at spawn"):
		return
	var rock_layers := rock.layers
	var old_rock: WeakRef = weakref(rock)
	rock = null
	if not _record(YardFixture.open_yard_chest(_game) and _game.items.take_all() == 101
			and _game.items.bag.quantity_at(0) == 100 and _game.items.bag.has_item(YardFixture.HOUSE_KEY),
			"Take All moves the coins and house key into the player bag"):
		return
	if not _record(YardFixture.resolve(_game, chest, &"Close") and YardFixture.resolve(_game, chest, &"Lock"),
			"Close and lock the yard chest using the retained chest key"):
		return
	chest = null
	_game.world.remove_target(_game.yard.targets_by_id[GONE])

	if not _record(await _walk(Vector2i(30, 9)) and await _idle() and await _walk(Vector2i(34, 9))
			and await _walk(Vector2i(31, 9)), "Walk across the preloaded sloped edge and reverse"):
		return
	if not _record(await _walk(Vector2i(45, 9)) and await _idle() and await _walk(Vector2i(52, 9)),
			"Walk across the two-region tollhouse through both unlocked doors"):
		return
	rock = _road_rock()
	_record(rock != null and rock.layers == 0 and rock.is_visible_in_tree()
		and _game.world.grid.tile_state(Vector2i(4, 0)) == Graph.TileState.BLOCKED,
		"The distant yard rock skips rendering while its region and blocked tile stay active")
	rock = null
	var east := _game.yard.targets_by_id[EAST_DOOR] as Door
	east.perform(&"Close")
	east.perform(&"Lock")
	east = null
	if not _record(_game.actor.move_to(Vector2i(75, 9)) and await _stage(YARD, Stream.Phase.UNLINKING),
			"Cross onto East Road and begin retiring the distant yard while still walking"):
		return
	var outgoing := _game.manager.snapshot()
	_record(outgoing.location[3] == Vector2i(69, 9) and _game.walk.is_moving()
		and not _game.ground.regions[YARD].visible and _game.saves.commit(_game.manager).is_empty(),
		"Save during unlink uses the last committed player center and keeps the yard hidden")
	if not _record(await _arrive(Vector2i(75, 9)) and await _idle()
			and not _game.ground.regions.has(YARD) and not old_chest.get_ref() and not old_piece.get_ref()
			and not old_rock.get_ref()
			and not ResourceLoader.has_cached(STORED_PATH) and not ResourceLoader.has_cached(CHEST_MODEL),
			"Completed retirement releases scene, target and regional model resources"):
		return
	await _unmount()
	_mount("journey")
	if not _record(_game.manager.snapshot() == outgoing and not _game.walk.is_moving()
			and _game.ground.regions.size() == 3 and not _game.ground.regions.has(YARD)
			and _game.ground.regions.has(APPROACH) and _game.ground.regions.has(ROAD) and _game.ground.regions.has(EAST),
			"Resume at rest with the whole visible east neighborhood and the distant yard unloaded"):
		return
	if not _record(await _walk(Vector2i(64, 9)) and await _stage(YARD, Stream.Phase.LINKING)
			and not _game.ground.regions[YARD].visible and not _game.world.grid.is_region_loaded(YARD),
			"Reverse over the east seam while the yard stages terrain and navigation together"):
		return
	rock = _road_rock()
	_record(rock != null and rock.layers == 0 and not rock.is_visible_in_tree(),
		"The rock registers for culling during the hidden yard reload")
	rock = null
	var incoming := _game.manager.snapshot()
	_record(incoming.location[3] == Vector2i(64, 9) and _game.saves.commit(_game.manager).is_empty()
		and await _idle() and _game.manager.snapshot() == incoming and not _game.walk.is_moving(),
		"Save during incoming work and retain that snapshot when background publication finishes")
	await _unmount()
	_mount("journey")
	if not _record(_game.manager.snapshot() == incoming and not _game.walk.is_moving()
			and not _game.ground.regions.has(YARD), "Second remount resumes exactly the committed center without an old route"):
		return
	if not _record(await _idle() and await _walk(Vector2i(52, 9))
			and _game.yard.targets_by_id[EAST_DOOR].locked and _game.actor.move_to(Vector2i(45, 9))
			and _game.walk.steps_left() == 13 and await _arrive(Vector2i(45, 9)),
			"After replacing residency, the remembered tollhouse lock forces the thirteen-step bypass"):
		return
	if not _record(await _walk(Vector2i(30, 9)), "Return across the reattached sloped yard seam"):
		return
	rock = _road_rock()
	_record(rock != null and rock.is_visible_in_tree() and rock.layers == rock_layers
		and _game.world.grid.tile_state(Vector2i(4, 0)) == Graph.TileState.BLOCKED,
		"The reattached rock regains its render layers as the player returns and still blocks its original tile")
	chest = _game.yard.chest
	_record(chest and chest.locked and not chest.is_open and chest.contents.used() == 0
		and _game.items.bag.quantity_at(0) == 100 and not _game.items.container
		and not _game.yard.targets_by_id.has(GONE), "No loot, old container window or removed door resurrects")


func _remote_lever() -> void:
	var layout := Map.MAPS.definition_for(MAP_ID).duplicate() as Layout
	var link := preload("res://game/world/village/ash_lever.tres").duplicate() as Placement.Lever
	link.id = &"remote_gate_release"
	link.hearth_id = LEVER_HEARTH
	link.gate_id = LEVER_GATE
	link.gate_name = "Distant gate"
	link.bolted = "Bolted from within."
	link.pulled = "The gate opens."
	var gate_placement := Placement.new()
	gate_placement.id = LEVER_GATE
	gate_placement.kind = Placement.Kind.EDGE_DOOR
	gate_placement.tile = LEVER_EDGE
	gate_placement.facing = Placement.Facing.NORTH
	gate_placement.model_path = "res://game/world/village/bedroom_door.glb"
	gate_placement.starts_locked = true
	gate_placement.lever = link
	var hearth_placement := Placement.new()
	hearth_placement.id = LEVER_HEARTH
	hearth_placement.kind = Placement.Kind.HEARTH
	hearth_placement.tile = Vector2i(75, 7)
	hearth_placement.size = Vector2i(2, 1)
	hearth_placement.model_path = "res://game/world/village/hearth.glb"
	hearth_placement.light_observations = preload("res://game/world/village/cottage_hearth.tres")
	hearth_placement.lever = link
	var placements := layout.placements.duplicate()
	placements.append_array([gate_placement, hearth_placement])
	layout.placements = placements
	_mount("remote-lever", layout)
	var gate := _game.yard.targets_by_id.get(LEVER_GATE) as Door
	var views := _lever_views()
	var beyond := LEVER_EDGE + Vector2i.UP
	if not _record(gate != null and gate.locked and not gate.is_open and views.size() == 1
			and _game.world.grid.path(LEVER_EDGE, beyond).size() > 2,
			"Start with one live bolted leaf and no direct link across the yard edge"):
		return
	var old_gate: WeakRef = weakref(gate)
	var old_view: WeakRef = weakref(views[0])
	var old_region: WeakRef = weakref(_game.ground.regions[YARD])
	views.clear()
	var source := _game.world.surface.at(LEVER_EDGE)
	if not _record(await _walk(Vector2i(30, 9)) and await _idle()
			and await _walk(Vector2i(45, 9)) and await _idle()
			and await _walk(Vector2i(75, 9)) and await _idle(), "Walk through the streamed seams to the distant hearth"):
		return
	var retired := not _game.ground.regions.has(YARD) and not _game.yard.targets_by_id.has(LEVER_GATE) \
		and _game.world.grid.tile_state(LEVER_EDGE) == Graph.TileState.UNLOADED
	_record(retired and not _game.actor.interact(gate, &"Examine", source),
		"Retirement removes the yard floor, target and ability to use the old door")
	gate = null
	if not _record(retired and not old_gate.get_ref() and not old_view.get_ref() and not old_region.get_ref(),
			"Actual yard retirement frees the old gate, view and regional scene"):
		return
	var hearth := _game.yard.targets_by_id.get(LEVER_HEARTH) as LightFixture
	if not _record(hearth and YardFixture.resolve(_game, hearth, &"Extinguish")
			and YardFixture.resolve(_game, hearth, &"Examine") and YardFixture.resolve(_game, hearth, LightFixture.PULL),
			"The cold hearth can reveal and pull its lever with the linked gate unloaded"):
		return
	var saved := _game.manager.changes.snapshot()
	var records: Dictionary = saved.get([MAP_ID, &""], {})
	_record(hearth.operated and records.get(LEVER_HEARTH, {}).get("discovery_id") == link.id
		and records.get(LEVER_GATE, {}).get("is_open") == true and not _game.yard.targets_by_id.has(LEVER_GATE),
		"Operating at a distance records discovery and the opening without mounting a door")
	if not _record(await _walk(Vector2i(64, 9)) and await _idle() and await _walk(Vector2i(30, 9)),
			"Return to the yard through the same streaming seams"):
		return
	gate = _game.yard.targets_by_id.get(LEVER_GATE) as Door
	views = _lever_views()
	_record(gate and gate.is_open and not gate.locked and gate.progress == 1.0 and views.size() == 1
		and views[0].target == gate and views[0].collision_layer == 0 and gate.actions().is_empty(),
		"The returning region mounts one settled, actionless door with a non-picking leaf")
	_record(_game.world.grid.path(LEVER_EDGE, beyond) == [LEVER_EDGE, beyond]
		and _game.world.grid.path(beyond, LEVER_EDGE) == [beyond, LEVER_EDGE]
		and await _walk(LEVER_EDGE) and await _walk(beyond) and await _walk(LEVER_EDGE)
		and _game.manager.changes.snapshot() == saved,
		"The reconstructed threshold crosses both ways without replaying or changing the saved operation")


func _lever_views() -> Array[DoorView]:
	var views: Array[DoorView] = []
	for node in _game.yard.find_children("*", "StaticBody3D", true, false):
		if node is DoorView and node.target.placement_id == LEVER_GATE:
			views.append(node)
	return views


func _road_rock() -> MeshInstance3D:
	var piece: Node3D = _game.ground.regions.get(YARD)
	if piece:
		for model: Node3D in piece.get_children():
			if model.scene_file_path == ROCK_MODEL and Vector2(model.position.x, model.position.z) == Vector2(4, 0):
				var meshes := model.find_children("*", "MeshInstance3D", true, false)
				if not meshes.is_empty():
					return meshes.front() as MeshInstance3D
	return null


func _visible_arrivals() -> void:
	_mount("arrivals")
	var snapshot := _game.manager.snapshot()
	snapshot.location[3] = Vector2i(75, 9)
	if not _record(_game.manager.restore(snapshot).is_empty() and _game.ground.regions.size() == 3
			and not _game.ground.regions.has(YARD) and _game.world.grid.is_region_loaded(APPROACH)
			and _game.world.grid.is_region_loaded(ROAD) and _game.world.grid.is_region_loaded(EAST),
			"An x75 arrival immediately publishes every road strip in sight without loading the yard"):
		return
	snapshot.location[3] = Vector2i(48, 9)
	if not _record(_game.manager.restore(snapshot).is_empty() and _game.ground.regions.size() == 4
			and _game.world.grid.connected(Vector2i(48, 9), Vector2i(49, 9)),
			"An x48 arrival immediately publishes both halves of the tollhouse and their shared links"):
		return
	_game.camera._orbit(Vector2(_game.camera._yaw - 512.0, 490.0 - _game.camera._pitch))
	await physics_frame
	await process_frame
	var west := _screen_at(Vector2i(47, 10))
	var east := _screen_at(Vector2i(50, 10))
	var west_pick := _game._pick(west)
	var east_pick := _game._pick(east)
	Inputs.click(root, east)
	_record(west_pick and west_pick.tile == Vector2i(47, 10)
		and east_pick and east_pick.tile == Vector2i(50, 10)
		and _game.walk.is_moving() and _game.walk.destination == Vector2i(50, 10),
		"The first viewport input can pick either half and walk across the restored seam")


func _screen_at(tile: Vector2i) -> Vector2:
	var y := _game.ground.height_at(Vector2(tile))
	return _game.camera.unproject_position(Vector3(tile.x, y, tile.y))


func _staging() -> void:
	var layout := _dense_layout()
	_mount("dense", layout)
	_game.set_process(false)
	_game.set_physics_process(false)
	var stream := _game.yard.streamer as Stream
	var scope := Changes.scope(layout, _game.yard.surface.instance_id)
	var stage_id := &"stream-box-000"
	var edited_id := &"stream-box-001"
	if not _record(not _game.ground.regions.has(YARD) and _walk_manually(Vector2i(71, 9)),
			"Start east of the dense prefetch band with only the distant arrival roads loaded"):
		return
	_game.manager.stream()
	_record(not stream.busy(), "The dense region remains unloaded just beyond 38 tiles")
	if not _record(_walk_manually(Vector2i(70, 9)) and await _pump_until(Stream.Phase.LINKING),
			"The 38-tile threshold requests dense yard terrain and reaches the hidden linking stage"):
		return
	var piece := _game.ground.regions[YARD]
	var edited := _game.yard.targets_by_id[edited_id] as Chest
	var weak_piece: WeakRef = weakref(piece)
	var removed: WeakRef = weakref(_game.yard.targets_by_id[stage_id])
	_game.manager.changes.remove(scope, stage_id, Placement.Kind.CHEST)
	edited.contents.add(&"coins", 5)
	edited.locked = true
	_record(not _game.ground.regions[YARD].visible and not _game.world.grid.is_region_loaded(YARD)
		and not _game.world.pick_at(_game.yard.surface.at(edited.tile)) and not _game.actor.interact(edited, &"Unlock") and not _game.yard.targets_by_id.has(stage_id),
		"Staged props and colliders stay unavailable while removals and edits apply")
	piece = null
	if not _record(_walk_manually(Vector2i(73, 9)) and await _pump_until(Stream.Phase.IDLE),
			"Reversal past the retain band cancels the undelivered region and drains staged objects"):
		return
	await process_frame
	await process_frame
	var committed := _game.manager.changes.snapshot()
	edited.contents.add(&"coins", 4)
	edited = null
	_record(_game.manager.changes.snapshot() == committed and not weak_piece.get_ref() and not removed.get_ref(),
		"Retired scene and deleted target release, and old held chest state cannot change the journal")
	if not _record(_walk_manually(Vector2i(70, 9)) and await _pump_until(Stream.Phase.IDLE)
			and _game.world.grid.is_region_loaded(YARD),
			"Return to the dense prefetch boundary and publish the corrected region once"):
		return
	edited = _game.yard.targets_by_id[edited_id] as Chest
	_record(edited and edited.locked and edited.contents.quantity_at(0) == 5
		and not _game.yard.targets_by_id.has(stage_id) and _game.yard.targets_by_id.size() == 135
		and _game.yard.targets_by_id.has(&"west_vault") and _game.yard.targets_by_id.has(&"east_vault"),
		"Staged edits survive a reversal and the tombstoned placement stays absent")
	_record(_walk_manually(Vector2i(72, 9)), "Return to the last dense retention tile")
	_game.manager.stream()
	_record(not stream.busy() and _game.world.grid.is_region_loaded(YARD), "Dense residency is retained at x72")
	if not _record(_walk_manually(Vector2i(73, 9)) and await _pump_until(Stream.Phase.IDLE)
			and not _game.ground.regions.has(YARD), "Dense residency releases one tile beyond its 40-tile band"):
		return
	_game.manager.changes.remove(scope, edited_id, Placement.Kind.CHEST)
	if _record(_walk_manually(Vector2i(70, 9)) and await _pump_until(Stream.Phase.IDLE),
			"Reactivate the same dense region after deleting another target from afar"):
		_record(not _game.yard.targets_by_id.has(edited_id) and not _game.yard.targets_by_id.has(stage_id),
			"Remote and staged removals both persist across release and reactivation")


func _request_retry() -> void:
	_mount("retry")
	_game.set_process(false)
	_game.set_physics_process(false)
	var stream := _game.yard.streamer as Stream
	var entry := _game.ground.entries[APPROACH]
	var correct := entry.terrain_path
	entry.terrain_path = "res://game/world/no-terrain-for-stream-regression.glb"
	var approached := _walk_manually(Vector2i(1, 9))
	_game.manager.stream()
	var requested := approached and stream.phase == Stream.Phase.REQUESTED and stream.region == APPROACH
	var drained := await _pump_until(Stream.Phase.IDLE)
	entry.terrain_path = correct
	if not _record(requested and drained and not _game.ground.regions.has(APPROACH)
			and _game.world.grid.is_region_loaded(YARD),
			"Failed native asset requests leave existing navigation untouched with no partial scene"):
		return
	if not _record(_walk_manually(Vector2i(-5, 9)), "Leave the failed region's retry window"):
		return
	_game.manager.stream()
	if not _record(_walk_manually(Vector2i(2, 9)) and await _pump_until(Stream.Phase.REQUESTED),
			"Returning after the asset is repaired requests it again"):
		return
	if not _record(_game.manager.replace_map(&"toll_fork").is_empty(), "Replace the surface during the renewed request"):
		return
	for frame in 100:
		_game.manager.stream()
		await process_frame
		if _game.manager._retired.is_empty():
			break
	_record(_game.manager._retired.is_empty() and _game.yard.definition.map_id == &"toll_fork"
		and _game.walk.tile == Vector2i(1, 2) and _game.ground.regions.keys() == [YARD],
		"Retired readiness work cannot publish into the replacement map or change the arrival")


func _check_default_stock_replaced_by_records() -> void:
	var layout := Map.MAPS.definition_for(MAP_ID)
	var saved := Changes.new()
	var scope := Changes.scope(layout, &"stock")
	var empty := Chest.new(Vector2i.ZERO)
	empty.locked = true
	saved.record(scope, CHEST, empty)
	var large := Chest.new(Vector2i.ZERO)
	large.contents.add(&"coins", 100)
	var oversize := Changes.new()
	oversize.record(scope, CHEST, large)
	var removed := Changes.new()
	removed.remove(scope, CHEST)
	var coin = Items.COINS
	var original_limit: int = coin.stack_limit
	coin.stack_limit = 10
	var fresh := Map.new(layout)
	var restored_empty := Map.new(layout, &"empty", &"", saved)
	var restored_large := Map.new(layout, &"large", &"", oversize)
	var restored_removed := Map.new(layout, &"removed", &"", removed)
	coin.stack_limit = original_limit
	_record(not fresh.load_error.is_empty() and restored_empty.load_error.is_empty()
		and restored_empty.chest.locked and restored_empty.chest.contents.used() == 0,
		"A saved empty chest skips now-invalid authored starting stock when a stack limit drops")
	_record(restored_large.load_error.is_empty() and restored_large.chest.contents.quantity_at(0) == 100,
		"Saved over-limit stock remains in its exact slot instead of being clipped or replaced")
	_record(restored_removed.load_error.is_empty() and not restored_removed.chest,
		"A removed chest cannot validate or allocate its old default stock")
	for fixture in [fresh, restored_empty, restored_large, restored_removed]:
		fixture.free()


func _dense_layout() -> Layout:
	var original := Map.MAPS.definition_for(MAP_ID)
	var layout := original.duplicate() as Layout
	var placements: Array[Placement] = []
	for p in original.placements:
		if p.id == original.spawn_id:
			var spawn := p.duplicate() as Placement
			spawn.tile = Vector2i(75, 9)
			placements.append(spawn)
		elif p.tile.x > 32:
			placements.append(p)
	for i in 132:
		var p := Placement.new()
		p.kind = Placement.Kind.CHEST
		p.id = StringName("stream-box-%03d" % i)
		p.tile = Vector2i(-32 + i % 64, 12 + floori(i / 64.0))
		placements.append(p)
	layout.placements = placements
	return layout


func _mount(case_name: String, layout: Layout = null) -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join(case_name + ".cfg")
	_game.saves.directory = _folder.path_join(case_name)
	if layout:
		var map := Map.new(layout, &"dense-test", &"", null, true)
		map.name = "Map"
		_game.get_node("WorldManager").add_child(map)
	root.add_child(_game)
	current_scene = _game


func _unmount() -> void:
	if is_instance_valid(_game):
		current_scene = null
		_game.queue_free()
		await process_frame
		await process_frame
		_game = null
	paused = false


func _walk(tile: Vector2i) -> bool:
	return _game.actor.move_to(tile) and await _arrive(tile)


func _arrive(tile: Vector2i) -> bool:
	for i in 1000:
		if not _game.walk.is_moving():
			break
		await physics_frame
	return _game.walk.tile == tile and not _game.walk.is_moving()


func _walk_manually(tile: Vector2i) -> bool:
	if not _game.actor.move_to(tile):
		return false
	for i in 400:
		if not _game.walk.is_moving():
			break
		_game.manager.advance(STEP)
	return _game.walk.tile == tile and not _game.walk.is_moving()


func _stage(id: StringName, phase: int) -> bool:
	var stream := _game.yard.streamer as Stream
	for i in 600:
		if stream.region == id and stream.phase == phase:
			return true
		await process_frame
	return false


func _idle() -> bool:
	var stream := _game.yard.streamer as Stream
	for i in 600:
		await process_frame
		if not stream.busy():
			await process_frame
			if not stream.busy():
				return true
	return false


func _pump_until(phase: int) -> bool:
	var stream := _game.yard.streamer as Stream
	for i in 800:
		_game.manager.stream()
		if stream.phase == phase:
			return true
		await process_frame
	return false


func _clean() -> void:
	var folder := DirAccess.open(_folder)
	if not folder:
		return
	for case_name in ["journey", "dense", "retry", "remote-lever"]:
		var saves := DirAccess.open(_folder.path_join(case_name))
		if saves and not folder.is_link(case_name):
			for file in saves.get_files():
				saves.remove(file)
			folder.remove(case_name)
	for file in folder.get_files():
		folder.remove(file)
	DirAccess.remove_absolute(_folder)


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed

