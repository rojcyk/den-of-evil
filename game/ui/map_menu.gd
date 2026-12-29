extends PanelContainer
## Only lightweight catalog IDs and names live in the HUD.

const Catalog := preload("res://game/world/map_catalog.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")

signal chosen(id: StringName)

@onready var header: WindowHeader = $Rows/Header/Drag
@onready var close: Button = $Rows/Header/Close
@onready var _scroll: ScrollContainer = $Rows/Scroll
@onready var _choices: VBoxContainer = $Rows/Scroll/Choices
@onready var _error: Label = $Rows/Error

var left_edge: float
var _buttons: Dictionary[StringName, Button] = {}


func _ready() -> void:
	header.panel = self
	header.dragged.connect(func(origin: Vector2) -> void: header.place(origin, left_edge))
	get_viewport().size_changed.connect(_fit)
	_error.minimum_size_changed.connect(_fit)
	visibility_changed.connect(_fit)


func populate(catalog: Catalog) -> void:
	var surfaces := catalog.surface_destinations()
	if not surfaces.is_empty():
		_section("Surface")
		for id in surfaces:
			_choice(id, surfaces[id])
	var first_dungeon := true
	for id in catalog.dungeons:
		var link := catalog.dungeons[id]
		if not link or not link.listed:
			continue
		if first_dungeon:
			_section("Dungeons")
			first_dungeon = false
		_choice(id, link.title)


func _section(title: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"MapSection"
	label.text = title
	label.uppercase = true
	label.custom_minimum_size.y = 28
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_choices.add_child(label)


func _choice(id: StringName, title: String) -> void:
	var button := Button.new()
	button.name = id
	button.theme_type_variation = &"MapChoice"
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 44
	button.pressed.connect(chosen.emit.bind(id))
	_choices.add_child(button)
	_buttons[id] = button
	var status := Label.new()
	status.name = "Status"
	status.mouse_filter = MOUSE_FILTER_IGNORE
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status.offset_right = -14
	button.add_child(status)


func set_current(current: StringName) -> void:
	for id in _buttons:
		var button := _buttons[id]
		button.disabled = id == current
		var status: Label = button.get_node("Status")
		status.text = "Current" if button.disabled else "›"
		status.theme_type_variation = &"MapSection" if button.disabled else &"WindowTitle"


func open() -> void:
	_error.hide()
	_scroll.scroll_vertical = 0
	show()


func show_error(message: String) -> void:
	# A hidden wrapping Label has no width until its first layout pass.
	_error.size.x = _scroll.size.x
	_error.text = message
	_error.show()
	_fit()


func _fit() -> void:
	if not visible:
		return
	header.cancel()
	var viewport := get_viewport_rect().size
	var height := get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	height += _choices.get_combined_minimum_size().y
	size = Vector2(minf(380, viewport.x - left_edge - 8), minf(height, viewport.y - 16))
	var origin := header.preferred if header.preferred != Vector2.INF else (viewport - size) / 2.0
	header.place(origin, left_edge)
