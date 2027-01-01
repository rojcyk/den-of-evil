extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- dungeon_run.

const Manager := preload("res://game/world/world_manager.gd")
const Map := preload("res://game/world/map_instance.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const ViewProbe := preload("res://tests/fixtures/run_floor_view_probe.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const ASHWICK := &"ashwick"
const CHURCH := &"church_steps"
const CELLAR := &"ashwick_cellar"
const HOUSES := &"houses"
const UPPER := &"identity_upper"
const LOWER := &"identity_lower"
const CHEST := &"shared_chest"
const GROUND := &"ground"
const BRIDGE := &"bridge"
const COINS := &"coins"
const STOCK := 23
const SPAWN := Vector2i(55, 11)
const STACKED_TILE := Vector2i(58, 9)
const STEP := 1.0 / 60.0
const TOWN_ADDRESS := [ASHWICK, &"town_visit", GROUND, Vector2i.ZERO]
const FLOOR_MODELS := ["res://game/world/toll_road.glb", "res://game/world/bridge.glb"]
const FIXTURES := {
	UPPER: "res://tests/fixtures/church_run_upper.tres",
	LOWER: "res://tests/fixtures/church_run_lower.tres",
}

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for id: StringName in FIXTURES:
		var entry := MapFile.new()
		entry.map_id = id
		entry.path = FIXTURES[id]
		Map.MAPS.maps.append(entry)
	var manager := Manager.new()
	root.add_child(manager)
	if _ok(manager.start(), "Start a new Ashwick session with isolated, unlisted floor fixtures"):
		var args := OS.get_cmdline_user_args()
		if args.size() == 3 and args[0] == "read":
			_read_checkpoint(manager, args[1], args[2].to_int())
		else:
			_check_run(manager)
			_check_legacy(manager)
	manager.queue_free()
	await process_frame
	print("Dungeon run tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_run(manager: Manager) -> void:
	var town := manager.snapshot()
	var town_map := manager.active_map
	var player := manager.session.actor
	var wrong_entrance := manager.ensure_run(&"cellar_steps")
	var inactive := manager.changes.run_id.is_empty()
	var run := manager.ensure_run(CHURCH)
	var valid_id := RegEx.create_from_string("^run_[0-9a-f]{32}$")
	if not _check(town.run_id == &"" and wrong_entrance == &"" and inactive and valid_id.search(String(run)) != null
			and manager.ensure_run(CHURCH) == run and manager.changes.run_id == run
			and manager.active_map == town_map and manager.session.actor == player
			and FLOOR_MODELS.all(func(path: String) -> bool: return not ResourceLoader.has_cached(path)),
			"Only the church entrance starts one run, without mounting or loading a floor"):
		return
	var other := Manager.new()
	root.add_child(other)
	if not _ok(other.start(), "Start a second independent character world"):
		other.queue_free()
		return
	var other_run := other.ensure_run(CHURCH)
	var other_town := other.snapshot()
	if not _check(not other_run.is_empty() and other_run != run, "The same entrance issues a distinct run for another world"):
		other.queue_free()
		return
	town = manager.snapshot()
	var upper := _floor(town, UPPER, GROUND, SPAWN)
	if not _ok(manager.restore(upper), "Enter the upper fixture with the matching run"):
		other.queue_free()
		return
	_check(ViewProbe.constructions == 1, "The fixture detects an actual floor view construction")
	var chest := manager.active_map.chest
	var actor := manager.session.actor
	var results: Array[bool] = []
	actor.resolved.connect(func(target, action, result) -> void:
		if target == chest and action == &"Open":
			results.append(result.success))
	var accepted := actor.interact(chest, &"Open")
	var no_early_record: bool = manager.changes.snapshot() == town.changes
	manager.advance(STEP)
	var changed := manager.changes.snapshot()
	var upper_scope := [UPPER, run]
	var opened: Dictionary = changed.get(upper_scope, {})
	changed.erase(upper_scope)
	var stock: Array = [[COINS, STOCK]]
	stock.resize(chest.contents.capacity)
	if not _check(accepted and no_early_record and results == [true] and chest.is_open
			and not town.changes.has(upper_scope) and changed == town.changes
			and opened.keys() == [CHEST] and opened[CHEST].slots == stock,
			"One resolved Open records the original stock of exactly one chest under its floor and run"):
		other.queue_free()
		return
	_check(manager.session.items.take_all() == STOCK and chest.contents.used() == 0,
		"Taking the stock commits the bag deposit and explicit empty chest")
	var floor_save := manager.snapshot()
	var lower := _floor(floor_save, LOWER, GROUND, SPAWN)
	if _ok(manager.restore(lower), "Restore the other floor in the same run"):
		_check(_stock(manager) and manager.changes.snapshot() == floor_save.changes,
			"The same placement and tile on the other floor retain their authored stock")
	_check(chest.contents.add(COINS, 3) == 3 and manager.changes.snapshot() == floor_save.changes,
		"Writing through a retained chest reference after its floor retires cannot repopulate the record")
	if _ok(other.restore(_floor(other_town, UPPER, GROUND, SPAWN)),
			"Enter the same upper fixture in the independent run"):
		_check(_stock(other) and other.changes.snapshot() == other_town.changes,
			"The same floor and placement in the other run have independent stock")
	if _ok(other.restore(_floor(other_town, LOWER, GROUND, SPAWN)),
			"Enter the same lower fixture in the independent run"):
		_check(_stock(other) and other.changes.snapshot() == other_town.changes,
			"The fourth floor and run combination also retains its untouched stock")
	other.queue_free()
	var town_address: Array = town.location
	town = floor_save.duplicate(true)
	town.location = town_address
	if not _check(manager.restore(town).is_empty() and manager.ensure_run(CHURCH) == run
			and manager.snapshot() == town, "Return to Ashwick with the active run and its unloaded chest record"):
		return
	_round_trip(manager)
	_check_surfaces(manager, town)
	if _ok(manager.restore(floor_save), "Rebuild the looted upper floor in the original run"):
		_check(manager.active_map.chest.contents.used() == 0 and not manager.active_map.chest.is_open
			and manager.session.items.bag.quantity_at(0) == STOCK and not manager.session.items.container,
			"Rebuilding applies the retained empty stock once and clears temporary access")
		_check_rejections(manager, other_run)


func _floor(state: Dictionary, id: StringName, surface: StringName, tile: Vector2i) -> Dictionary:
	var data := state.duplicate(true)
	data.location = [id, data.run_id, surface, tile]
	data.return_point = []
	return data


func _stock(manager: Manager) -> bool:
	var chest := manager.active_map.chest
	return chest != null and chest.placement_id == CHEST and chest.tile == Vector2i(55, 10) \
		and chest.contents.quantity_at(0) == STOCK and not chest.is_open


func _check_surfaces(manager: Manager, town: Dictionary) -> void:
	var below := _floor(town, UPPER, GROUND, STACKED_TILE)
	var deck := _floor(town, UPPER, BRIDGE, STACKED_TILE)
	if not _ok(manager.restore(below), "Restore the base surface at a tile under a bridge"):
		return
	var old := manager.session.actor.location
	if not _ok(manager.restore(deck), "Restore the bridge at the same floor and tile"):
		return
	var current := manager.session.actor.location
	_check(old.key() == below.location and current.key() == deck.location and old.key() != current.key()
		and manager.world.surfaces.layer_for(old) == 0 and manager.world.surfaces.layer_for(current) > 0
		and manager.snapshot() == deck, "The addresses keep the same run, floor and tile distinct by walkable surface")
	var ground_drop := manager.world.spawn_loot(manager.world.surface.at(STACKED_TILE), [[COINS, 5]])
	var bridge_drop := manager.world.spawn_loot(current, [[COINS, 7]])
	if not _check(ground_drop != null and bridge_drop != null and ground_drop.tile == STACKED_TILE
			and bridge_drop.tile == STACKED_TILE, "Spawn two piles at one tile on separate surfaces"):
		return
	var saved := manager.snapshot()
	if _ok(manager.restore(saved), "Restore both piles from the same floor scope"):
		var ground_pick := manager.world.pick_at(old)
		var bridge_pick := manager.world.pick_at(current)
		var ground_item := ground_pick.primary as GroundItem if ground_pick else null
		var bridge_item := bridge_pick.primary as GroundItem if bridge_pick else null
		_check(ground_item != null and bridge_item != null and ground_item != bridge_item
			and ground_item.contents.quantity_at(0) == 5 and bridge_item.contents.quantity_at(0) == 7
			and manager.snapshot() == saved, "A loaded floor restores each spawned identity and quantity on its surface")


func _check_rejections(manager: Manager, foreign: StringName) -> void:
	var before := manager.snapshot()
	var run: StringName = before.run_id
	var actor := manager.session.actor
	var map := manager.active_map
	var world := manager.world
	var changes := manager.changes
	var switches: Array[bool] = []
	var watch := func() -> void: switches.append(true)
	manager.map_changed.connect(watch)
	var missing := before.duplicate(true)
	missing.erase("run_id")
	_reject(manager, missing, "missing run field")
	for id in [&"", &"run_invalid", CHURCH, String(run)]:
		var invalid := before.duplicate(true)
		invalid.run_id = id
		invalid.changes = {}
		_reject(manager, invalid, "invalid active run %s [%s]" % [id, type_string(typeof(id))])
	for id in [&"", foreign, CHURCH, &"cellar_steps"]:
		var invalid := before.duplicate(true)
		invalid.location[1] = id
		_reject(manager, invalid, "invalid player run %s" % id)
	var foreign_map := before.duplicate(true)
	foreign_map.location = [ASHWICK, run, GROUND, Vector2i.ZERO]
	_reject(manager, foreign_map, "run ID on the town location")
	for floor: StringName in [UPPER, LOWER]:
		for id in [&"", foreign]:
			var invalid := before.duplicate(true)
			invalid.changes[[floor, id]] = before.changes[[UPPER, run]].duplicate(true)
			_reject(manager, invalid, "invalid run %s in %s floor changes" % [id, floor])
		changes.remove([floor, foreign], CHEST)
		var invalid := Map.new(null, foreign, floor, changes)
		_check(not invalid.load_error.is_empty() and not invalid.ground,
			"A foreign run cannot construct %s against the active journal" % floor)
		invalid.free()
	var missing_run_in_town := before.duplicate(true)
	missing_run_in_town.location = TOWN_ADDRESS
	missing_run_in_town.run_id = &""
	_reject(manager, missing_run_in_town, "inactive floor record with no active run")
	_check(manager.snapshot() == before and manager.session.actor == actor and manager.active_map == map
		and manager.world == world and manager.changes == changes and switches.is_empty(),
		"Rejected references preserve live world, player, journal and inventories without a map event")
	_check(manager.restore(before).is_empty() and manager.snapshot() == before and switches == [true],
		"The valid recovery emits exactly one map event and restores the same state")
	manager.map_changed.disconnect(watch)


func _reject(manager: Manager, data: Dictionary, label: String) -> void:
	var copy := data.duplicate(true)
	var check_error := manager.restore(data, true)
	var load_error := manager.restore(data)
	_check(not check_error.is_empty() and not load_error.is_empty() and data == copy,
		"Reject %s in validation and restore" % label)


func _round_trip(manager: Manager) -> void:
	var path := ProjectSettings.globalize_path("user://dungeon-run-%d-%d.save" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	if not _ok(manager.write_snapshot(path), "Write a checkpoint in town with the active run and stored floor changes"):
		return
	var log_path := path + ".log"
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", "read", path, str(OS.get_process_id())])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if _check(pid > 0, "Start a fresh process to reopen the town checkpoint"):
		var deadline := Time.get_ticks_msec() + 20000
		while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
			OS.delay_msec(10)
		var timed_out := OS.is_process_running(pid)
		if timed_out:
			OS.kill(pid)
		var code := -1 if timed_out else OS.get_process_exit_code(pid)
		var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
		var result := SuiteResult.new(log, code)
		for raw in log.split("\n", false):
			var line := raw.strip_edges()
			if line.begins_with("PASS ") or line.begins_with("FAIL "):
				_check(line.begins_with("PASS "), line.substr(5))
		if not _check(result.error.is_empty(), "Fresh process reports a clean exit and test count"):
			print("Reader diagnostic: %s\n%s" % ["timeout" if timed_out else result.error, log])
	for file in [path, log_path]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


func _read_checkpoint(manager: Manager, path: String, writer: int) -> void:
	var expected := {}
	if not _check(writer != OS.get_process_id() and manager.changes.run_id.is_empty(),
			"The fresh reader starts with no run and a different process ID"):
		return
	if not _ok(Snapshot.read(path, expected), "Read the town checkpoint published by the writer"):
		return
	var installed_floors: Array[StringName] = []
	var watch := func(node: Node) -> void:
		if node is Map and node.definition.map_id in FIXTURES:
			installed_floors.append(node.definition.map_id)
	node_added.connect(watch)
	var cold := FLOOR_MODELS.all(func(asset: String) -> bool: return not ResourceLoader.has_cached(asset))
	var before := manager.snapshot()
	_check(manager.load_snapshot(path, true).is_empty() and manager.snapshot() == before,
		"Validate the active run and the inactive floor record without changing the new session")
	for attempt in [1, 2]:
		if _ok(manager.load_snapshot(path), "Restore the town checkpoint (%d/2)" % attempt):
			var run := manager.ensure_run(CHURCH)
			var record := manager.changes.lookup([UPPER, run], CHEST)
			_check(run == expected.run_id and not run.is_empty() and record != null
				and record.slots.count(null) == 8 and manager.snapshot() == expected
				and manager.session.items.bag.quantity_at(0) == STOCK,
				"The church finds the exact run, empty chest and one deposit after restore %d" % attempt)
	node_added.disconnect(watch)
	_check(cold and installed_floors.is_empty()
		and ViewProbe.constructions == 0
		and FLOOR_MODELS.all(func(asset: String) -> bool: return not ResourceLoader.has_cached(asset)),
		"Reading an inactive floor creates no views, even off-tree, and leaves floor terrain unloaded")


func _check_legacy(manager: Manager) -> void:
	var bag: Array = []
	bag.resize(manager.session.items.bag.capacity)
	bag[3] = [COINS, 11]
	var stash: Array = []
	stash.resize(manager.session.items.stash.capacity)
	stash[1] = [COINS, 38]
	stash[6] = [Samples.IRON_SWORD.id, 1, Samples.UNIDENTIFIED.duplicate(true)]
	var chest_slots: Array = []
	chest_slots.resize(8)
	chest_slots[0] = [COINS, 4]
	var cellar := {
		"version": 18, "location": [CELLAR, &"cellar_steps", GROUND, Vector2i(0, -1)],
		"return_point": [ASHWICK, &"cellar_return"], "bag": bag, "stash": stash,
		"stats": manager.session.stats.snapshot(),
		"changes": {[CELLAR, &"cellar_steps"]: {&"stores_chest": {
			"kind": 5, "removed": false, "locked": false, "is_open": false, "slots": chest_slots,
		}}},
	}
	if _check_legacy_restore(manager, cellar, "permanent cellar link"):
		_check(manager.active_map.chest.contents.snapshot() == chest_slots
			and manager.ensure_run(CHURCH).is_empty(), "The cellar chest and permanent link do not become a church run")
		_check_cellar_exit(manager)
	var preview := cellar.duplicate(true)
	preview.location = [HOUSES, &"preview_visit", GROUND, Vector2i(0, -76)]
	preview.return_point = []
	_check_legacy_restore(manager, preview, "Houses preview with an unloaded cellar change")
	_check(manager.active_map.definition.map_id == HOUSES and manager.ensure_run(CHURCH).is_empty(),
		"The preview keeps its authored identity and cannot resolve the church entrance")


func _check_legacy_restore(manager: Manager, legacy: Dictionary, detail: String) -> bool:
	var original := legacy.duplicate(true)
	var expected := legacy.duplicate(true)
	expected.version = Snapshot.VERSION
	expected.run_id = &""
	expected.routes = []
	expected.pools = {"player": {"health": 100.0, "mana": 50.0}, "world": {}}
	var combat := Manager.Hit.Rolls.new()
	combat.rng.seed = Manager.Hit.Rolls.LEGACY_SEED
	expected.combat = combat.snapshot()
	return _check(manager.restore(legacy).is_empty() and manager.snapshot() == expected and legacy == original,
		"Version 18 restores the %s with exact bag, stash and world changes" % detail)


func _check_cellar_exit(manager: Manager) -> void:
	var stairs := manager.active_map.targets_by_id.get(&"stairs") as Manager.Passage
	var responses: Array[bool] = []
	var watch := func(target, action, result) -> void:
		if target == stairs and action == &"Exit":
			responses.append(result.success)
	manager.session.resolved.connect(watch)
	if _check(stairs != null and manager.session.actor.interact(stairs, &"Exit"),
			"Accept Exit on the original ladder in the restored version 18 cellar"):
		for tick in 1200:
			manager.stream()
			manager.advance(STEP)
			if not responses.is_empty():
				break
			OS.delay_usec(125)
		var after := manager.snapshot()
		_check(responses == [true] and after.location[0] == ASHWICK and after.location[3] == Vector2i(-10, 0)
			and after.return_point.is_empty() and after.run_id == &"",
			"The old cellar checkpoint exits once to its original Ashwick return tile")
	manager.session.resolved.disconnect(watch)


func _ok(error: String, description: String) -> bool:
	return _check(error.is_empty(), description if error.is_empty() else description + " (" + error + ")")


func _check(condition: bool, description: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", description)
	else:
		_failed += 1
		print("FAIL ", description)
	return condition
