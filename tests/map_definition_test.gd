extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- map_definition.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Region := preload("res://game/world/map_region.gd")
const Game := preload("res://game/main.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const Definition := preload("res://game/world/map_definition.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Catalog := preload("res://game/world/map_catalog.gd")
const MapEntry := preload("res://game/world/map_file.gd")
const Chest := preload("res://game/world/chest.gd")
const InputScript := preload("res://tests/viewport_input.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const Kind := Placement.Kind
const YARD := "res://tests/fixtures/test_yard_layout.tres"
const FORK := "res://tests/fixtures/toll_fork.tres"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	if "--map=toll_fork" in OS.get_cmdline_user_args():
		await _check_toll_fork()
	else:
		await _check_default()
		_check_selected_fork_process()
		_check_catalog()
		_check_identities()
		_check_bad_layouts()
		_check_scenery_offset()
		_check_scenery_definitions()
		_check_discovery_definitions()
		_check_lever_links()
	print("Map definition tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_default() -> void:
	var initially_lazy := not ResourceLoader.has_cached(YARD) and not ResourceLoader.has_cached(FORK)
	var game := _mount()
	_record(game.actor != null and game.yard.definition.map_id == &"test_yard"
		and game.walk.tile == Vector2i.ZERO and game.yard.entrances[&"crossroads"] == game.walk.tile,
		"The normal game starts at the yard's authored crossroads")
	_record(_qualified_spawn(game, &"test_yard", &"crossroads", Vector2i.ZERO),
		"The yard actor, entrance and ground selection share the same qualified spawn")
	_record(initially_lazy and ResourceLoader.has_cached(YARD) and not ResourceLoader.has_cached(FORK),
		"Starting the yard leaves the other map definition unloaded")
	await _unmount(game)


func _check_selected_fork_process() -> void:
	# The command-line selector and resource cache are process-wide.
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
		"--quit-after", "1000", "--script", "res://tests/map_definition_test.gd", "--", "--map=toll_fork",
	], output, true)
	var log := String(output[0]) if not output.is_empty() else ""
	var result := SuiteResult.new(log, code)
	_record(result.error.is_empty(),
		"The same game scene loads only Toll Fork when selected, redirects a chest approach and reaches its exit")
	if not result.error.is_empty():
		# Prefix child lines so the runner counts only this suite's assertions.
		for line in log.strip_edges().split("\n"):
			print("Child ", line)


func _check_toll_fork() -> void:
	var game := _mount()
	var started := (game.actor != null and game.yard.definition.map_id == &"toll_fork"
		and game.walk.tile == Vector2i(1, 2) and game.walk.tile == game.yard.entrances[&"south_road"])
	_record(started, "Toll Fork starts at its authored south road entrance")
	_record(ResourceLoader.has_cached(FORK) and not ResourceLoader.has_cached(YARD),
		"Selecting Toll Fork leaves the default map definition unloaded")
	if not started:
		await _unmount(game)
		return
	_record(_qualified_spawn(game, &"toll_fork", &"south_road", Vector2i(1, 2)),
		"The Toll Fork actor, entrance and ground selection share the same qualified spawn")
	var road := game.yard.targets_by_id.get(&"road_box") as Chest
	var toll := game.yard.targets_by_id.get(&"toll_box") as Chest
	for tick in 4:
		await physics_frame
	var approaching := _click_chest(game, road)
	for tick in 4:
		await physics_frame
	approaching = approaching and game.walk.is_moving() and not road.is_open
	var redirected := _click_chest(game, toll)
	var arrived := await _wait_at(game, Vector2i(0, -1))
	_record(approaching and redirected and arrived and toll.is_open and not road.is_open
		and game.items.container == toll and road.contents.quantity_at(0) == 17
		and toll.contents.quantity_at(0) == 43,
		"Redirecting to the toll chest opens only that chest and grants access to its 43 coins")
	var north: Vector2i = game.yard.entrances[&"north_road"]
	var requested := game.actor.move_to(north)
	arrived = await _wait_at(game, north)
	_record(requested and arrived and game.items.container == null,
		"Walking to the authored north entrance dismisses container access")
	await _unmount(game)


func _qualified_spawn(game: Game, map_id: StringName, entrance_id: StringName, tile: Vector2i) -> bool:
	if not game.actor:
		return false
	var spawn := game.yard.entrance_location(entrance_id)
	if not spawn:
		return false
	var chosen := game.world.pick_at(spawn)
	var key := [map_id, game.yard.surface.instance_id, &"ground", tile]
	return spawn.key() == key and game.actor.location.key() == key and game.actor.destination.key() == key \
		and chosen != null and chosen.location.key() == key


func _check_catalog() -> void:
	var catalog := Catalog.new()
	var yard := MapEntry.new()
	yard.map_id = &"test_yard"
	yard.path = YARD
	var fork := MapEntry.new()
	fork.map_id = &"toll_fork"
	fork.path = FORK
	catalog.default_id = yard.map_id
	catalog.maps = [fork, yard]
	_record(catalog.validation_error().is_empty() and catalog.path_for(&"test_yard") == YARD
		and catalog.path_for(&"toll_fork") == FORK and catalog.path_for(&"missing").is_empty(),
		"The catalog resolves stable map IDs independently of order")
	fork.map_id = yard.map_id
	_record(catalog.validation_error().contains("Duplicate map ID"),
		"The catalog rejects duplicate map IDs even when they name different files")
	fork.map_id = &" "
	_record(not catalog.validation_error().is_empty(), "A catalog entry requires an explicit map ID")


func _check_identities() -> void:
	for path: String in [YARD, FORK]:
		var definition := load(path) as Definition
		var first := MapInstance.new(definition)
		var reordered := _copy_definition(definition)
		reordered.placements.reverse()
		var second := MapInstance.new(reordered)
		var match_layout := (first.load_error.is_empty() and second.load_error.is_empty()
			and first.definition.map_id == second.definition.map_id and first.entrances == second.entrances
			and first.spawn == second.spawn and first.cells == second.cells and first.walls == second.walls
			and first.placements.size() == second.placements.size()
			and first.targets_by_id.size() == second.targets_by_id.size())
		for id in first.placements:
			var other: Placement = second.placements.get(id)
			match_layout = match_layout and other != null and other.tile == first.placements[id].tile
		for id in first.targets_by_id:
			var before := first.targets_by_id[id]
			var after = second.targets_by_id.get(id)
			match_layout = (match_layout and after != null and after != before and after.tile == before.tile
				and after.facing == before.facing and first.ids_by_target[before] == id
				and second.ids_by_target[after] == id)
		_record(match_layout, "%s reverses placement order without changing identities or door cuts" % definition.map_id)
		first.free()
		second.free()

	var original := MapInstance.new(load(FORK) as Definition)
	var edited := _copy_definition(original.definition)
	for placement in edited.placements:
		if placement.id == &"road_box":
			placement.tile = Vector2i(-2, 1)
		elif placement.id == &"south_road":
			placement.tile = Vector2i(2, 2)
	var moved := MapInstance.new(edited)
	var road := original.targets_by_id[&"road_box"] as Chest
	var other := moved.targets_by_id[&"road_box"] as Chest
	_record(road.tile == Vector2i(-1, 1) and other.tile == Vector2i(-2, 1)
		and original.ids_by_target[road] == &"road_box" and moved.ids_by_target[other] == &"road_box"
		and original.spawn == Vector2i(1, 2) and moved.spawn == Vector2i(2, 2)
		and moved.entrances[&"south_road"] == moved.spawn,
		"Moving a chest and spawn entrance preserves both IDs")
	var fresh := MapInstance.new(original.definition)
	var fresh_road := fresh.targets_by_id[&"road_box"] as Chest
	road.contents.add(&"coins", 5)
	road.perform(&"Lock")
	_record(road.locked and not fresh_road.locked and road.contents.quantity_at(0) == 22
		and fresh_road.contents.quantity_at(0) == 17, "Instances sharing one definition isolate chest state")
	var world := original.create_simulation()
	world.remove_target(road)
	_record(not original.targets_by_id.has(&"road_box") and not original.ids_by_target.has(road)
		and not original.targets.has(road) and original.placements.has(&"road_box") and world.grid.has_floor(road.tile)
		and fresh.targets_by_id[&"road_box"] == fresh_road,
		"Removing one live target clears both lookups without changing authored identity or another instance")
	var different_definition := _copy_definition(edited)
	different_definition.map_id = &"another_map"
	var different_map := MapInstance.new(different_definition)
	_record(different_map.load_error.is_empty() and different_map.definition.map_id != original.definition.map_id
		and different_map.targets_by_id[&"road_box"] != fresh_road,
		"Separately identified maps can reuse local placement IDs independently")
	original.free()
	moved.free()
	fresh.free()
	different_map.free()


func _check_bad_layouts() -> void:
	var definition := _test_definition()
	definition.placements.append_array([
		_placement(&"box", Kind.CHEST, Vector2i(2, 0)),
		_placement(&"box", Kind.CHEST, Vector2i(3, 0)),
	])
	_reject(definition, "Duplicate placement or entrance ID", "Duplicate object IDs reject the whole layout")
	definition.placements[2].kind = Kind.ENTRANCE
	_reject(definition, "Duplicate placement or entrance ID", "An entrance ID cannot collide with an object ID")
	definition.placements[2].id = &"entry"
	_reject(definition, "Duplicate placement or entrance ID", "Two entrances cannot share an ID")
	definition.placements[2].id = &""
	_reject(definition, "needs an ID", "Placements require explicitly authored IDs")
	definition.placements[2].id = &"unreachable"
	definition.placements[2].tile = Vector2i(40, 0)
	_reject(definition, "outside the map", "An out-of-bounds entrance rejects the whole layout")
	definition.placements[2].tile = definition.placements[1].tile
	_reject(definition, "blocked", "An entrance on a chest fails even after a target has been built")
	definition = _test_definition()
	definition.spawn_id = &"missing"
	_reject(definition, "Missing spawn entrance", "A map requires a valid default entrance")
	definition.spawn_id = &"entry"
	definition.map_id = &""
	_reject(definition, "map needs an ID", "A map requires an explicit ID")
	definition = _test_definition()
	definition.regions[0].terrain_path = "res://tests/fixtures/test_yard.tscn"
	_reject(definition, "imported terrain", "A map scene cannot be used as its own terrain")

	definition = _test_definition()
	definition.placements.append(_placement(&"house", Kind.HOUSE, Vector2i(10, 8), Vector2i(2, 2)))
	definition.placements.append(_placement(&"neighbor", Kind.HOUSE, Vector2i(8, 8), Vector2i(2, 2)))
	_reject(definition, "overlaps", "Opposite sides of the same thin wall reject the arrangement")
	definition.placements.pop_back()
	definition.placements.append(_placement(&"wall", Kind.WALL, Vector2i(9, 8)))
	var door := _placement(&"door", Kind.STONE_DOOR, Vector2i(9, 8))
	door.facing = Placement.Facing.EAST
	definition.placements.append(door)
	_reject(definition, "crosses a house wall", "A stone doorway cannot route through an uncut thin wall")


func _check_scenery_offset() -> void:
	var layout := _test_definition()
	var shelf := _placement(&"shelf", Kind.SCENERY, Vector2i(1, 0), Vector2i(1, 2))
	shelf.facing = Placement.Facing.EAST
	shelf.model_path = "res://game/world/undercroft/shelf_archive.glb"
	layout.placements.append(shelf)
	for outside: Vector2 in [Vector2(0.5, 0), Vector2(0, -0.5), Vector2(NAN, 0)]:
		shelf.offset = outside
		_reject(layout, "within half a tile", "Reject the scenery offset %s" % outside)

	shelf.offset = Vector2(-0.49, 0.1)
	var map := MapInstance.new(layout)
	if not map.load_error.is_empty():
		_record(false, "A shelf with a valid offset mounts: %s" % map.load_error)
		map.free()
		return
	root.add_child(map)
	var center := Vector2(1.0, 0.5) + shelf.offset
	var models := map.ground.regions[&"yard"].get_children()
	_record(models.any(func(model: Node) -> bool:
		return (model is Node3D and model.scene_file_path == shelf.model_path
			and Vector2(model.position.x, model.position.z).is_equal_approx(center))),
		"A rotated shelf uses the authored world-axis offset from its footprint centre")
	var world := map.create_simulation()
	_record(not world.grid.has_floor(Vector2i(1, 0)) and not world.grid.has_floor(Vector2i(1, 1))
		and world.grid.has_floor(Vector2i(0, 1)) and world.grid.has_floor(Vector2i(2, 1)),
		"The shelf still blocks its two authored tiles and leaves the adjacent tiles open")
	world.shutdown()
	map.free()


func _check_scenery_definitions() -> void:
	var layout := _test_definition()
	var first := _placement(&"first_birch", Kind.SCENERY, Vector2i(1, 0))
	first.model_path = "res://game/world/village/birch.glb"
	var text := Placement.SceneryType.new()
	text.id = &"fixture_birch"
	text.name = "Birch"
	text.description = "Its bark is pale."
	first.scenery_definition = text
	var second := first.duplicate() as Placement
	second.id = &"second_birch"
	second.tile = Vector2i(3, 0)
	layout.placements.append_array([first, second])
	var valid := MapInstance.new(layout)
	_record(valid.load_error.is_empty() and valid.targets_by_id.has(first.id) and valid.targets_by_id.has(second.id),
		"Two placements may share one scenery definition without an above-ground picking shape")
	valid.free()
	second.scenery_definition = text.duplicate() as Placement.SceneryType
	_reject(layout, "Duplicate scenery definition ID", "Distinct scenery resources cannot claim the same definition ID")
	second.scenery_definition = null
	text.id = &" \t"
	_reject(layout, "needs an ID", "Examinable scenery requires a nonblank definition ID")
	text.id = &"fixture_birch"
	text.name = " "
	_reject(layout, "needs a name and description", "Examinable scenery requires a readable name")
	text.name = "Birch"
	text.description = "\t"
	_reject(layout, "needs a name and description", "Examinable scenery requires a readable description")
	text.description = "Its bark is pale."
	first.kind = Kind.DECORATION
	_reject(layout, "Only scenery", "Walkable decoration cannot use a blocking scenery definition")


func _check_discovery_definitions() -> void:
	var layout := _test_definition()
	var first := _placement(&"reading_a", Kind.SCENERY, Vector2i(1, 0))
	first.model_path = "res://game/world/village/birch.glb"
	var discovery := Placement.Discovery.new()
	discovery.id = &"fixture_secret"
	discovery.key_id = &"church_key"
	discovery.found = "There was a key underneath."
	discovery.no_room = "Make room for the key."
	first.key_discovery = discovery
	layout.placements.append(first)
	_reject(layout, "needs examinable scenery", "A saved discovery must belong to examinable scenery")
	var description := Placement.SceneryType.new()
	description.id = &"fixture_reading"
	description.name = "Marker"
	description.description = "The hiding spot is empty."
	first.scenery_definition = description
	discovery.id = &"  "
	_reject(layout, "discovery ID", "A discovery with a blank identity fails validation")
	discovery.id = &"fixture_secret"
	discovery.key_id = &"coins"
	_reject(layout, "Unknown discovery key", "A non-key item cannot serve as a discovery key")
	discovery.key_id = &"church_key"
	discovery.no_room = " "
	_reject(layout, "full bag message", "A reward discovery requires refusal text for full inventory")
	discovery.no_room = "Make room for the key."
	var second := first.duplicate() as Placement
	second.id = &"reading_b"
	second.tile = Vector2i(3, 0)
	layout.placements.append(second)
	var changes := MapInstance.WorldChanges.new()
	var map := MapInstance.new(layout, &"discovery_first", &"", changes)
	var a := map.targets_by_id.get(first.id) as MapInstance.ExaminableScenery
	var b := map.targets_by_id.get(second.id) as MapInstance.ExaminableScenery
	if a == null or b == null:
		_record(false, "Two live placements can share a discovery definition")
		map.free()
		return
	var bag := MapInstance.Inventory.new(2)
	var awarded := a.perform_for(&"Examine", bag)
	_record(awarded.success and a.discovered and not b.discovered and bag.used() == 1,
		"A shared discovery definition grants a key only for the examined placement")
	map.free()
	map = MapInstance.new(layout, &"discovery_second", &"", changes)
	a = map.targets_by_id.get(first.id) as MapInstance.ExaminableScenery
	b = map.targets_by_id.get(second.id) as MapInstance.ExaminableScenery
	_record(a != null and b != null and a.discovered and not b.discovered
		and a.perform_for(&"Examine", bag).message == description.description
		and bag.used() == 1 and b.perform_for(&"Examine", bag).success and bag.used() == 2,
		"Rebuilding the map restores only the discovered placement and leaves the other reward available")
	map.free()


func _check_lever_links() -> void:
	var layout := _test_definition()
	var hearth := _placement(&"test_hearth", Kind.HEARTH, Vector2i(1, -2), Vector2i(2, 1))
	hearth.model_path = "res://game/world/village/hearth.glb"
	hearth.light_observations = preload("res://game/world/village/cottage_hearth.tres")
	var gate := _placement(&"test_gate", Kind.EDGE_DOOR, Vector2i(3, -2))
	gate.model_path = "res://game/world/village/cottage_door.glb"
	gate.starts_locked = true
	var link := preload("res://game/world/village/ash_lever.tres").duplicate() as Placement.Lever
	link.hearth_id = hearth.id
	link.gate_id = gate.id
	link.gate_name = "Fixture gate"
	link.bolted = "Bolted from within."
	link.pulled = "The gate opens."
	gate.lever = link
	layout.placements.append_array([hearth, gate])
	_reject(layout, "one examinable hearth and one bolted edge door", "Reject a gate whose hearth does not share its link")
	hearth.lever = link
	link.gate_id = &"missing_gate"
	_reject(layout, "one examinable hearth and one bolted edge door", "Reject a lever that points to a missing placement")
	link.gate_id = gate.id
	gate.starts_locked = false
	_reject(layout, "one examinable hearth and one bolted edge door", "Reject an unbolted door assigned to a lever")
	gate.starts_locked = true
	gate.required_key = &"church_key"
	_reject(layout, "one examinable hearth and one bolted edge door", "Reject a key lock on a lever-only gate")
	gate.required_key = &""
	link.id = &" "
	_reject(layout, "a discovery ID", "Reject a lever whose discovery ID is blank")
	link.id = &"fixture_lever"
	link.spent = " "
	_reject(layout, "all lever messages", "Reject a lever with an empty spent observation")
	link.spent = "The lever stays down."
	var map := MapInstance.new(layout)
	_record(map.load_error.is_empty() and map.targets_by_id.has(hearth.id) and map.targets_by_id.has(gate.id),
		"An examinable hearth and bolted edge door with one shared link mount together")
	map.free()


func _reject(definition: Definition, message: String, description: String) -> void:
	var instance := MapInstance.new(definition)
	_record(instance.load_error.contains(message) and instance.get_child_count() == 0
		and instance.ground == null and instance.placements.is_empty() and instance.entrances.is_empty()
		and instance.targets_by_id.is_empty() and instance.ids_by_target.is_empty()
		and instance.cells.is_empty() and instance.walls.is_empty() and instance.doors.is_empty()
		and instance.targets.is_empty(), description)
	instance.free()


func _test_definition() -> Definition:
	var definition := Definition.new()
	definition.map_id = &"fixture_map"
	var region := Region.new()
	region.id = &"yard"
	region.bounds = Rect2i(-32, -32, 65, 65)
	region.terrain_path = "res://game/world/terrain.glb"
	definition.regions = [region]
	definition.spawn_id = &"entry"
	definition.placements = [_placement(&"entry", Kind.ENTRANCE, Vector2i.ZERO)]
	return definition


func _copy_definition(source: Definition) -> Definition:
	var copy := source.duplicate() as Definition
	var placements: Array[Placement] = []
	for placement in source.placements:
		placements.append(placement.duplicate() as Placement)
	copy.placements = placements
	return copy


func _placement(id: StringName, kind: Placement.Kind, tile: Vector2i, size := Vector2i.ONE) -> Placement:
	var placement := Placement.new()
	placement.id = id
	placement.kind = kind
	placement.tile = tile
	placement.size = size
	return placement


func _mount() -> Game:
	var game := Main.instantiate() as Game
	game.get_node("HUD").settings_path = "user://den-of-evil-map-test-%d.cfg" % OS.get_process_id()
	root.size = Vector2i(1280, 720)
	root.add_child(game)
	current_scene = game
	return game


func _unmount(game: Game) -> void:
	var path: String = game.hud.settings_path
	current_scene = null
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _click_chest(game: Game, chest: Chest) -> bool:
	if not chest:
		return false
	var center := Vector3(chest.center.x, game.ground.height_at(chest.center) + 0.45, chest.center.y)
	var screen := game.camera.unproject_position(center)
	var target := game._pick(screen)
	if not target or target.primary != chest:
		return false
	InputScript.click(root, screen)
	return true


func _wait_at(game: Game, tile: Vector2i) -> bool:
	for tick in 240:
		if not game.walk.is_moving():
			return game.walk.tile == tile
		await physics_frame
	return false


func _record(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
