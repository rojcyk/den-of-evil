extends PanelContainer
## A non-modal menu. Choosing an action issues a command, opening the menu does not.

const Door := preload("res://game/world/door.gd")
const LABELS := {
	Door.Action.OPEN: "Open", Door.Action.CLOSE: "Close",
	Door.Action.LOCK: "Lock", Door.Action.UNLOCK: "Unlock",
}

signal chosen(door: Door, action: Door.Action)

var _door: Door
var _origin: Vector2
var _buttons: Dictionary[Door.Action, Button] = {}


func _ready() -> void:
	for action in LABELS:
		var button := Button.new()
		button.name = LABELS[action]
		button.text = LABELS[action]
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(128, 44)
		button.pressed.connect(_choose.bind(action))
		$Rows.add_child(button)
		_buttons[action] = button
	resized.connect(_fit)
	hidden.connect(_dismiss)
	get_viewport().size_changed.connect(_fit)
	get_window().focus_exited.connect(hide)


func show_for(door: Door, point: Vector2) -> void:
	hide()
	_door = door
	_door.actions_changed.connect(hide)
	_origin = point + Vector2(8, 8)
	var actions := door.actions()
	for action in _buttons:
		_buttons[action].visible = action in actions
	$Rows/Title.text = "Locked door" if door.locked else "Door"
	show()
	reset_size()
	_fit()


func _fit() -> void:
	if visible:
		var bounds := get_viewport_rect().grow(-8)
		position = _origin.clamp(bounds.position, bounds.end - size)


func _choose(action: Door.Action) -> void:
	var door := _door
	hide()
	if action in door.actions():
		chosen.emit(door, action)


func _dismiss() -> void:
	_door.actions_changed.disconnect(hide)
	_door = null


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed and not get_global_rect().has_point(event.position):
			hide()
