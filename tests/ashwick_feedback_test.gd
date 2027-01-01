extends SceneTree
## Confirm that Ashwick's interaction presentation follows committed results.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Target := preload("res://game/world/interactable.gd")
const Door := preload("res://game/world/door.gd")
const Chest := preload("res://game/world/chest.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const LightFixture := preload("res://game/world/light_fixture.gd")
const LightView := preload("res://game/world/light_fixture_view.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const STEP := 1.0 / 60.0
const CELLAR := &"ashwick_cellar"
const COTTAGE_FIRE := &"cottage_hearth"
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const Passage := preload("res://game/world/passage.gd")
const HEARTH_START := Vector2i(-11, 1)
const LIT_OBSERVATION := "Red coals under the logs."
const COLD_DISCOVERY := "An iron lever lies\nunder the ash."
const COLD_OBSERVATION := "The lever is within reach."
const VAULT_AMBIENCE := "res://game/audio/cellar/vault.ogg"
const FIREPLACE_CRACKLE := "res://game/audio/ashwick/fireplace.ogg"

var _game: Game
var _folder: String
var _cues: Node
var _heard: Array[String] = []
var _resolution_count := 0
var _last_target: Target
var _last_action: StringName
var _last_success := false
var _last_message := ""
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = ProjectSettings.globalize_path("user://ashwick-feedback-%d-%d" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate the feedback test profile"):
		root.size = Vector2i(1280, 720)
		_game = Main.instantiate() as Game
		_game.saves.directory = _folder
		_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
		root.add_child(_game)
		_game.set_process(false)
		_game.set_physics_process(false)
		_game.hud.music_volume.value = 0.0
		root.focus_entered.emit()
		_cues = _game.get_node("Cues")
		_cues.child_entered_tree.connect(_hear)
		_game.manager.session.resolved.connect(_resolved)
		await process_frame
		if _check(_game.phase == Game.Phase.PLAYING and _game.yard.definition.map_id == &"ashwick",
				"Mount the production Ashwick scene"):
			_check(await _crackle_is_quiet(), "Distant lit hearths are quiet at the square")
			await _doors_and_candles()
			await _fireplace_feedback()
			if _check(await _enter_cellar(), "Reach Ashwick's storage cellar through its stairs"):
				_check(await _crackle_is_quiet(), "Descending into the cellar stops the cottage crackle")
				# Fixed-step commands can resolve faster than the mixer finishes their one-shots.
				paused = true
				await process_frame
				await process_frame
				paused = false
				await _chest_and_pickups()
		_game.hud.effects_volume.value = 0.0
		_last_target = null
		_game.queue_free()
		await process_frame
		paused = false
		_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE
			+ [VAULT_AMBIENCE, FIREPLACE_CRACKLE]),
			"Leaving the game releases the ambience recordings")
		for filename in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(filename))
		_check(DirAccess.remove_absolute(_folder) == OK, "Remove the isolated feedback profile")
	print("Ashwick feedback tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _doors_and_candles() -> void:
	var chapel := _game.yard.targets_by_id.get(&"chapel_entry") as Door
	if not _check(chapel != null and _game.actor.interact(chapel, &"Open"),
			"Queue the chapel approach from the square"):
		return
	_advance(1)
	var before := _resolution_count
	_check(_game.actor.move_to(Vector2i(-1, 0)) and _settle_at(Vector2i(-1, 0))
		and _resolution_count == before and not chapel.is_open and _heard.is_empty(),
		"Redirecting the approach leaves the door shut without feedback")
	if not _check(_walk(chapel.action_cells(&"Open")[0]), "Reach the chapel threshold"):
		return
	await _check_lock_cues(chapel, "Chapel door")
	# The leaf reaches the frame just before the simulation finishes the swing.
	_check_reversals(chapel, "oak_latch.ogg", "door_close.ogg", "Chapel door",
		Door.SWING_TIME * 0.75, Door.SWING_TIME)

	var altar := _game.yard.targets_by_id.get(&"high_altar") as LightFixture
	if not _check(altar and _walk(Vector2i(1, -14)) and altar.lit, "Reach the lit altar"):
		return
	var view := _fixture_view(altar)
	if not _check(view != null, "The altar owns a live fixture view"):
		return
	_heard.clear()
	var snuffed := _use(altar, &"Extinguish")
	var plumes := view.find_children("*", "CPUParticles3D", true, false)
	_check(snuffed and not altar.lit and plumes.size() == 6 and _heard == ["snuff.ogg"],
		"Extinguishing the altar creates six wisps and one confirmed sound")
	_heard.clear()
	var relit := _use(altar, &"Light")
	await process_frame
	await process_frame
	_check(relit and altar.lit and not plumes.any(is_instance_valid)
		and _heard == ["light.ogg"], "Relighting promptly retires the smoke and plays one ignition")

	var bedroom := _game.yard.targets_by_id.get(&"byre_bedroom") as Door
	if not _check(bedroom != null, "Find the Ashwick bedroom door"):
		return
	var save := _game.manager.snapshot()
	save.location[3] = bedroom.action_cells(&"Open")[0]
	_heard.clear()
	if not _check(_game.manager.restore(save).is_empty() and _heard.is_empty(),
			"Restoring an Ashwick snapshot creates no interaction cues"):
		return
	bedroom = _game.yard.targets_by_id.get(&"byre_bedroom") as Door
	_check(bedroom and _use(bedroom, &"Open") and bedroom.is_open and _heard == ["oak_latch.ogg"],
		"Bedroom Open resolves through the shared latch cue")


func _fireplace_feedback() -> void:
	var hearth := _game.yard.targets_by_id.get(COTTAGE_FIRE) as LightFixture
	if not _check(hearth and hearth.lit and _walk(hearth.action_cells(&"Extinguish")[0]),
			"Reach the lit cottage hearth"):
		return
	var view := _fixture_view(hearth)
	if not _check(view != null, "The cottage hearth owns a live fixture view"):
		return
	_check(await _wait_for_crackle(), "The lit cottage hearth plays one nearby crackle on Ambience with Music muted")
	var prior_effects := _game.hud.effects_volume.value
	_game.hud.effects_volume.value = 0.0
	_check(await _crackle_is_quiet(), "Muting Effects silences the lit hearth")
	_game.hud.effects_volume.value = prior_effects
	_check(await _wait_for_crackle(), "Restoring Effects makes the lit hearth audible again")
	# Positional playback is installed on a physics tick.
	await physics_frame
	await physics_frame
	paused = true
	_check(await _crackle_is_quiet(), "Pausing silences the lit hearth")
	paused = false
	_check(await _wait_for_crackle(), "Resuming play restores the hearth crackle")
	root.focus_exited.emit()
	_check(await _crackle_is_quiet(), "Losing window focus silences the lit hearth")
	root.focus_entered.emit()
	_check(await _wait_for_crackle(), "Regaining window focus restores the hearth crackle")
	await _examine_fireplace(hearth, view, LIT_OBSERVATION, false)
	await _examine_fireplace(hearth, view, LIT_OBSERVATION, true)
	root.size = Vector2i(1280, 720)
	_heard.clear()
	var snuffed := _use(hearth, &"Extinguish")
	var plumes := view.find_children("*", "CPUParticles3D", true, false)
	_check(snuffed and not hearth.lit and not plumes.is_empty() and _heard == ["snuff.ogg"],
		"Extinguishing the hearth creates smoke and plays one snuff")
	_check(await _crackle_is_quiet(), "Extinguishing the hearth stops its crackle")
	_heard.clear()
	var relit := _use(hearth, &"Light")
	await process_frame
	await process_frame
	_check(relit and hearth.lit and not plumes.any(is_instance_valid)
		and _heard == ["light.ogg"], "Relighting the hearth clears its smoke and plays one ignition")
	_check(await _wait_for_crackle(), "Relighting the hearth restarts its crackle")
	if not _check(_walk(Vector2i.ZERO) and await _crackle_is_quiet(),
			"Walking away silences the hearth while it remains lit"):
		return
	if not _check(_walk(hearth.action_cells(&"Extinguish")[0]) and await _wait_for_crackle(),
			"Returning to the lit hearth restores the nearby crackle"):
		return
	if not _check(_use(hearth, &"Extinguish"), "Extinguish the hearth before taking a snapshot"):
		return
	var saved := _game.manager.snapshot()
	_heard.clear()
	if not _check(_game.manager.restore(saved).is_empty(), "Restore an Ashwick snapshot near the extinguished hearth"):
		return
	hearth = _game.yard.targets_by_id.get(COTTAGE_FIRE) as LightFixture
	view = _fixture_view(hearth)
	_check(hearth and not hearth.lit and view and await _crackle_is_quiet()
		and view.find_children("*", "CPUParticles3D", true, false).is_empty() and _heard.is_empty(),
		"Restoring an extinguished hearth leaves it quiet without replaying smoke or snuff")
	if hearth and view:
		await _examine_fireplace(hearth, view, COLD_DISCOVERY, false)
		await _examine_fireplace(hearth, view, COLD_OBSERVATION, false)
	_check(hearth and _use(hearth, &"Light") and await _wait_for_crackle(),
		"The restored fireplace can be lit and crackles again")
	if hearth:
		await _examine_after_unload(hearth)


func _examine_fireplace(hearth: LightFixture, view: LightView, expected: String, touch: bool) -> void:
	var mode := "Portrait hold" if touch else "Mouse right-click"
	var state := "lit" if hearth.lit else "extinguished"
	var label := mode + " on the " + state + " hearth"
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(320, 568) if touch else Vector2i(1280, 720)
	_game._walk_to(HEARTH_START)
	if not _check(_settle_at(HEARTH_START) and HEARTH_START not in hearth.action_cells(&"Examine"),
			label + " starts out of reach"):
		return
	await physics_frame
	await process_frame
	var pick = null
	var point := Vector2.INF
	for height in [0.45, 0.75, 1.2]:
		var center := hearth.center
		var aim := Vector3(center.x, _game.ground.height_at(center) + height, center.y)
		point = _game.camera.unproject_position(aim)
		if root.get_visible_rect().has_point(point):
			pick = _game._pick(point)
			if pick and pick.primary == hearth:
				break
	if not _check(pick != null and pick.primary == hearth, label + " uses the real fireplace pick"):
		return
	var lit := hearth.lit
	var discovered := hearth.discovered
	var stairs := _game.yard.targets_by_id.get(&"cellar_steps") as Passage
	var primary := &"Extinguish" if lit else &"Light"
	var before := _game.manager.snapshot()
	var resolved := _resolution_count
	var voices := _crackle_players()
	var crackle := voices[0].get_stream_playback() if voices.size() == 1 else null
	var plumes := view.find_children("*", "CPUParticles3D", true, false)
	_heard.clear()
	if not touch:
		Inputs.hover(root, point)
		_game._update_hint(pick)
		_check(_game.hud.action_hint.visible and _game.hud.action_hint.text == "%s fireplace" % primary
			and _game._notice.is_empty() and resolved == _resolution_count and _game.manager.snapshot() == before,
			label + " hover only shows the primary action hint")
	if touch:
		Inputs.touch(root, point, true)
		for tick in 37:
			await physics_frame
		Inputs.touch(root, point, false)
	else:
		Inputs.click(root, point, MOUSE_BUTTON_RIGHT)
	for frame in 4:
		await process_frame
	var menu := _game.hud.action_menu
	var buttons := menu.find_children("*", "Button", true, false)
	var expected_buttons := [String(primary), "Examine"]
	if discovered and not lit:
		expected_buttons.append("Pull lever")
	if not _check(menu.visible and buttons.map(func(button: Button) -> String: return button.text) == expected_buttons
			and not _game.walk.is_moving() and resolved == _resolution_count
			and root.get_visible_rect().encloses(menu.get_global_rect())
			and _game._notice.is_empty() and _game.manager.snapshot() == before,
			label + " menu preserves the primary action and reveals no observation"):
		menu.hide()
		return
	var button: Vector2 = buttons[1].get_global_rect().get_center()
	if touch:
		# Parse contacts so the menu receives Godot's emulated mouse events.
		for down in [true, false]:
			var tap := InputEventScreenTouch.new()
			tap.position = button
			tap.pressed = down
			Input.parse_input_event(tap)
			await process_frame
	else:
		Inputs.click(root, button)
	_advance(2)
	_check(_game.walk.is_moving() and resolved == _resolution_count and _game._notice.is_empty(),
		label + " starts an approach before producing feedback")
	for tick in 180:
		if not _game.walk.is_moving():
			break
		_advance(1)
	_advance(10)
	var arrival := _game.walk.tile
	var after := _game.manager.snapshot()
	_check(not menu.visible and not _game.walk.is_moving() and arrival in [Vector2i(-13, 0), Vector2i(-12, 0)]
		and _game.walk.direction == Vector2i.UP and _resolution_count == resolved + 1 and _last_target == hearth
		and _last_action == &"Examine" and _last_success and _last_message == expected
		and _game.hud.action_hint.visible and _game.hud.action_hint.text == expected,
		label + " reports the observation once after approaching and facing the firebox")
	await process_frame
	var after_voices := _crackle_players()
	var same_crackle := after_voices == voices and voices.size() == (1 if lit else 0)
	if lit and same_crackle:
		same_crackle = crackle != null and voices[0].get_stream_playback() == crackle
	var expected_changes: Dictionary = before.changes.duplicate(true)
	if not lit and not discovered:
		expected_changes[[&"ashwick", &""]][COTTAGE_FIRE]["discovery_id"] = &"ash_lever"
	_check(hearth.discovered == (discovered or not lit) and after.changes == expected_changes
		and stairs and stairs.concealed and after.bag == before.bag,
		label + " records only a first cold discovery and leaves the stairs concealed")
	_check(hearth.lit == lit and _heard.is_empty()
		and same_crackle and view.find_children("*", "CPUParticles3D", true, false) == plumes,
		label + " leaves combustion, smoke and sound unchanged")
	menu.hide()


func _examine_after_unload(hearth: LightFixture) -> void:
	_game._walk_to(HEARTH_START)
	if not _check(_settle_at(HEARTH_START), "Return outside examination reach before replacing the map"):
		return
	var snapshot := _game.manager.snapshot()
	var old_actor := _game.actor
	var before := _resolution_count
	var queued := old_actor.interact(hearth, &"Examine")
	_advance(3)
	var approaching := queued and _game.walk.is_moving() and _resolution_count == before and _game._notice.is_empty()
	if not _check(approaching and _game.manager.restore(snapshot).is_empty(),
			"Replace the live map while the hearth Examine is still pending"):
		return
	_advance(100)
	var current := _game.yard.targets_by_id.get(COTTAGE_FIRE) as LightFixture
	var obsolete := not old_actor.interact(hearth, &"Examine")
	_check(current != null and current != hearth and obsolete and _resolution_count == before and _game._notice.is_empty(),
		"Unloading cancels the queued observation and detaches the original actor")
	_check(current and _use(current, &"Examine") and _last_message == LIT_OBSERVATION,
		"The newly loaded hearth examines once after a fresh command")


func _fixture_view(target: LightFixture) -> LightView:
	for piece in _game.yard.content.values():
		for candidate in piece.views:
			if candidate is LightView and candidate.target == target:
				return candidate
	return null


func _crackle_players() -> Array[AudioStreamPlayer3D]:
	var playing: Array[AudioStreamPlayer3D] = []
	for voice: AudioStreamPlayer3D in _game.find_children("*", "AudioStreamPlayer3D", true, false):
		if voice.playing and not voice.stream_paused and voice.stream and voice.stream.resource_path == FIREPLACE_CRACKLE:
			playing.append(voice)
	return playing


func _wait_for_crackle() -> bool:
	for frame in 180:
		_game._place_player(_game.walk.position)
		var players := _crackle_players()
		if players.size() == 1 and players[0].has_stream_playback():
			var voice := players[0]
			var stream := voice.stream as AudioStreamOggVorbis
			return voice.bus == &"Ambience" and stream and stream.loop
		if frame % 20 == 0:
			OS.delay_usec(1000)
		await process_frame
	return false


func _crackle_is_quiet() -> bool:
	# Check across frames so a stale request cannot start after travel or restore.
	await process_frame
	for frame in 12:
		if not paused:
			_game._place_player(_game.walk.position)
		await process_frame
		if not _crackle_players().is_empty():
			return false
	return true


func _check_reversals(target: Target, open_sound: String, close_sound: String, label: String,
		seat_from: float, seat_until: float) -> void:
	_heard.clear()
	if not _check(_use(target, &"Open", true, 1) and _heard == [open_sound], label + " starts one opening cue"):
		return
	var opening := _live_voice(open_sound)
	var open_onset := _cue_level(opening, 0.0, 0.035)
	_check(open_onset >= -36.0,
		label + " has an audible opening attack in the first 35 ms (%.1f dBFS)" % open_onset)
	if target is Chest:
		# The lid reaches its open stop around 50 ms before the simulation finishes the swing.
		var stop_level := _cue_level(opening, Chest.LID_TIME - 0.07, 0.04)
		var late_level := _cue_level(opening, Chest.LID_TIME, 0.10)
		_check(stop_level >= -26.0 and stop_level >= late_level + 3.0,
			label + " has a clear impact at the open stop (%.1f vs %.1f dBFS)" % [stop_level, late_level])
	_advance(5)
	var progress := float(target.get("progress"))
	_check(progress > 0.0 and progress < 1.0 and opening and opening.playing
		and _use(target, &"Close", true, 1) and not opening.playing and _live_voice(close_sound)
		and _heard == [open_sound, close_sound], label + " replaces an opening cue when reversed mid-swing")
	_advance(24)
	if not _check(is_zero_approx(float(target.get("progress"))) and _use(target, &"Open", true, 1),
			label + " seats and can be reopened"):
		return
	_advance(24)
	_heard.clear()
	if not _check(_use(target, &"Close", true, 1) and _heard == [close_sound], label + " starts one closing cue"):
		return
	var closing := _live_voice(close_sound)
	var close_onset := _cue_level(closing, 0.0, 0.035)
	var seat := _cue_level(closing, seat_from, seat_until - seat_from)
	_check(close_onset >= -36.0,
		label + " has an audible closing attack in the first 35 ms (%.1f dBFS)" % close_onset)
	_check(seat >= -26.0 and seat >= close_onset + 3.0,
		label + " has a stronger sound at contact (%.1f dBFS)" % seat)
	_advance(9 if target is Chest else 5)
	progress = float(target.get("progress"))
	var can_reverse := progress > 0.0 and progress < 1.0 and closing and closing.playing
	# Read the starting position before the mixer advances the new cue.
	AudioServer.lock()
	var reversed := can_reverse and _use(target, &"Open", true, 1)
	var reopened := _live_voice(open_sound)
	var offset := reopened.get_playback_position() if reopened else -INF
	AudioServer.unlock()
	_check(reversed and not closing.playing and reopened and _heard == [close_sound, open_sound],
		label + " replaces a closing cue when reversed mid-swing")
	if target is Chest:
		# The lid advances for the current tick before the Open action resolves.
		var expected := Chest.LID_TIME * (target as Chest).progress
		_check(absf(offset - expected) <= 0.01,
			label + " skips to the current lid position when it reopens (%.1f vs %.1f ms)" % [
				offset * 1000.0, expected * 1000.0])
	_advance(24)
	_check(is_equal_approx(float(target.get("progress")), 1.0) and _heard == [close_sound, open_sound],
		label + " reaches open with no stale cue replay")


func _check_lock_cues(target: Target, label: String) -> void:
	for action: StringName in [&"Lock", &"Unlock"]:
		var should_lock := action == &"Lock"
		var sound := "lock.ogg" if should_lock else "unlock.ogg"
		_heard.clear()
		var resolved := _use(target, action, true, 1)
		_check(resolved and target.get("locked") == should_lock and not target.get("is_open")
			and is_zero_approx(float(target.get("progress"))) and _heard == [sound],
			"%s %s starts one cue on resolution and leaves it closed" % [label, action])
		_check_lock_onset(sound, "%s %s" % [label, action])
		if should_lock:
			_check_locked_attempt(target, label)
	if target is Chest:
		_heard.clear()
		_check(_use(target, &"Examine", true, 1) and _heard.is_empty(),
			"Examining the unlocked chest leaves the lock quiet")
	# Release the test voices before the next fixed-step interactions.
	await process_frame


func _check_locked_attempt(target: Target, label: String) -> void:
	_heard.clear()
	var chest := target is Chest
	var action := target.primary_action()
	var resolved := _use(target, action, chest, 1)
	var expected_action := &"Examine" if chest else &"Open"
	var expected_message := "The chest is locked." if chest else "Door locked"
	_check(resolved and action == expected_action and _last_message == expected_message
		and target.get("locked") and not target.get("is_open")
		and is_zero_approx(float(target.get("progress"))) and _heard == ["locked.ogg"],
		"%s %s reports the locked state and rattles once without opening" % [label, action])
	_check_lock_onset("locked.ogg", "%s locked attempt" % label)


func _check_lock_onset(sound: String, label: String) -> void:
	var voice := _live_voice(sound)
	var onset := _cue_level(voice, 0.0, 0.035)
	_check(onset >= -36.0, "%s is audible in the first 35 ms (%.1f dBFS)" % [label, onset])
	if voice:
		voice.stop()
		voice.queue_free()


func _cue_level(voice: AudioStreamPlayer, from_seconds: float, duration: float) -> float:
	if not voice or not voice.stream:
		return -INF
	# Decode the actual cue independently of the test runner's dummy mixer.
	var playback := voice.stream.instantiate_playback()
	playback.start(from_seconds)
	var frames := playback.mix_audio(1.0, roundi(duration * AudioServer.get_mix_rate()))
	playback.stop()
	var energy := 0.0
	for frame in frames:
		energy += frame.length_squared() / 2.0
	return linear_to_db(sqrt(energy / frames.size())) if not frames.is_empty() else -INF


func _enter_cellar() -> bool:
	var stairs := CellarFixture.reveal(_game)
	if not stairs or not await _wait_for_crackle() or not _game.actor.interact(stairs, &"Enter"):
		return false
	for tick in 1800:
		_advance(1)
		if _game.yard.definition.map_id == CELLAR:
			return true
		if tick % 16 == 0:
			await process_frame
	return false


func _chest_and_pickups() -> void:
	var chest := _game.yard.targets_by_id.get(&"stores_chest") as Chest
	if not _check(chest and _walk(chest.action_cells(&"Open")[0]), "Reach the cellar chest from its front"):
		return
	await _check_lock_cues(chest, "Cellar chest")
	# The lid meets the rim around the end of the simulation's swing.
	_check_reversals(chest, "chest_open.ogg", "chest_close.ogg", "Cellar chest",
		Chest.LID_TIME - 0.03, Chest.LID_TIME + 0.02)
	_heard.clear()
	if not _check(_walk(Vector2i(0, 0)) and not _game.items.container and chest.is_open
		and _walk(chest.action_cells(&"Search")[0]) and _use(chest, &"Search")
		and chest.is_open and _game.items.container == chest and _heard.is_empty(),
			"Returning to Search an open chest grants fresh access without repeating a lid cue"):
		return
	await process_frame
	var bag := _game.items.bag
	var items := _game.hud.items
	var detail := items.get_node("Detail") as Label
	var take_all := items.take_all.get_global_rect().get_center()
	Inputs.click(root, take_all)
	_check(chest.contents.used() == 0 and bag.quantity_at(0) == 3 and bag.item_at(1) == &"rope"
		and items.bag.arrivals == PackedInt32Array([0, 1]) and _heard == ["cloth.ogg"],
		"Mixed Take All accents both receiving slots and uses one general pickup sound")
	if not _check(chest.contents.add(&"coins", 11) == 11 and bag.restore(_almost_full()),
			"Prepare a chest stack when only one coin can fit"):
		return
	_heard.clear()
	Inputs.click(root, take_all)
	_check(bag.quantity_at(0) == 9999 and chest.contents.quantity_at(0) == 10
		and items.bag.arrival_strength > 0.0 and detail.text == "Took 1 · Inventory full"
		and _heard == ["coins.ogg"], "Partial Take All accents and counts the one coin that moved")
	Inputs.click(root, take_all)
	_check(bag.quantity_at(0) == 9999 and chest.contents.quantity_at(0) == 10
		and is_zero_approx(items.bag.arrival_strength) and detail.text == "Inventory full"
		and _heard == ["coins.ogg", "full.ogg"], "An immediate zero Take All clears the prior success accent")

	bag.restore(_almost_full())
	_heard.clear()
	_drag(items.container.slot_rect(0).get_center(), items.bag.slot_rect(0).get_center())
	_check(bag.quantity_at(0) == 9999 and chest.contents.quantity_at(0) == 9
		and detail.text == "Moved 1 · 9 left" and _heard == ["coins.ogg"],
		"Dragging into a nearly full matching stack confirms the one coin transferred")
	bag.restore(_empty_bag())
	chest.contents.add(&"chest_key", 1)
	_heard.clear()
	Inputs.click(root, items.container.slot_rect(1).get_center())
	_check(bag.item_at(0) == &"chest_key" and items.bag.arrivals == PackedInt32Array([0])
		and _heard == ["key.ogg"], "Clicking a key in the chest accents the receiving slot and plays its material cue")

	var closed := _use(chest, &"Close")
	var closing := _live_voice("chest_close.ogg")
	var traveled := _game.manager.visit_map(&"asset_map").is_empty()
	_check(closed and closing and traveled and not closing.playing,
		"Travel stops an in-flight chest swing sound")
	if traveled:
		_loose_pickup()


func _loose_pickup() -> void:
	var bag := _game.items.bag
	bag.restore(_empty_bag())
	if not _check(bag.add(&"coins", 8) == 8 and _game.items.drop(0), "Create a loose pickup through the inventory"):
		return
	var coin := _game.world.pick(_game.walk.tile).primary as GroundItem
	if not _check(coin != null and bag.restore(_almost_full()), "Prepare a loose stack when only one coin can fit"):
		return
	var icon := _game.hud.items.backpack
	_heard.clear()
	_check(_use(coin, &"Take") and coin.contents.quantity_at(0) == 7 and bag.quantity_at(0) == 9999
		and icon.self_modulate != Color.WHITE and _heard == ["coins.ogg"],
		"Partial loose Take accents the backpack and leaves the uncollected coins in place")
	_check(_use(coin, &"Take", false) and coin.contents.quantity_at(0) == 7 and bag.quantity_at(0) == 9999
		and icon.self_modulate == Color.WHITE and _heard == ["coins.ogg", "full.ogg"],
		"An immediate full-bag refusal clears the prior backpack accent")
	_game.hud.effects_volume.value = 0.0
	bag.restore(_empty_bag())
	_heard.clear()
	var taken := _use(coin, &"Take")
	_game.hud.effects_volume.value = 80.0
	_advance(30)
	_check(taken and bag.quantity_at(0) == 7 and not _game.world.has_target(coin)
		and _heard.is_empty(), "Muted Take removes one stack and unmuting does not replay its cue")


func _empty_bag() -> Array:
	var slots: Array = []
	slots.resize(_game.items.bag.capacity)
	return slots


func _almost_full() -> Array:
	var slots := _empty_bag()
	slots[0] = [&"coins", 9998]
	for slot in range(1, slots.size()):
		slots[slot] = [&"rope", 1]
	return slots


func _live_voice(file: String) -> AudioStreamPlayer:
	for node in _cues.get_children():
		var voice := node as AudioStreamPlayer
		if voice and voice.playing and voice.stream and voice.stream.resource_path.get_file() == file:
			return voice
	return null


func _hear(node: Node) -> void:
	var voice := node as AudioStreamPlayer
	if voice and voice.stream:
		_heard.append(voice.stream.resource_path.get_file())


func _resolved(target: Target, action: StringName, result: Target.Result) -> void:
	_resolution_count += 1
	_last_target = target
	_last_action = action
	_last_success = result.success
	_last_message = result.message


func _use(target: Target, action: StringName, success := true, limit := 480) -> bool:
	var before := _resolution_count
	_game.actor.interact(target, action)
	for tick in limit:
		if _resolution_count != before:
			break
		_advance(1)
	return (_resolution_count == before + 1 and _last_target == target
		and _last_action == action and _last_success == success)


func _walk(tile: Vector2i) -> bool:
	return _game.actor.move_to(tile) and _settle_at(tile)


func _settle_at(tile: Vector2i) -> bool:
	for tick in 600:
		if not _game.walk.is_moving():
			return _game.walk.tile == tile
		_advance(1)
	return false


func _advance(count: int) -> void:
	for tick in count:
		_game.manager.stream()
		_game._physics_process(STEP)
		_game._place_player(_game.walk.position)


func _drag(source: Vector2, dest: Vector2) -> void:
	Inputs.mouse_button(root, source, MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.position = dest
	motion.global_position = dest
	motion.relative = dest - source
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	Inputs.mouse_button(root, dest, MOUSE_BUTTON_LEFT, false)


func _check(ok: bool, label: String) -> bool:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return ok
