extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- ashwick_music.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Door := preload("res://game/world/door.gd")
const MusicScene := preload("res://game/audio/music.tscn")
const MusicScore := preload("res://game/audio/music_score.gd")
const Schedule := preload("res://game/audio/music_schedule.gd")
const Cue := preload("res://game/audio/sound_cue.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")

const ASHWICK := &"ashwick"
const ASSET_MAP := &"asset_map"
const CELLAR := &"ashwick_cellar"
const CHAPEL_DOOR := &"chapel_entry"
const COTTAGE_DOOR := &"cottage_entry"
const CELLAR_STAIRS := &"cellar_steps"
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const SCORE := [
	"res://game/audio/ashwick/well.ogg",
	"res://game/audio/ashwick/hearth.ogg",
	"res://game/audio/ashwick/chapel.ogg",
]
const SEED := 722041
const ENTRY_LIMIT := 360
const REST_LIMIT := 4900

var _passed := 0
var _failed := 0
var _folder: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_schedule()
	var assets_ready := _check_assets()
	if assets_ready:
		await _check_playback()
	_folder = ProjectSettings.globalize_path("user://ashwick-music-%d-%d" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate the music settings and game save"):
		if assets_ready:
			await _check_cues()
			await _check_region_and_stairs()
			await _check_dungeon_scores()
			await _check_game()
		_check(_clean(), "Remove the isolated music settings and game save")
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE),
		"Game teardown releases Ashwick's ambient recordings")
	print("Ashwick music tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_schedule() -> void:
	var schedule := Schedule.new(PackedStringArray(SCORE))
	schedule.rng.seed = SEED
	var bag: Array[String] = []
	var orders := {}
	var pairs := {}
	var overlaps := {}
	var rests := {}
	var previous := ""
	var run_length := 0
	var valid_tracks := true
	var valid_runs := true
	for index in 300:
		var track := schedule.next_track()
		valid_tracks = valid_tracks and track in SCORE and not bag.has(track) and track != previous
		if not previous.is_empty():
			pairs[[previous, track]] = true
		previous = track
		bag.append(track)
		if bag.size() == SCORE.size():
			orders[bag.duplicate()] = true
			bag.clear()
		run_length += 1
		var delay := schedule.transition_seconds()
		if delay < 0:
			valid_runs = valid_runs and run_length < 3 and delay >= -8.0 and delay <= -3.0
			overlaps[roundi(-delay)] = true
		else:
			valid_runs = valid_runs and run_length <= 3 and delay >= 20.0 and delay <= 80.0
			rests[roundi(delay)] = true
			run_length = 0
	_check(valid_tracks and pairs.size() == 6 and orders.size() > 2,
		"Shuffled sets use all three cues, allow all six joins, and avoid immediate repeats")
	_check(valid_runs and overlaps.size() >= 2 and rests.size() >= 2,
		"Runs end within three cues and vary both the crossfade and music-free interval")

	schedule = Schedule.new(PackedStringArray(SCORE))
	schedule.rng.seed = SEED
	var heard := schedule.next_track()
	var normal := schedule.peek_track()
	var preferred := ""
	for track: String in SCORE:
		if track != heard and track != normal:
			preferred = track
	_check(schedule.has_turn(preferred) and schedule.next_track(preferred) == preferred
		and not schedule.has_turn(heard) and schedule.next_track(heard).is_empty()
		and schedule.next_track() == normal,
		"A requested score cue can move earlier without repeating an already heard cue")


func _check_assets() -> bool:
	var ready := true
	for path: String in SCORE:
		var stream: AudioStreamOggVorbis
		if ResourceLoader.exists(path):
			stream = ResourceLoader.load(path, "AudioStreamOggVorbis", ResourceLoader.CACHE_MODE_IGNORE)
		ready = _check(stream != null and stream.get_length() > 0.0 and not stream.loop,
			"%s imports as a finite, non-looping music stream" % path.get_file()) and ready
	return ready


func _check_playback() -> void:
	var score := load("res://game/audio/ashwick/score.tres") as MusicScore
	if not _check(score != null and score.tracks.size() == SCORE.size()
			and SCORE.all(func(path: String) -> bool: return score.tracks.has(path)),
			"Ashwick's score references all three shipped cues"):
		return
	var music = MusicScene.instantiate()
	root.add_child(music)
	music.set_score(score)
	music.schedule.rng.seed = SEED
	await _frames(90)
	_check(_players(music).is_empty(), "An Ashwick entrance waits before starting a cue")
	if _check(await _wait_for_count(music, 1, ENTRY_LIMIT), "The score begins playing after the entrance delay"):
		var active := _players(music)[0]
		music.set_score(score)
		_check(active.playing, "Locations sharing a score keep the current cue playing")

	var overlapped := false
	var rested := false
	for index in 8:
		var first := await _wait_for_count(music, 1, REST_LIMIT)
		if not first:
			break
		var outgoing := _players(music)[0]
		outgoing.seek(outgoing.stream.get_length() - 2.5)
		var overlap := await _wait_for_count(music, 2, 80, true)
		if overlap:
			var incoming: AudioStreamPlayer
			for voice in _players(music):
				if voice != outgoing:
					incoming = voice
			var before_in := incoming.volume_linear
			var before_out := outgoing.volume_linear
			if not overlapped:
				var before_position := outgoing.get_playback_position()
				paused = true
				await _frames(12)
				_check(incoming.stream_paused and outgoing.stream_paused and is_equal_approx(incoming.volume_linear, before_in)
					and is_equal_approx(outgoing.volume_linear, before_out)
					and absf(outgoing.get_playback_position() - before_position) < 0.1,
					"Pausing during a crossfade freezes both cues and the mix")
				paused = false
			await _mix_frames(50)
			var handles_pause := not incoming.stream_paused and not outgoing.stream_paused
			if not overlapped:
				_check(handles_pause, "Resuming a crossfade unpauses both cues")
				root.focus_exited.emit()
				await _frames(2)
				var suspended := incoming.stream_paused and outgoing.stream_paused
				root.focus_entered.emit()
				await _frames(2)
				_check(suspended and not incoming.stream_paused and not outgoing.stream_paused,
					"Window focus changes suspend and resume both cues")
			overlapped = overlapped or (incoming.stream != outgoing.stream
				and incoming.volume_linear > before_in and outgoing.volume_linear < before_out)
			# Retire the outgoing voice without waiting for a full song.
			outgoing.seek(outgoing.stream.get_length() - 0.012)
			if not await _wait_for_count(music, 1, 200, true):
				break
		else:
			outgoing.seek(outgoing.stream.get_length() - 0.012)
			if not await _wait_for_count(music, 0, 200, true):
				break
			if not rested:
				paused = true
				await _frames(REST_LIMIT)
				_check(_players(music).is_empty(), "The music-free timer stays paused while the world is paused")
				paused = false
			await _frames(60)
			rested = rested or (_players(music).is_empty() and await _wait_for_count(music, 1, REST_LIMIT))
		if overlapped and rested:
			break
	_check(overlapped, "Live Godot audio players overlap different cues with opposing fades")
	_check(rested, "A run finishes into silence and starts a fresh cue after the rest")

	music.set_score(null)
	_check(not _players(music).is_empty(), "A quiet region keeps the outgoing note while it fades")
	await _frames(90)
	_check(_released(music), "The fade into a quiet region releases the active audio resources")
	var missing := MusicScore.new()
	missing.tracks = PackedStringArray(["res://tests/missing-cue.ogg"])
	music.set_score(missing)
	await _frames(ENTRY_LIMIT)
	_check(_released(music), "Entering with unavailable music leaves the players idle")
	await _check_requests(music)
	music.queue_free()
	await process_frame


func _check_requests(music: Node) -> void:
	var score := MusicScore.new()
	score.tracks = PackedStringArray([SCORE[0]])
	score.entrance_seconds = Vector2.ZERO
	score.rest_seconds = Vector2.ONE
	music.set_score(score)
	if not _check(await _wait_for_cue(music, SCORE[0]), "The score can restart after an unavailable cue"):
		return
	music.request_track(SCORE[1], 0.5)
	_check(await _wait_for_cue(music, SCORE[1]), "A specific track can interrupt the score on demand")

	music.request_silence(2.0)
	music.queue_track(SCORE[2])
	var faded := await _wait_for_count(music, 0, 1200, true)
	await _frames(10)
	_check(faded and _players(music).is_empty(), "A queued cue waits through a requested music-free interval")
	if _check(await _wait_for_cue(music, SCORE[2]), "The queued track starts when the requested rest ends"):
		var cue := _players(music)[0]
		cue.seek(cue.stream.get_length() - 0.012)
		_check(await _wait_for_count(music, 0, 200, true) and await _wait_for_cue(music, SCORE[0]),
			"Finishing the temporary cue resumes the underlying score after a rest")

	music.queue_track(SCORE[1])
	music.set_score(null)
	await _frames(ENTRY_LIMIT)
	_check(_released(music), "Removing the score clears queued requests from the old location")
	music.request_track(SCORE[2])
	_check(await _wait_for_cue(music, SCORE[2]), "A temporary track can play in a location with no score")
	music.set_score(null)
	_check(_players(music).size() == 1, "An unscored seam preserves the active event track")
	music.request_silence(30.0)
	await _frames(90)
	music.request_track(ResourceUID.id_to_text(ResourceLoader.get_resource_uid(SCORE[2])))
	music.queue_track(SCORE[0])
	_check(await _wait_for_cue(music, SCORE[2]),
		"An urgent repeat by resource UID can break silence, even with a subsequent routine event")


func _check_cues() -> void:
	var game := _mount()
	var music := game.get_node("Music")
	var cues := game.get_node("Cues")
	if not _check(game.phase == Game.Phase.PLAYING and game.yard.destination_id() == ASHWICK,
			"Start in Ashwick for live sound cues"):
		await _unmount(game)
		return
	var effects: Array[String] = []
	cues.child_entered_tree.connect(func(node: Node) -> void:
		var voice := node as AudioStreamPlayer
		if voice and voice.stream:
			effects.append(voice.stream.resource_path.get_file()))
	var chapel = game.yard.targets_by_id[CHAPEL_DOOR]
	chapel.locked = true
	game.actor.interact(chapel, &"Open")
	for tick in 270:
		game.manager.advance(1.0 / 60.0)
	_check(not chapel.is_open and effects == ["locked.ogg"] and music._queued.is_empty(),
		"A locked door plays one refusal and requests no opening sound or theme")
	effects.clear()
	chapel.locked = false
	game.actor.interact(chapel, &"Open")
	for tick in 270:
		game.manager.advance(1.0 / 60.0)
	var latch := cues.get_child(cues.get_child_count() - 1) as AudioStreamPlayer if not effects.is_empty() else null
	_check(chapel.is_open and effects == ["oak_latch.ogg"] and latch and latch.playing
		and latch.bus == &"Effects", "A successful chapel Open plays the latch exactly once")
	if _check(await _wait_for_cue(music, SCORE[2]), "The chapel requests its theme at the next musical opening"):
		var active := _players(music)[0]
		var track := active.stream
		game.actor.interact(chapel, &"Close")
		for tick in 6:
			game.manager.advance(1.0 / 60.0)
		game.actor.interact(chapel, &"Open")
		game.manager.advance(1.0 / 60.0)
		_check(chapel.is_open and active.playing and active.stream == track and not active.stream_paused,
			"Reversing the chapel door lets the active music continue")
	game.hud.gear.button_pressed = true
	await _frames(3)
	cues.trigger(&"Open", COTTAGE_DOOR)
	_check(cues.get_child_count() == 0, "Pausing drops old effects and rejects stale events")
	game.hud.music_volume.value = 0.0
	game.hud.gear.button_pressed = false
	var cottage = game.yard.targets_by_id[COTTAGE_DOOR]
	game.actor.move_to(cottage.tile - cottage.facing)
	for tick in 360:
		game.manager.advance(1.0 / 60.0)
	_check(cottage.is_open and cues.get_child_count() == 1 and _released(music),
		"Walking through the cottage door automatically plays one latch with music off")
	game.hud.effects_volume.value = 0.0
	_check(is_zero_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(&"Effects")))
		and AudioServer.get_bus_send(AudioServer.get_bus_index(&"Combat")) == &"Effects",
		"The effects slider controls the shared parent of category buses")
	game.hud.music_volume.value = 70.0
	await _frames(2)
	cues.trigger(&"Open", COTTAGE_DOOR)
	_check(cues.get_child_count() == 0 and await _wait_for_cue(music, SCORE[1]),
		"Muting effects leaves music requests active")
	var quiet := Cue.new()
	quiet.event = &"Aftermath"
	quiet.music_action = Cue.MusicAction.SILENCE
	quiet.silence_seconds = 10.0
	var urgent := Cue.new()
	urgent.event = &"Encounter"
	urgent.music_action = Cue.MusicAction.INTERRUPT
	urgent.track = SCORE[0]
	cues.set_cues([quiet, urgent] as Array[Cue])
	cues.trigger(quiet.event)
	await _frames(100)
	_check(_released(music), "A silence event fades active music out")
	cues.trigger(urgent.event)
	_check(await _wait_for_cue(music, SCORE[0]), "An urgent event breaks the rest")
	var new_score := MusicScore.new()
	new_score.tracks = PackedStringArray([SCORE[2]])
	music.set_score(new_score)
	_check(await _wait_for_cue(music, SCORE[2]) and _players(music).size() == 2,
		"Travel between two scored areas crossfades instead of cutting the current note")
	game.hud.effects_volume.value = 80.0
	var asset_map := game.yard.MAPS.definition_for(ASSET_MAP)
	var item := Placement.new()
	item.id = &"audio_pickup"
	item.kind = Placement.Kind.GROUND_ITEM
	item.tile = Vector2i(0, 1)
	item.item_id = &"chest_key"
	asset_map.placements.append(item)
	if not _check(game.manager.visit_map(ASSET_MAP).is_empty(), "Travel from Ashwick to the quiet Asset Map"):
		asset_map.placements.erase(item)
		await _unmount(game)
		return
	cues.trigger(urgent.event)
	await _frames(ENTRY_LIMIT)
	_check(_released(music) and cues.get_child_count() == 0, "Old area rules cannot trigger after travel")
	var pickup := Cue.new()
	pickup.event = &"Take"
	pickup.source = item.id
	pickup.sound = "res://game/audio/ashwick/oak_latch.ogg"
	cues.set_cues([pickup] as Array[Cue])
	var key = game.yard.targets_by_id.get(pickup.source)
	if _check(key != null, "The fixture puts a collectable key in the Asset Map aisle"):
		game.actor.interact(key, &"Take")
		for tick in 240:
			if not game.yard.targets_by_id.has(pickup.source):
				break
			game.manager.advance(1.0 / 60.0)
		_check(not game.yard.targets_by_id.has(pickup.source) and cues.get_child_count() == 1,
			"A successful pickup still matches the source ID after removing the item from the map")
		cues.set_cues([] as Array[Cue])
		_check(cues.get_child_count() == 1 and cues.get_child(0).playing,
			"A confirmed one-shot can finish across a change of region rules")
	asset_map.placements.erase(item)
	await _unmount(game)


func _check_region_and_stairs() -> void:
	var game := _mount()
	var music := game.get_node("Music")
	if not _check(game.phase == Game.Phase.PLAYING and game.yard.destination_id() == ASHWICK,
			"Start in Ashwick for region and cellar cue checks"):
		await _unmount(game)
		return
	var saved := game.manager.snapshot()
	var first_wood_tile := Vector2i(33, 7)
	saved.location[3] = first_wood_tile + Vector2i.LEFT
	if not _check(game.manager.restore(saved).is_empty(), "Prepare the commons side of the east wood boundary"):
		await _unmount(game)
		return
	var next_region := game.ground.entries[&"east_wood"]
	var arrival := Cue.new()
	arrival.event = &"EnterRegion"
	arrival.source = next_region.id
	arrival.music_action = Cue.MusicAction.INTERRUPT
	arrival.track = SCORE[0]
	var opened := Cue.new()
	opened.event = &"Open"
	opened.sound = "res://game/audio/ashwick/oak_latch.ogg"
	var original := next_region.audio_cues
	next_region.audio_cues = [arrival, opened]
	var loot := game.world.spawn_loot(game.world.surface.at(first_wood_tile), [[&"coins", 1]])
	game.actor.interact(loot, &"Open")
	for tick in 60:
		game._physics_process(1.0 / 60.0)
	next_region.audio_cues = original
	_check(game.walk.tile == first_wood_tile and game.get_node("Cues").get_child_count() == 1
		and await _wait_for_cue(music, SCORE[0]), "Arrival and action on the same tick use the east wood cues")

	var commons := game.ground.entries[&"commons"]
	var stairs := Cue.new()
	stairs.event = &"Enter"
	stairs.source = CELLAR_STAIRS
	stairs.music_action = Cue.MusicAction.INTERRUPT
	stairs.track = SCORE[1]
	original = commons.audio_cues
	commons.audio_cues = [stairs] as Array[Cue]
	saved = game.manager.snapshot()
	saved.location[3] = game.yard.entrances[&"cellar_return"]
	var restored := game.manager.restore(saved).is_empty()
	commons.audio_cues = original
	if not _check(restored, "Prepare the landing beside the cottage cellar stairs"):
		await _unmount(game)
		return
	var revealed := CellarFixture.reveal(game)
	if not _check(revealed and game.actor.interact(revealed, stairs.event), "Reveal the hatch and request cellar entry"):
		await _unmount(game)
		return
	for frame in 900:
		if game.yard.definition.map_id == CELLAR:
			break
		if frame % 20 == 0:
			OS.delay_usec(1000)
		await process_frame
	_check(game.yard.definition.map_id == CELLAR and await _wait_for_cue(music, SCORE[1]),
		"A committed stair cue takes effect after entering the cellar")
	await _unmount(game)


func _check_dungeon_scores() -> void:
	var game := _mount()
	var music := game.get_node("Music")
	var heard: Array[String] = []
	var previews := [&"undercroft", &"massacre", &"abandoned_crypt", &"dirty_cave"]
	for id in previews:
		if not _check(game.manager.visit_map(id).is_empty(), "Enter %s for its score" % id):
			break
		var score := game.yard.definition.music
		if not _check(score and score.tracks.size() == 2 and music.schedule.score == score,
				"%s selects its own pair of recordings" % id):
			break
		if not _check(await _wait_for_count(music, 1, ENTRY_LIMIT), "%s starts after its entrance delay" % id):
			break
		var first := _players(music)[0].stream.resource_path
		var second: String = music.schedule.peek_track()
		if not _check(first in score.tracks and second in score.tracks and first != second,
				"%s schedules the other piece before repeating" % id):
			break
		for path in [first, second]:
			if path == second:
				music.request_track(second, 0.25)
			if not _check(await _wait_for_cue(music, path), "%s plays on the Music bus" % path.get_file()):
				break
			var stream := load(path) as AudioStreamOggVorbis
			_check(stream and not stream.loop and stream.get_length() > score.overlap_seconds.y
				and path not in SCORE and path not in heard, "%s is a distinct, finite recording" % path.get_file())
			heard.append(path)
		_check(game.manager.visit_map(ASSET_MAP).is_empty(), "Leave %s for the quiet gallery" % id)
		await _frames(ENTRY_LIMIT)
		_check(_released(music), "Both %s voices release after travel" % id)
	await _unmount(game)
	_check(heard.size() == previews.size() * 2 and await AudioFixture.wait_for_release(self, heard),
		"All dungeon streams are released after leaving the previews")


func _check_game() -> void:
	var game := _mount()
	var music := game.get_node_or_null("Music")
	if not _check(game.phase == Game.Phase.PLAYING and game.yard.destination_id() == ASHWICK
			and music != null and game.manager.visit_map(ASSET_MAP).is_empty(),
			"The main game can leave its starting map for the quiet Asset Map"):
		await _unmount(game)
		return
	await _frames(ENTRY_LIMIT)
	_check(_released(music), "The Asset Map stays quiet beyond Ashwick's entrance delay")
	var entered := game.manager.visit_map(ASHWICK).is_empty()
	if not _check(entered and await _wait_for_count(music, 1, ENTRY_LIMIT),
			"A committed map change starts the Ashwick score in the main game"):
		await _unmount(game)
		return

	var active := _players(music)[0]
	_check(active.bus == &"Music" and AudioServer.get_bus_index(&"Music") > 0,
		"Ashwick uses a dedicated music bus")
	_click(game.hud.gear)
	await _frames(2)
	_check(paused and game.hud.panel.visible and active.stream_paused,
		"Opening Settings pauses the playing cue")
	game.hud.music_volume.grab_focus()
	_press_key(KEY_HOME)
	_check(game.hud.music_volume.value == 0.0, "The music slider can be set to zero with the keyboard")
	_press_key(KEY_ESCAPE)
	await _frames(ENTRY_LIMIT)
	_check(not paused and _released(music), "Music at zero releases the current cue and stays off after closing Settings")

	_click(game.hud.gear)
	game.hud.music_volume.grab_focus()
	for step in 11:
		_press_key(KEY_RIGHT)
	var expected_volume: float = game.hud.music_volume.value
	var settings := ConfigFile.new()
	_check(expected_volume > 0.0 and expected_volume < game.hud.music_volume.max_value
		and settings.load(game.hud.settings_path) == OK
		and is_equal_approx(float(settings.get_value("audio", "music_volume", -1.0)), expected_volume),
		"Changing music while paused saves the selected volume immediately")
	_press_key(KEY_ESCAPE)
	_check(await _wait_for_count(music, 1, ENTRY_LIMIT), "Raising the volume starts music again after Settings closes")

	var saved := game.saves.commit(game.manager).is_empty()
	await _unmount(game)
	game = _mount()
	music = game.get_node("Music")
	_check(saved and game.phase == Game.Phase.PLAYING and game.yard.destination_id() == ASHWICK
		and is_equal_approx(game.hud.music_volume.value, expected_volume) and _players(music).is_empty(),
		"Restarting in saved Ashwick restores the volume and begins a fresh score entrance")
	_check(await _wait_for_count(music, 1, ENTRY_LIMIT), "The score plays after a saved Ashwick restart")
	var left := game.manager.visit_map(ASSET_MAP).is_empty()
	await _frames(ENTRY_LIMIT)
	_check(left and _released(music), "The live game releases the score and stays silent after leaving Ashwick")
	await _unmount(game)
	_check(await AudioFixture.wait_for_release(self, SCORE), "The mixer retires all of Ashwick's decoded streams")


func _wait_for_count(music: Node, count: int, limit: int, mix_time := false) -> bool:
	for frame in limit:
		if _players(music).size() == count:
			return true
		if mix_time or frame % 20 == 0:
			# The dummy mixer and background resource loader use wall time.
			OS.delay_usec(1000)
		await process_frame
	return _players(music).size() == count


func _wait_for_cue(music: Node, path: String) -> bool:
	for frame in ENTRY_LIMIT:
		for voice in _players(music):
			if voice.stream and voice.stream.resource_path == path:
				return true
		if frame % 20 == 0:
			OS.delay_usec(1000)
		await process_frame
	return false


func _players(music: Node) -> Array[AudioStreamPlayer]:
	var playing: Array[AudioStreamPlayer] = []
	for voice: AudioStreamPlayer in music.find_children("*", "AudioStreamPlayer", true, false):
		if voice.bus == &"Music" and voice.playing:
			playing.append(voice)
	return playing


func _released(music: Node) -> bool:
	for voice: AudioStreamPlayer in music.find_children("*", "AudioStreamPlayer", true, false):
		if voice.bus == &"Music" and (voice.playing or voice.stream != null):
			return false
	return true


func _mount() -> Game:
	var game := Main.instantiate() as Game
	game.saves.directory = _folder.path_join("save")
	game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	root.size = Vector2i(1280, 720)
	root.add_child(game)
	return game


func _unmount(game: Game) -> void:
	game.queue_free()
	await process_frame
	paused = false


func _click(control: Control) -> void:
	Inputs.click(root, control.get_global_rect().get_center())


func _press_key(keycode: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = down
		root.push_input(event)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _mix_frames(count: int) -> void:
	for frame in count:
		OS.delay_usec(1000)
		await process_frame


func _clean() -> bool:
	var save_folder := _folder.path_join("save")
	if DirAccess.dir_exists_absolute(save_folder):
		for file in DirAccess.get_files_at(save_folder):
			DirAccess.remove_absolute(save_folder.path_join(file))
		DirAccess.remove_absolute(save_folder)
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	return DirAccess.remove_absolute(_folder) == OK


func _check(condition: bool, description: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", description)
	else:
		_failed += 1
		printerr("FAIL ", description)
	return condition
