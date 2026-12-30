extends Node
## The active map owns the rules. Only confirmed events reach this player.

const Cue := preload("res://game/audio/sound_cue.gd")
const Library := preload("res://game/audio/cue_library.gd")
const Music := preload("res://game/audio/music.gd")
const MAX_VOICES := 12

@export var music: Music
var _rules: Dictionary[StringName, Dictionary] = {}
var _defaults: Array[Cue] = []
var _sounds: Dictionary[String, AudioStream] = {}
var _gain := 1.0


func _ready() -> void:
	get_window().focus_exited.connect(_stop_sounds)


func set_cues(cues: Array[Cue], local: Array[Cue] = [], shared: Library = null) -> void:
	# Confirmed one-shots own their short tail even across a region seam.
	_rules.clear()
	if shared:
		_defaults = shared.cues
	else:
		_defaults = []
	for cue in _defaults + cues + local:
		if cue and not cue.event.is_empty():
			_rules.get_or_add(cue.event, {})[cue.source] = cue
	_load_sounds()


func _load_sounds() -> void:
	# Only short effects for the current area. No file reads in action callbacks.
	var sounds: Dictionary[String, AudioStream] = {}
	if _gain > 0.0:
		for by_source in _rules.values():
			for cue: Cue in by_source.values():
				if not cue.sound.is_empty() and ResourceLoader.exists(cue.sound, "AudioStream"):
					sounds[cue.sound] = load(cue.sound) as AudioStream
	_sounds = sounds


func set_effects_volume(gain: float) -> void:
	var muted := _gain == 0.0
	_gain = clampf(gain, 0.0, 1.0)
	var bus := AudioServer.get_bus_index(&"Effects")
	if bus > 0:
		AudioServer.set_bus_volume_linear(bus, _gain)
	if _gain == 0.0:
		_stop_sounds()
		_sounds.clear()
	elif muted:
		_load_sounds()


func stop_swings(instance_id := 0) -> void:
	# Keep only the object's numeric ID on the short-lived player.
	for voice: AudioStreamPlayer in get_children():
		var swing: int = voice.get_meta(&"swing", 0)
		if swing and (not instance_id or instance_id == swing):
			voice.stop()
			voice.queue_free()


func trigger(event: StringName, source: StringName = &"", after_travel := Signal(),
		fallback: StringName = &"", swing_id := 0, skip_seconds := 0.0) -> void:
	if swing_id:
		stop_swings(swing_id)
	if not music.accepts_events():
		return
	# The original action and placement (including a music-only cue) take precedence.
	var by_source: Dictionary = _rules.get(event, {})
	var cue: Cue = by_source.get(source, by_source.get(&""))
	if not cue and _rules.has(fallback):
		by_source = _rules[fallback]
		cue = by_source.get(source, by_source.get(&""))
	if not cue:
		return
	if after_travel.is_null():
		_change_music(cue)
	elif cue.music_action != Cue.MusicAction.KEEP:
		# The stair belongs to the old map, but the new score must be in place
		# before we can queue or interrupt it. Never retain the old world.
		after_travel.connect(_change_music.bind(cue), CONNECT_ONE_SHOT)
	var stream: AudioStream = _sounds.get(cue.sound)
	if not stream or get_child_count() >= MAX_VOICES:
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = cue.bus
	voice.volume_db = cue.volume_db
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	if swing_id:
		voice.set_meta(&"swing", swing_id)
	# Shared swing recordings follow the motion. Custom cues always start at the beginning.
	voice.play(skip_seconds if cue.event == fallback and cue in _defaults else 0.0)


func _change_music(cue: Cue) -> void:
	match cue.music_action:
		Cue.MusicAction.NEXT:
			music.queue_track(cue.track)
		Cue.MusicAction.INTERRUPT:
			music.request_track(cue.track, cue.fade_seconds)
		Cue.MusicAction.SILENCE:
			music.request_silence(cue.silence_seconds)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_stop_sounds()


func _stop_sounds() -> void:
	for voice: AudioStreamPlayer in get_children():
		voice.stop()
		voice.queue_free()
