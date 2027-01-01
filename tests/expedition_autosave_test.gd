extends SceneTree
## Run with godot --headless --script res://tests/run.gd -- expedition_autosave.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Store := preload("res://game/world/checkpoint_store.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const STEP := 1.0 / 60.0
const ASH := &"ashwick"
const UPPER := &"church_upper"
const LOWER := &"church_lower"
const HATCH := &"church_steps"
const UP := &"stairs_up"
const DOWN := &"stairs_down"
const CHEST := &"stores_chest"
const TOWN_LANDING := Vector2i(2, -13)
const UPPER_LANDING := Vector2i(-3, -3)
const LOWER_LANDING := Vector2i(3, -3)
const TOWN_RETURN := [ASH, &"church_return"]
const UPPER_RETURN := [UPPER, &"lower_return"]
const GENERATION_ONE := "checkpoint-0000000000000001.save"
const GENERATION_TWO := "checkpoint-0000000000000002.save"
const ARRIVALS := [
	["entry", UPPER, UPPER_LANDING, TOWN_RETURN, 7],
	["descent", LOWER, LOWER_LANDING, UPPER_RETURN, 13],
	["ascent", UPPER, LOWER_LANDING, TOWN_RETURN, 0],
	["town", ASH, TOWN_LANDING, [], -1],
	["replacement", ASH, TOWN_LANDING, [], -1],
]


class FaultStore:
	extends Store

	var failures := 0
	var attempts := 0
	var delay := false
	var interrupted_copy := ""

	func _publish(pending: String, destination: String) -> Error:
		attempts += 1
		if delay:
			OS.delay_msec(80)
		if failures > 0:
			failures -= 1
			# Preserve the real verified write as if the process stopped before rename.
			if not interrupted_copy.is_empty():
				var copy := DirAccess.copy_absolute(pending, interrupted_copy)
				if copy != OK:
					return copy
			return ERR_CANT_CREATE
		return super(pending, destination)


var _game: Game
var _folder: String
var _commits := 0
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "read":
		_folder = args[1]
		_check(args[2].to_int() != OS.get_process_id(), "Restore in a process distinct from all checkpoint writers")
		for arrival in ARRIVALS:
			await _read_arrival(arrival)
		await _recover("interrupted", GENERATION_TWO.get_basename() + ".pending")
		await _recover("corrupt", GENERATION_TWO)
	else:
		_folder = ProjectSettings.globalize_path("user://expedition-autosave-%d-%d" % [
			OS.get_process_id(), Time.get_ticks_usec()])
		if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate the autosave profiles and settings"):
			await _arrivals()
			await _ordering_and_recovery()
			await _periodic_and_cancel()
			await _alternate_folder()
			_restart_process()
			_clean(_folder)
	print("Expedition autosave tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _arrivals() -> void:
	await _mount("journey")
	_check(not _game.autosaving and _files("journey").is_empty(), "An initial game writes no checkpoint")
	if _place(TOWN_LANDING) and await _journey():
		var run := _game.manager.changes.run_id
		var old := _game.manager.snapshot()
		if _check(_replace() and _game.manager.changes.run_id != run
				and _game.manager.snapshot().bag == old.bag
				and not _game.manager.changes.snapshot().has([UPPER, run])
				and not _game.manager.changes.snapshot().has([LOWER, run]),
				"Replacement retires both floor journals, creates a new run and keeps the earned bag"):
			await _capture("replacement")
	await _unmount()


func _journey() -> bool:
	if not await _travel(HATCH, &"Enter", UPPER, UPPER_LANDING) or not await _capture("entry"):
		return false
	if not _loot(8) or not _check(_game.items.drop(1), "Leave the looted rope on the upper floor"):
		return false
	if not await _travel(DOWN, &"Descend", LOWER, LOWER_LANDING) or not await _capture("descent"):
		return false
	if not _loot(13):
		return false
	if not await _travel(UP, &"Ascend", UPPER, LOWER_LANDING) or not await _capture("ascent"):
		return false
	return await _travel(UP, &"Exit", ASH, TOWN_LANDING) and await _capture("town")


func _capture(stage: String) -> bool:
	var expected := _game.manager.snapshot()
	if not _check(_game.autosaving, stage + " starts an autosave at commit"):
		return false
	await _wait_save()
	if not _check(_game.phase == Game.Phase.PLAYING and not paused and _latest(_game.saves) == expected,
			stage + " publishes the exact live checkpoint and stays in play"):
		return false
	var path := _game.saves.current_path
	return _check(DirAccess.make_dir_absolute(_directory(stage)) == OK
		and DirAccess.copy_absolute(path, _directory(stage).path_join(path.get_file())) == OK,
		stage + " retains a separate verified checkpoint for cold restart")


func _read_arrival(arrival: Array) -> void:
	var stage: String = arrival[0]
	var map: StringName = arrival[1]
	var tile: Vector2i = arrival[2]
	var exit: Array = arrival[3]
	var chest_coins: int = arrival[4]
	var before := _files(stage)
	await _mount(stage, null, 120.0)
	var expected := _latest(_game.saves)
	var address: Array = expected.get("location", [])
	var live := _game.manager.snapshot()
	if _check(_game.phase == Game.Phase.PLAYING and address.size() == 4 and live == expected
			and address[0] == map and address[3] == tile and not expected.run_id.is_empty()
			and (map == ASH or address[1] == expected.run_id) and expected.return_point == exit
			and (chest_coins < 0 or _game.yard.chest.contents.quantity_at(0) == chest_coins)
			and not _game.actor.passage,
			stage + " cold restores the exact run, address, bag, chest, journals and exit"):
		for frame in 6:
			_game._physics_process(STEP)
		_check(not _game.autosaving and _commits == 0 and _files(stage) == before,
			stage + " load creates no checkpoint")
		_game.autosave_interval = 0.0
		var upper_reachable := map == UPPER
		if map == LOWER:
			upper_reachable = await _travel(UP, &"Ascend", UPPER, LOWER_LANDING)
			if upper_reachable:
				_check(_game.yard.chest.contents.used() == 0 and _game.items.bag.snapshot() == expected.bag,
					"The cold lower arrival leads back to the looted upper chest and preserves the bag")
		if upper_reachable:
			await _travel(UP, &"Exit", ASH, TOWN_LANDING)
			await _wait_save()
		if stage == "replacement" and await _travel(HATCH, &"Enter", UPPER, UPPER_LANDING):
			_check(_game.manager.changes.run_id == expected.run_id
				and _game.yard.chest.contents.quantity_at(0) == 7 and _game.items.bag.snapshot() == expected.bag,
				"The cold replacement enters fresh stock with the same new run and earned bag")
			await _wait_save()
	await _unmount()


func _ordering_and_recovery() -> void:
	var disk := FaultStore.new()
	await _mount("ordering", disk)
	var manager := _game.manager
	manager.ensure_run(HATCH)
	_check(_replace(), "Publish an initial complete expedition before simulating interruption")
	await _wait_save()
	var good := _latest(disk)
	var good_path := disk.current_path
	var good_bytes := FileAccess.get_file_as_bytes(good_path)
	var pending := _directory("interrupted").path_join(GENERATION_TWO.get_basename() + ".pending")
	_check(DirAccess.make_dir_absolute(_directory("interrupted")) == OK
		and DirAccess.copy_absolute(good_path, _directory("interrupted").path_join(GENERATION_ONE)) == OK,
		"Keep an independently recoverable copy of the last verified file")
	disk.interrupted_copy = pending
	disk.failures = 1
	_check(_replace(), "Start a newer write that cannot publish")
	var attempted := manager.snapshot()
	await _wait_save()
	var interrupted := {}
	_check(_game.phase == Game.Phase.AUTOSAVE_FAILED and paused and manager.snapshot() == attempted
		and disk.current_path == good_path and FileAccess.get_file_as_bytes(good_path) == good_bytes
		and Snapshot.read(pending, interrupted).is_empty() and interrupted == attempted and good != attempted,
		"A real complete pending write is interrupted before publication and preserves the last good save and session")
	disk.interrupted_copy = ""
	_game.hud.save_primary.pressed.emit()
	await _wait_save()
	_check(_game.phase == Game.Phase.PLAYING and not paused and _latest(disk) == attempted,
		"Retry saves in place from the retained live session")
	_check(DirAccess.make_dir_absolute(_directory("corrupt")) == OK
		and DirAccess.copy_absolute(good_path, _directory("corrupt").path_join(GENERATION_ONE)) == OK,
		"Keep the backup beside a copy of the newer successfully published generation")
	var damaged := FileAccess.get_file_as_bytes(disk.current_path)
	if _check(not damaged.is_empty(), "Read the actual newest generation before damage"):
		damaged.resize(damaged.size() >> 1)
		var file := FileAccess.open(_directory("corrupt").path_join(GENERATION_TWO), FileAccess.WRITE)
		_check(file != null and file.store_buffer(damaged), "Truncate the copied newest autosave")
		if file:
			file.close()

	disk.delay = true
	disk.failures = 1
	var start := disk.attempts
	_check(_replace() and _replace(), "Queue a newer expedition while the first write is active")
	var latest := manager.snapshot()
	await _wait_save()
	_check(disk.attempts == start + 2 and _game.phase == Game.Phase.PLAYING and not paused
		and _latest(disk) == latest, "An older publication failure still drains the latest capture without a warning")

	start = disk.attempts
	_check(_replace() and _replace() and _game.autosaving, "Overlap an active and queued autosave with Save and Exit")
	_game.items.bag.add(&"coins", 9)
	var manual := manager.snapshot()
	_game.request_save_and_exit()
	await _wait_save()
	_check(_game.phase == Game.Phase.SAVED and disk.attempts == start + 2
		and not _game.autosaving and _latest(disk) == manual,
		"Manual Save and Exit supersedes queued autosaves after the active write joins")
	_game.hud.save_secondary.pressed.emit()
	_check(_replace() and _replace() and _game.autosaving, "Leave the scene with an active and a queued autosave")
	var final := manager.snapshot()
	await _unmount()
	_check(not disk.autosave_pending() and _latest(disk) == final,
		"Scene teardown joins the writer and publishes the latest complete state")


func _recover(profile: String, rejected: String) -> void:
	var before := _files(profile)
	var unusable := _directory(profile).path_join(rejected)
	var bytes := FileAccess.get_file_as_bytes(unusable)
	await _mount(profile)
	var disk := _game.saves
	var good := {}
	var expected := _directory(profile).path_join(GENERATION_ONE)
	if _check(_game.phase == Game.Phase.LOAD_FAILED and paused and disk.current_path.is_empty()
			and disk.recovery_path == expected and _game.hud.save_primary.text == "Recover save"
			and Snapshot.read(expected, good).is_empty() and not bytes.is_empty(),
			profile + " newest offers the last complete published generation on restart"):
		_game.hud.save_primary.pressed.emit()
		_check(_game.phase == Game.Phase.PLAYING and not paused and _game.manager.snapshot() == good
			and disk.current_path == expected and not _game.autosaving
			and _files(profile) == before and FileAccess.get_file_as_bytes(unusable) == bytes,
			profile + " recovery loads exact verified state and preserves the rejected file")
	await _unmount()


func _periodic_and_cancel() -> void:
	await _mount("periodic")
	_game._physics_process(3.0 * STEP)
	_check(not _game.autosaving and _files("periodic").is_empty(), "Zero interval disables periodic writes")
	_game.autosave_interval = 0.025
	_game._physics_process(0.02)
	_game.hud.gear.button_pressed = true
	for tick in 12:
		_game._physics_process(0.01)
	_check(paused and not _game.autosaving and _files("periodic").is_empty(),
		"Settings pause does not advance the configured gameplay clock")
	_game.hud.gear.button_pressed = false
	_game._physics_process(0.01)
	var timed := _game.manager.snapshot()
	_check(not paused and _game.autosaving, "Resuming reaches the reconfigured periodic deadline")
	_game.items.bag.add(&"coins", 5)
	await _wait_save()
	_check(_latest(_game.saves) == timed and _game.items.bag.quantity_at(0) == 5,
		"The periodic writer sees its committed snapshot while play can keep changing")

	_game.autosave_interval = 0.0
	_game.actor.move_to(Vector2i(0, -6))
	for tick in 180:
		_game._physics_process(STEP)
		if _game.walk.tile.y <= -5:
			break
	_check(_game.walk.tile.y <= -5 and not _game.yard.streamer.busy()
		and _game.manager.capture_checkpoint().manifest.is_empty(),
		"Reach an idle streamer gap before the next region is ready")
	var prior := _game.saves.current_path
	_game.autosave_interval = 0.01
	_game._physics_process(STEP)
	_check(not _game.autosaving and _game.saves.current_path == prior and _game.phase == Game.Phase.PLAYING,
		"An expired clock waits for the required region even when the streamer looks idle")
	for tick in 1200:
		_game.manager.stream()
		_game._physics_process(STEP)
		if _game.autosaving or paused:
			break
		OS.delay_usec(125)
	var stable := _game.manager.snapshot()
	await _wait_save()
	_check(_game.saves.current_path != prior and _latest(_game.saves) == stable,
		"Periodic saving resumes once the complete arrival data is available")

	_game.autosave_interval = 0.0
	if _place(TOWN_LANDING):
		prior = _game.saves.current_path
		_check(_queue(HATCH, &"Enter"), "Start a real hatch passage before cancellation")
		for tick in 1200:
			_game.manager.stream()
			var arrival := _game.manager._arrival
			if arrival and arrival.stream and not arrival.stream.busy():
				break
			OS.delay_usec(125)
		var arrival := _game.manager._arrival
		_check(arrival != null and arrival.stream != null and not arrival.stream.busy(),
			"Stage a ready destination without committing the crossing")
		_game.actor.move_to(Vector2i(1, -13))
		for tick in 90:
			_game.manager.stream()
			_game._physics_process(STEP)
		_check(_game.yard.definition.map_id == ASH and _game.walk.tile == Vector2i(1, -13)
			and _game.manager.changes.run_id.is_empty() and _commits == 0 and not _game.autosaving
			and _game.saves.current_path == prior and not _game.actor.passage,
			"Cancelled ready travel leaves the timeline at the previous verified checkpoint")
		if await _travel(HATCH, &"Enter", UPPER, UPPER_LANDING):
			await _wait_save()
			_check(_latest(_game.saves) == _game.manager.snapshot(),
				"Retrying the cancelled travel saves only once the destination commits")
	await _unmount()

	await _mount("preview", null, 0.01)
	var visited := _game.manager.visit_map(&"undercroft")
	for tick in 12:
		_game.manager.stream()
		_game._physics_process(STEP)
	_check(visited.is_empty() and _game.yard.definition.map_id == &"undercroft" and _commits == 0
		and not _game.autosaving and _files("preview").is_empty(),
		"A development preview does not trigger expedition or periodic saves")
	await _unmount()


func _alternate_folder() -> void:
	var disk := FaultStore.new()
	await _mount("alternate", disk)
	var reference := disk.directory + ".location"
	if _check(DirAccess.make_dir_absolute(reference) == OK, "Block publication of the isolated save-folder reference"):
		_game.request_save_and_exit()
		await _wait_save()
		_check(_game.phase == Game.Phase.SAVE_FAILED and paused, "The original folder reports the reference conflict")
		# Supply the chooser result without opening a native folder dialog.
		_game._save_and_exit(_folder)
		await _wait_save()
		_check(_game.phase == Game.Phase.SAVED and not disk.current_path.is_empty(), "Publish a verified alternate copy")
		_game.hud.save_secondary.pressed.emit()
		_game.manager.ensure_run(HATCH)
		_check(_replace(), "Autosave after resuming in the alternate folder")
		await _wait_save()
		var published := disk.current_path
		var writes := disk.attempts
		_check(_game.phase == Game.Phase.AUTOSAVE_LOCATION and paused
			and _game.hud.save_primary.text == "Retry" and _game.hud.save_secondary.text == "Return to game"
			and _game.hud.open_save_folder.is_visible_in_tree() and _latest(disk) == _game.manager.snapshot(),
			"An unremembered alternate folder reports the successful autosave and offers recovery actions")
		_game.hud.save_primary.pressed.emit()
		_check(_game.phase == Game.Phase.AUTOSAVE_LOCATION and disk.attempts == writes,
			"Retry with the reference still blocked does not write another checkpoint")
		DirAccess.remove_absolute(reference)
		_game.hud.save_primary.pressed.emit()
		_check(_game.phase == Game.Phase.PLAYING and not paused and disk.current_path == published
			and disk.attempts == writes and FileAccess.get_file_as_string(reference) == disk.directory,
			"Retry repairs only the reference and resumes play")
	await _unmount()


func _mount(profile: String, disk: Store = null, interval := 0.0) -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join(profile + ".cfg")
	if disk:
		_game.saves = disk
	_game.saves.directory = _directory(profile)
	_game.can_quit = false
	_game.autosave_interval = interval
	root.add_child(_game)
	current_scene = _game
	_game.set_process(false)
	_game.set_physics_process(false)
	_commits = 0
	_game.manager.expedition_committed.connect(func() -> void: _commits += 1)
	await process_frame


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	_game = null
	await process_frame
	await process_frame
	paused = false


func _place(tile: Vector2i) -> bool:
	var data := _game.manager.snapshot()
	data.location[3] = tile
	return _check(_game.manager.restore(data).is_empty(), "Prepare the player at the church hatch")


func _replace() -> bool:
	return _game.manager.replace_run(_game.manager.changes.run_id).is_empty()


func _queue(target_id: StringName, action: StringName) -> bool:
	var target := _game.yard.targets_by_id.get(target_id) as Game.Interactable
	return target != null and _game.actor.interact(target, action)


func _travel(stair: StringName, action: StringName, map: StringName, tile: Vector2i) -> bool:
	var before := _commits
	if not _check(_queue(stair, action), "Request %s at %s" % [action, stair]):
		return false
	for tick in 1200:
		_game.manager.stream()
		_game._physics_process(STEP)
		if _commits != before or not _game.actor.passage:
			break
		OS.delay_usec(125)
	return _check(_commits == before + 1 and _game.yard.definition.map_id == map and _game.walk.tile == tile,
		"%s commits once at %s %s" % [action, map, tile])


func _loot(quantity: int) -> bool:
	if not _check(_queue(CHEST, &"Open"), "Approach and open the floor chest"):
		return false
	for tick in 1200:
		_game.manager.stream()
		_game._physics_process(STEP)
		if not _game.walk.is_moving():
			break
	return _check(_game.items.take_all() == quantity, "Loot exactly %d items before the next checkpoint" % quantity)


func _wait_save() -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while _game.autosaving or _game.phase == Game.Phase.SAVING:
		if Time.get_ticks_msec() >= deadline:
			_check(false, "The writer completes within the bounded wait")
			return
		OS.delay_usec(250)
		await process_frame


func _latest(disk: Store) -> Dictionary:
	var snapshot := {}
	if not disk.current_path.is_empty() and Snapshot.read(disk.current_path, snapshot).is_empty():
		return snapshot
	return {}


func _directory(profile: String) -> String:
	return _folder.path_join(profile)


func _files(profile: String) -> PackedStringArray:
	return DirAccess.get_files_at(_directory(profile)) if DirAccess.dir_exists_absolute(_directory(profile)) else PackedStringArray()


func _restart_process() -> void:
	var log_path := _folder.path_join("reader.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", "read", _folder, str(OS.get_process_id())])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Start a dedicated fresh autosave restore process"):
		return
	var deadline := Time.get_ticks_msec() + 30000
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
	if not _check(not timed_out and outcome.error.is_empty(), "Fresh process exits cleanly with matching check counts"):
		print("Reader diagnostic %s\n%s" % [outcome.error, log])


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
