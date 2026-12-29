extends Camera3D
## Player-centered perspective camera. One pixel of drag is one angular unit.

const PIVOT := Vector3(0, 0.9, 0)
const UNITS_PER_TURN := 2048.0
const RADIANS_PER_UNIT := TAU / UNITS_PER_TURN
const MIN_PITCH := 128.0
const MAX_PITCH := UNITS_PER_TURN / 4.0
const DIRECTIONS := {
	&"camera_orbit_left": Vector2.LEFT,
	&"camera_orbit_right": Vector2.RIGHT,
	&"camera_tilt_up": Vector2.UP,
	&"camera_tilt_down": Vector2.DOWN,
}
const KEY_SPEED := Vector2(600.0, 300.0)
const KEY_RESPONSE := 35.0  # Roughly 20 ms to halve the remaining speed difference.
const DEFAULT_ZOOM := 512.0
const MIN_ZOOM := 128.0
const CLOSE_ZOOM := 896.0
const ZOOM_STEP := 25.0
const MAX_ZOOM := CLOSE_ZOOM + 12.0 * ZOOM_STEP
const DEFAULT_DISTANCE := 10.0
const CLOSE_DISTANCE := DEFAULT_DISTANCE * DEFAULT_ZOOM / CLOSE_ZOOM
const MIN_DISTANCE := DEFAULT_DISTANCE / 4.0
const HERO_SPAN := 2.15  # Vertical world space at the pivot, including headroom.
const FOCAL_LENGTH_PX := DEFAULT_DISTANCE * 72.0

var dragging := false
var _mouse_origin: Vector2
var _previous_mode: Input.MouseMode
var _held: Array[StringName] = []
var _key_velocity := Vector2.ZERO
var _zoom := DEFAULT_ZOOM
var _zoom_limit := MAX_ZOOM
var _saved_yaw := NAN
var _pan: Tween
var _focus_offset := Vector3.ZERO:
	set(value):
		_focus_offset = value
		_update_position()

@onready var _yaw := rotation.y / RADIANS_PER_UNIT
@onready var _pitch := -rotation.x / RADIANS_PER_UNIT


func _ready() -> void:
	get_window().focus_exited.connect(_cancel_input)
	get_viewport().size_changed.connect(_update_field_of_view)
	_update_field_of_view()
	_orbit(Vector2.ZERO)


func _exit_tree() -> void:
	_cancel_input(true)


func set_grid_alignment(enabled: bool) -> void:
	# A map change always starts centred on the new arrival.
	if _pan:
		_pan.kill()
		_focus_offset = Vector3.ZERO
	if enabled:
		if is_nan(_saved_yaw):
			_saved_yaw = _yaw
		_yaw = 0.0
	elif not is_nan(_saved_yaw):
		_yaw = _saved_yaw
		_saved_yaw = NAN
	else:
		return
	_orbit(Vector2.ZERO)


## Ease the view across the short step between the floor and furniture.
## Orbit and zoom can still change while the new pose is already in place.
func ease_from(offset: Vector3) -> void:
	if _pan:
		_pan.kill()
	_focus_offset += offset
	_pan = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pan.tween_property(self, "_focus_offset", Vector3.ZERO, 0.18)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_cancel_input(true)


func _cancel_input(restore_pointer := false) -> void:
	_held.clear()
	_key_velocity = Vector2.ZERO
	_end_drag(restore_pointer)


func _end_drag(restore_pointer := true) -> void:
	if not dragging:
		return
	dragging = false
	Input.mouse_mode = _previous_mode
	# Don't move the desktop pointer over a different application after a focus loss.
	if restore_pointer and get_window().has_focus() and _previous_mode != Input.MOUSE_MODE_CAPTURED:
		var bounds := get_viewport().get_visible_rect().size - Vector2.ONE
		get_viewport().warp_mouse(_mouse_origin.clamp(Vector2.ZERO, bounds))


func _input(event: InputEvent) -> void:
	# Finish gestures even if the pointer has crossed a UI control.
	if not _held.is_empty() and event.is_released():
		for action: StringName in DIRECTIONS:
			if event.is_action_released(action):
				_held.erase(action)
	if not dragging:
		return
	if event is InputEventMouseMotion:
		_orbit(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		if not event.pressed:
			_end_drag()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not current or not event.is_pressed():
		return
	# Only track presses the GUI passed through. Global polling includes UI input.
	for action: StringName in DIRECTIONS:
		if event.is_action_pressed(action, true):
			if not event.is_echo() and action not in _held:
				_held.append(action)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_MIDDLE:
				_key_velocity = Vector2.ZERO
				_mouse_origin = event.position
				_previous_mode = Input.mouse_mode
				dragging = true
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var ticks: float = event.factor if event.factor > 0 else 1.0
				if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					ticks = -ticks
					# Zoom out from the visible view even after a window shrink.
					_zoom = minf(_zoom, _zoom_limit)
				_zoom = clampf(_zoom + ticks * ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)
				_update_position()
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if dragging or (_held.is_empty() and _key_velocity == Vector2.ZERO):
		return
	var target := Vector2.ZERO
	for action in _held:
		target += DIRECTIONS[action] * KEY_SPEED
	# Integrate the speed ramp over this frame so travel is independent of frame rate.
	var previous := _key_velocity
	_key_velocity = target + (previous - target) * exp(-KEY_RESPONSE * delta)
	if _key_velocity.distance_to(target) < 0.5:
		_key_velocity = target
	_orbit(target * delta + (previous - _key_velocity) / KEY_RESPONSE)


func _orbit(motion: Vector2) -> void:
	_yaw = wrapf(_yaw - motion.x, 0.0, UNITS_PER_TURN)
	_pitch = clampf(_pitch + motion.y, MIN_PITCH, MAX_PITCH)
	rotation = Vector3(-_pitch, _yaw, 0) * RADIANS_PER_UNIT
	_update_position()


func _update_position() -> void:
	# The last twelve notches cover equal distances so close-ups stay within easy reach.
	var distance := DEFAULT_DISTANCE * DEFAULT_ZOOM / _zoom
	if _zoom > CLOSE_ZOOM:
		distance = remap(minf(_zoom, _zoom_limit), CLOSE_ZOOM, MAX_ZOOM, CLOSE_DISTANCE, MIN_DISTANCE)
	position = PIVOT + _focus_offset + basis.z * distance


func _update_field_of_view() -> void:
	# A fixed focal length in pixels lets a larger window reveal more of the world.
	var height := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	fov = maxf(1.0, rad_to_deg(2.0 * atan(0.5 * height / FOCAL_LENGTH_PX)))
	# Keep the requested zoom so a larger window restores the close-up.
	var fit := clampf(FOCAL_LENGTH_PX * HERO_SPAN / height, MIN_DISTANCE, CLOSE_DISTANCE)
	_zoom_limit = remap(fit, MIN_DISTANCE, CLOSE_DISTANCE, MAX_ZOOM, CLOSE_ZOOM)
	_update_position()
