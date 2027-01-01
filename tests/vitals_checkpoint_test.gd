extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- vitals_checkpoint.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Stats := preload("res://game/characters/character_stats.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const UPPER_LAYOUT := preload("res://game/world/church_upper.tres")
const LOWER_LAYOUT := preload("res://game/world/church_lower.tres")
const STEP := 1.0 / 60.0
const ASHWICK := &"ashwick"
const UPPER := &"church_upper"
const LOWER := &"church_lower"
const CHEST := &"stores_chest"
const DOOR := &"archive_door"
const SCENERY := &"archive_sill"
const NPC := &"resource_test_keeper"
const WOUNDED := {"health": 0.25, "mana": 27.25}

var _game: Game
var _folder: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var read_only := args.size() == 3 and args[0] == "read"
	_configure_fixtures()
	if read_only:
		_folder = args[1]
		_check(OS.get_process_id() != args[2].to_int(), "The restart uses a fresh Godot process")
		await _mount()
		_check_restart()
		await _unmount()
	else:
		_folder = ProjectSettings.globalize_path("user://vitals-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
		if _check(DirAccess.make_dir_absolute(_folder) == OK, "Use an isolated settings and checkpoint folder"):
			await _mount()
			if _check(_game.phase == Game.Phase.PLAYING and _game.yard.definition.map_id == ASHWICK
					and _game.saves.current_path.is_empty(), "Start a fresh Ashwick scene"):
				await _check_hud()
				await _check_journey()
			await _unmount()
			_clean(_folder)
	print("Vitals checkpoint tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _configure_fixtures() -> void:
	# Each suite runs in its own process. Reuse the actual church route with
	# test-local authored owners on its existing placements.
	var keeper := Stats.PLAYER.duplicate() as Stats.Definition
	keeper.id = &"test_keeper"
	keeper.player = false
	keeper.starting_health = 19.75
	keeper.starting_mana = 11.5
	var upper := UPPER_LAYOUT as Game.MapInstance.Definition
	var lower := LOWER_LAYOUT as Game.MapInstance.Definition
	upper.npcs[NPC] = keeper
	for placement in upper.placements:
		if placement.id == CHEST:
			placement.max_health = 12
		elif placement.id == DOOR:
			placement.max_health = 8
	for placement in lower.placements:
		if placement.id == CHEST:
			placement.max_health = 16


func _mount() -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	_game.saves.directory = _folder.path_join("checkpoints")
	_game.autosave_interval = 0.0
	root.add_child(_game)
	current_scene = _game
	_game.set_physics_process(false)
	await process_frame


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	_game = null
	await process_frame
	await process_frame
	paused = false
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE + ["res://game/audio/cellar/vault.ogg"]),
		"Scene teardown drains the headless ambient playback before exit")


func _check_hud() -> void:
	var player := _game.manager.session.pools
	var hud := _game.hud
	_check(_game.actor.pools == player and _labels("100 / 100", "50 / 50"), "HUD and actor bind the fresh session's pools")
	player.damage(99.8)
	player.spend_mana(40.00390625)
	_check(is_equal_approx(player.health, 0.2) and player.mana == 9.99609375
		and _labels("1 / 100", "9.99 / 50") and not player.can_spend_mana(10.0),
		"0.2 HP reads as one and the displayed mana does not round up to an unaffordable cost")
	player.spend_mana(9.9921875)
	_check(player.mana == 0.00390625 and _labels("1 / 100", "<0.01 / 50"),
		"A positive sub-hundredth mana balance has a distinct label")
	_check(player.damage(0.5) > 0.0 and player.health == 0.0 and _labels("0 / 100", "<0.01 / 50")
		and _game.actor.pools == player and _game.phase == Game.Phase.PLAYING,
		"Actual depletion shows zero and leaves final death outside this step")
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(320, 568)
	await _settle_layout()
	var backpack := hud.items.backpack.get_global_rect().get_center()
	_check(hud.vitals.visible and root.get_visible_rect().encloses(hud.vitals.get_global_rect()),
		"Portrait meters are initially visible inside the viewport")
	Inputs.click(root, backpack)
	await _settle_layout()
	_check(hud.items.bag.is_visible_in_tree() and not hud.vitals.visible,
		"A routed click opens overlapping inventory and hides portrait meters")
	Inputs.click(root, backpack)
	await _settle_layout()
	_check(not hud.items.bag.is_visible_in_tree() and hud.vitals.visible and _labels("0 / 100", "<0.01 / 50"),
		"Closing inventory reveals the same values")
	var hint := hud.action_hint
	var meter := hud.vitals.get_global_rect()
	hint.position = meter.position + Vector2(1.0, 1.0)
	hud.avoid_vitals(hint)
	_check(not hint.get_global_rect().intersects(meter) and hint.position.y >= 0.0,
		"An overlapping hint fits above the meters")
	root.size = Vector2i(1280, 720)
	await _settle_layout()


func _check_journey() -> void:
	var manager := _game.manager
	var state := manager.snapshot()
	state.location[3] = Vector2i(2, -13)
	state.pools.player = WOUNDED.duplicate()
	if not _check(manager.restore(state).is_empty() and _labels("1 / 100", "27.25 / 50"),
			"Restore the wounded player at the church hatch before issuing travel"):
		return
	var player := manager.session.pools
	var departure := _game.actor
	if not await _travel(&"church_steps", &"Enter", UPPER):
		return
	_check(_game.actor != departure and _game.actor.pools == player and manager.session.pools == player
		and player.snapshot() == WOUNDED and _labels("1 / 100", "27.25 / 50"),
		"An expedition changes actor and floor while retaining the wounded session pools and HUD")
	var run := manager.changes.run_id
	var scope := [UPPER, run]
	var npc := _game.yard.pools_for(NPC)
	var chest := _game.yard.pools_for(CHEST)
	var door := _game.yard.pools_for(DOOR)
	if not _check(npc != null and chest != null and door != null and _game.yard.placements.has(SCENERY)
			and _game.yard.pools_for(SCENERY) == null and _game.yard.pools_for(&"unknown") == null
			and manager.changes.pool_snapshot().is_empty(), "Only authored NPC and object owners have pools; reads need no save records"):
		return
	_check(npc.health == 19.75 and npc.mana == 11.5 and chest.health == 12.0 and door.health == 8.0,
		"NPC and both destructible placements start at their authored amounts")
	var chest_target := _game.yard.targets_by_id[CHEST]
	_check(npc.damage(1.25) == 1.25 and npc.spend_mana(2.0) == 2.0 and npc.health == 18.5 and npc.mana == 9.5
		and chest.damage(0.75) == 0.75 and chest.health == 11.25 and door.damage(8.5) == 8.0 and door.health == 0.0
		and _game.yard.targets_by_id.has(DOOR) and player.snapshot() == WOUNDED and not chest_target.is_open,
		"NPC, player, chest and door change independently; depletion does not destroy a placement")
	npc.stats.set_modifier(Stats.TEMPORARY, &"npc_mana_bonus", {&"max_mana": 2})
	var with_door := manager.snapshot()
	_game.world.remove_target(_game.yard.targets_by_id[DOOR])
	var removed := manager.snapshot()
	door.heal(3.0)
	_check(not _game.yard.targets_by_id.has(DOOR) and _game.yard.pools_for(DOOR) == null
		and with_door.pools.world[scope].has(DOOR) and not removed.pools.world[scope].has(DOOR)
		and manager.snapshot() == removed, "Removing a placement clears its pool record and disconnects its retained owner")
	_check_rejections(removed, scope, with_door.pools.world[scope][DOOR])
	if not await _travel(&"stairs_down", &"Descend", LOWER):
		return
	var lower := manager.snapshot()
	chest.heal(5.0)
	npc.damage(0.25)
	_check(manager.snapshot() == lower and _game.yard.pools_for(CHEST).health == 16.0
		and not _game.yard.pools_for(NPC), "Unloaded owners cannot publish and the same chest ID on the lower floor stays independent")
	var on_disk := {}
	if _check(Snapshot.read(_game.saves.current_path, on_disk).is_empty() and on_disk == lower
			and lower.pools.player == WOUNDED and _labels("1 / 100", "27.25 / 50"),
			"The real descent autosave writes the exact player and unloaded world pool amounts"):
		_restart_process(1)
		_restart_process(2)
		_check_legacy(lower)
	if not await _travel(&"stairs_up", &"Ascend", UPPER):
		return
	var reloaded_npc := _game.yard.pools_for(NPC)
	_check(reloaded_npc != null and reloaded_npc != npc and reloaded_npc.health == 18.5 and reloaded_npc.mana == 9.5
		and reloaded_npc.max_mana == 52 and _game.yard.pools_for(CHEST).health == 11.25 and not _game.yard.pools_for(DOOR),
		"Returning reconstructs the exact amounts and stat sources without resurrecting the removed door")
	if not await _travel(&"stairs_up", &"Exit", ASHWICK):
		return
	if _check(manager.replace_run(run).is_empty() and manager.changes.run_id != run,
			"Retire the old run through the production replacement API"):
		await _wait_autosave()
		var replaced := manager.snapshot()
		reloaded_npc.heal(5.0)
		_check(not replaced.pools.world.has(scope) and manager.snapshot() == replaced,
			"Retired floors lose their pool records and stale owners cannot put them back")
		if await _travel(&"church_steps", &"Enter", UPPER):
			_check(_game.yard.pools_for(NPC).health == 19.75 and _game.yard.pools_for(CHEST).health == 12.0
				and _game.yard.pools_for(DOOR).health == 8.0 and manager.session.pools.snapshot() == WOUNDED,
				"The new run starts its own world pools and preserves player wounds")


func _check_rejections(live: Dictionary, scope: Array, removed_door: Dictionary) -> void:
	var invalid := live.duplicate(true)
	invalid.erase("pools")
	_reject(invalid, live, "a missing pool envelope")
	for amount: Variant in [INF, -INF, NAN, -0.5, 101.0, 100, "0.25"]:
		invalid = live.duplicate(true)
		invalid.pools.player.health = amount
		_reject(invalid, live, "invalid player HP (%s, %s)" % [amount, type_string(typeof(amount))])
	invalid = live.duplicate(true)
	invalid.pools.player.mana = 50.25
	_reject(invalid, live, "player mana above its restored maximum")
	invalid = live.duplicate(true)
	invalid.pools.world[scope][NPC].definition = &"different_character"
	_reject(invalid, live, "an NPC from another definition")
	invalid = live.duplicate(true)
	invalid.pools.world[scope][NPC].mana = 52.25
	_reject(invalid, live, "NPC mana above its restored maximum")
	invalid = live.duplicate(true)
	invalid.pools.world[scope][CHEST].mana = 0.0
	_reject(invalid, live, "mana on a destructible object")
	invalid = live.duplicate(true)
	invalid.pools.world[scope][CHEST].health = 12.25
	_reject(invalid, live, "object HP above its authored maximum")
	invalid = live.duplicate(true)
	invalid.pools.world[scope][SCENERY] = {"health": 0.0}
	_reject(invalid, live, "an HP record for scenery that does not own it")
	invalid = live.duplicate(true)
	invalid.pools.world[scope][DOOR] = removed_door.duplicate(true)
	_reject(invalid, live, "a pool record for an explicitly removed placement")
	invalid = live.duplicate(true)
	invalid.pools.world = {scope: {String(NPC): live.pools.world[scope][NPC]}}
	_reject(invalid, live, "a plain String where an owner ID requires StringName")
	invalid = live.duplicate(true)
	invalid.pools.world = {[String(UPPER), scope[1]]: live.pools.world[scope]}
	_reject(invalid, live, "a mistyped map key")
	invalid = live.duplicate(true)
	var foreign_run := &"run_00000000000000000000000000000000"
	invalid.pools.world = {[UPPER, foreign_run]: live.pools.world[scope]}
	_reject(invalid, live, "a floor record owned by a different dungeon run")


func _reject(data: Dictionary, before: Dictionary, reason: String) -> void:
	var manager := _game.manager
	var actor := _game.actor
	var pools := manager.session.pools
	var world := _game.world
	_check(not manager.restore(data).is_empty() and manager.snapshot() == before and _game.actor == actor
		and manager.session.pools == pools and _game.world == world and _labels("1 / 100", "27.25 / 50"),
		"Reject %s without changing the live player, world or HUD" % reason)


func _check_legacy(lower: Dictionary) -> void:
	var manager := _game.manager
	var legacy := lower.duplicate(true)
	legacy.version = 20
	legacy.erase("pools")
	legacy.erase("combat")
	legacy.stats.permanent[&"legacy_maxima"] = {&"max_health": 7, &"max_mana": 3}
	var path := _folder.path_join("version-20.save")
	if not _check(Snapshot.write_new(path, legacy).is_empty(), "Write a genuine v20 envelope without any pool fields"):
		return
	var original := FileAccess.get_file_as_bytes(path)
	if _check(manager.load_snapshot(path).is_empty() and manager.snapshot().version == Snapshot.VERSION
			and manager.snapshot().location == legacy.location and manager.snapshot().stats == legacy.stats
			and manager.session.pools.snapshot() == {"health": 107.0, "mana": 53.0}
			and manager.changes.pool_snapshot().is_empty() and _labels("107 / 107", "53 / 53")
			and _game.yard.pools_for(CHEST).health == 16.0 and FileAccess.get_file_as_bytes(path) == original,
			"Legacy pools initialize from authored starts and restored maxima without rewriting the v20 file"):
		manager.session.pools.damage(106.75)
		manager.session.pools.spend_mana(25.75)
		var migrated := manager.snapshot()
		var new_path := _folder.path_join("migrated.save")
		_check(manager.write_snapshot(new_path).is_empty() and manager.load_snapshot(new_path).is_empty()
			and manager.snapshot() == migrated and manager.session.pools.snapshot() == WOUNDED
			and _labels("1 / 107", "27.25 / 53"), "The next checkpoint keeps the new wounds without initializing again")
	_check(manager.restore(lower).is_empty() and manager.snapshot() == lower,
		"Resume the original wounded descent after the isolated migration case")


func _check_restart() -> void:
	var path := _game.saves.current_path
	var data := {}
	if not _check(_game.phase == Game.Phase.PLAYING and _game.yard.definition.map_id == LOWER
			and _game.walk.tile == Vector2i(3, -3) and not path.is_empty() and Snapshot.read(path, data).is_empty(),
			"Fresh game resumes the actual descent checkpoint at its saved tile"):
		return
	var manager := _game.manager
	var owner := manager.session.pools
	var scope := [UPPER, data.run_id]
	_check(manager.snapshot() == data and _game.actor.pools == owner and owner.snapshot() == WOUNDED
		and data.pools.world[scope][NPC].health == 18.5 and data.pools.world[scope][CHEST].health == 11.25
		and _labels("1 / 100", "27.25 / 50"), "The HUD, actor and unloaded world start with the exact wound and cost records")
	var bytes := FileAccess.get_file_as_bytes(path)
	owner.damage(0.25)
	owner.spend_mana(1.0)
	_check(_labels("0 / 100", "26.25 / 50") and manager.load_snapshot(path).is_empty()
		and manager.snapshot() == data and manager.session.pools != owner
		and _game.actor.pools == manager.session.pools and _labels("1 / 100", "27.25 / 50")
		and FileAccess.get_file_as_bytes(path) == bytes,
		"A second restore replaces the live pools, preserves the wounds and never rewrites the checkpoint")


func _restart_process(attempt: int) -> void:
	var log_path := _folder.path_join("reader-%d.log" % attempt)
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", "read", _folder, str(OS.get_process_id())])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Start independent checkpoint reader %d" % attempt):
		return
	var deadline := Time.get_ticks_msec() + 30000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var result := SuiteResult.new(log, code)
	if not _check(not timed_out and result.error.is_empty(), "Reader %d passes %d checks" % [attempt, result.passed]):
		print("Reader diagnostic %s\n%s" % [result.error, log])


func _travel(id: StringName, action: StringName, destination: StringName) -> bool:
	var target := _game.yard.targets_by_id.get(id) as Game.Interactable
	if not _check(target != null and _game.actor.interact(target, action), "Request %s at %s" % [action, id]):
		return false
	for tick in 1200:
		_game.manager.stream()
		_game._physics_process(STEP)
		if _game.yard.definition.map_id == destination or not _game.actor.passage:
			break
		OS.delay_usec(125)
	await _wait_autosave()
	return _check(_game.yard.definition.map_id == destination and _game.phase == Game.Phase.PLAYING,
		"%s arrives at %s and remains playable" % [action, destination])


func _wait_autosave() -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while _game.autosaving and Time.get_ticks_msec() < deadline:
		await process_frame
		OS.delay_usec(250)
	_check(not _game.autosaving, "Arrival autosave settles within the wait")


func _labels(hp: String, mana: String) -> bool:
	var vitals := _game.hud.vitals
	return vitals.health_value.text == hp and vitals.mana_value.text == mana


func _settle_layout() -> void:
	await process_frame
	await process_frame


func _clean(folder: String) -> void:
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		_clean(folder.path_join(name))
	DirAccess.remove_absolute(folder)


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label)
	return condition
