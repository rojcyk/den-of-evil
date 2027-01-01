extends PanelContainer
## Only lightweight catalog IDs and names live in the HUD.

const Catalog := preload("res://game/world/map_catalog.gd")
const SettingsSlider := preload("res://game/ui/settings_slider.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")

signal chosen(id: StringName, entrance: StringName)

@onready var header: WindowHeader = $Rows/Header/Drag
@onready var close: Button = $Rows/Header/Close
@onready var _scroll: ScrollContainer = $Rows/Scroll
@onready var _choices: VBoxContainer = $Rows/Scroll/Choices
@onready var _error: Label = $Rows/Error

var left_edge: float
var _buttons: Dictionary[StringName, Button] = {}
var _row_buttons: Dictionary[StringName, Button] = {}
var _preview_titles: Dictionary[StringName, Label] = {}


func _ready() -> void:
	_scroll.scroll_deadzone = SettingsSlider.SCROLL_DEADZONE
	header.panel = self
	header.dragged.connect(func(origin: Vector2) -> void: header.place(origin, left_edge))
	get_viewport().size_changed.connect(_fit)
	_error.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	_error.minimum_size_changed.connect(_fit)
	_choices.minimum_size_changed.connect(_fit)
	visibility_changed.connect(_fit)


func populate(catalog: Catalog) -> void:
	var surfaces := catalog.surface_destinations()
	for previews in [false, true]:
		var first := true
		for id in surfaces:
			var file := surfaces[id]
			if file.rows_entrance.is_empty() == previews:
				continue
			if first:
				_section(tr("Previews") if previews else tr("Surface"))
				first = false
			if previews:
				_preview(file)
			else:
				_choice(id, file.title)
				for entrance in file.destinations:
					_choice(id, file.destinations[entrance], entrance)
	var first_dungeon := true
	for id in catalog.dungeons:
		var link := catalog.dungeons[id]
		if not link or not link.listed:
			continue
		if first_dungeon:
			_section(tr("Dungeons"))
			first_dungeon = false
		_choice(id, link.title)


func _section(title: String) -> void:
	var label := Label.new()
	label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	label.theme_type_variation = &"MapSection"
	label.text = title
	label.uppercase = true
	label.custom_minimum_size.y = 28
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_choices.add_child(label)


func _choice(id: StringName, title: String, entrance: StringName = &"") -> void:
	var button := Button.new()
	var key := entrance if not entrance.is_empty() else id
	button.name = key
	button.mouse_filter = MOUSE_FILTER_PASS
	button.theme_type_variation = &"MapChoice"
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 44
	button.pressed.connect(chosen.emit.bind(id, entrance))
	_choices.add_child(button)
	_buttons[key] = button
	var status := Label.new()
	status.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	status.name = "Status"
	status.mouse_filter = MOUSE_FILTER_IGNORE
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status.offset_right = -14
	button.add_child(status)


func _preview(file: MapFile) -> void:
	# Keep Scene and Rows together when they wrap beneath a long title.
	var line := HFlowContainer.new()
	line.name = file.map_id
	_choices.add_child(line)
	var title := Label.new()
	title.text = file.title
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(title)
	_preview_titles[file.map_id] = title
	var actions := HBoxContainer.new()
	line.add_child(actions)
	if not file.preview_action.is_empty():
		_buttons[file.map_id] = _jump(actions, file)
	_row_buttons[file.map_id] = _jump(actions, file, file.rows_entrance)


func _jump(parent: Control, file: MapFile, entrance: StringName = &"") -> Button:
	var button := Button.new()
	button.name = file.preview_action if entrance.is_empty() else "Rows"
	button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	button.mouse_filter = MOUSE_FILTER_PASS
	button.theme_type_variation = &"ToolbarButton"
	button.text = tr(file.preview_action) if entrance.is_empty() else tr("Rows")
	button.custom_minimum_size = Vector2(70, 44)
	button.pressed.connect(chosen.emit.bind(file.map_id, entrance))
	parent.add_child(button)
	return button


func set_current(current: StringName) -> void:
	for id in _preview_titles:
		_preview_titles[id].theme_type_variation = &"AccentLabel" if id == current else &""
	for id in _buttons:
		if _preview_titles.has(id):
			continue
		var button := _buttons[id]
		button.disabled = id == current
		var status: Label = button.get_node("Status")
		status.text = tr("Current") if button.disabled else "›"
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
