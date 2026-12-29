extends AudioListener3D
## Only the listener's active area owns voices and timers. Adjacent regions
## can share a scene path without restarting the wind or the wait for a call.

signal listening(point: Vector3)
signal loop_loaded(path: String, recording: AudioStream)

const Music := preload("res://game/audio/music.gd")
const AmbientSound := preload("res://game/audio/ambient_sound.gd")
const SHELTER_GAIN := 0.4

@export var music: Music
var _path := ""
var _enabled := true
var _sheltered := false
var _pending := ""
var _area: Node
var _fade: Tween
var _last_point := Vector3.INF
var _loop_paths: Array[String] = []


func _ready() -> void:
	make_current()
	set_process(false)
	get_window().focus_exited.connect(func() -> void: process_mode = PROCESS_MODE_DISABLED)
	get_window().focus_entered.connect(func() -> void: process_mode = PROCESS_MODE_INHERIT)


func set_area(path: String) -> void:
	path = ResourceUID.ensure_path(path)
	if _path != path:
		_path = path
		_refresh()


func set_enabled(enabled: bool) -> void:
	if _enabled != enabled:
		_enabled = enabled
		if not enabled:
			_last_point = Vector3.INF
			listening.emit(Vector3.INF)
		_refresh()


func follow(point: Vector3, view: Basis, sheltered: bool) -> void:
	# Hear the room from the traveller, with stereo aligned to the orbit.
	var ears := point + Vector3.UP * 1.1
	global_transform = Transform3D(view, ears)
	if _enabled and ears != _last_point and music.accepts_events():
		_last_point = ears
		listening.emit(ears)
	if _sheltered != sheltered:
		_sheltered = sheltered
		if _area:
			_fade_to_room(1.0)


func refresh_sources() -> void:
	# A prop became audible while the listener was standing still.
	_last_point = Vector3.INF


func request_loop(path: String) -> void:
	if path in _loop_paths or not ResourceLoader.exists(path, "AudioStream"):
		return
	if ResourceLoader.load_threaded_request(path, "AudioStream") == OK:
		if _loop_paths.is_empty():
			get_tree().process_frame.connect(_collect_loops)
		_loop_paths.append(path)


func _collect_loops(closing := false) -> void:
	# A prop can leave the tree while its recording is still loading.
	for path in _loop_paths.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if not closing and status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_loop_paths.erase(path)
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var recording := ResourceLoader.load_threaded_get(path) as AudioStream
			if recording and not closing:
				loop_loaded.emit(path, recording)
	if _loop_paths.is_empty():
		get_tree().process_frame.disconnect(_collect_loops)


func _refresh() -> void:
	if _area:
		_fade.kill()
		remove_child(_area)
		_area.queue_free()
		_area = null
	set_process(_enabled and not _path.is_empty() and _pending.is_empty())


func _process(_delta: float) -> void:
	# Share the web gesture gate with music, independent of the music slider.
	if not music.accepts_events():
		return
	set_process(false)
	if ResourceLoader.exists(_path, "PackedScene") and ResourceLoader.load_threaded_request(_path, "PackedScene") == OK:
		_pending = _path
		get_tree().process_frame.connect(_collect)


func _collect(closing := false) -> void:
	# Collect even after mute, pause or departure. Never install a stale scene.
	var status := ResourceLoader.load_threaded_get_status(_pending)
	if not closing and status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	get_tree().process_frame.disconnect(_collect)
	var path := _pending
	_pending = ""
	var scene: PackedScene
	if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		scene = ResourceLoader.load_threaded_get(path) as PackedScene
	if closing:
		return
	if not _enabled or _path != path or not music.accepts_events():
		_refresh()
	elif scene:
		_area = scene.instantiate()
		add_child(_area)
		_fade_to_room(2.0)


func _fade_to_room(seconds: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	var gain := SHELTER_GAIN if _sheltered else 1.0
	for voice: AmbientSound in _area.get_children():
		_fade.tween_property(voice, "room_gain", gain, seconds)


func _exit_tree() -> void:
	if not _loop_paths.is_empty():
		_collect_loops(true)
	if not _pending.is_empty():
		_collect(true)
