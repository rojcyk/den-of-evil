extends Node
## Issue one world command per gesture. Godot still routes emulated mouse events to UI.

const WorldPick := preload("res://game/world/world_pick.gd")

signal selected(target: WorldPick, screen: Vector2, context: bool)

const TAP_SLOP := 12.0

var pick: Callable
var _touch: InputEventScreenTouch
var _tap: InputEventScreenTouch
var _target: WorldPick

@onready var _hold: Timer = $Hold


func _ready() -> void:
	_hold.timeout.connect(_show_context)
	get_window().focus_exited.connect(cancel)
	get_viewport().size_changed.connect(cancel)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		cancel()


func cancel() -> void:
	_hold.stop()
	_touch = null
	_tap = null
	_target = null


func cancel_region(rect: Rect2i) -> void:
	if _target and _target.uses_region(rect):
		cancel()


func _unhandled_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event == _tap:
		selected.emit(_target, event.position, false)
		cancel()
	elif not event.is_pressed():
		return
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		selected.emit(pick.call(event.position), event.position, event.button_index == MOUSE_BUTTON_RIGHT)
	elif event is InputEventScreenTouch and event.index == 0:
		# The camera may follow a walk during a long press. Retain the target,
		# then choose the action from its current state when the gesture resolves.
		_touch = event
		_target = pick.call(event.position)
		_hold.start()
	else:
		return
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	# Also cancel drags that move over UI before their release.
	if not _touch:
		return
	if event is InputEventScreenDrag and event.position.distance_to(_touch.position) > TAP_SLOP:
		cancel()
	elif event is InputEventScreenTouch:
		if (not event.pressed and not event.canceled and event.index == _touch.index
				and event.position.distance_to(_touch.position) <= TAP_SLOP):
			# Only dispatch a release that survives GUI handling.
			_hold.stop()
			_tap = event
			_touch = null
		else:
			cancel()


func _show_context() -> void:
	selected.emit(_target, _touch.position, true)
	cancel()
