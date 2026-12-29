extends Node
## A location supplies the underlying score. Requests may replace a phrase,
## take the next opening, or leave space for the world.

const Score := preload("res://game/audio/music_score.gd")
const Schedule := preload("res://game/audio/music_schedule.gd")
const LOAD_AHEAD := 2.0

var _quiet := Score.new()
var schedule := Schedule.new(PackedStringArray(), _quiet)
var _locked := OS.has_feature("web")
var _gain := 1.0
var _wait := 0.0
var _fade_in := 1.0
var _tail_level := 1.0
var _transition := 0.0
var _last_path := ""
var _pending := ""
var _retired := ""
var _queued := ""
var _requested_fade := -1.0
var _silencing := 0.0

@onready var _lead: AudioStreamPlayer = $A
@onready var _tail: AudioStreamPlayer = $B


func _ready() -> void:
	set_process(false)
	set_process_input(_locked)
	get_window().focus_exited.connect(func() -> void: process_mode = PROCESS_MODE_DISABLED)
	get_window().focus_entered.connect(func() -> void: process_mode = PROCESS_MODE_INHERIT)


func _input(event: InputEvent) -> void:
	if event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton
			or event is InputEventScreenTouch or event is InputEventJoypadButton):
		_locked = false
		set_process_input(false)
		_start()


func accepts_events() -> bool:
	return can_process() and not _locked


func set_score(score: Score) -> void:
	if not score:
		score = _quiet
	if score == schedule.score:
		# Adjacent areas may share a score, but not pending event requests.
		if not _queued.is_empty():
			_cancel_load()
			_queued = ""
			_requested_fade = -1.0
		return
	var available := PackedStringArray()
	for file in score.tracks:
		var path := ResourceUID.ensure_path(file)
		if not available.has(path) and ResourceLoader.exists(path, "AudioStream"):
			available.append(path)
	# Keep the old recording just long enough to fade into the new area.
	# A shared recording can finish without restarting from its first note.
	if _lead.playing and not get_tree().paused:
		_cancel_load()
		_queued = ""
		_silencing = 0.0
		schedule = Schedule.new(available, score)
		if available.is_empty():
			request_silence(0.0)
		elif schedule.contains(_last_path):
			schedule.next_track(_last_path)
			_transition = schedule.transition_seconds()
			_requested_fade = -1.0
		else:
			_requested_fade = 2.0
		return
	_stop()
	_last_path = ""
	schedule = Schedule.new(available, score)
	_start()


func set_music_volume(linear_gain: float) -> void:
	_gain = clampf(linear_gain, 0.0, 1.0)
	if _gain == 0.0:
		_stop()
	elif not is_processing():
		_start()


func _start() -> void:
	if not _locked and _gain > 0.0 and schedule.has_tracks():
		_wait = schedule.entrance_seconds()
		set_process(true)


## An immediate request can interrupt a rest. Let the cue finish, then leave
## a full rest before returning to the location's score.
func request_track(path: String, fade_seconds := 2.0) -> void:
	path = ResourceUID.ensure_path(path)
	if path == _last_path and _lead.playing and _silencing <= 0.0:
		return
	if _queue(path):
		_requested_fade = maxf(0.1, fade_seconds)
		_silencing = 0.0


## A routine event can wait for the next musical opening, including any rest.
func queue_track(path: String) -> void:
	path = ResourceUID.ensure_path(path)
	if path == _last_path or _requested_fade >= 0.0:
		return
	if schedule.contains(path) and not schedule.has_turn(path):
		return
	if _queue(path):
		_requested_fade = -1.0


func _queue(path: String) -> bool:
	if _locked or _gain == 0.0 or path.is_empty():
		return false
	if not ResourceLoader.exists(path, "AudioStream"):
		return false
	if _pending != path:
		_cancel_load()
	_queued = path
	set_process(true)
	return true


func request_silence(seconds: float) -> void:
	if _locked or _gain == 0.0:
		return
	_cancel_load()
	_queued = ""
	_requested_fade = -1.0
	_wait = maxf(0.0, seconds)
	_silencing = 1.0 if _lead.stream or _tail.stream else 0.0
	set_process(true)


func _process(delta: float) -> void:
	if _silencing > 0.0:
		var factor := maxf(0.0, 1.0 - delta / _silencing)
		_silencing -= delta
		_lead.volume_linear *= factor
		_tail.volume_linear *= factor
		if _silencing <= 0.0:
			_clear_voices()
		return
	if _requested_fade >= 0.0:
		_prepare_next(0.0)
		return

	# Only rests use frame time. Follow the audio clock for both envelopes
	# so a late frame cannot shorten a phrase or cause cumulative drift.
	if _lead.stream and not _lead.playing:
		_clear_voices()
		_wait = maxf(0.0, _transition)
	if _lead.stream:
		var position := _lead.get_playback_position()
		var phase := minf(1.0, position / _fade_in) * PI / 2.0
		_lead.volume_linear = _gain * sin(phase)
		if _tail.stream:
			_tail.volume_linear = _gain * _tail_level * cos(phase)
			if not _tail.playing or position >= _fade_in:
				_tail.stream = null
		if _transition <= 0.0:
			_prepare_next(_lead.stream.get_length() - position + _transition)
	else:
		_wait -= delta
		_prepare_next(_wait)


func _prepare_next(until_start: float) -> void:
	if until_start > LOAD_AHEAD or not _retired.is_empty():
		return
	if _pending.is_empty():
		_pending = schedule.peek_track() if _queued.is_empty() else _queued
		if _pending.is_empty():
			if until_start <= 0.0:
				_stop()
			return
		if ResourceLoader.load_threaded_request(_pending, "AudioStream") != OK:
			_pending = ""
			_stop()
			return
	if until_start > 0.0:
		return
	var status := ResourceLoader.load_threaded_get_status(_pending)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var path := _pending
	_pending = ""
	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_stop()
		return
	var stream := ResourceLoader.load_threaded_get(path) as AudioStream
	if not stream:
		_stop()
		return
	_play(stream, path)


func _play(stream: AudioStream, path: String) -> void:
	# A second interrupt during a crossfade keeps the stronger of the two
	# voices for its outgoing tail. Never allocate a third voice.
	if not _tail.playing or (_lead.playing and _lead.volume_linear >= _tail.volume_linear):
		var incoming := _tail
		_tail = _lead
		_lead = incoming
	_tail_level = minf(1.0, _tail.volume_linear / _gain)
	_fade_in = _requested_fade if _requested_fade >= 0.0 else schedule.rng.randf_range(1.0, 3.0)
	if _tail.playing:
		var remaining := _tail.stream.get_length() - _tail.get_playback_position()
		_fade_in = maxf(0.1, minf(remaining, _requested_fade) if _requested_fade >= 0.0 else remaining)
	_last_path = path
	var in_score := schedule.contains(path)
	if in_score:
		schedule.next_track(path)
	if in_score and _requested_fade < 0.0:
		_transition = schedule.transition_seconds()
	else:
		_transition = schedule.rest_seconds()
	_queued = ""
	_requested_fade = -1.0
	_lead.stream = stream
	_lead.volume_linear = 0.0
	_lead.play()


func _cancel_load() -> void:
	if _pending.is_empty():
		return
	# Collect the obsolete read even while muted or paused. Keep just one
	# request in flight so rapid changes can't build a backlog of streams.
	_retired = _pending
	_pending = ""
	get_tree().process_frame.connect(_drain_load)


func _drain_load(closing := false) -> void:
	var status := ResourceLoader.load_threaded_get_status(_retired)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not closing:
		return
	if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(_retired)
	_retired = ""
	get_tree().process_frame.disconnect(_drain_load)


func _clear_voices() -> void:
	_lead.stream = null
	_tail.stream = null


func _stop() -> void:
	set_process(false)
	_cancel_load()
	_clear_voices()
	_silencing = 0.0
	_queued = ""
	_requested_fade = -1.0
	_wait = 0.0
	if not schedule.has_tracks():
		_last_path = ""


func _exit_tree() -> void:
	_stop()
	if not _retired.is_empty():
		_drain_load(true)
