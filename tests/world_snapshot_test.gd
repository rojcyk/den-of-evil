extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- world_snapshot.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Chest := preload("res://game/world/chest.gd")
const Door := preload("res://game/world/door.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Items := preload("res://game/items/catalog.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const Hit := preload("res://game/combat/damage_hit.gd")
const YardLayout := preload("res://tests/fixtures/test_yard_layout.tres")
const YARD := &"test_yard"
const FORK := &"toll_fork"
const COINS := &"coins"
const STONE := &"stone_door"
const EDGE := &"house_door"
const ROAD_BOX := &"road_box"
const FORK_TILE := Vector2i(0, 1)
const EXTRA_SLOT := 6
const CHILD_TIMEOUT_MS := 20000
const STR := &"strength"
const RING := &"snapshot_ring"
const HOLY := &"holy_resistance"
const HUMAN := &"human_guard"
const LEGACY := "holy-v21.doe"

var _game: Game
var _folder: String
var _passing := 0
var _failing := 0


func _initialize() -> void:
	YardCatalog.install()
	var layout := YardLayout as Game.MapInstance.Definition
	var human := Stats.Definition.new()
	human.id = HUMAN
	human.name = "Human Guard"
	human.holy_resistance = 50
	layout.npcs[HUMAN] = human
	for placement in layout.placements:
		if placement.id == STONE:
			placement.max_health = 100
			placement.resistances[HOLY] = 50
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] in ["write", "read"]:
		_folder = args[1]
		await _run_workload(args[0])
	else:
		_folder = ProjectSettings.globalize_path("user://snapshot-test-%d-%d" % [
			OS.get_process_id(), Time.get_ticks_usec()])
		var storage := DirAccess.make_dir_absolute(_folder) == OK \
			and DirAccess.make_dir_absolute(_folder.path_join("write")) == OK \
			and DirAccess.make_dir_absolute(_folder.path_join("read")) == OK
		if _record(storage, "Create isolated checkpoint and settings paths for the two processes"):
			if _run_child("write"):
				_run_child("read")
		_clean()
	print("World snapshot tests: %d passed, %d failed" % [_passing, _failing])
	quit(1 if _failing else 0)


func _run_child(role: String) -> bool:
	var path := _folder.path_join(role).path_join("run.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", role, _folder])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _record(pid > 0, "Start a separate process to %s the checkpoint" % role):
		return false
	var deadline := Time.get_ticks_msec() + CHILD_TIMEOUT_MS
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var log := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var result := SuiteResult.new(log, code)
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_record(line.begins_with("PASS "), line.substr(5))
		elif line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR:"):
			print("Child %s diagnostic: %s" % [role, line])
	return _record(not timed_out and result.error.is_empty(), "The checkpoint %s process exits cleanly (%s)" % [
		role, "timeout" if timed_out else result.error if not result.error.is_empty() else "exit 0"])


func _clean() -> void:
	for file in ["checkpoint.doe", LEGACY, "expected.bin", "truncated.doe", "damaged.doe",
			"write/run.log", "read/run.log", "write/settings.cfg", "read/settings.cfg"]:
		var path := _folder.path_join(file)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	for directory in ["write", "read", ""]:
		var path := _folder.path_join(directory)
		if DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)


func _run_workload(role: String) -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join(role).path_join("settings.cfg")
	root.add_child(_game)
	current_scene = _game
	if role == "write":
		_write_checkpoint()
	else:
		_read_checkpoint()
	current_scene = null
	_game.queue_free()
	for frame in 3:
		await process_frame
	_game = null


func _write_checkpoint() -> void:
	if not _check_holy_migration():
		return
	var manager := _game.manager
	var bag := _game.items.bag
	var chest := _game.yard.chest
	var stone := _game.yard.targets_by_id[STONE] as Door
	var stats := manager.session.stats
	var departing_actor := _game.actor
	if not _record(_game.actor.stats == stats and _saved_strength(stats),
			"The player uses the migrated session's single set of stat sources"):
		return
	if not _record(YardFixture.open_yard_chest(_game) and _game.items.take_all() == 101
			and bag.quantity_at(0) == 100 and bag.has_item(YardFixture.HOUSE_KEY),
			"Unlock the yard chest and loot its 100 coins and house key"):
		return
	if not _record(YardFixture.resolve(_game, chest, &"Close") and YardFixture.resolve(_game, chest, &"Lock"),
			"Close and lock the yard chest with the retained key"):
		return
	stone.perform(&"Close")
	stone.locked = true
	_game.world.remove_target(_game.yard.targets_by_id[EDGE])
	if not _record(chest.locked and stone.locked and not _game.yard.targets_by_id.has(EDGE)
			and manager.replace_map(FORK).is_empty(), "Leave a locked empty chest, a locked door and a removed door in the unloaded yard"):
		return
	_record(manager.session.stats == stats and _game.actor.stats == stats and departing_actor.stats == null
		and _game.actor != departing_actor and _saved_strength(_game.actor.stats)
		and manager.session.pools.health == 73.75 and manager.session.pools.mana == 42.5,
		"Map replacement rebinds the player without accumulating sources or leaving them on the retired actor")
	var roadside := _game.yard.targets_by_id[ROAD_BOX] as Chest
	if not _record(_open(roadside), "Open the roadside chest at Toll Fork"):
		return
	var observations: Array[Dictionary] = []
	bag.changed.connect(func() -> void: observations.append(manager.snapshot()), CONNECT_ONE_SHOT)
	var moved := _game.items.transfer(roadside.contents, 0, bag, EXTRA_SLOT)
	_record(moved == 17 and observations.size() == 1 and observations[0] == manager.snapshot()
		and roadside.contents.used() == 0 and bag.quantity_at(EXTRA_SLOT) == 17,
		"A transfer listener captures the bag deposit and emptied chest together")
	_game.actor.move_to(Vector2i(0, 3))
	manager.advance(1.0 / 60.0)
	var checkpoint := manager.snapshot()
	if not _record(not checkpoint.is_empty() and _game.walk.is_moving() and _game.walk.tile == FORK_TILE
			and _game.walk.position != Vector2(FORK_TILE) and checkpoint.location[3] == FORK_TILE,
			"A mid-step snapshot captures the last standing tile"):
		return
	# Mutating the captured values must never modify the live session.
	var expected := checkpoint.duplicate(true)
	checkpoint.bag[0][1] = 900
	checkpoint.changes[[FORK, &""]][ROAD_BOX].slots[0] = [COINS, 4]
	_record(manager.snapshot() == expected, "Captured bag and object values are detached from live state")
	checkpoint.stats.equipment[RING][STR] = 900
	_record(manager.snapshot() == expected and expected.stats.size() == 4 and expected.stats.base[STR] == 40
		and expected.stats.permanent == {&"training": {STR: 4}}
		and expected.stats.equipment == {RING: {STR: 10}}
		and expected.stats.temporary == {&"effect": {STR: 7}},
		"The checkpoint captures detached stat sources without calculated totals")
	var path := _folder.path_join("checkpoint.doe")
	var error := manager.write_snapshot(path)
	if not _record(error.is_empty(), "Write the verified versioned checkpoint to a new file"):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	bag.add(COINS, 1)
	_record(not manager.write_snapshot(path).is_empty() and FileAccess.get_file_as_bytes(path) == bytes,
		"Writing again cannot replace the existing checkpoint")
	var file := FileAccess.open(_folder.path_join("expected.bin"), FileAccess.WRITE)
	if not _record(file != null, "Open a test-only file for the writer's expected state"):
		return
	_record(file.store_var({"checkpoint": expected, "writer": OS.get_process_id()}),
		"Record the exact location and state for verification in the new process")
	file.close()


func _check_holy_migration() -> bool:
	var manager := _game.manager
	var fresh := manager.snapshot()
	var expected := fresh.stats.duplicate(true) as Dictionary
	expected.base[STR] = 40
	expected.permanent[&"training"] = {STR: 4}
	expected.equipment[RING] = {STR: 10}
	expected.temporary[&"effect"] = {STR: 7}
	var old_sources := expected.duplicate(true)
	var sources := {Stats.PERMANENT: &"training", Stats.EQUIPMENT: RING, Stats.TEMPORARY: &"effect"}
	for kind: StringName in Stats.KINDS:
		old_sources[kind][sources[kind]][HOLY] = 20
		old_sources[kind][&"holy_only"] = {HOLY: 3}
	for version in range(17, 21):
		var legacy := fresh.duplicate(true)
		legacy.version = version
		legacy.stats = old_sources.duplicate(true)
		legacy.erase("pools")
		legacy.erase("combat")
		if version < 20:
			legacy.erase("routes")
		if version < 19:
			legacy.erase("run_id")
		if version < 18:
			legacy.erase("stash")
		var original := legacy.duplicate(true)
		if not _record(manager.restore(legacy).is_empty() and manager.session.stats.snapshot() == expected
				and manager.session.pools.health == 100.0 and legacy == original,
				"Version %d keeps mixed source IDs, discards empty bundles and applies authored pools" % version):
			return false
	var human := _game.yard.pools_for(HUMAN)
	var stone := _game.yard.pools_for(STONE)
	var player := manager.session.pools
	if not _record(human and stone and human.stats.effective(HOLY) == 50,
			"Human NPCs and destructible objects retain Holy defenses"):
		return false
	var holy := Hit.new().add(Hit.Type.HOLY, 20)
	var against_human := manager.resolve_hit(player, human, holy)
	var against_stone := manager.resolve_hit(player, stone, holy)
	_record(against_human and against_human.removed == 10.0 and against_stone and against_stone.removed == 10.0
		and manager.resolve_hit(human, player, holy) == null, "Player Holy damage uses both target defenses")
	_record(human.stats.set_modifier(Stats.TEMPORARY, &"ward", {HOLY: 5}) and human.stats.effective(HOLY) == 55,
		"NPCs can retain a separate Holy resistance source")
	player.damage(26.25)
	player.spend_mana(7.5)
	var current := manager.snapshot()
	var legacy := current.duplicate(true)
	legacy.version = 21
	legacy.erase("combat")
	legacy.stats = old_sources.duplicate(true)
	_reject_invalid_legacy_sources(legacy, sources)
	var combat := Hit.Rolls.new()
	combat.rng.seed = Hit.Rolls.LEGACY_SEED
	current.combat = combat.snapshot()
	var path := _folder.path_join(LEGACY)
	if not _record(Snapshot.write_new(path, legacy).is_empty(), "Write a version 21 checkpoint with player and NPC Holy sources"):
		return false
	var bytes := FileAccess.get_file_as_bytes(path)
	return _record(manager.load_snapshot(path).is_empty() and manager.snapshot() == current
		and FileAccess.get_file_as_bytes(path) == bytes and _game.yard.pools_for(HUMAN).stats.effective(HOLY) == 55,
		"Version 21 removes only player Holy and preserves the original file, NPC wards and fractional pools")


func _reject_invalid_legacy_sources(legacy: Dictionary, sources: Dictionary) -> void:
	var manager := _game.manager
	var before := manager.snapshot()
	var stats := manager.session.stats
	var pools := manager.session.pools
	var actor := _game.actor
	var world := _game.world
	var notices: Array[bool] = []
	var watch := func() -> void: notices.append(true)
	manager.map_changed.connect(watch)
	pools.changed.connect(watch)
	stats.changed.connect(watch)
	for kind: StringName in Stats.KINDS:
		var malformed := legacy.duplicate(true)
		malformed.stats[kind][sources[kind]][HOLY] = 20.5
		_reject(malformed, "Reject an invalid legacy Holy value in %s before stripping it" % kind)
		var current := before.duplicate(true)
		current.stats[kind] = legacy.stats[kind].duplicate(true)
		_reject(current, "Reject a Holy bundle in a current %s group" % kind)
	var bad := legacy.duplicate(true)
	bad.stats.permanent[&"holy_only"] = {HOLY: Stats.MAX_VALUE + 1}
	_reject(bad, "Reject an out-of-range Holy-only legacy bonus")
	bad = legacy.duplicate(true)
	bad.stats.permanent[&"holy_only"] = {String(HOLY): 3}
	_reject(bad, "Reject a plain String key for a legacy Holy-only stat")
	bad = legacy.duplicate(true)
	bad.stats.permanent[String(&"invalid_id")] = {HOLY: 3}
	_reject(bad, "Reject a plain String ID for a legacy Holy-only source")
	bad = legacy.duplicate(true)
	bad.stats.permanent[&"holy_only"][&"unknown"] = 3
	_reject(bad, "Reject an unknown stat accompanying a legacy Holy bonus")
	bad = legacy.duplicate(true)
	bad.stats.permanent = {}
	var oversized: Dictionary = bad.stats.permanent
	for index in Stats.MAX_SOURCES_PER_KIND + 1:
		oversized[StringName("source_%d" % index)] = {HOLY: 1}
	_reject(bad, "Reject an oversized legacy group even if every bundle only grants Holy")
	_record(manager.snapshot() == before and manager.session.stats == stats and _game.actor == actor
		and _game.world == world and notices.is_empty(), "Rejected legacy and current sources leave the live world and notifications intact")
	manager.map_changed.disconnect(watch)
	pools.changed.disconnect(watch)
	stats.changed.disconnect(watch)


func _read_checkpoint() -> void:
	var file := FileAccess.open(_folder.path_join("expected.bin"), FileAccess.READ)
	if not _record(file != null, "The read process can read the writer's expectation"):
		return
	var evidence: Variant = file.get_var(false)
	file.close()
	if not _record(evidence is Dictionary and evidence.writer != OS.get_process_id(),
			"The reader has a different process ID from the writer"):
		return
	var expected: Dictionary = evidence.checkpoint
	var manager := _game.manager
	var bag := _game.items.bag
	var previous_actor := _game.actor
	var previous_world := _game.world
	var previous_chest := _game.yard.chest
	var previous_stats := manager.session.stats
	if not _record(bag.used() == 0 and _game.yard.definition.map_id == YARD and YardFixture.open_yard_chest(_game),
			"The reader starts a fresh game with active access to a different chest"):
		return
	var path := _folder.path_join("checkpoint.doe")
	_record(previous_stats == previous_actor.stats and previous_stats.set_base(STR, 17)
		and previous_stats.effective(STR) == 17, "The fresh process has different live values before validating the checkpoint")
	var before := manager.snapshot()
	var notifications: Array[bool] = []
	var watch := func() -> void: notifications.append(true)
	manager.map_changed.connect(watch)
	bag.changed.connect(watch)
	previous_stats.changed.connect(watch)
	_record(manager.load_snapshot(path, true).is_empty() and manager.snapshot() == before
		and _game.actor == previous_actor and _game.world == previous_world
		and _game.items.container == previous_chest and notifications.is_empty(),
		"Validation alone preserves the live session and emits no changes")
	_record(manager.load_snapshot(_folder.path_join(LEGACY), true).is_empty() and manager.snapshot() == before
		and notifications.is_empty(), "A fresh process can validate a legacy Holy save without touching the live session")
	_record(manager.session.stats == previous_stats and previous_actor.stats == previous_stats
		and previous_stats.effective(STR) == 17, "Check-only validation leaves the live statistics object and value intact")
	manager.map_changed.disconnect(watch)
	bag.changed.disconnect(watch)
	previous_stats.changed.disconnect(watch)

	var initial_limit: int = Items.items[COINS].stack_limit
	Items.items[COINS].stack_limit = 50
	var success := _restore_once(path, expected)
	Items.items[COINS].stack_limit = initial_limit
	if not success:
		return
	_record(manager.session.stats != previous_stats and previous_stats.effective(STR) == 17
		and previous_actor.stats == null, "A fresh-process restore binds the saved sources to the new actor only")
	_record(_game.items.bag == bag and bag.used() == 4 and bag.quantity_at(0) == 100
		and bag.has_item(YardFixture.CHEST_KEY) and bag.has_item(YardFixture.HOUSE_KEY)
		and bag.quantity_at(EXTRA_SLOT) == 17 and not _game.items.container
		and not _game.hud.items.container.visible and not _game.walk.is_moving()
		and _game.walk.position == Vector2(FORK_TILE) and not _game.route.visible,
		"Restore keeps exact sparse slots and old quantities after a lower stack limit, with no old interaction or route")
	var roadside := _game.yard.targets_by_id[ROAD_BOX] as Chest
	_record(roadside.contents.used() == 0 and not roadside.is_open,
		"The saved Toll Fork chest stays empty and its transient lid state resets")
	var stale := _game.world.pick(Vector2i(0, 3))
	var stale_actor := _game.actor
	var changed_stats := manager.session.stats
	_record(changed_stats.remove_modifier(Stats.EQUIPMENT, RING) and changed_stats.effective(STR) == 51,
		"The live player can remove the qualifying item between restores")
	bag.add(COINS, 1)
	roadside.contents.add(COINS, 5)
	if not _record(_open(roadside), "The live game can change its bag and reopen the saved chest between restores"):
		return
	_game.actor.move_to(Vector2i(0, 3))
	if not _record(_game.walk.is_moving() and _restore_once(path, expected), "Rereading the same file yields the same exact checkpoint"):
		return
	_record(stale_actor.stats == null and manager.session.stats != changed_stats and changed_stats.effective(STR) == 51,
		"Restoring twice replaces the mutated sources and detaches the retired actor")
	_game._select(stale, Vector2.ZERO, false)
	_record(stale.location.key() == _game.world.surface.at(stale.tile).key() and not _game.walk.is_moving()
		and stale_actor != _game.actor and not _game.items.container and not _game.hud.items.container.visible,
		"A pick from the prior load is rejected even when its logical location matches")
	_game._select(_game.world.pick(stale.tile), Vector2.ZERO, false)
	_record(_game.walk.is_moving(), "A ground pick from the newly restored map still works")
	if not _record(manager.replace_map(YARD).is_empty(), "Return to the yard that was unloaded when saving"):
		return
	var stone := _game.yard.targets_by_id[STONE] as Door
	_record(_game.yard.chest.contents.used() == 0 and _game.yard.chest.locked and stone.locked
		and not _game.yard.targets_by_id.has(EDGE) and _game.world.grid.connected(Vector2i(-3, 4), Vector2i(-2, 4)),
		"The unloaded yard restores the empty locked chest, locked stone door and permanently removed edge door")
	var human := _game.yard.pools_for(HUMAN)
	_record(human != null and human.health == 90.0 and human.stats.effective(HOLY) == 55
		and human.stats.snapshot().temporary == {&"ward": {HOLY: 5}}
		and _game.yard.pools_for(STONE).health == 90.0 and manager.session.pools.health == 73.75
		and manager.session.pools.mana == 42.5 and _saved_strength(manager.session.stats),
		"After resave and two fresh-process restores, exact wounds, NPC Holy and retained player sources survive")
	var saved_yard := manager.snapshot()
	stone.locked = false
	if _record(YardFixture.open_yard_chest(_game), "Have open chest access before testing failed restores"):
		_check_rejections(path, saved_yard)


func _restore_once(path: String, expected: Dictionary) -> bool:
	var manager := _game.manager
	var bag := _game.items.bag
	var events: Array[String] = []
	var coherent: Array[bool] = []
	var see_map := func() -> void:
		events.append("map")
		coherent.append(bag.snapshot() == expected.bag and _game.actor.location.key() == expected.location
			and _game.actor.stats == manager.session.stats and _saved_strength(_game.actor.stats))
	var see_bag := func() -> void:
		events.append("bag")
		coherent.append(manager.snapshot().is_empty() and not manager.restore(expected).is_empty()
			and _game.ground == _game.yard.ground and _game.walk == _game.actor.walk
			and bag.snapshot() == expected.bag and _game.actor.location.key() == expected.location
			and _game.actor.stats == manager.session.stats and _saved_strength(_game.actor.stats))
	manager.map_changed.connect(see_map)
	bag.changed.connect(see_bag)
	var error := manager.load_snapshot(path)
	manager.map_changed.disconnect(see_map)
	bag.changed.disconnect(see_bag)
	_record(events == ["map", "bag"] and coherent == [true, true],
		"Publish the complete map and bag once in order, and reject nested snapshot operations")
	return _record(error.is_empty() and _game.manager.snapshot() == expected
			and manager.get_child_count() == 1 and _game.world._actors.size() == 1,
			"Load all four location fields, all saved values, one map and one player exactly")


func _check_rejections(path: String, good: Dictionary) -> void:
	var manager := _game.manager
	var actor := _game.actor
	var world := _game.world
	var session := _game.items
	var bag := session.bag
	var chest := session.container
	var stats := manager.session.stats
	var before := manager.snapshot()
	var notifications: Array[bool] = []
	var watch := func() -> void: notifications.append(true)
	manager.map_changed.connect(watch)
	bag.changed.connect(watch)
	stats.changed.connect(watch)
	var world_records := manager.changes.snapshot()
	manager.changes.remove([YARD, &""], &"absent")
	manager.changes.remove([YARD], EDGE)
	manager.changes.remove([String(YARD), &""], EDGE)
	manager.changes.remove([YARD, &"wrong_instance"], EDGE)
	manager.changes.remove([YARD, &""], &"crossroads")
	_record(manager.changes.snapshot() == world_records, "An invalid removal by ID cannot poison the save journal")

	var bad := good.duplicate(true)
	bad.version += 1
	_reject(bad, "Reject an unsupported checkpoint version")
	bad = good.duplicate(true)
	bad.erase("bag")
	_reject(bad, "Reject a missing inventory")
	bad = good.duplicate(true)
	bad.erase("stats")
	_reject(bad, "Reject a current save missing its required statistics field")
	bad = good.duplicate(true)
	bad.stats.base[STR] = 99
	bad.stats.equipment[RING][STR] = "not a stat value"
	_reject(bad, "Reject a current save with a malformed modifier and a different base")
	_record(not manager.restore(bad, true).is_empty() and manager.session.stats == stats
		and actor.stats == stats and _saved_strength(stats), "Malformed stats fail preflight and preserve the live statistics")
	var gear := [&"iron_sword", 1, Samples.KNOWN]
	bad = good.duplicate(true)
	bad.stats[&"gear"] = [gear]
	_record(manager.restore(bad, true).is_empty() and manager.snapshot() == before,
		"Preflight accepts an independently owned fixed sword without activating anything")
	bad.bag[0] = gear
	_reject(bad, "Reject the same sword owned by fixed gear and the bag")
	bad = good.duplicate(true)
	bad.stats[&"gear"] = [gear]
	bad.stash[0] = gear
	_reject(bad, "Reject the same sword owned by fixed gear and the stash")
	bad = good.duplicate(true)
	bad.stats[&"gear"] = [gear]
	bad.stats.equipment[Samples.KNOWN.instance_id] = {STR: 7}
	_reject(bad, "Reject a checkpoint with the same source ID in a fixed copy and a gear modifier")
	bad = good.duplicate(true)
	bad.stats[&"gear"] = [gear]
	bad.changes[[FORK, &""]][ROAD_BOX].slots[0] = gear
	_reject(bad, "Reject the same sword owned by fixed gear and an unloaded container")

	bad = good.duplicate(true)
	bad.bag[0] = [&"unknown_item", 1]
	_reject(bad, "Reject an unknown item")
	bad.bag[0] = [COINS, -1]
	_reject(bad, "Reject a negative quantity")
	for index in 3:
		bad = good.duplicate(true)
		bad.location[index] = &" " if index == 1 else &"unknown_id"
		_reject(bad, "Reject an invalid map, instance or surface ID at index %d" % index)
	for tile in [Vector2i(-200, 0), Vector2i(0, -6), Vector2i(1, -3), Vector2i(3, -1)]:
		bad = good.duplicate(true)
		bad.location[3] = tile
		_reject(bad, "Reject a blocked or absent standing tile at %s" % tile)
	bad = good.duplicate(true)
	bad.changes[[FORK, &""]][ROAD_BOX].slots[0] = [COINS, "not a count"]
	_reject(bad, "Reject invalid slots in an unloaded map")
	bad = good.duplicate(true)
	bad.changes[[FORK, &""]][&"removed_from_catalog"] = bad.changes[[FORK, &""]][ROAD_BOX]
	_reject(bad, "Reject an unknown placement in an unloaded map")
	bad = good.duplicate(true)
	bad.changes[[YARD, &""]][STONE].is_open = true
	_reject(bad, "Reject a door marked open and locked")

	var bytes := FileAccess.get_file_as_bytes(path)
	var damaged := bytes.duplicate()
	damaged[damaged.size() - 1] = damaged[damaged.size() - 1] ^ 1
	var corrupt_path := _folder.path_join("damaged.doe")
	var truncated_path := _folder.path_join("truncated.doe")
	_record(_write_bytes(corrupt_path, damaged) and not manager.load_snapshot(corrupt_path).is_empty(),
		"Reject a checkpoint with damaged contents")
	_record(_write_bytes(truncated_path, bytes.slice(0, bytes.size() - 1))
		and not manager.load_snapshot(truncated_path).is_empty(),
		"Reject a truncated checkpoint")
	_record(not manager.load_snapshot(_folder.path_join("missing.doe")).is_empty(),
		"Report a missing checkpoint safely")
	_record(FileAccess.get_file_as_bytes(path) == bytes and manager.snapshot() == before
		and _game.actor == actor and _game.world == world and _game.items == session
		and session.bag == bag and session.container == chest and _game.hud.items.container.visible
		and manager.session.stats == stats and actor.stats == stats and _saved_strength(stats)
		and notifications.is_empty(),
		"Rejected data and files leave the original checkpoint, live world, bag and open access untouched")
	manager.map_changed.disconnect(watch)
	bag.changed.disconnect(watch)
	stats.changed.disconnect(watch)


func _saved_strength(stats: Stats) -> bool:
	return stats and stats.base(STR) == 40 and stats.effective(STR) == 61 \
		and stats.qualifying(STR) == 54 and stats.qualifying(STR, RING) == 44


func _reject(data: Dictionary, label: String) -> void:
	_record(not _game.manager.restore(data).is_empty(), label)


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	var stored := file.store_buffer(bytes)
	file.close()
	return stored


func _open(chest: Chest) -> bool:
	if not chest or not _game.actor.interact(chest, &"Open"):
		return false
	for tick in 240:
		_game.manager.advance(1.0 / 60.0)
		if _game.items.container == chest:
			return true
	return false


func _record(passed: bool, label: String) -> bool:
	if passed:
		_passing += 1
		print("PASS ", label)
	else:
		_failing += 1
		printerr("FAIL ", label)
	return passed
