extends AudioStreamPlayer3D
## A streamed prop owns the voice. Only load its loop within earshot.

const Ambience := preload("res://game/audio/ambience.gd")

@export_file("*.ogg") var sound: String
var _rng := RandomNumberGenerator.new()
var _near := false
var _listener: Ambience


func _ready() -> void:
	_listener = get_viewport().get_audio_listener_3d() as Ambience
	if _listener:
		_listener.listening.connect(_listen)
		_listener.loop_loaded.connect(_start)
		_listener.refresh_sources()
		visibility_changed.connect(_check_visible)
		get_window().focus_exited.connect(func() -> void: process_mode = PROCESS_MODE_DISABLED)
		get_window().focus_entered.connect(func() -> void: process_mode = PROCESS_MODE_INHERIT)


func _check_visible() -> void:
	if is_visible_in_tree():
		_listener.refresh_sources()
	else:
		_silence()


func _listen(point: Vector3) -> void:
	# A replaced map leaves the tree before its deferred deletion.
	if not is_inside_tree():
		return
	var near := is_visible_in_tree() and global_position.distance_squared_to(point) < max_distance * max_distance
	if near == _near:
		return
	if not near:
		_silence()
		return
	_near = true
	_listener.request_loop(sound)


func _start(path: String, recording: AudioStream) -> void:
	if stream or not _near or sound != path or not is_inside_tree():
		return
	if not can_process():
		_near = false
		_listener.refresh_sources()
		return
	stream = recording
	play(_rng.randf_range(0.0, stream.get_length()))


func _silence() -> void:
	_near = false
	stop()
	stream = null
