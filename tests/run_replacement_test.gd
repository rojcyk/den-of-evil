extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- run_replacement.

const Manager := preload("res://game/world/world_manager.gd")
const Map := preload("res://game/world/map_instance.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const SuiteResult := preload("res://tests/suite_result.gd")

const ASH := &"ashwick"
const UPPER := &"church_upper"
const LOWER := &"church_lower"
const HATCH := &"church_steps"
const UP := &"stairs_up"
const DOWN := &"stairs_down"
const CHEST := &"stores_chest"
const BOOK := &"prayer_book"
const LOCKER := &"personal_stash"
const COINS := &"coins"
const ROPE := &"rope"
const SHORTCUT := &"test_archive_shortcut"
const WAYPOINT := &"test_burial_waypoint"
const LATE := &"test_late_award"
const TOWN := Vector2i(2, -13)
const UPPER_LANDING := Vector2i(-3, -3)
const LOWER_LANDING := Vector2i(3, -3)
const STASH_SLOT := 7
const STEP := 1.0 / 60.0
const LIMIT := 1200
const FLOOR_TERRAIN := "res://game/world/watch_vault.glb"
const ARCHIVE_SHELF := "res://game/world/undercroft/shelf_archive.glb"

var _manager := Manager.new()
var _path: String
var _results: Array = []
var _replacements: Array[StringName] = []
var _changes := 0
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog := Map.MAPS
	catalog.routes[SHORTCUT] = Map.Catalog.Route.SHORTCUT
	catalog.routes[WAYPOINT] = Map.Catalog.Route.WAYPOINT
	catalog.routes[LATE] = Map.Catalog.Route.WAYPOINT
	root.add_child(_manager)
	_manager.session.resolved.connect(func(target, action, result) -> void:
		_results.append([target.placement_id, action, result.success]))
	_manager.map_changed.connect(func() -> void: _changes += 1)
	if _ok(_manager.start(), "Start an isolated world with test-only permanent route IDs"):
		var args := OS.get_cmdline_user_args()
		if args.size() == 3 and args[0] == "read":
			_path = args[1]
			await _read_checkpoint(args[2].to_int())
		else:
			_path = ProjectSettings.globalize_path("user://run-replacement-%d-%d.save" % [
				OS.get_process_id(), Time.get_ticks_usec()])
			if await _replace_and_save():
				_restart_process()
			for file in [_path, _path + ".log"]:
				if FileAccess.file_exists(file):
					DirAccess.remove_absolute(file)
	_manager.queue_free()
	await process_frame
	await process_frame
	print("Run replacement tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _replace_and_save() -> bool:
	var items := _manager.session.items
	var stats := _manager.session.stats
	_check(not _manager.replace_run(&"").is_empty() and not _manager.unlock_route(&"", SHORTCUT),
		"Replacement and awards require an active run")
	if not _check(items.bag.add_instance(Samples.IRON_SWORD.id, Samples.UNIDENTIFIED)
			and stats.set_base(&"strength", 24)
			and stats.set_modifier(Stats.PERMANENT, &"test_training", {&"strength": 3}),
			"Prepare a unique sword and permanent character statistics"):
		return false
	if not _use(LOCKER, &"Open") or not _check(items.transfer(items.bag, 0, items.stash, STASH_SLOT) == 1
			and items.stash.instance_at(STASH_SLOT) == Samples.UNIDENTIFIED and items.bag.used() == 0,
			"Deposit the exact unidentified sword through the real stash interaction"):
		return false
	if not _use(BOOK, &"Examine") or not _check(_discovered(), "Earn a persistent discovery in Ashwick"):
		return false
	if not _travel(HATCH, &"Enter", UPPER, UPPER_LANDING):
		return false
	var old_run := _manager.changes.run_id
	if not _use(CHEST, &"Open") or not _check(items.take_all() == 8,
			"Empty the original archive chest into the bag"):
		return false
	var rope_slot := -1
	for slot in items.bag.capacity:
		if items.bag.item_at(slot) == ROPE:
			rope_slot = slot
			break
	if not _check(rope_slot >= 0 and items.drop(rope_slot) and not items.bag.has_item(ROPE),
			"Leave one previously carried rope behind on the old upper floor"):
		return false
	if not _use(&"archive_door", &"Lock"):
		return false
	var archive := [UPPER, old_run]
	var vault := [LOWER, old_run]
	var old_chest := _manager.active_map.chest
	var old_drops := _manager.changes.drops_for(archive)
	var old_map: WeakRef = weakref(_manager.active_map)
	var old_world: WeakRef = weakref(_manager.world)
	var old_door: WeakRef = weakref(_target(&"archive_door"))
	if not _travel(DOWN, &"Descend", LOWER, LOWER_LANDING) or not _use(CHEST, &"Open") \
			or not _check(items.take_all() == 13, "Empty the original burial vault chest"):
		return false
	await process_frame
	_check(not old_map.get_ref() and not old_world.get_ref() and not old_door.get_ref()
		and not ResourceLoader.has_cached(ARCHIVE_SHELF),
		"The old archive releases its map, simulation, door and exclusive shelf on departure")
	if not _check(_v19_migration(old_run), "Version 19 migration restores the active run and exact journals with empty routes"):
		return false
	_check(not _manager.replace_run(old_run).is_empty() and _manager.unlock_route(old_run, SHORTCUT)
		and not _manager.unlock_route(old_run, SHORTCUT) and not _manager.unlock_route(old_run, &"unknown_route"),
		"The floor can earn one known permanent shortcut but cannot replace its own run")
	if not await _return_to_town():
		return false
	if not _check(_manager.unlock_route(old_run, WAYPOINT), "Earn an independent permanent waypoint in Ashwick"):
		return false
	_check_pending(old_run)
	if not _check(await _check_stock_failure(old_run), "Invalid fresh chest stock leaves the depleted old run playable"):
		return false
	_manager.changes.remove(vault, CHEST)
	var before := _manager.snapshot()
	var lower_record := _manager.changes.lookup(vault, CHEST)
	if not _check(lower_record != null and lower_record.removed and before.changes.has(archive)
			and old_drops.size() == 1 and _stock_rejection(old_run, before),
			"A removed old chest cannot hide invalid default stock from replacement validation"):
		return false
	var actor := _manager.session.actor
	var map := _manager.active_map
	var journal := _manager.changes
	var switches := _changes
	_manager.run_replaced.connect(_on_replaced.bind(old_run))
	if not _ok(_manager.replace_run(old_run), "Replace the unloaded dungeon after restoring valid stock"):
		return false
	var new_run := journal.run_id
	var after := _manager.snapshot()
	var expected := before.duplicate(true)
	expected.run_id = new_run
	expected.changes.erase(archive)
	expected.changes.erase(vault)
	if not _check(new_run != old_run and not new_run.is_empty() and after == expected
			and _manager.active_map == map and _manager.session.actor == actor
			and _manager.session.items == items and _manager.changes == journal
			and _changes == switches and _replacements == [new_run] and _manager.world._actors.size() == 1
			and not ResourceLoader.has_cached(FLOOR_TERRAIN),
			"Retirement swaps one ID and clears only old floor state without replacing the town or its single actor"):
		return false
	old_chest.contents.add(COINS, 1)
	journal.record(archive, CHEST, old_chest)
	journal.remove(vault, CHEST)
	for drop in old_drops:
		journal.add_drop(archive, drop)
	_check(not _manager.replace_run(old_run).is_empty() and not _manager.unlock_route(old_run, LATE)
		and _manager.snapshot() == after and not journal.lookup(archive, CHEST)
		and journal.drops_for(archive).is_empty() and _replacements == [new_run],
		"Stale commands and callbacks cannot recreate retired chest, drop or award records")
	_check_rejections(before, after)
	_check(_permanent_progress(), "Both permanent routes, discovery, character and exact stash item survive replacement")
	return _ok(_manager.write_snapshot(_path), "Publish the replaced run's checkpoint in Ashwick")


func _v19_migration(run: StringName) -> bool:
	var newer := _manager.snapshot()
	var older := newer.duplicate(true)
	older.version = 19
	older.erase("routes")
	older.erase("pools")
	older.erase("combat")
	var combat := Manager.Hit.Rolls.new()
	combat.rng.seed = Manager.Hit.Rolls.LEGACY_SEED
	newer.combat = combat.snapshot()
	var untouched := older.duplicate(true)
	return _manager.restore(older).is_empty() and older == untouched and _manager.snapshot() == newer \
		and _manager.changes.run_id == run and _manager.changes.unlocked_routes().is_empty()


func _check_pending(run: StringName) -> void:
	var before := _manager.snapshot()
	var location := _manager.session.actor.location
	var swaps := _changes
	_results.clear()
	var accepted := _manager.session.actor.interact(_target(HATCH), &"Enter")
	var queued := not _manager.replace_run(run).is_empty()
	_manager.stream()
	var staging := _manager._arrival != null and not _manager.replace_run(run).is_empty()
	var preserved := _manager.snapshot() == before and not _manager.unlock_route(run, LATE)
	var redirected := _manager.session.actor.move_to_location(location)
	for tick in LIMIT:
		_tick()
		if not _manager._arrival and _manager._retired.is_empty() and _manager._retired_definitions.is_empty():
			break
		OS.delay_usec(125)
	_check(accepted and queued and staging and preserved and redirected and _changes == swaps
		and _manager._arrival == null and _manager._retired.is_empty() and _manager._retired_definitions.is_empty()
		and _manager.snapshot() == before and _results.is_empty(),
		"Queued and staged stairs reject replacement, then a redirect drains them without a switch or award")


func _check_stock_failure(run: StringName) -> bool:
	var prior := _manager.snapshot()
	if not _stock_rejection(run, prior):
		return false
	var coins := Map.Items.COINS
	var limit := coins.stack_limit
	coins.stack_limit = 1
	var upper := _travel(HATCH, &"Enter", UPPER, UPPER_LANDING)
	var lower := upper and _travel(DOWN, &"Descend", LOWER, LOWER_LANDING)
	var usable := lower and _manager.active_map.chest.contents.used() == 0 and _manager.changes.run_id == run
	var returned := usable and await _return_to_town()
	coins.stack_limit = limit
	return returned and _manager.snapshot().changes == prior.changes and _manager.snapshot().bag == prior.bag


func _stock_rejection(run: StringName, before: Dictionary) -> bool:
	var coins := Map.Items.COINS
	var limit := coins.stack_limit
	var actor := _manager.session.actor
	var swaps := _changes
	var events := _replacements.size()
	coins.stack_limit = 1
	var error := _manager.replace_run(run)
	var valid_prior := _manager.restore(before, true).is_empty()
	coins.stack_limit = limit
	return not error.is_empty() and valid_prior and _manager.snapshot() == before \
		and _manager.session.actor == actor and swaps == _changes and events == _replacements.size()


func _on_replaced(run: StringName, old_run: StringName) -> void:
	_replacements.append(run)
	_check(_manager.changes.run_id == run and _manager.changes.drops_for([UPPER, old_run]).is_empty()
		and not _manager.changes.lookup([LOWER, old_run], CHEST) and _manager.snapshot().is_empty()
		and not _manager.replace_run(run).is_empty() and not _manager.unlock_route(run, LATE),
		"The single replacement event sees committed retirement and blocks nested operations")


func _check_rejections(old: Dictionary, current: Dictionary) -> void:
	var active := _manager.session.actor
	var swaps := _changes
	var missing := current.duplicate(true)
	missing.erase("routes")
	_reject(missing, "missing")
	for bad in [true, [String(SHORTCUT)], [SHORTCUT, SHORTCUT], [&""], [null], [&"unknown_route"]]:
		var data := current.duplicate(true)
		data.routes = bad
		_reject(data, str(bad) + " [%s]" % type_string(typeof(bad)))
	var mixed := current.duplicate(true)
	mixed.changes = old.changes.duplicate(true)
	_reject(mixed, "a current run with retired floor records")
	_check(_manager.snapshot() == current and _manager.session.actor == active and _changes == swaps,
		"Rejected payloads leave the committed run and its town actor unchanged")


func _reject(data: Dictionary, detail: String) -> void:
	var original := data.duplicate(true)
	_check(not _manager.restore(data, true).is_empty() and not _manager.restore(data).is_empty() and data == original,
		"Reject checkpoint validation and restore for " + detail)


func _permanent_progress() -> bool:
	var stats := _manager.session.stats
	return _manager.changes.has_route(SHORTCUT) and _manager.changes.has_route(WAYPOINT) \
		and not _manager.changes.has_route(LATE) and _discovered() and stats.effective(&"strength") == 27 \
		and _manager.session.items.stash.instance_at(STASH_SLOT) == Samples.UNIDENTIFIED \
		and _manager.session.items.bag.snapshot().all(func(slot: Variant) -> bool:
			return slot == null or slot[0] != Samples.IRON_SWORD.id)


func _discovered() -> bool:
	var book := _target(BOOK) as Map.ExaminableScenery
	return book != null and book.discovered


func _read_checkpoint(writer: int) -> void:
	var expected := {}
	if not _check(writer != OS.get_process_id() and Snapshot.read(_path, expected).is_empty(),
			"The fresh process receives the exact on-disk checkpoint"):
		return
	for attempt in [1, 2]:
		if not _ok(_manager.load_snapshot(_path), "Restore replacement checkpoint %d/2" % attempt):
			return
		_check(_manager.snapshot() == expected and _permanent_progress() and _manager.world._actors.size() == 1,
			"Restore %d retains exact character, stash, town, routes and run without duplication" % attempt)
	var run: StringName = expected.run_id
	if not _travel(HATCH, &"Enter", UPPER, UPPER_LANDING):
		return
	var map := _manager.active_map
	var door := map.doors[Vector2i(0, -1)]
	_check(_manager.changes.run_id == run and map.chest.contents.quantity_at(0) == 7
		and map.chest.contents.has_item(ROPE) and not door.locked and not door.is_open
		and _manager.changes.drops_for([UPPER, run]).is_empty(),
		"The new archive starts with its original chest and closed unlocked door and no old rope drop")
	if not _travel(DOWN, &"Descend", LOWER, LOWER_LANDING):
		return
	_check(_manager.active_map.chest != null and _manager.active_map.chest.contents.quantity_at(0) == 13
		and _manager.session.items.bag.snapshot() == expected.bag,
		"The new burial chest exists at its original stock without duplicating carried loot")
	if await _return_to_town():
		_check(_permanent_progress() and _manager.changes.run_id == run,
			"Completing a trip leaves town, routes and stash intact after restart")


func _restart_process() -> void:
	var log_path := _path + ".log"
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", "read", _path, str(OS.get_process_id())])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Start a dedicated v20 restore process"):
		return
	var deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var outcome := SuiteResult.new(log, code)
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_check(line.begins_with("PASS "), line.substr(5))
	if not _check(not timed_out and outcome.error.is_empty(), "Restore process exits 0 with matching check counts"):
		print("Reader diagnostic: %s\n%s" % [outcome.error, log])


func _return_to_town() -> bool:
	if not _travel(UP, &"Ascend", UPPER, LOWER_LANDING):
		return false
	var left := _travel(UP, &"Exit", ASH, TOWN)
	await process_frame
	await process_frame
	return left


func _travel(id: StringName, action: StringName, map: StringName, tile: Vector2i) -> bool:
	var before := _changes
	return _use(id, action) and _check(_manager.active_map.definition.map_id == map
		and _manager.session.actor.location.tile == tile and _changes == before + 1,
		"Arrive at %s %s with one map event" % [map, tile])


func _use(id: StringName, action: StringName) -> bool:
	var target := _target(id)
	_results.clear()
	if not _check(target != null and _manager.session.actor.interact(target, action), "Accept %s on %s" % [action, id]):
		return false
	for tick in LIMIT:
		_tick()
		if not _results.is_empty():
			break
		if _manager._arrival:
			OS.delay_usec(125)
	return _check(_results == [[id, action, true]], "%s on %s resolves exactly once" % [action, id])


func _target(id: StringName) -> Manager.Interactable:
	return _manager.active_map.targets_by_id.get(id)


func _tick() -> void:
	_manager.stream()
	_manager.advance(STEP)


func _ok(error: String, label: String) -> bool:
	return _check(error.is_empty(), label if error.is_empty() else label + " (" + error + ")")


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
	return condition
