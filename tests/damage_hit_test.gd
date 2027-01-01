extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- damage_hit.

const Hit := preload("res://game/combat/damage_hit.gd")
const Manager := preload("res://game/world/world_manager.gd")
const Pools := preload("res://game/characters/resource_pools.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Yard := preload("res://tests/fixtures/test_yard_layout.tres")
const SuiteResult := preload("res://tests/suite_result.gd")

const YARD := &"test_yard"
const FORK := &"toll_fork"
const NPC := &"test_keeper"
const DOOR := &"house_door"
const STONE_DOOR := &"stone_door"
const SCENERY := &"road_rock"
const FIRE := &"fire_resistance"
const BEFORE := "before.save"
const AFTER := "after.save"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_install_fixture()
	var manager := Manager.new()
	root.add_child(manager)
	if args.size() == 3 and args[0] == "read":
		_check(OS.get_process_id() != args[2].to_int(), "Checkpoint reader runs in a fresh Godot process")
		_check_disk_resume(manager, args[1])
	else:
		_check_signed_resistance()
		_check_damage_types()
		if _ok(manager.start(), "Mount the isolated yard with a character, doors and scenery"):
			var fresh := manager.snapshot()
			_check_grouped_hit(manager)
			if _ok(manager.restore(fresh), "Reset before validating owners and invalid amounts"):
				_check_rejections(manager)
			if _ok(manager.restore(fresh), "Reset before checking exact depletion"):
				_check_depletion(manager)
			if _ok(manager.restore(fresh), "Reset before writing the checkpoint pair"):
				_check_checkpoints(manager)
	manager.free()
	await process_frame
	await process_frame
	print("Damage hit tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _install_fixture() -> void:
	# The runner gives each suite its own process and resource cache.
	YardCatalog.install()
	var layout := Yard as Manager.MapInstance.Definition
	var keeper := _keeper()
	keeper.max_health = 200
	keeper.armor = 10
	keeper.fire_resistance = 25
	layout.npcs[NPC] = keeper
	for placement in layout.placements:
		match placement.id:
			DOOR:
				placement.max_health = 100
				placement.armor = 10
				placement.resistances[FIRE] = 25
			STONE_DOOR:
				placement.max_health = 57
				placement.resistances[FIRE] = 43


func _keeper() -> Stats.Definition:
	var keeper := Stats.Definition.new()
	keeper.id = NPC
	keeper.name = "Keeper"
	keeper.description = "A character for the damage tests."
	return keeper


func _check_signed_resistance() -> void:
	var fire := Hit.new().add(Hit.Type.FIRE, 100)
	var definition := _keeper()
	definition.fire_resistance = -25
	var stats := Stats.create(definition)
	_check(_preview_equals(fire, stats, 125), "100 Fire against -25% calculates 125 before the HP limit")
	_check(stats.set_modifier(Stats.PERMANENT, &"ward", {FIRE: 125})
		and _preview_equals(fire, stats, 25), "The ordinary +100% total caps at 75%")
	_check(stats.set_modifier(Stats.TEMPORARY, &"curse", {FIRE: -40})
		and _preview_equals(fire, stats, 40), "Reduce the uncapped +100% total by 40 before applying the cap")

	var warded := _keeper()
	warded.damage_immunities.append(FIRE)
	warded.fire_resistance = 100
	stats = Stats.create(warded)
	_check(_preview_equals(fire, stats, 10), "Explicit Fire immunity grants 90% resistance")
	_check(stats.set_modifier(Stats.TEMPORARY, &"ward", {FIRE: 50})
		and stats.set_modifier(Stats.TEMPORARY, &"curse", {FIRE: -20})
		and _preview_equals(fire, stats, 30), "Explicit immunity counts the reduction and ignores ordinary bonuses")
	var cold := Hit.new().add(Hit.Type.COLD, 100)
	_check(_preview_equals(cold, stats, 100), "Fire immunity leaves Cold damage unchanged")


func _preview_equals(hit: Hit, stats: Stats, amount: float) -> bool:
	var result := hit.calculate(true, stats)
	return result != null and result.total == amount and result.removed == 0.0 and not result.depleted


func _check_damage_types() -> void:
	var definition := _keeper()
	definition.armor = 2
	definition.fire_resistance = 10
	definition.cold_resistance = 20
	definition.lightning_resistance = 30
	definition.poison_resistance = 40
	definition.corruption_resistance = 50
	definition.holy_resistance = 60
	var hit := Hit.new()
	for type: Hit.Type in Hit.Type.values():
		hit.add(type, 10.0)
	var expected := {
		Hit.Type.PHYSICAL: 8.0, Hit.Type.FIRE: 9.0, Hit.Type.COLD: 8.0,
		Hit.Type.LIGHTNING: 7.0, Hit.Type.POISON: 6.0, Hit.Type.CORRUPTION: 5.0,
		Hit.Type.HOLY: 4.0, Hit.Type.TRUE: 10.0,
	}
	var result := hit.calculate(true, Stats.create(definition))
	_check(result != null and result.amounts == expected and result.total == 57.0,
		"Each damage type uses its own defense and preserves its contribution")
	var fractional := Hit.new().add(Hit.Type.FIRE, 0.25).add(Hit.Type.TRUE, 0.125)
	fractional.incoming_percent = 50.0
	result = fractional.calculate(true, Stats.create(definition))
	_check(result != null and is_equal_approx(result.amounts[Hit.Type.FIRE], 0.3375)
		and result.amounts[Hit.Type.TRUE] == 0.125 and is_equal_approx(result.total, 0.4625),
		"Fractional contributions survive resistance and the incoming modifier")


func _check_grouped_hit(manager: Manager) -> void:
	var player := manager.session.pools
	var keeper := manager.active_map.pools_for(NPC)
	var door := manager.active_map.pools_for(DOOR)
	if not _check(player != null and keeper != null and door != null, "Find the three independent damage owners"):
		return
	var before := manager.snapshot()
	var changed: Array[float] = []
	var nested: Array[Hit.Result] = []
	var observe := func() -> void:
		changed.append(keeper.health)
		nested.append(manager.resolve_hit(player, door, Hit.new().add(Hit.Type.TRUE, 1.0)))
	keeper.changed.connect(observe)
	var hit := _mixed_hit()
	_check(_preview_equals(hit, keeper.stats, 45.0) and manager.snapshot() == before and changed.is_empty(),
		"Preview evaluates mitigation without an HP change, save change or signal")
	var result := manager.resolve_hit(player, keeper, hit)
	keeper.changed.disconnect(observe)
	_check(_matches(result, 45, 45) and result.amounts[Hit.Type.PHYSICAL] == 30.0
		and result.amounts[Hit.Type.FIRE] == 15.0 and not result.depleted,
		"40 Physical plus 20 Fire removes 45 against 10 armor and 25% Fire resistance")
	_check(changed == [205.0] and nested == [null] and door.health == 100.0,
		"Mixed hit emits one committed change and rejects a synchronous nested hit")
	_check(result != null and result.source_id == player.owner_id and result.target_id == NPC
		and result.map_id == YARD and result.instance_id == manager.active_map.surface.instance_id,
		"Committed result identifies the source, target and location")
	_check(_matches(manager.resolve_hit(player, door, hit), 45, 45) and door.health == 55.0,
		"The same mixed hit uses the door's independently authored defenses")

	changed.clear()
	var observe_door := func() -> void: changed.append(door.health)
	door.changed.connect(observe_door)
	_check(_matches(manager.resolve_hit(player, door, Hit.new().add(Hit.Type.PHYSICAL, 8)), 0, 0)
		and changed.is_empty() and door.health == 55.0, "Armor stops a single 8 Physical hit without an HP change")
	var bundled := Hit.new().add(Hit.Type.PHYSICAL, 8).add(Hit.Type.PHYSICAL, 8)
	_check(_matches(manager.resolve_hit(player, door, bundled), 6, 6) and changed == [49.0],
		"Two 8 Physical contributions share one application of 10 armor")
	door.changed.disconnect(observe_door)

	_check(_matches(manager.resolve_hit(player, door, Hit.new().add(Hit.Type.TRUE, 44)), 44, 44)
		and door.health == 5.0, "Set up 5 HP by committing an independent hit")
	var events: Array[String] = []
	var on_changed := func() -> void: events.append("HP %d" % door.health)
	var on_depleted := func() -> void: events.append("depleted")
	door.changed.connect(on_changed)
	door.depleted.connect(on_depleted)
	hit = Hit.new().add(Hit.Type.PHYSICAL, 30).add(Hit.Type.TRUE, 40)
	hit.incoming_percent = 50.0
	result = manager.resolve_hit(player, door, hit)
	var repeated := manager.resolve_hit(player, door, hit)
	door.changed.disconnect(on_changed)
	door.depleted.disconnect(on_depleted)
	_check(_matches(result, 70, 5) and result.amounts[Hit.Type.PHYSICAL] == 30.0
		and result.amounts[Hit.Type.TRUE] == 40.0 and result.depleted,
		"50% incoming damage raises post-armor Physical to 30 and leaves 40 True fixed")
	_check(door.health == 0.0 and events == ["HP 0", "depleted"] and manager.active_map.targets_by_id.has(DOOR)
		and repeated == null,
		"Overkill removes only 5 HP, reports depletion once and leaves the placement in the world")


func _check_rejections(manager: Manager) -> void:
	var player := manager.session.pools
	var keeper := manager.active_map.pools_for(NPC)
	var door := manager.active_map.pools_for(DOOR)
	var before := manager.snapshot()
	var changes: Array[float] = []
	var observe := func() -> void: changes.append(player.health)
	player.changed.connect(observe)
	var holy := Hit.new().add(Hit.Type.TRUE, 1).add(Hit.Type.HOLY, 8)
	_check(manager.resolve_hit(keeper, player, holy) == null,
		"NPC Holy rejects the entire mixed hit and applies none of its True damage")
	_check(manager.active_map.placements.has(SCENERY) and manager.active_map.pools_for(SCENERY) == null
		and manager.resolve_hit(player, manager.active_map.pools_for(SCENERY), holy) == null,
		"Scenery without an HP pool cannot take a hit")
	var detached := Pools.character(Stats.create())
	_check(manager.resolve_hit(detached, keeper, holy) == null
		and manager.resolve_hit(keeper, detached, Hit.new().add(Hit.Type.TRUE, 1)) == null,
		"Standalone pools cannot act as an active player or target")
	paused = true
	var paused_result := manager.resolve_hit(keeper, player, Hit.new().add(Hit.Type.TRUE, 1))
	paused = false
	_check(paused_result == null, "Pause prevents a supplied hit from committing")
	for value: float in [-0.25, NAN, INF]:
		var invalid := Hit.new().add(Hit.Type.TRUE, 1).add(Hit.Type.FIRE, value)
		_check(manager.resolve_hit(keeper, player, invalid) == null, "Reject an invalid part of %s" % value)
	var invalid_incoming := Hit.new().add(Hit.Type.FIRE, 1)
	invalid_incoming.incoming_percent = NAN
	_check(manager.resolve_hit(keeper, player, invalid_incoming) == null
		and manager.resolve_hit(keeper, player, Hit.new()) == null, "Reject an invalid incoming modifier and an empty hit")
	var overflow := Hit.new().add(Hit.Type.FIRE, 1.0e308).add(Hit.Type.TRUE, 1.0e308)
	var grouped_overflow := Hit.new().add(Hit.Type.FIRE, 1.0e308).add(Hit.Type.FIRE, 1.0e308)
	_check(manager.resolve_hit(keeper, player, overflow) == null and manager.resolve_hit(keeper, player, grouped_overflow) == null,
		"Reject overflow in a grouped type or in the total")
	_check(manager.snapshot() == before and changes.is_empty(),
		"Rejected commands leave HP and the journal unchanged and emit no change signal")
	player.changed.disconnect(observe)
	_check(_matches(manager.resolve_hit(player, keeper, holy), 9, 9), "The active player can deal Holy damage")
	var target = manager.active_map.targets_by_id.get(DOOR)
	if _check(target != null, "The opted-in door has a live interaction target"):
		manager.world.remove_target(target)
		before = manager.snapshot()
		_check(manager.active_map.pools_for(DOOR) == null
			and manager.resolve_hit(player, door, holy) == null and manager.snapshot() == before,
			"A retained reference cannot commit damage after its door is removed")


func _check_depletion(manager: Manager) -> void:
	var player := manager.session.pools
	var keeper := manager.active_map.pools_for(NPC)
	var stone := manager.active_map.pools_for(STONE_DOOR)
	var fire := Hit.new().add(Hit.Type.FIRE, 100)
	_expect_depleted(manager, player, stone, fire, 57.0, "43% Fire resistance on a 57 HP door")

	_check(player.stats.set_base(&"vitality", 13) and player.heal(100.0) == 15.0 and player.health == 115.0,
		"Set up the player with 115 HP and 0% Fire resistance")
	fire.incoming_percent = 15.0
	_expect_depleted(manager, keeper, player, fire, 115.0, "15% incoming damage on a 115 HP player")
	var at_zero := manager.snapshot()
	_check(manager.restore(at_zero).is_empty() and manager.snapshot() == at_zero
		and manager.session.pools.health == 0.0 and manager.active_map.pools_for(STONE_DOOR).health == 0.0,
		"Restoring exact depletion preserves zero HP on the player and the door")
	player = manager.session.pools
	keeper = manager.active_map.pools_for(NPC)
	player.heal(1.0)
	var almost := Hit.new().add(Hit.Type.TRUE, 1.0 - 1.0e-12)
	var result := manager.resolve_hit(keeper, player, almost)
	_check(result != null and not result.depleted and player.health > 0.0 and player.health < 1.0e-11,
		"Genuinely positive fractional HP survives a nearly lethal hit")


func _expect_depleted(manager: Manager, source: Pools, target: Pools, hit: Hit, expected: float, detail: String) -> void:
	var events: Array[String] = []
	var on_changed := func() -> void: events.append("changed")
	var on_depleted := func() -> void: events.append("depleted")
	target.changed.connect(on_changed)
	target.depleted.connect(on_depleted)
	var result := manager.resolve_hit(source, target, hit)
	target.changed.disconnect(on_changed)
	target.depleted.disconnect(on_depleted)
	_check(_matches(result, expected, expected) and result.depleted and target.health == 0.0
		and events == ["changed", "depleted"], "Exactly lethal hit reports depletion once for " + detail)


func _check_checkpoints(manager: Manager) -> void:
	var folder := ProjectSettings.globalize_path("user://damage-hit-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if not _check(DirAccess.make_dir_absolute(folder) == OK, "Create an isolated checkpoint directory"):
		return
	var before := manager.snapshot()
	var legacy := before.duplicate(true)
	legacy.version = 20
	legacy.erase("pools")
	legacy.erase("combat")
	var combat := Hit.Rolls.new()
	combat.rng.seed = Hit.Rolls.LEGACY_SEED
	before.combat = combat.snapshot()
	_check(manager.restore(legacy).is_empty() and manager.snapshot() == before,
		"Legacy v20 starts with authored HP and migrates to the current snapshot format")
	var wrote := _ok(manager.write_snapshot(folder.path_join(BEFORE)), "Save a current snapshot before the hits")
	wrote = _wound_owners(manager) and wrote
	wrote = _ok(manager.write_snapshot(folder.path_join(AFTER)), "Save a current snapshot after the hits") and wrote
	var stale := manager.active_map.pools_for(DOOR)
	if _ok(manager.replace_map(FORK), "Unload the wounded character and door by traveling away"):
		var player := manager.session.pools
		var away := manager.snapshot()
		_check(player.health == 88.75 and manager.resolve_hit(player, stale, _mixed_hit()) == null
			and manager.snapshot() == away, "Travel preserves player injuries and refuses a hit against the unloaded door")
		if _ok(manager.replace_map(YARD), "Travel back to the wounded owners"):
			var live := manager.active_map.pools_for(DOOR)
			_check(live != stale and _wounded(manager) and manager.resolve_hit(player, stale, _mixed_hit()) == null,
				"Returning rebuilds each wounded map owner and refuses the stale reference")
	if wrote:
		_check_disk_resume(manager, folder)
		_check_fresh_reader(folder)
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _check_disk_resume(manager: Manager, folder: String) -> void:
	var path := folder.path_join(AFTER)
	var after := {}
	if not _ok(Snapshot.read(path, after), "Read the saved wounded checkpoint"):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	for attempt in range(1, 3):
		if _ok(manager.load_snapshot(path), "Restore the after-hit checkpoint (%d/2)" % attempt):
			_check(after.version == Snapshot.VERSION and manager.snapshot() == after and _wounded(manager)
				and FileAccess.get_file_as_bytes(path) == bytes,
				"Restore %d preserves three exact wounds and does not change the checkpoint" % attempt)
	if _ok(manager.load_snapshot(folder.path_join(BEFORE)), "Restore the checkpoint written before the hits"):
		_check(manager.session.pools.health == 100.0 and manager.active_map.pools_for(NPC).health == 250.0
			and manager.active_map.pools_for(DOOR).health == 100.0, "The before-hit checkpoint restores full health")
		if _wound_owners(manager):
			_check(manager.snapshot() == after, "Explicitly issuing the same inputs reproduces the saved outcome")


func _check_fresh_reader(folder: String) -> void:
	var log_path := folder.path_join("reader.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path,
		"--fixed-fps", "60", "--quit-after", "10000", "--script", get_script().resource_path,
		"--", "read", folder, str(OS.get_process_id())])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Launch a fresh checkpoint reader"):
		return
	var limit := Time.get_ticks_msec() + 30000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < limit:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var result := SuiteResult.new(log, code)
	if not _check(not timed_out and result.error.is_empty(), "Fresh process passes %d checkpoint checks" % result.passed):
		print("Reader diagnostic %s\n%s" % [result.error, log])


func _wound_owners(manager: Manager) -> bool:
	var player := manager.session.pools
	var keeper := manager.active_map.pools_for(NPC)
	var door := manager.active_map.pools_for(DOOR)
	var mixed := _mixed_hit()
	var keeper_hit := manager.resolve_hit(player, keeper, mixed)
	var door_hit := manager.resolve_hit(player, door, mixed)
	var player_hit := manager.resolve_hit(keeper, player, Hit.new().add(Hit.Type.TRUE, 11.25))
	return _check(_matches(keeper_hit, 45, 45) and _matches(door_hit, 45, 45)
		and _matches(player_hit, 11.25, 11.25) and _wounded(manager), "Commit exactly one injury to each owner")


func _wounded(manager: Manager) -> bool:
	var keeper := manager.active_map.pools_for(NPC)
	var door := manager.active_map.pools_for(DOOR)
	return manager.session.pools.health == 88.75 and keeper != null and keeper.health == 205.0 \
		and door != null and door.health == 55.0


func _mixed_hit() -> Hit:
	return Hit.new().add(Hit.Type.PHYSICAL, 40).add(Hit.Type.FIRE, 20)


func _matches(result: Hit.Result, total: float, removed: float) -> bool:
	return result != null and result.total == total and result.removed == removed


func _ok(error: String, label: String) -> bool:
	return _check(error.is_empty(), label if error.is_empty() else label + " — " + error)


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
	return condition

