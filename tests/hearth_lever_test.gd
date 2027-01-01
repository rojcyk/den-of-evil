extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- hearth_lever.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Target := preload("res://game/world/interactable.gd")
const LightFixture := preload("res://game/world/light_fixture.gd")
const LeverGate := preload("res://game/world/lever_gate.gd")
const Door := preload("res://game/world/door.gd")
const DoorView := preload("res://game/world/door_view.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const HEARTH := &"cottage_hearth"
const GATE := &"cottage_north_gate"
const RELEASE := &"ash_lever"
const SCOPE := [&"ashwick", &""]
const START := Vector2i(-11, 1)
const INSIDE := Vector2i(-11, 0)
const EDGE := Vector2i(-11, -1)
const OUTSIDE := Vector2i(-11, -2)
const FOUND := "An iron lever lies\nunder the ash."
const PULLED := "The back door swings open."
const SPENT := "The lever is stuck down."
const BOLTED := "Bolted from within."
const COLD := "cold"
const REVEALED := "revealed"
const OPENED := "opened"
const STAGES := [COLD, REVEALED, OPENED]
const CHECKPOINT := "checkpoint-0000000000000001.save"
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _events: Array = []
var _heard: Array[String] = []
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "--read" and args[2] in STAGES:
		_folder = args[1]
		await _mount(args[2])
		await _read_twice(args[2])
		await _unmount()
	else:
		_folder = ProjectSettings.globalize_path("user://hearth-lever-%d-%d" % [
			OS.get_process_id(), Time.get_ticks_usec()])
		var ready := DirAccess.make_dir_absolute(_folder) == OK
		for stage in STAGES:
			ready = DirAccess.make_dir_absolute(_folder.path_join(stage)) == OK and ready
		if _check(ready, "Create isolated directories for the three lever checkpoints"):
			await _mount("journey")
			await _journey()
			await _unmount()
			for stage in STAGES:
				if _check(FileAccess.file_exists(_path(stage)), "The %s checkpoint reached disk" % stage):
					_run_child(stage)
			_clean()
	print("Hearth lever tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _journey() -> void:
	var hearth := _hearth()
	var gate := _gate()
	if not _check(hearth and hearth.lit and gate and gate.locked and not gate.is_open
			and gate.actions() == [&"Examine"] and await _walk(START),
			"Reach the normally lit Ashwick fireplace beside the initially bolted gate"):
		return
	_check(_route_matches(false) and gate.tile == EDGE and gate.facing == Vector2i.UP
		and not hearth.actions().has(LightFixture.PULL), "The usable threshold floor has a closed north edge and a longer route around it")
	for action: StringName in [&"Open", &"Unlock", &"Close", &"Lock"]:
		_events.clear()
		_check(not _game.actor.interact(gate, action) and _resolved(GATE, action, false, "Action unavailable")
			and gate.locked and not gate.is_open, "A direct %s command cannot bypass the bolted gate" % action)
	_game.world.remove_target(gate)
	_check(_game.world.has_target(gate), "Ordinary object removal cannot bypass the bolted gate")
	_check(await _use(gate, &"Examine") and _resolved(GATE, &"Examine", true, BOLTED)
		and gate.locked and not gate.is_open and _heard.is_empty(), "Examining the closed gate reports the bolt without opening or sounding it")
	var before := _records()
	_check(await _use(hearth, &"Examine") and _resolved(HEARTH, &"Examine", true, "Red coals under the logs.")
		and not hearth.discovered and _record_hearth().is_empty() and _record_gate().is_empty()
		and _records() == before and _heard.is_empty(), "Examining a lit hearth leaves both the gate and existing world changes untouched")
	var front := _game.yard.targets_by_id.get(&"cottage_entry") as Door
	_check(await _lock_front_door() and _game.world.grid.path(INSIDE, OUTSIDE).is_empty()
		and await _walk(START) and await _use(hearth, &"Examine")
		and _resolved(HEARTH, &"Examine", true, "Red coals under the logs."),
		"With both doors bolted from the inside, the player can still reach and use the fireplace")
	_check(front and await _use(front, &"Unlock") and not front.locked and gate.locked,
		"The ordinary front latch remains operable from inside before discovery")
	if not _check(await _use(hearth, &"Extinguish") and await _walk(START)
			and not hearth.lit and not hearth.discovered and _record_gate().is_empty(), "Extinguishing alone leaves the secret undiscovered"):
		return
	_write(COLD)
	_check(await _cancel_approach(hearth, &"Examine") and not hearth.discovered
		and _record_hearth() == {"kind": Placement.Kind.HEARTH, "lit": false}
		and gate.locked and _record_gate().is_empty(), "Redirecting the first cold Examine reveals nothing, sounds nothing and keeps the detour")
	if not _check(await _walk(START) and await _use(hearth, &"Examine") and _resolved(HEARTH, &"Examine", true, FOUND)
			and _game.walk.tile in hearth.action_cells(&"Examine") and _game.walk.direction == Vector2i.UP
			and _heard.is_empty() and hearth.actions() == [&"Light", &"Examine", LightFixture.PULL]
			and _record_hearth().get("discovery_id") == RELEASE and _record_gate().is_empty(),
			"First cold arrival discovers only the lever and unlocks its menu action"):
		return
	_check(await _use(hearth, &"Light") and hearth.lit and hearth.discovered and gate.locked
		and hearth.actions() == [&"Extinguish", &"Examine"], "Relighting after discovery hides Pull lever but keeps the discovery and bolt")
	_write(REVEALED)
	_check(await _use(hearth, &"Extinguish") and hearth.actions().has(LightFixture.PULL),
		"Cooling the revealed hearth makes Pull lever available again")
	_check(await _cancel_approach(hearth, LightFixture.PULL) and not hearth.operated
		and _record_gate().is_empty() and _route_matches(false), "Redirecting a pending Pull keeps the gate bolted and produces no feedback")
	await _check_interrupted_pull(hearth)
	await _check_occupied_gate(hearth)
	if not await _release(hearth, gate):
		return
	await _check_open_threshold(gate)
	_check(await _use(hearth, &"Light") and hearth.lit and gate.is_open
		and _heard == ["light.ogg"], "Lighting the hearth after the pull leaves the gate open and sounds ignition only")
	_check(await _lock_front_door() and _route_matches(true) and await _walk(OUTSIDE) and await _walk(INSIDE),
		"A locked front door cannot strand the player after unlocking the back passage")
	_write(OPENED)
	_check_bad_records()
	_check_legacy_cold()


func _cancel_approach(hearth: LightFixture, action: StringName) -> bool:
	if not await _walk(START):
		return false
	_events.clear()
	_heard.clear()
	var accepted := _game.actor.interact(hearth, action)
	_tick(2)
	var started := accepted and _game.walk.is_moving() and _events.is_empty()
	var redirected := await _walk(INSIDE)
	_tick(80)
	return started and redirected and _events.is_empty() and _heard.is_empty()


func _check_interrupted_pull(hearth: LightFixture) -> void:
	if not _check(await _walk(START), "Stand outside reach for the competing fixture changes"):
		return
	_events.clear()
	_heard.clear()
	var accepted := _game.actor.interact(hearth, LightFixture.PULL)
	_tick(2)
	var approaching := accepted and _game.walk.is_moving() and _events.is_empty()
	# Model a second source changing the fire twice between player ticks.
	var toggled := hearth.perform(&"Light").success and hearth.perform(&"Extinguish").success
	_tick(60)
	_check(approaching and toggled and hearth.allows(LightFixture.PULL) and not hearth.operated
		and _resolved(HEARTH, LightFixture.PULL, false, "Action unavailable")
		and _record_gate().is_empty() and _heard.is_empty(),
		"Relighting cancels a queued pull even when the hearth cools again before the next player tick")


func _check_occupied_gate(hearth: LightFixture) -> void:
	var blocker := _game.world.add_actor(EDGE)
	if not _check(blocker != null, "Place a second actor in the bolted gate's sweep"):
		return
	var refused := await _use(hearth, LightFixture.PULL) and _resolved(HEARTH, LightFixture.PULL, false, "Doorway occupied")
	_game.world.remove_actor(blocker)
	_check(refused and not hearth.operated and hearth.allows(LightFixture.PULL) and _record_gate().is_empty()
		and _route_matches(false) and _heard.is_empty(), "An occupied threshold refuses the pull without spending it, linking the edge or playing a cue")


func _release(hearth: LightFixture, gate: LeverGate) -> bool:
	var published: Array = []
	gate.topology_changed.connect(func() -> void:
		published.append([hearth.operated, gate.is_open, _record_gate().get("is_open")]), CONNECT_ONE_SHOT)
	if not _check(await _use(hearth, LightFixture.PULL) and _resolved(HEARTH, LightFixture.PULL, true, PULLED)
			and published == [[true, true, true]] and _heard == ["unlock.ogg"]
			and gate.progress < 1.0 and hearth.actions() == [&"Light", &"Examine"],
			"One pull publishes both halves together, starts the leaf swing and plays exactly one unlock cue"):
		return false
	_tick(24)
	_check(gate.progress == 1.0 and _route_matches(true) and _heard == ["unlock.ogg"],
		"The released leaf settles with two-way routing and no extra cue")
	var saved := _game.manager.changes.snapshot()
	await _use(hearth, LightFixture.PULL)
	_check(_resolved(HEARTH, LightFixture.PULL, false, "Action unavailable") and _heard.is_empty()
		and _game.manager.changes.snapshot() == saved and gate.is_open and gate.actions().is_empty(),
		"Repeating Pull cannot close, reopen, change the save record or replay the cue")
	_check(await _use(gate, &"Close") and _resolved(GATE, &"Close", false, "Action unavailable")
		and _game.manager.changes.snapshot() == saved and gate.progress == 1.0 and _heard.is_empty(),
		"A direct Close command cannot move the released gate")
	_check(await _use(hearth, &"Examine") and _resolved(HEARTH, &"Examine", true, SPENT)
		and _heard.is_empty() and _game.manager.changes.snapshot() == saved,
		"A cold repeat examination reports the spent lever without replay")
	return true


func _check_open_threshold(gate: LeverGate) -> void:
	if not _check(await _walk(INSIDE) and await _walk(OUTSIDE) and await _walk(EDGE),
			"Walk north through the released edge and step back onto its threshold"):
		return
	var pick := _game.world.pick(EDGE, gate)
	var view := _gate_view()
	_check(pick and pick.primary == null and pick.ground and gate not in pick.targets
		and view and view.collision_layer == 0, "A stale open leaf pick resolves to useful floor with no gate action")
	var bag := _game.items.bag
	if not _check(bag.add(&"coins", 3) == 3 and _game.items.drop(0), "Drop fixture coins on the open threshold"):
		return
	pick = _game.world.pick(EDGE, gate)
	if not _check(pick and pick.primary is GroundItem and pick.primary in pick.targets and gate not in pick.targets,
			"A stale leaf pick on the open edge preserves the overlapping dropped coins"):
		return
	_check(await _use(pick.primary, &"Take") and bag.quantity_at(0) == 3 and gate.is_open
		and _heard == ["coins.ogg"], "Pickup takes the overlapping stack without a gate command or cue")


func _lock_front_door() -> bool:
	var front := _game.yard.targets_by_id.get(&"cottage_entry") as Door
	if not front:
		return false
	if front.is_open and not await _use(front, &"Close"):
		return false
	_tick(24)
	return await _use(front, &"Lock") and front.locked


func _write(stage: String) -> void:
	_check(_game.manager.write_snapshot(_path(stage)).is_empty(), "Write the %s checkpoint between ticks" % stage)


func _read_twice(stage: String) -> void:
	var path := _path(stage)
	var original := FileAccess.get_file_as_bytes(path)
	if not _check(_game.phase == Game.Phase.PLAYING and _state_matches(stage),
			"Fresh process restores the %s state, matching actions, gate pose, collision and route" % stage):
		return
	_check(_heard.is_empty(), "Loading the %s checkpoint plays no interaction sound" % stage)
	var verge := Vector2i(-15, -27)
	if _check(await _walk(verge), "Reach the woodland seam from the %s checkpoint" % stage):
		for frame in 240:
			if _game.world.grid.is_region_loaded(&"north_wood"):
				break
			_game.manager.stream()
			OS.delay_usec(500)
			await process_frame
		_check(await _walk(Vector2i(-15, -38)) and _game.ground.coverage.at(_game.walk.tile) == &"north_wood"
			and await _walk(verge) and _game.ground.coverage.at(_game.walk.tile) == &"commons" and _state_matches(stage)
			and not _heard.has("unlock.ogg"), "Cross the woodland seam and return without changing or replaying the %s gate" % stage)
	var old_target: WeakRef = weakref(_gate())
	var old_view: WeakRef = weakref(_gate_view())
	_heard.clear()
	_events.clear()
	var restored := _game.manager.load_snapshot(path).is_empty()
	await process_frame
	await process_frame
	_check(restored and _state_matches(stage) and _heard.is_empty() and _events.is_empty()
		and not old_target.get_ref() and not old_view.get_ref() and FileAccess.get_file_as_bytes(path) == original,
		"A second load of the %s file tears down the old gate and restores without replay or rewriting it" % stage)
	if stage != COLD:
		_check(await _use(_hearth(), &"Extinguish") and not _hearth().lit and _hearth().discovered,
			"The restored %s fireplace can still be extinguished" % stage)
	if stage == REVEALED:
		_check(_hearth().allows(LightFixture.PULL) and _gate().locked and not _gate().is_open,
			"Extinguishing the restored revealed fireplace offers the pull before another examination")
	if stage == OPENED:
		_check(await _use(_hearth(), LightFixture.PULL)
			and _resolved(HEARTH, LightFixture.PULL, false, "Action unavailable") and _heard.is_empty()
			and _gate().progress == 1.0, "A second launch cannot replay the already-spent pull")
	else:
		_check(await _use(_hearth(), &"Examine") and _hearth().allows(LightFixture.PULL) and _gate().locked
			and _resolved(HEARTH, &"Examine", true, FOUND if stage == COLD else "The lever is within reach.")
			and _heard.is_empty(), "The %s checkpoint preserves the correct cold examination and available pull" % stage)


func _state_matches(stage: String) -> bool:
	var expected_discovery := stage != COLD
	var expected_open := stage == OPENED
	var hearth := _hearth()
	var gate := _gate()
	var view := _gate_view()
	return hearth and gate and view and hearth.lit == expected_discovery and hearth.discovered == expected_discovery \
		and hearth.operated == expected_open and not hearth.allows(LightFixture.PULL) and gate.is_open == expected_open \
		and gate.locked != expected_open and gate.progress == float(expected_open) \
		and (view.collision_layer == 0) == expected_open and _route_matches(expected_open)


func _check_bad_records() -> void:
	var live := _game.manager.snapshot()
	for defect in ["absent discovery", "unknown discovery", "closed released gate"]:
		var invalid := live.duplicate(true)
		var records: Dictionary = invalid.changes[SCOPE]
		match defect:
			"absent discovery": records.erase(HEARTH)
			"unknown discovery": records[HEARTH]["discovery_id"] = &"unrelated"
			"closed released gate": records[GATE]["is_open"] = false
		var problem := _game.manager.restore(invalid)
		_check(problem.contains("Invalid saved") and _game.manager.snapshot() == live
			and _state_matches(OPENED), "Reject %s without replacing the live open gate" % defect)


func _check_legacy_cold() -> void:
	var legacy := _game.manager.snapshot()
	legacy.version = 15
	legacy.erase("stats")
	legacy.erase("stash")
	legacy.erase("run_id")
	legacy.erase("routes")
	legacy.erase("pools")
	legacy.erase("combat")
	legacy.location[3] = START
	legacy.changes = {SCOPE: {HEARTH: {"kind": 16, "lit": false}}}
	var path := _folder.path_join("legacy-cold.save")
	if not _check(Snapshot.write_new(path, legacy).is_empty(), "Write a literal pre-lever version 15 cold-hearth record"):
		return
	var original := FileAccess.get_file_as_bytes(path)
	_heard.clear()
	var restored := _game.manager.load_snapshot(path).is_empty()
	_check(restored and _state_matches(COLD) and _game.walk.tile == START and _heard.is_empty()
		and FileAccess.get_file_as_bytes(path) == original, "Before-lever version 15 keeps the cold fire, old tile and bolted path without rewriting")


func _route_matches(open: bool) -> bool:
	var graph := _game.world.grid
	var outward: Array[Vector2i] = graph.path(INSIDE, OUTSIDE)
	var inward: Array[Vector2i] = graph.path(OUTSIDE, INSIDE)
	if open:
		return outward == [INSIDE, EDGE, OUTSIDE] and inward == [OUTSIDE, EDGE, INSIDE]
	return outward.size() > 3 and inward.size() > 3


func _hearth() -> LightFixture:
	return _game.yard.targets_by_id.get(HEARTH) as LightFixture


func _gate() -> LeverGate:
	return _game.yard.targets_by_id.get(GATE) as LeverGate


func _gate_view() -> DoorView:
	for node in _game.yard.find_children("*", "StaticBody3D", true, false):
		if node is DoorView and node.target.placement_id == GATE:
			return node
	return null


func _records() -> Dictionary:
	return _game.manager.changes.snapshot().get(SCOPE, {})


func _record_hearth() -> Dictionary:
	return _records().get(HEARTH, {})


func _record_gate() -> Dictionary:
	return _records().get(GATE, {})


func _run_child(stage: String) -> void:
	var log_path := _folder.path_join(stage + ".log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--fixed-fps", "60", "--quit-after", "10000",
		"--script", get_script().resource_path, "--", "--read", _folder, stage])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Launch a separate reader for the %s checkpoint" % stage):
		return
	var deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var log := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var result := SuiteResult.new(log, -1 if timed_out else OS.get_process_exit_code(pid))
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_check(line.begins_with("PASS "), line.substr(5))
		elif line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR:") or line.begins_with("WARNING:"):
			print("Reader ", stage, " diagnostic: ", line)
	_check(not timed_out and result.error.is_empty(), "The %s reader exits cleanly (%s)" % [
		stage, "timeout" if timed_out else result.error if not result.error.is_empty() else "exit 0"])


func _mount(profile: String) -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _folder.path_join(profile + ".cfg")
	_game.saves.directory = _folder.path_join(profile)
	root.add_child(_game)
	current_scene = _game
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.hud.music_volume.value = 0.0
	_game.manager.session.resolved.connect(_observe)
	_game.get_node("Cues").child_entered_tree.connect(_hear)
	await process_frame


func _unmount() -> void:
	_game.hud.effects_volume.value = 0.0
	current_scene = null
	_game.queue_free()
	for frame in 4:
		await process_frame
	_game = null
	paused = false
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE),
		"Scene teardown drains the headless ambient playback")


func _clean() -> void:
	for stage in STAGES:
		if FileAccess.file_exists(_path(stage)):
			DirAccess.remove_absolute(_path(stage))
		DirAccess.remove_absolute(_folder.path_join(stage))
	for filename in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(filename))
	DirAccess.remove_absolute(_folder)


func _path(stage: String) -> String:
	return _folder.path_join(stage).path_join(CHECKPOINT)


func _observe(target: Target, action: StringName, result: Target.Result) -> void:
	_events.append([target.placement_id if target else &"", action, result.success, result.message])


func _hear(child: Node) -> void:
	var voice := child as AudioStreamPlayer
	if voice and voice.stream:
		_heard.append(voice.stream.resource_path.get_file())


func _resolved(id: StringName, action: StringName, success: bool, message: String) -> bool:
	return _events == [[id, action, success, message]]


func _use(target: Target, action: StringName) -> bool:
	_events.clear()
	_heard.clear()
	_game.actor.interact(target, action)
	for step in 480:
		if not _events.is_empty():
			break
		_tick(1)
		if step % 16 == 0:
			await process_frame
	return _events.size() == 1 and _events[0][0] == target.placement_id and _events[0][1] == action


func _walk(tile: Vector2i) -> bool:
	if not _game.actor.move_to(tile):
		return false
	for step in 1800:
		if not _game.walk.is_moving():
			return _game.walk.tile == tile
		_tick(1)
		if step % 16 == 0:
			await process_frame
	return false


func _tick(count: int) -> void:
	for step in count:
		_game.manager.stream()
		_game._physics_process(STEP)
		_game._place_player(_game.walk.position)


func _check(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
