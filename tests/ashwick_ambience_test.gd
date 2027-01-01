extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- ashwick_ambience.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Door := preload("res://game/world/door.gd")
const Passage := preload("res://game/world/passage.gd")
const AmbientSound := preload("res://game/audio/ambient_sound.gd")
const MapInstance := preload("res://game/world/map_instance.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")

const ASHWICK := &"ashwick"
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const CELLAR := &"ashwick_cellar"
const CELLAR_SOUNDS := {"Drips": 3, "Joists": 2, "Depths": 1}
const CELLAR_RESONANCE := "res://game/audio/cellar/vault.ogg"
const WIND := AudioFixture.ASHWICK_WIND
const WOLF := AudioFixture.ASHWICK_WOLF
const WIND_CAP_DB := -2.0
const WIND_LULL_MIN_DB := -12.0
const LULL_FRACTION := 0.32
const BREEZE_FRACTION := 0.78
# Allow a full breeze, descent, calm and return with time to spare.
const CYCLE_FRAMES := 55 * 60

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if _check_assets():
		await _check_game()
	print("Ashwick ambience tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_assets() -> bool:
	var ready := true
	for path: String in AudioFixture.ASHWICK_AMBIENCE:
		var stream: AudioStreamOggVorbis
		if ResourceLoader.exists(path):
			stream = ResourceLoader.load(path, "AudioStreamOggVorbis", ResourceLoader.CACHE_MODE_IGNORE)
		ready = _check(stream != null and stream.get_length() > 0.0 and stream.loop == (path == WIND),
			"%s imports with the intended loop setting" % path.get_file()) and ready
	return ready


func _check_game() -> void:
	var folder := ProjectSettings.globalize_path("user://ashwick-ambience-%d-%d" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	if not _check(DirAccess.make_dir_absolute(folder) == OK, "Isolate Ashwick ambience settings"):
		return
	var game := Main.instantiate() as Game
	game.saves.directory = folder
	game.get_node("HUD").settings_path = folder.path_join("settings.cfg")
	root.size = Vector2i(1280, 720)
	root.add_child(game)
	await _exercise(game)
	game.queue_free()
	await process_frame
	paused = false
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE),
		"The dummy mixer releases all of Ashwick's ambience assets")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	_check(DirAccess.remove_absolute(folder) == OK, "Remove the isolated ambience settings")


func _exercise(game: Game) -> void:
	var ambience := game.get_node_or_null("Ambience")
	var quiet := _quiet_destination()
	if not _check(ambience != null and game.phase == Game.Phase.PLAYING and not quiet.is_empty(),
			"Start the main game with an ambience player and a quiet travel destination"):
		return
	var moved := game.yard.destination_id() == quiet or game.manager.visit_map(quiet).is_empty()
	await _frames(90)
	if not _check(moved and ambience.get_child_count() == 0, "A map with no authored ambience stays quiet"):
		return
	if not _check(game.manager.visit_map(ASHWICK).is_empty() and await _wait_until(
			func() -> bool: return _playing_wind(ambience), 360),
			"Entering Ashwick starts a wind bed on the Ambience bus"):
		return
	var wind := ambience.get_node("Outdoors/Wind") as AmbientSound
	var wolf := ambience.get_node_or_null("Outdoors/Wolf") as AudioStreamPlayer
	if not _check(ambience.get_node("Outdoors").get_child_count() == 2 and wolf != null and wolf.bus == &"Ambience",
			"Wind and the lone wolf are Ashwick's only ambience players"):
		return
	var wolf_timer := wolf.get_node_or_null("Timer") as Timer
	if not _check(wolf_timer != null and _waiting(wolf_timer, 240.0, 540.0) and not wolf.playing,
			"The wolf waits 4–9 minutes before its first call"):
		return
	_check(_takes(wolf.stream as AudioStreamRandomizer) == [WOLF], "The howl uses the lone distant wolf recording")

	game.hud.music_volume.value = 0.0
	_check(wind.playing, "Wind continues when the score is muted")
	await _frames(150)
	_check(is_equal_approx(wind.volume_db, WIND_CAP_DB), "The first breeze reaches the authored cap")

	# Shorten the current wait. The real timeout handler still chooses the next wait.
	wolf_timer.start(0.1)
	await _frames(12)
	_check(wind.playing and wolf.playing and _waiting(wolf_timer, 240.0, 540.0)
		and wind.max_polyphony == 1 and wolf.max_polyphony == 1,
		"The wolf howls over the wind and schedules its next call with one voice per player")

	await _check_interruption(game, wind, wolf, false)
	await _check_interruption(game, wind, wolf, true)
	await _check_wind_variation(game, wind)

	# Both directions use the actual cottage door and the player's committed tile.
	await _check_shelter(game, wind)
	await _check_cellar(game, ambience)

	game.hud.music_volume.value = 70.0
	var music := game.get_node("Music")
	var music_playing := func() -> bool:
		for voice: AudioStreamPlayer in music.find_children("*", "AudioStreamPlayer", true, false):
			if voice.playing:
				return true
		return false
	if _check(await _wait_until(music_playing, 360), "The score can play alongside Ashwick's ambience"):
		game.hud.effects_volume.value = 0.0
		await _frames(4)
		_check(ambience.get_child_count() == 0 and music_playing.call(),
			"Muting Effects releases the ambience scene while the music keeps playing")
		game.hud.effects_volume.value = 80.0
		_check(await _wait_until(func() -> bool: return _playing_wind(ambience), 360),
			"Restoring Effects re-enters the current ambience")

	var left := game.manager.visit_map(quiet).is_empty()
	await _frames(90)
	_check(left and ambience.get_child_count() == 0,
		"Leaving Ashwick releases all voices and timers without starting them in a quiet map")


func _check_cellar(game: Game, ambience: Node) -> void:
	var hatch := CellarFixture.reveal(game)
	if not _check(hatch != null and game.actor.interact(hatch, &"Enter"), "Use the cottage hatch"):
		return
	if not _check(await _wait_until(func() -> bool:
		return game.yard.definition.map_id == CELLAR and ambience.has_node("Cellar"), 600),
		"The cellar loads its ambience with Music muted"):
		return
	if not _check(_playing_resonance(ambience) and _waiting_cellar(ambience),
			"The resonance starts at once while the other cellar sounds wait"):
		return

	var resonance := ambience.get_node("Cellar/Resonance") as AmbientSound
	var playback: WeakRef = weakref(resonance.get_stream_playback())
	Inputs.click(root, game.hud.gear.get_global_rect().get_center())
	await _frames(18)
	var held := paused and resonance.stream_paused
	game.hud.gear.button_pressed = false
	await _frames(2)
	_check(held and not paused and _playing_resonance(ambience)
		and playback.get_ref() == resonance.get_stream_playback(),
		"Closing Settings resumes the same resonance playback")

	var paths: Array[String] = [CELLAR_RESONANCE]
	for name: String in CELLAR_SOUNDS:
		var voice := ambience.get_node("Cellar/" + name) as AmbientSound
		var timer := voice.get_node("Timer") as Timer
		var pool := voice.stream as AudioStreamRandomizer
		var takes := _takes(pool)
		var finite: bool = takes.size() == CELLAR_SOUNDS[name]
		if name == "Depths":
			finite = finite and takes == ["res://game/audio/cellar/stone.ogg"]
		for slot in takes.size():
			var stream := pool.get_stream(slot) as AudioStreamOggVorbis
			finite = finite and stream != null and not stream.loop
		_check(finite, "%s has the intended finite takes" % name)
		paths.append_array(takes)
		# Shorten the wait while keeping the real playback and rescheduling code in use.
		timer.start(0.1)
		_check(await _wait_until(func() -> bool: return voice.playing, 30)
			and _waiting(timer, voice.interval.x, voice.interval.y), "%s plays and schedules its next sound" % name)

	game.hud.effects_volume.value = 0.0
	_check(ambience.get_child_count() == 0 and await AudioFixture.wait_for_release(self, paths),
		"Muting Effects downstairs releases the cellar voices, timers and recordings")
	game.hud.effects_volume.value = 80.0
	_check(await _wait_until(func() -> bool: return ambience.has_node("Cellar"), 360)
		and _playing_resonance(ambience) and _waiting_cellar(ambience),
		"Restoring Effects brings back the resonance while the other cellar sounds wait")

	var ladder := game.yard.targets_by_id.get(&"stairs") as Passage
	if not _check(ladder != null and game.actor.interact(ladder, &"Exit"), "Use the cellar ladder"):
		return
	_check(await _wait_until(func() -> bool:
		return game.yard.definition.map_id == ASHWICK and _playing_wind(ambience), 600)
		and not ambience.has_node("Cellar") and await AudioFixture.wait_for_release(self, paths),
		"Returning upstairs restores the outdoor ambience and releases the cellar recordings")


func _playing_resonance(ambience: Node) -> bool:
	var voice := ambience.get_node_or_null("Cellar/Resonance") as AmbientSound
	if not voice or not voice.playing or voice.stream_paused or voice.bus != &"Ambience" \
			or voice.interval != Vector2.ZERO:
		return false
	var stream := voice.stream as AudioStreamOggVorbis
	return stream != null and stream.resource_path == CELLAR_RESONANCE and stream.loop


func _waiting_cellar(ambience: Node) -> bool:
	var cellar := ambience.get_node_or_null("Cellar")
	if cellar == null or ambience.get_child_count() != 1 or cellar.get_child_count() != CELLAR_SOUNDS.size() + 1:
		return false
	for name: String in CELLAR_SOUNDS:
		var voice := cellar.get_node_or_null(name) as AmbientSound
		if not voice or voice.playing or voice.bus != &"Ambience" or voice.interval.x <= 0.0:
			return false
		var timer := voice.get_node_or_null("Timer") as Timer
		if not timer or not _waiting(timer, voice.interval.x, voice.interval.y):
			return false
	return true


func _quiet_destination() -> StringName:
	for id in MapInstance.MAPS.surface_destinations():
		if id == ASHWICK:
			continue
		var definition := MapInstance.MAPS.definition_for(id)
		if definition and definition.ambience_path.is_empty() and definition.regions.all(
				func(region: Resource) -> bool: return region.ambience_path.is_empty()):
			return id
	return &""


func _check_interruption(game: Game, wind: AudioStreamPlayer, wolf: AudioStreamPlayer, lose_focus: bool) -> void:
	var wolf_timer := wolf.get_node("Timer") as Timer
	wolf_timer.start(0.1)
	await _frames(12)
	var was_playing := wolf.playing
	var wolf_wait := wolf_timer.time_left
	if lose_focus:
		root.focus_exited.emit()
	else:
		Inputs.click(root, game.hud.gear.get_global_rect().get_center())
	await _frames(18)
	var held := wind.stream_paused and is_equal_approx(wolf_timer.time_left, wolf_wait) and (lose_focus or paused)
	if lose_focus:
		root.focus_entered.emit()
	else:
		game.hud.gear.button_pressed = false
	await _frames(2)
	var interruption := "Window focus loss" if lose_focus else "Opening Settings"
	_check(held and not paused and wind.playing,
		"%s pauses the wind and wolf timer until play resumes" % interruption)
	_check(was_playing and not wolf.playing, "%s discards the in-progress howl" % interruption)


func _check_wind_variation(game: Game, wind: AmbientSound) -> void:
	# Run the real tweens on fixed frame deltas while the player stands still.
	game.set_process(false)
	game.set_physics_process(false)
	var playback := wind.get_stream_playback()
	var cap := db_to_linear(WIND_CAP_DB)
	var floor_gain := cap * db_to_linear(WIND_LULL_MIN_DB) * 0.9985
	var previous := wind.volume_linear
	var previous_lull := -1
	var recoveries := 0
	var gaps := {}
	var within_cap := true
	var above_floor := true
	var continuous := true
	var smooth := true
	var low := false
	var tested_pause := false
	var froze := false
	for frame in 4 * CYCLE_FRAMES:
		await process_frame
		var gain := wind.volume_linear
		within_cap = within_cap and gain <= cap * 1.0015
		above_floor = above_floor and gain >= floor_gain
		continuous = continuous and wind.playing and wind.get_stream_playback() == playback
		smooth = smooth and absf(gain - previous) < cap * 0.025
		if not tested_pause and gain < previous and gain > cap * 0.35 and gain < cap * 0.65:
			tested_pause = true
			paused = true
			await _frames(90)
			froze = wind.stream_paused and is_equal_approx(wind.volume_linear, gain)
			paused = false
		if not low and gain < cap * LULL_FRACTION:
			if previous_lull >= 0:
				gaps[frame - previous_lull] = true
			previous_lull = frame
			low = true
		elif low and gain > cap * BREEZE_FRACTION:
			low = false
			recoveries += 1
			if recoveries == 4:
				break
		previous = gain
	game.set_physics_process(true)
	game.set_process(true)
	_check(recoveries == 4 and gaps.size() > 1, "The wind lulls and recovers at varying intervals")
	_check(recoveries == 4 and above_floor, "The wind stays above its authored gain floor through every lull")
	_check(within_cap and smooth and continuous, "Wind changes smoothly within its cap on one continuous playback")
	_check(tested_pause and froze and recoveries == 4, "Pausing mid-lull freezes its level and resumes the same envelope")


func _check_shelter(game: Game, wind: AmbientSound) -> void:
	var door := game.yard.targets_by_id.get(&"cottage_entry") as Door
	if not _check(door != null, "Find the authored cottage door for the shelter check"):
		return
	var outside := door.tile + door.facing
	var inside := door.tile - door.facing
	if not _check(await _walk_to(game, outside), "Walk to the cottage entrance"):
		return
	game.set_process(false)
	game.set_physics_process(false)
	var falling := await _wait_until(func() -> bool:
		return wind.variation_gain > 0.35 and wind.variation_gain < 0.55, CYCLE_FRAMES)
	game.set_physics_process(true)
	game.set_process(true)
	var playback := wind.get_stream_playback()
	var observed := [wind.variation_gain, true]
	var floor_fraction := db_to_linear(WIND_LULL_MIN_DB) * 0.9985
	var observe := func() -> void:
		observed[1] = (observed[1] and wind.get_stream_playback() == playback
			and wind.variation_gain >= floor_fraction
			and absf(wind.variation_gain - observed[0]) < 0.02)
		observed[0] = wind.variation_gain
	process_frame.connect(observe)
	var entered := await _walk_to(game, inside)
	await _frames(120)
	var cap := db_to_linear(WIND_CAP_DB)
	# Check the room attenuation at both ends of a live lull.
	game.set_process(false)
	game.set_physics_process(false)
	var reached_lull := await _wait_until(func() -> bool: return wind.variation_gain < LULL_FRACTION, CYCLE_FRAMES)
	var low_mix := is_equal_approx(wind.volume_linear, cap * wind.variation_gain * 0.4)
	var returned := await _wait_until(func() -> bool: return wind.variation_gain > 0.35, CYCLE_FRAMES)
	var recovery_mix := is_equal_approx(wind.volume_linear, cap * wind.variation_gain * 0.4)
	game.set_physics_process(true)
	game.set_process(true)
	_check(falling and entered and wind.playing and reached_lull and returned and low_mix and recovery_mix,
		"The cottage attenuates the same wind bed during both the lull and recovery")
	var exited := await _walk_to(game, outside)
	await _frames(120)
	process_frame.disconnect(observe)
	_check(exited and wind.playing and observed[1] and is_equal_approx(wind.volume_linear, cap * wind.variation_gain),
		"Returning outdoors restores the open-air mix without resetting the wind variation")


func _walk_to(game: Game, tile: Vector2i) -> bool:
	if not game.actor.move_to(tile):
		return false
	for tick in 240:
		if not game.walk.is_moving():
			return game.walk.tile == tile
		await physics_frame
	return false


func _waiting(timer: Timer, minimum: float, maximum: float) -> bool:
	# The observer may reach the timer a few ticks after its interval starts.
	return timer.one_shot and timer.wait_time >= minimum and timer.wait_time <= maximum and timer.time_left > 0.0


func _playing_wind(ambience: Node) -> bool:
	var voice := ambience.get_node_or_null("Outdoors/Wind") as AudioStreamPlayer
	return voice != null and voice.bus == &"Ambience" and voice.playing and voice.stream.resource_path == WIND


func _takes(pool: AudioStreamRandomizer) -> Array[String]:
	var paths: Array[String] = []
	if pool:
		for slot in pool.streams_count:
			var stream := pool.get_stream(slot)
			if stream:
				paths.append(stream.resource_path)
	return paths


func _wait_until(condition: Callable, limit: int) -> bool:
	for frame in limit:
		if condition.call():
			return true
		if frame % 20 == 0:
			# The background resource loader uses wall time.
			OS.delay_usec(1000)
		await process_frame
	return condition.call()


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _check(condition: bool, description: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", description)
	else:
		_failed += 1
		printerr("FAIL ", description)
	return condition
