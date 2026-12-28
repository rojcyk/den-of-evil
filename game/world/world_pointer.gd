extends Node
## Issue one world command per gesture. Godot still routes emulated mouse events to UI.

const WorldPick := preload("res://game/world/world_pick.gd")

signal selected(target: WorldPick, screen: Vector2, context: bool)

const LONG_PRESS := 0.45
const TAP_SLOP := 12.0

var pick: Callable
var _touch: InputEventScreenTouch
var _tap: InputEventScreenTouch
var _target: WorldPick
var _held := 0.0


func _ready() -> void:
	get_window().focus_exited.connect(_cancel)
	get_viewport().size_changed.connect(_cancel)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_cancel()


func _cancel() -> void:
	_touch = null
	_tap = null
	_target = null


func _unhandled_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event == _tap:
		selected.emit(_target, event.position, false)
		_cancel()
	elif not event.is_pressed():
		return
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		selected.emit(pick.call(event.position), event.position, event.button_index == MOUSE_BUTTON_RIGHT)
	elif event is InputEventScreenTouch and event.index == 0:
		# The camera may follow a walk during a long press. Retain the target,
		# then choose the action from its current state when the gesture resolves.
		_touch = event
		_target = pick.call(event.position)
		_held = 0.0
	else:
		return
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	# Also cancel drags that move over UI before their release.
	if not _touch:
		return
	if event is InputEventScreenDrag and event.position.distance_to(_touch.position) > TAP_SLOP:
		_cancel()
	elif event is InputEventScreenTouch:
		if (not event.pressed and not event.canceled and event.index == _touch.index
				and event.position.distance_to(_touch.position) <= TAP_SLOP):
			# Only dispatch a release that survives GUI handling.
			_tap = event
			_touch = null
		else:
			_cancel()


func _physics_process(delta: float) -> void:
	if _touch:
		_held += delta
		if _held >= LONG_PRESS:
			selected.emit(_target, _touch.position, true)
			_cancel()
