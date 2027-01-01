extends PanelContainer
## Context is non-modal. A state change dismisses all stale choices at once.

const Interactable := preload("res://game/world/interactable.gd")
const Location := preload("res://game/world/world_location.gd")
const WorldPick := preload("res://game/world/world_pick.gd")

signal chosen(target: Interactable, action: StringName, location: Location)
signal ground_chosen(location: Location)

var _pick: WorldPick
var _origin: Vector2

@onready var _choices: VBoxContainer = $Rows/Scroll/Choices
@onready var _scroll: ScrollContainer = $Rows/Scroll


func _ready() -> void:
	resized.connect(_fit)
	hidden.connect(_dismiss)
	get_viewport().size_changed.connect(_fit)
	get_window().focus_exited.connect(hide)


func cancel_region(rect: Rect2i) -> void:
	if _pick and _pick.uses_region(rect):
		hide()


func show_for(selection: WorldPick, point: Vector2) -> void:
	hide()
	if selection.targets.is_empty():
		return
	_pick = selection
	_origin = point + Vector2(8, 8)
	var multiple := selection.targets.size() > 1
	$Rows/Title.text = tr("Choose action") if multiple else selection.targets[0].display_title()
	for target in selection.targets:
		target.actions_changed.connect(hide)
		target.removed.connect(hide)
		for action in target.actions():
			var label := "%s %s" % [action, target.title.to_lower()] if multiple else String(action)
			_button(label, target.action_caption(action, multiple)).pressed.connect(_choose.bind(target, action))
	if selection.ground:
		_button("Walk here", tr("Walk here")).pressed.connect(_walk)
	_scroll.scroll_vertical = 0
	show()
	_fit()


func _button(id: String, label: String) -> Button:
	var button := Button.new()
	button.name = id
	button.text = label
	button.theme_type_variation = &"MenuAction"
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(144, 44)
	_choices.add_child(button, true)
	return button


func _fit() -> void:
	if not visible:
		return
	var bounds := get_viewport_rect().grow(-8)
	# Reserve the themed frame, title, divider and spacing before fitting choices.
	var available := bounds.size - get_theme_stylebox(&"panel").get_minimum_size()
	available.y -= $Rows.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var content := _choices.get_combined_minimum_size()
	content.x += _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	_scroll.custom_minimum_size = content.min(available.max(Vector2.ZERO))
	reset_size()
	position = _origin.clamp(bounds.position, bounds.end - size)


func _choose(target: Interactable, action: StringName) -> void:
	if visible and action in target.actions():
		var location := _pick.location
		hide()
		chosen.emit(target, action, location)


func _walk() -> void:
	if not visible or not _pick:
		return
	var location := _pick.location
	hide()
	ground_chosen.emit(location)


func _dismiss() -> void:
	for target in _pick.targets:
		target.actions_changed.disconnect(hide)
		target.removed.disconnect(hide)
	_pick = null
	for button in _choices.get_children():
		_choices.remove_child(button)
		button.queue_free()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed and not get_global_rect().has_point(event.position):
			hide()
