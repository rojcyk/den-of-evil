extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- hearth_lever.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Target := preload("res://game/world/interactable.gd")
const LightFixture := preload("res://game/world/light_fixture.gd")
const Passage := preload("res://game/world/passage.gd")
const View := preload("res://game/world/interactable_view.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const SuiteResult := preload("res://tests/suite_result.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const HEARTH := &"cottage_hearth"
const STAIRS := &"cellar_steps"
const RELEASE := &"ash_lever"
const ASHWICK := &"ashwick"
const CELLAR := &"ashwick_cellar"
const SCOPE := [ASHWICK, &""]
const START := Vector2i(-11, 1)
const INSIDE := Vector2i(-11, 0)
const HATCH := Vector2i(-10, -1)
const LANDING := Vector2i(-10, 0)
const COVER_MODEL := "res://game/world/village/cellar_cover.glb"
const STAIRS_MODEL := "res://game/world/village/cellar_steps.glb"
const FOUND := "An iron lever lies\nunder the ash."
const PULLED := "The cellar stairs are revealed."
const SPENT := "The lever is stuck down."
const COLD := "cold"
const DISCOVERED := "discovered"
const REVEALED := "revealed"
const STAGES := [COLD, DISCOVERED, REVEALED]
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
	var stairs := _stairs()
	if not _check(hearth and hearth.lit and _stairs_match(false) and await _walk(START),
			"Reach the lit cottage hearth beside the solid, concealed hatch"):
		return
	_check(not _game.yard.placements.has(&"cottage_north_gate")
		and not _game.world.grid.connected(Vector2i(-11, -1), Vector2i(-11, -2)),
		"The old back doorway is a solid exterior wall")
	_check(not hearth.allows(LightFixture.PULL) and not await _walk(HATCH) and _game.walk.tile != HATCH,
		"The cover blocks movement and the lit hearth offers no pull")
	_check(await _use(stairs, &"Enter") and _resolved(STAIRS, &"Enter", false, "Action unavailable")
		and not _game.manager.visit_map(CELLAR).is_empty() and _game.yard.definition.map_id == ASHWICK
		and _heard.is_empty() and _stairs_match(false), "Neither Enter nor Maps can bypass the covered hatch")
	_game.world.remove_target(stairs)
	_check(_stairs() == stairs and _game.world.has_target(stairs) and _stairs_match(false),
		"Ordinary target removal cannot bypass the cover")
	var before := _records()
	_check(await _use(hearth, &"Examine") and _resolved(HEARTH, &"Examine", true, "Red coals under the logs.")
		and not hearth.discovered and _records() == before and _stairs_match(false) and _heard.is_empty(),
		"Examining a lit hearth changes nothing and plays no cue")
	if not _check(await _use(hearth, &"Extinguish") and await _walk(START)
			and not hearth.lit and not hearth.discovered and _stairs_match(false),
			"Extinguishing alone leaves the secret undiscovered"):
		return
	_write(COLD)
	_check(await _cancel_approach(hearth, &"Examine") and not hearth.discovered
		and _record_hearth() == {"kind": Placement.Kind.HEARTH, "lit": false}
		and _record_stairs().is_empty() and _stairs_match(false),
		"Redirecting the first cold Examine reveals nothing and plays no sound")
	if not _check(await _use(hearth, &"Examine") and _resolved(HEARTH, &"Examine", true, FOUND)
			and _game.walk.tile in hearth.action_cells(&"Examine") and _game.walk.direction == Vector2i.UP
			and _heard.is_empty() and hearth.actions() == [&"Light", &"Examine", LightFixture.PULL]
			and _record_hearth().get("discovery_id") == RELEASE and _record_stairs().is_empty()
			and _stairs_match(false), "First cold Examine reveals only the lever and its action"):
		return
	_check(await _use(hearth, &"Light") and hearth.lit and hearth.discovered
		and not hearth.allows(LightFixture.PULL) and _stairs_match(false),
		"Relighting hides Pull lever but remembers the discovery and keeps the stairs concealed")
	_write(DISCOVERED)
	_check(await _use(hearth, &"Extinguish") and hearth.allows(LightFixture.PULL),
		"Cooling the hearth again makes Pull lever available without another Examine")
	_check(await _cancel_approach(hearth, LightFixture.PULL) and not hearth.operated
		and _record_stairs().is_empty() and _stairs_match(false),
		"Redirecting a queued Pull leaves the cover in place and plays no cue")
	await _check_interrupted_pull(hearth)
	if not await _reveal(hearth, stairs):
		return
	_check(await _use(hearth, &"Light") and hearth.lit and _stairs_match(true) and _heard == ["light.ogg"],
		"Relighting the hearth leaves the stairs revealed and plays only ignition")
	_write(REVEALED)
	_check_bad_records()
	stairs = null
	hearth = null
	await _cellar_round_trip()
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
	if not _check(await _walk(START), "Stand outside reach for competing changes to the fire"):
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
		and _record_stairs().is_empty() and _stairs_match(false) and _heard.is_empty(),
		"Relighting cancels a queued pull even when the hearth cools again before the next tick")


func _reveal(hearth: LightFixture, stairs: Passage) -> bool:
	var cover: WeakRef = weakref(_cover())
	var published: Array = []
	stairs.changed.connect(func() -> void:
		published.append([hearth.operated, not stairs.concealed, _record_stairs()]), CONNECT_ONE_SHOT)
	var record := {"kind": Placement.Kind.STAIRS, "discovery_id": RELEASE}
	if not _check(await _use(hearth, LightFixture.PULL) and _resolved(HEARTH, LightFixture.PULL, true, PULLED)
			and published == [[true, true, record]] and _heard == ["unlock.ogg"]
			and _stairs() == stairs and _stairs_match(true) and not hearth.allows(LightFixture.PULL),
			"One pull publishes the discovery and one working staircase with its light and unlock cue"):
		return false
	await process_frame
	await process_frame
	_check(not cover.get_ref() and _heard == ["unlock.ogg"] and _stairs_match(true),
		"The cover is released and no extra staircase or cue appears")
	var saved := _game.manager.changes.snapshot()
	await _use(hearth, LightFixture.PULL)
	_check(_resolved(HEARTH, LightFixture.PULL, false, "Action unavailable") and _heard.is_empty()
		and _game.manager.changes.snapshot() == saved and _stairs_match(true),
		"Repeating Pull changes nothing and cannot replay the unlock cue")
	_check(await _use(hearth, &"Examine") and _resolved(HEARTH, &"Examine", true, SPENT)
		and _heard.is_empty() and _game.manager.changes.snapshot() == saved,
		"Examining the spent lever reports its position without another effect")
	return true


func _cellar_round_trip() -> void:
	var former_stairs: WeakRef = weakref(_stairs())
	var former_view: WeakRef = weakref(_stair_views()[0])
	var records := _records()
	if not _check(await _travel(_stairs(), &"Enter", CELLAR)
			and _game.walk.tile == _game.yard.spawn
			and _game.manager.snapshot().return_point == [ASHWICK, &"cellar_return"],
			"The revealed stairs travel once to the existing cellar at its normal landing"):
		return
	await process_frame
	_check(not former_stairs.get_ref() and not former_view.get_ref(),
		"Entering the cellar releases the old cottage stair target and view")
	var exit := _game.yard.targets_by_id.get(&"stairs") as Passage
	_check(await _travel(exit, &"Exit", ASHWICK) and _game.walk.tile == LANDING
		and _state_matches(REVEALED) and _records() == records and not _heard.has("unlock.ogg"),
		"The cellar exit remounts one already revealed stair with no replay")


func _travel(stairs: Passage, action: StringName, destination: StringName) -> bool:
	_events.clear()
	_heard.clear()
	if not stairs or not _game.actor.interact(stairs, action):
		return false
	for step in 1800:
		_tick(1)
		if _game.yard.definition.map_id == destination:
			return _resolved(stairs.placement_id, action, true, "")
		if step % 16 == 0:
			OS.delay_usec(500)
			await process_frame
	return false


func _write(stage: String) -> void:
	_check(_game.manager.write_snapshot(_path(stage)).is_empty(), "Write the %s checkpoint between ticks" % stage)


func _read_twice(stage: String) -> void:
	var path := _path(stage)
	var original := FileAccess.get_file_as_bytes(path)
	if not _check(_game.phase == Game.Phase.PLAYING and _state_matches(stage),
			"Fresh process restores the %s hearth, stairs, light, and actions" % stage):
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
			and not _heard.has("unlock.ogg"), "Cross the woodland seam and return without replaying the %s release" % stage)
	var old_target: WeakRef = weakref(_stairs())
	var old_view: WeakRef = weakref(_stair_views()[0] if stage == REVEALED else _cover())
	_heard.clear()
	_events.clear()
	var restored := _game.manager.load_snapshot(path).is_empty()
	await process_frame
	await process_frame
	_check(restored and _state_matches(stage) and _heard.is_empty() and _events.is_empty()
		and not old_target.get_ref() and not old_view.get_ref() and FileAccess.get_file_as_bytes(path) == original,
		"A second load of the %s file releases the old objects without replaying or rewriting" % stage)
	if stage != COLD:
		_check(await _use(_hearth(), &"Extinguish") and not _hearth().lit and _hearth().discovered,
			"The restored %s fireplace can still be extinguished" % stage)
	if stage == REVEALED:
		_check(await _use(_hearth(), LightFixture.PULL)
			and _resolved(HEARTH, LightFixture.PULL, false, "Action unavailable") and _heard.is_empty()
			and _stairs_match(true), "A second launch cannot replay the spent pull")
	else:
		_check(await _use(_hearth(), &"Examine") and _hearth().allows(LightFixture.PULL) and _stairs_match(false)
			and _resolved(HEARTH, &"Examine", true, FOUND if stage == COLD else "The lever is within reach.")
			and _heard.is_empty(), "The %s checkpoint preserves the right examination and keeps the cover in place" % stage)


func _state_matches(stage: String) -> bool:
	var discovered := stage != COLD
	var revealed := stage == REVEALED
	var hearth := _hearth()
	return hearth and hearth.lit == discovered and hearth.discovered == discovered \
		and hearth.operated == revealed and not hearth.allows(LightFixture.PULL) \
		and (_record_stairs().get("discovery_id") == RELEASE if revealed else _record_stairs().is_empty()) \
		and _stairs_match(revealed)


func _check_bad_records() -> void:
	var live := _game.manager.snapshot()
	for defect in ["absent hearth discovery", "unknown hearth discovery", "unknown staircase release"]:
		var invalid := live.duplicate(true)
		var records: Dictionary = invalid.changes[SCOPE]
		match defect:
			"absent hearth discovery": records.erase(HEARTH)
			"unknown hearth discovery": records[HEARTH]["discovery_id"] = &"unrelated"
			"unknown staircase release": records[STAIRS]["discovery_id"] = &"unrelated"
		var problem := _game.manager.restore(invalid)
		_check(problem.contains("Invalid saved") and _game.manager.snapshot() == live
			and _state_matches(REVEALED), "Reject %s without replacing the live staircase" % defect)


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
		and FileAccess.get_file_as_bytes(path) == original,
		"The pre-lever checkpoint keeps the hearth cold and the stairs hidden without rewriting")


func _stairs_match(revealed: bool) -> bool:
	var stairs := _stairs()
	if not stairs or stairs.tile != HATCH or _game.world.grid.has_floor(HATCH):
		return false
	var views := _stair_views()
	var cover := _cover()
	var pick := _game.world.pick(HATCH, stairs)
	if not pick or pick.ground:
		return false
	if revealed:
		return not stairs.concealed and stairs.actions() == [&"Enter"] and stairs.action_cells(&"Enter") == [LANDING] \
			and pick.primary == stairs and not cover and views.size() == 1 and views[0].model.scene_file_path == STAIRS_MODEL \
			and views[0].model.find_children("*", "OmniLight3D").size() == 1
	return stairs.concealed and stairs.actions().is_empty() and stairs.primary_action().is_empty() \
		and stairs.action_cells(&"Enter").is_empty() and stairs not in pick.targets \
		and pick.primary == null and views.is_empty() and cover != null \
		and cover.find_children("*", "Light3D").is_empty()


func _hearth() -> LightFixture:
	return _game.yard.targets_by_id.get(HEARTH) as LightFixture


func _stairs() -> Passage:
	return _game.yard.targets_by_id.get(STAIRS) as Passage


func _stair_views() -> Array[View]:
	var views: Array[View] = []
	for node in _game.yard.find_children("*", "StaticBody3D", true, false):
		if node is View and node.target.placement_id == STAIRS:
			views.append(node)
	return views


func _cover() -> Node3D:
	for model: Node3D in _game.yard.find_children("*", "Node3D", true, false):
		if model.scene_file_path == COVER_MODEL and model.is_visible_in_tree():
			return model
	return null


func _records() -> Dictionary:
	return _game.manager.changes.snapshot().get(SCOPE, {})


func _record_hearth() -> Dictionary:
	return _records().get(HEARTH, {})


func _record_stairs() -> Dictionary:
	return _records().get(STAIRS, {})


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
