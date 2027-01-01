extends SceneTree
## Exercise furniture, fireplaces and table candles through the live maps and commands.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Target := preload("res://game/world/interactable.gd")
const Door := preload("res://game/world/door.gd")
const View := preload("res://game/world/interactable_view.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const GraphicsFixture := preload("res://tests/graphics_fixture.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const ASHWICK := &"ashwick"
const GALLERY := &"asset_map"
const COTTAGE_FIRE := &"cottage_hearth"
const WEAVER_FIRE := &"weaver_hearth"
const EXHIBIT_FIRE := &"hearth"
const CROFT_DOOR := &"croft_entry"
const CROFT_FIRE := &"croft_hearth"
const CROFT_TABLE := &"croft_table"
const PRIEST_TABLE := &"priest_table"
const PRIEST_BED := Vector2i(-4, -18)
const COTTAGE_TABLE := &"cottage_table"
const WEAVER_TABLE := &"weaver_table"
const EXHIBIT_LONG_TABLE := &"table_long"
const EXHIBIT_ABANDONED_TABLE := &"table_abandoned"
const CHURCH_ALTAR := &"high_altar"
const EXHIBIT_ALTAR := &"altar"
const HOUSE_TABLES: Array[StringName] = [
	COTTAGE_TABLE, WEAVER_TABLE, CROFT_TABLE, &"byre_table", &"spinney_table", &"spinney_bedside",
	PRIEST_TABLE,
]
const EXHIBIT_TABLES: Array[StringName] = [&"table_small", &"table", EXHIBIT_LONG_TABLE, EXHIBIT_ABANDONED_TABLE]
const ACTIONS := {
	"chair": &"Sit", "bed": &"Lie down", "bed_quilt": &"Lie down", "hearth": &"Extinguish",
}
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _resolved: Array = []
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = OS.get_temp_dir().path_join("furniture-hearth-%d-%d" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate the furniture and hearth save profile"):
		await _mount()
		if _check(_playing(ASHWICK), "Begin a fresh game in Ashwick"):
			await _locked_cottage()
			await _locked_croft()
			await _exercise_all()
			await _exercise_tables(HOUSE_TABLES)
			_check_candle_light_clearance()
			await _persistence()
		if _game:
			await _unmount()
		for file in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(file))
		_check(DirAccess.remove_absolute(_folder) == OK, "Remove the isolated profile")
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE + [
		"res://game/audio/ashwick/fireplace.ogg",
		"res://game/audio/interaction/snuff.ogg",
		"res://game/audio/interaction/light.ogg",
	]), "Release the village ambience and fixture sounds before stopping the test")
	print("Furniture and hearth tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _mount() -> void:
	_game = Main.instantiate() as Game
	_game.saves.directory = _folder
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.manager.session.resolved.connect(_on_resolved)
	_resolved.clear()
	await process_frame


func _unmount() -> void:
	_game.queue_free()
	_game = null
	await process_frame
	paused = false


func _playing(map_id: StringName) -> bool:
	return _game.phase == Game.Phase.PLAYING and _game.yard and _game.yard.definition.map_id == map_id


func _locked_cottage() -> void:
	var fire := _target(COTTAGE_FIRE)
	var bed := _first_target("bed_quilt")
	var door := _target(&"cottage_entry") as Door
	var exterior := Vector2i(-13, -2)
	var roof: Placement = _game.yard.placements[&"cottage_roof"]
	if not _check(fire and door and await _walk_to(exterior) and door.perform(&"Lock").success,
			"Reach the outside of the cottage behind its lit hearth and lock its closed door"):
		return
	_game.actor.interact(fire, &"Extinguish")
	await _settle()
	_check(fire.primary_action() == &"Extinguish" and not roof.footprint().has_point(_game.walk.tile)
		and _successes(fire, &"Extinguish") == 0,
		"A hearth cannot be extinguished through the wall or from outside the locked cottage")
	if _check(bed and await _walk_to(Vector2i(-15, 2)), "Approach the bed's thin cottage wall from outside"):
		_game.actor.interact(bed, &"Lie down")
		await _settle()
		_check(not _resting() and not roof.footprint().has_point(_game.walk.tile)
			and _successes(bed, &"Lie down") == 0,
			"The bed's adjacent exterior tile cannot bypass the locked door")
	await _cottage_roof(bed, roof, door)


func _locked_croft() -> void:
	var door := _target(CROFT_DOOR) as Door
	if not _check(door and door.locked and not door.is_open,
			"The abandoned croft starts locked and shut"):
		return
	var outside := door.tile + door.facing
	if not _check(await _walk_to(outside), "Reach the locked croft's threshold from outside"):
		return
	_check(not await _walk_to(door.tile - door.facing) and _game.walk.tile == outside
		and door.locked and not door.is_open, "A walk into the locked croft stops at the near side")
	var point := await _screen_point(door)
	if not _check(point != Vector2.INF, "The locked croft door can be picked"):
		return
	var resisted := [false]
	door.lock_resisted.connect(func() -> void: resisted[0] = true, CONNECT_ONE_SHOT)
	Inputs.click(root, point)
	_check(await _settle() and resisted[0] and door.locked and not door.is_open,
		"Clicking the locked croft door tries the latch and leaves it shut")
	Inputs.click(root, point, MOUSE_BUTTON_RIGHT)
	await process_frame
	var unlock := _choice("Unlock")
	if not _check(unlock and door.locked, "The croft door menu offers Unlock"):
		return
	Inputs.click(root, unlock.get_global_rect().get_center())
	if not _check(await _settle() and not door.locked and not door.is_open,
			"Selecting Unlock releases the croft door without opening it"):
		return
	_check(await _walk_to(door.tile - door.facing) and door.is_open,
		"The unlocked croft can be entered normally")


func _cottage_roof(bed: Target, placement: Placement, door: Door) -> void:
	var roof: Node3D
	for model: Node3D in _game.ground.roofs:
		if model.scene_file_path == placement.model_path:
			roof = model
			break
	var view := _view_for(bed)
	if not _check(bed and roof and view and await _walk_to(Vector2i(-15, 2)),
			"Stand outside the closed cottage roof with the bed close to the camera"):
		_check(door.perform(&"Unlock").success, "Unlock the cottage for the furniture tour")
		return
	var camera := _game.camera
	var pitch := camera._pitch
	camera._orbit(Vector2(0, camera.MAX_PITCH - pitch))
	await physics_frame
	var point := camera.unproject_position(view.global_position + Vector3.UP * 0.35)
	var pick := _game._pick(point)
	Inputs.click(root, point, MOUSE_BUTTON_RIGHT)
	await process_frame
	_check(GraphicsFixture.roof_matches(roof, false) and root.get_visible_rect().has_point(point)
		and pick and not pick.primary and bed not in pick.targets
		and not _game.hud.action_menu.visible,
		"The roof hides the bed from overhead picking and its menu while the floor stays selectable")
	_check_covered_table(roof)
	_game.hud.action_menu.hide()
	if _check(door.perform(&"Unlock").success and await _walk_to(Vector2i(-12, 1)),
			"Walk into the cottage through the unlocked door"):
		point = await _screen_point(bed)
		var exposed := GraphicsFixture.roof_matches(roof, true) and point != Vector2.INF
		_check(exposed, "The same bed is pickable after the roof cuts away on entry")
		if exposed:
			Inputs.click(root, point)
			_check(await _settle() and _resting() == bed and await _use(bed, &"Stand up"),
				"Clicking the exposed cottage bed lies down and still permits standing up")
		await _touch_while_leaving(bed, roof)
	camera._orbit(Vector2(0, pitch - camera._pitch))


func _check_covered_table(roof: Node3D) -> void:
	var table := _target(COTTAGE_TABLE)
	var view := _view_for(table) if table else null
	if not _check(view != null, "Find the cottage table beneath the visible roof"):
		return
	var point := _game.camera.unproject_position(view.global_position + Vector3.UP * 0.75)
	var pick := _game._pick(point)
	_check(GraphicsFixture.roof_matches(roof, false) and root.get_visible_rect().has_point(point)
		and pick and not pick.primary and table not in pick.targets,
		"The visible roof conceals the table candle action while leaving floor picking available")


func _touch_while_leaving(bed: Target, roof: Node3D) -> void:
	if not _check(await _walk_to(Vector2i(-8, 1)) and GraphicsFixture.roof_matches(roof, true),
			"Stand just inside the open cottage doorway with the roof cut away"):
		return
	var exit_tile := Vector2i(-7, 1)
	var point := await _screen_point(bed)
	if not _check(point != Vector2.INF and _game.actor.move_to(exit_tile),
			"Begin walking out while the bed remains visible"):
		return
	var before := _successes(bed, &"Lie down")
	Inputs.touch(root, point, true)
	var reached_exit := await _settle() and _game.walk.tile == exit_tile and GraphicsFixture.roof_matches(roof, false)
	Inputs.touch(root, point, false)
	_check(reached_exit and await _settle() and _game.walk.tile == exit_tile
		and _successes(bed, &"Lie down") == before and not _resting(),
		"A touch released after the roof returns cannot turn the player back to the hidden bed")


func _exercise_all() -> void:
	var map_id := _game.yard.definition.map_id
	var examined := {}
	for placement: Placement in _game.yard.definition.placements:
		var model := placement.model_path.get_file().get_basename()
		if not ACTIONS.has(model):
			continue
		examined[model] = true
		var target := _target(placement.id)
		var initially_lit := placement.id != CROFT_FIRE
		var action: StringName = &"Light" if not initially_lit else ACTIONS[model]
		if not _check(target and target.primary_action() == action
				and _same_solid_footprint(placement, target),
				"%s %s offers %s and keeps its solid footprint" % [map_id, placement.id, action]):
			continue
		var approaches := target.action_cells(action)
		if not _check(await _use(target, action) and _legal_approach(target, approaches),
				"%s %s resolves %s exactly once from a reachable floor tile" % [map_id, placement.id, action]):
			continue
		if model == "hearth":
			var reverse := &"Light" if initially_lit else &"Extinguish"
			_check(target.primary_action() == reverse and _fire_visual(target, not initially_lit)
				and await _use(target, reverse) and target.primary_action() == action
				and _fire_visual(target, initially_lit),
				"%s can toggle its flames and light in both directions" % placement.id)
		else:
			var return_tile := _game.walk.tile
			_check(_resting() == target and _traveller_pose(target, model != "chair"),
				"%s uses the matching player pose at its own position and facing" % placement.id)
			_check(_resting() == target and target.primary_action() == &"Stand up"
				and await _use(target, &"Stand up") and not _resting()
				and _game.walk.tile == return_tile and _traveller_pose(null),
				"%s releases the player onto their approach in the standing pose" % placement.id)
	_check(examined.has_all(ACTIONS.keys()), "%s includes chairs, both beds and hearths" % map_id)


func _exercise_tables(ids: Array[StringName]) -> void:
	for id in ids:
		var table := _target(id)
		var placement := _game.yard.placements.get(id) as Placement
		var initially_lit := id not in [CROFT_TABLE, EXHIBIT_ABANDONED_TABLE]
		var action := &"Extinguish" if initially_lit else &"Light"
		var reverse := &"Light" if initially_lit else &"Extinguish"
		if not _check(table and placement and table.primary_action() == action
				and _same_solid_footprint(placement, table) and _fire_visual(table, initially_lit),
				"%s starts with its expected candle state and preserves every solid table tile" % id):
			continue
		var open_sides := _open_table_sides(table)
		var offered := table.action_cells(action).filter(func(cell: Vector2i) -> bool:
			return _game.world.grid.has_floor(cell, table.layer))
		var every_side_offered := open_sides.all(func(cell: Vector2i) -> bool: return cell in offered)
		_check(_whole_fixture_pickable(table) and not open_sides.is_empty() and offered.size() == open_sides.size()
			and every_side_offered,
			"Every tile of %s selects one candle and every clear side offers an approach" % id)
		if not _check(await _use(table, action) and _legal_approach(table, open_sides)
				and table.primary_action() == reverse and _fire_visual(table, not initially_lit),
				"%s toggles its candle once from a clear approach" % id):
			continue
		_check(await _use(table, reverse) and table.primary_action() == action
			and _fire_visual(table, initially_lit), "%s can restore its initial candle state" % id)


func _open_table_sides(table: Target) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell: Vector2i in table.footprint_cells():
		for side in Placement.DIRECTIONS:
			var neighbor := cell + side
			if neighbor not in result and _game.world.grid.has_floor(neighbor, table.layer) \
					and side not in _game.yard.walls.get(cell, []) and -side not in _game.yard.walls.get(neighbor, []):
				result.append(neighbor)
	return result


func _check_candle_light_clearance() -> void:
	var terrain := _game.ground.regions[&"commons"].get_node("Terrain") as MeshInstance3D
	var cleared := true
	for id in HOUSE_TABLES:
		var table := _target(id)
		var view := _view_for(table) if table else null
		var lights := view.model.find_children("*", "OmniLight3D") if view else []
		if lights.size() != 1:
			cleared = false
			continue
		var light := lights[0] as OmniLight3D
		var meshes := view.model.find_children("*", "MeshInstance3D", true, false)
		cleared = cleared and (light.light_cull_mask & terrain.layers) == 0 and not meshes.is_empty() \
			and meshes.all(func(mesh: MeshInstance3D) -> bool: return (light.light_cull_mask & mesh.layers) != 0)
	_check(cleared, "Every candle light clears the shared commons terrain mesh's light budget")


func _same_solid_footprint(placement: Placement, target: Target) -> bool:
	var rect := placement.footprint()
	var cells := target.footprint_cells()
	return cells.size() == rect.get_area() and cells.keys().all(func(cell: Vector2i) -> bool:
		return rect.has_point(cell) and cells[cell] and not _game.world.grid.has_floor(cell, target.layer))


func _whole_fixture_pickable(target: Target) -> bool:
	return target.footprint_cells().keys().all(func(cell: Vector2i) -> bool:
		var pick := _game.world.pick(cell)
		return pick and pick.primary == target)


func _legal_approach(target: Target, approaches: Array[Vector2i]) -> bool:
	var tile := _game.walk.tile
	return tile in approaches and not target.footprint_cells().has(tile) \
		and _game.world.grid.has_floor(tile, target.layer) and target.layer == _game.walk.layer


func _persistence() -> void:
	var cottage := _target(COTTAGE_FIRE)
	var weaver := _target(WEAVER_FIRE)
	var table := _target(COTTAGE_TABLE)
	await _extinguish_altar(CHURCH_ALTAR, Vector2i(0, -13))
	_check(_offers(COTTAGE_TABLE, &"Extinguish") and _offers(COTTAGE_FIRE, &"Extinguish"),
		"Extinguishing the church altar leaves the cottage candle and hearth lit")
	if _check(table and await _use(table, &"Extinguish"), "Extinguish only the western cottage table candle"):
		_check(_offers(COTTAGE_FIRE, &"Extinguish") and _offers(WEAVER_TABLE, &"Extinguish"),
			"The cottage hearth and the weaver's table candle stay lit")
	if not _check(cottage and weaver and await _use(cottage, &"Extinguish")
			and weaver.primary_action() == &"Extinguish", "Extinguishing one hearth leaves another burning"):
		return
	var records: Dictionary = _game.manager.snapshot().changes.get([ASHWICK, &""], {})
	_check(not records.has(CROFT_FIRE) and not records.has(CROFT_TABLE),
		"Returning the croft lights to their initial dark state clears their saved records")
	var croft_fire := _target(CROFT_FIRE)
	var croft_table := _target(CROFT_TABLE)
	var priest_table := _target(PRIEST_TABLE)
	if not _check(croft_fire and croft_table and priest_table
			and await _use(croft_fire, &"Light") and await _use(croft_table, &"Light")
			and await _use(priest_table, &"Extinguish"),
			"Light both croft fixtures and put out the candle in the priest's room before leaving"):
		return
	var old_map: WeakRef = weakref(_game.yard)
	if not _check(_game.manager.visit_map(GALLERY).is_empty() and _playing(GALLERY),
			"Open the Asset Map through the regular travel command"):
		return
	await process_frame
	_check(not old_map.get_ref() and not _game.actor.accepts_interaction(cottage),
		"Leaving Ashwick releases the old map and its hearth is no longer usable")
	await _exercise_all()
	await _exercise_tables(EXHIBIT_TABLES)
	await _viewport_actions()
	await _table_viewport()
	await _extinguish_altar(EXHIBIT_ALTAR, Vector2i(19, 0))
	if not _check(_game.manager.visit_map(ASHWICK).is_empty() and _playing(ASHWICK),
			"Return to Ashwick"):
		return
	var reloaded := _target(COTTAGE_FIRE)
	_check(reloaded and reloaded != cottage and reloaded.primary_action() == &"Light"
		and _target(WEAVER_FIRE).primary_action() == &"Extinguish"
		and _fire_visual(reloaded, false) and _fire_visual(_target(WEAVER_FIRE), true),
		"Fresh Ashwick targets reconstruct the last state of each hearth on return")
	var reloaded_table := _target(COTTAGE_TABLE)
	_check(reloaded_table and reloaded_table != table and _offers(COTTAGE_TABLE, &"Light")
		and _fire_visual(reloaded_table, false) and _offers(WEAVER_TABLE, &"Extinguish"),
		"Returning reconstructs the dark cottage table and the untouched weaver's table")
	_check(_offers(CHURCH_ALTAR, &"Light") and _fire_visual(_target(CHURCH_ALTAR), false, 2),
		"Returning to Ashwick keeps the church altar candles and their lights out")
	_check(_fixture_lit(CROFT_FIRE, true) and _fixture_lit(CROFT_TABLE, true)
		and _fixture_lit(PRIEST_TABLE, false),
		"Returning restores the lit croft fixtures and the dark candle in the priest's room")
	var bed: Target
	for placement: Placement in _game.yard.definition.placements:
		if placement.kind == Placement.Kind.BED and placement.tile == PRIEST_BED:
			bed = _target(placement.id)
			break
	if not _check(bed and await _use(bed, &"Lie down") and _resting() == bed,
			"Lie down in the priest's bed before saving"):
		return
	var safe_tile := _game.walk.tile
	var changes: Dictionary = _game.manager.snapshot().get("changes", {})
	var cottage_records: Dictionary = changes.get([ASHWICK, &""], {})
	var exhibit_records: Dictionary = changes.get([GALLERY, &""], {})
	_check(cottage_records.has_all([COTTAGE_FIRE, COTTAGE_TABLE, CHURCH_ALTAR, CROFT_FIRE, CROFT_TABLE, PRIEST_TABLE])
		and exhibit_records.has_all([EXHIBIT_FIRE, EXHIBIT_LONG_TABLE, EXHIBIT_ALTAR]),
		"The save keeps separate hearth, table and altar records for both maps")
	_game.can_quit = false
	_game.request_save_and_exit()
	for frame in 60:
		if _game.phase != Game.Phase.SAVING:
			break
		await process_frame
	_check(_game.phase == Game.Phase.SAVED, "Save and Exit publishes a checkpoint while lying in the priest's bed")
	await _unmount()
	await _mount()
	if not _check(_playing(ASHWICK) and _game.walk.tile == safe_tile
			and _game.world.grid.has_floor(safe_tile) and not _resting() and not _game.walk.is_moving()
			and _traveller_pose(null),
			"A fresh game loads the checkpoint upright on the saved approach tile"):
		return
	_check(_offers(COTTAGE_FIRE, &"Light") and _offers(WEAVER_FIRE, &"Extinguish"),
		"Restart preserves the extinguished and untouched Ashwick hearths individually")
	var croft_door := _target(CROFT_DOOR) as Door
	_check(croft_door and not croft_door.locked, "Restart preserves the unlocked croft entrance")
	var priest_door := _target(&"priest_door") as Door
	_check(_fixture_lit(CROFT_FIRE, true) and _fixture_lit(CROFT_TABLE, true)
		and _fixture_lit(PRIEST_TABLE, false) and _game.ground.sheltered
		and priest_door and priest_door.is_open and not priest_door.swinging(),
		"Restart restores the room's cutaway, open door and dark candle along with both lit croft fixtures")
	_check(await _walk_to(_game.yard.spawn), "After restart, return from the priest's room through the church")
	var restored_table := _target(COTTAGE_TABLE)
	_check(_offers(COTTAGE_TABLE, &"Light") and _fire_visual(restored_table, false)
		and _offers(WEAVER_TABLE, &"Extinguish"), "Restart preserves each Ashwick candle's state")
	if _check(restored_table and await _use(restored_table, &"Light") and _fire_visual(restored_table, true),
			"The restored dark candle can be relit"):
		_check(_offers(COTTAGE_FIRE, &"Light"), "Relighting the candle leaves the cottage hearth out")
	await _relight_altar(CHURCH_ALTAR)
	if _check(_game.manager.visit_map(GALLERY).is_empty() and _playing(GALLERY),
			"Visit the previously unloaded Asset Map after loading the checkpoint"):
		_check(_offers(EXHIBIT_FIRE, &"Light") and _fire_visual(_target(EXHIBIT_FIRE), false),
			"The Asset Map hearth retains its own extinguished state across restart")
		_check(_offers(EXHIBIT_LONG_TABLE, &"Light") and _fire_visual(_target(EXHIBIT_LONG_TABLE), false)
			and _offers(&"table", &"Extinguish") and _offers(&"table_small", &"Extinguish")
			and _fixture_lit(EXHIBIT_ABANDONED_TABLE, false),
			"The Asset Map candle retains its saved state and each neighboring candle keeps its default")
		await _relight_altar(EXHIBIT_ALTAR)
		_check(_offers(EXHIBIT_FIRE, &"Light") and _offers(EXHIBIT_LONG_TABLE, &"Light"),
			"Relighting the display altar leaves its neighboring hearth and table candle out")
		_check(_game.manager.visit_map(ASHWICK).is_empty() and _playing(ASHWICK)
			and _offers(COTTAGE_TABLE, &"Extinguish") and _fire_visual(_target(COTTAGE_TABLE), true)
			and _offers(COTTAGE_FIRE, &"Light") and _offers(CHURCH_ALTAR, &"Extinguish")
			and _fire_visual(_target(CHURCH_ALTAR), true, 2),
			"The relit cottage and church candles stay lit on the next visit")


func _extinguish_altar(id: StringName, near: Vector2i) -> void:
	var altar := _target(id)
	var placement := _game.yard.placements.get(id) as Placement
	if not _check(altar and placement and altar.title == "Altar candles"
			and altar.actions() == [&"Extinguish"] and placement.footprint().get_area() == 3
			and _same_solid_footprint(placement, altar) and _whole_fixture_pickable(altar)
			and _fire_visual(altar, true, 2) and await _walk_to(near),
			"%s starts with one lit action across its three solid tiles" % id):
		return
	var point := await _screen_point(altar)
	if not _check(point != Vector2.INF, "The candles on %s are pickable from nearby" % id):
		return
	var before := _successes(altar, &"Extinguish")
	var approaches := altar.action_cells(&"Extinguish")
	Inputs.click(root, point)
	_check(await _settle() and _legal_approach(altar, approaches) and _offers(id, &"Light")
		and _successes(altar, &"Extinguish") == before + 1 and _fire_visual(altar, false, 2),
		"One click approaches %s and turns off its flame shader and both lights" % id)


func _relight_altar(id: StringName) -> void:
	var altar := _target(id)
	_check(_offers(id, &"Light") and _fire_visual(altar, false, 2),
		"Restart preserves the independently extinguished %s candles and lights" % id)
	_check(altar and await _use(altar, &"Light") and _offers(id, &"Extinguish") and _fire_visual(altar, true, 2),
		"Relighting the saved %s candles restores its flame shader and both lights" % id)


func _table_viewport() -> void:
	var chair := _target(&"chair")
	var table := _target(EXHIBIT_LONG_TABLE)
	if not _check(chair and table and await _use(chair, &"Sit") and _resting() == chair,
			"Sit before operating the candle at another table"):
		return
	var started := _game.actor.interact(table, &"Extinguish")
	_check(started and not _resting() and await _settle() and _offers(EXHIBIT_LONG_TABLE, &"Light")
		and _fire_visual(table, false), "The candle command releases the chair and extinguishes after the walk")
	var far_approach := table.tile + Vector2i(3, 0)
	if not _check(await _use(table, &"Light") and await _walk_to(far_approach),
			"Relight the long table and walk to its far end"):
		return
	var camera := _game.camera
	var pitch := camera._pitch
	camera._orbit(Vector2(0, camera.MAX_PITCH - pitch))
	await physics_frame
	var far_end := table.tile + Vector2i(2, 0)
	var point := camera.unproject_position(Vector3(far_end.x, _game.ground.height_at(Vector2(far_end)) + 0.75, far_end.y))
	var pick := _game._pick(point)
	if _check(root.get_visible_rect().has_point(point) and pick and pick.primary == table,
			"Pick the table from the far end of its three-tile surface"):
		var before := _successes(table, &"Extinguish")
		Inputs.click(root, point)
		_check(await _settle() and _game.walk.tile == far_approach
			and _successes(table, &"Extinguish") == before + 1 and _fire_visual(table, false),
			"A primary click at the far end extinguishes the one candle exactly once")
	camera._orbit(Vector2(0, pitch - camera._pitch))


func _viewport_actions() -> void:
	var chair := _target(&"chair")
	var fire := _target(EXHIBIT_FIRE)
	if not _check(chair and fire and await _walk_to(Vector2i(-6, 0)),
			"Approach the chair exhibit from the Asset Map aisle"):
		return
	var chair_point := await _screen_point(chair)
	if not _check(chair_point != Vector2.INF, "The chair can be picked from the Asset Map aisle"):
		return
	var before := _successes(chair, &"Sit")
	Inputs.click(root, chair_point)
	_check(_game.walk.is_moving() and not _resting() and _successes(chair, &"Sit") == before,
		"Primary click starts the approach and does not sit before arrival")
	_advance(3)
	_check(await _walk_to(Vector2i(-5, 0)) and not _resting() and _successes(chair, &"Sit") == before,
		"Redirecting mid-step cancels the original Sit action")
	chair_point = await _screen_point(chair)
	if not _check(chair_point != Vector2.INF, "The chair can be selected again after redirecting"):
		return
	Inputs.touch(root, chair_point, true)
	Inputs.touch(root, chair_point, false)
	_check(await _settle() and _resting() == chair and _successes(chair, &"Sit") == before + 1,
		"A single synthesized tap retries Sit and resolves it once")
	chair_point = await _screen_point(chair)
	Inputs.click(root, chair_point, MOUSE_BUTTON_RIGHT)
	await process_frame
	var stand := _choice("Stand up")
	if _check(stand and _resting() == chair, "Right-click offers Stand up without immediately leaving the chair"):
		Inputs.click(root, stand.get_global_rect().get_center())
		_check(await _settle() and not _resting(), "Choosing Stand up leaves the chair")
	if not _check(await _use(chair, &"Sit") and await _walk_to(_game.yard.spawn) and not _resting(),
			"A normal walk command also releases the chair and can reach the aisle"):
		return
	if not _check(await _walk_to(fire.tile + Vector2i(-3, -2)), "Approach the fireplace exhibit within picking distance"):
		return
	var fire_point := await _screen_point(fire)
	if not _check(fire_point != Vector2.INF, "The mesh is a pickable fireplace exhibit"):
		return
	Inputs.click(root, fire_point, MOUSE_BUTTON_RIGHT)
	await process_frame
	var extinguish := _choice("Extinguish")
	if _check(extinguish and fire.primary_action() == &"Extinguish",
			"The fireplace menu offers Extinguish while the flame stays lit"):
		Inputs.click(root, extinguish.get_global_rect().get_center())
		_check(await _settle() and fire.primary_action() == &"Light" and _fire_visual(fire, false),
			"Selecting Extinguish in the menu stops the flame and turns off its light")


func _offers(id: StringName, action: StringName) -> bool:
	var target := _target(id)
	return target and target.primary_action() == action


func _fixture_lit(id: StringName, lit: bool) -> bool:
	return _offers(id, &"Extinguish" if lit else &"Light") and _fire_visual(_target(id), lit)


func _fire_visual(target: Target, lit: bool, light_count := -1) -> bool:
	var view := _view_for(target)
	if not view or view.model.is_processing() != lit:
		return false
	var lights := view.model.find_children("*", "OmniLight3D")
	var meshes := view.model.find_children("*", "MeshInstance3D")
	if lights.is_empty() or meshes.is_empty() or (light_count >= 0 and lights.size() != light_count):
		return false
	var mesh := meshes.front() as MeshInstance3D
	var phase: Variant = mesh.get_instance_shader_parameter(&"flame")
	return phase is Vector3 and (phase.z > 0.0 if lit else phase.z == 0.0) \
		and lights.all(func(light: OmniLight3D) -> bool: return light.visible == lit)


func _traveller_pose(target: Target, lying := false) -> bool:
	var model := _game.figure.get_node_or_null("Model")
	if not model:
		return false
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	if parts.is_empty():
		return false
	for part: MeshInstance3D in parts:
		var sit := part.find_blend_shape_by_name(&"Seated")
		var lie := part.find_blend_shape_by_name(&"Reclining")
		if sit < 0 or lie < 0 or part.get_blend_shape_value(sit) != (1.0 if target and not lying else 0.0) \
				or part.get_blend_shape_value(lie) != (1.0 if target and lying else 0.0):
			return false
	var expected := target.center if target else Vector2(_game.walk.tile)
	var player := _game.player.position
	var forward := _game.figure.basis.z
	return Vector2(player.x, player.z).is_equal_approx(expected) \
		and (not target or Vector2(forward.x, forward.z).is_equal_approx(Vector2(target.facing)))


func _screen_point(target: Target) -> Vector2:
	await physics_frame
	var view := _view_for(target)
	if not view:
		return Vector2.INF
	for mesh: MeshInstance3D in view.model.find_children("*", "MeshInstance3D"):
		var bounds := mesh.global_transform * mesh.get_aabb()
		for fraction in [0.35, 0.6, 0.8]:
			var sample := bounds.get_center()
			sample.y = bounds.position.y + bounds.size.y * fraction
			var point := _game.camera.unproject_position(sample)
			if not root.get_visible_rect().has_point(point):
				continue
			var pick := _game._pick(point)
			if pick and pick.primary == target:
				return point
	return Vector2.INF


func _view_for(target: Target) -> View:
	for view: Node in _game.yard.find_children("*", "StaticBody3D", true, false):
		if view is View and view.target == target:
			return view
	return null


func _choice(label: String) -> Button:
	for button: Button in _game.hud.action_menu.get_node("Rows/Scroll/Choices").get_children():
		if button.text == label and button.is_visible_in_tree():
			return button
	return null


func _use(target: Target, action: StringName) -> bool:
	var before := _successes(target, action)
	return _game.actor.interact(target, action) and await _settle() and _successes(target, action) == before + 1


func _walk_to(tile: Vector2i) -> bool:
	return _game.actor.move_to(tile) and await _settle() and _game.walk.tile == tile


func _settle() -> bool:
	for batch in 150:
		_advance(8)
		await process_frame
		if not _game.walk.is_moving():
			return true
	return false


func _advance(count: int) -> void:
	for tick in count:
		_game.manager.stream()
		_game.manager.advance(STEP)
	_game._place_player(_game.walk.position)


func _target(id: StringName) -> Target:
	return _game.yard.targets_by_id.get(id)


func _first_target(model: String) -> Target:
	for placement: Placement in _game.yard.definition.placements:
		if placement.model_path.get_file().get_basename() == model:
			return _target(placement.id)
	return null


func _resting() -> Target:
	return _game.actor.resting


func _on_resolved(target: Target, action: StringName, result: Target.Result) -> void:
	if target and result.success:
		_resolved.append([target.get_instance_id(), action])


func _successes(target: Target, action: StringName) -> int:
	return _resolved.count([target.get_instance_id(), action])


func _check(condition: bool, label: String) -> bool:
	print(("PASS " if condition else "FAIL ") + label)
	if condition:
		_passed += 1
	else:
		_failed += 1
	return condition
