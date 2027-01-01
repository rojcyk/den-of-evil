extends PanelContainer
## This window owns the entire outfit. No selection outlives the dialog.

const Catalog := preload("res://game/world/previews/equipment_catalog.gd")
const FittingFigure := preload("res://game/characters/fitting_figure.gd")
const Ground := preload("res://game/world/map_ground.gd")
const SettingsSlider := preload("res://game/ui/settings_slider.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")
const FULL_HEIGHT := 2.15
const MAX_ZOOM := 4.0

@onready var header: WindowHeader = $Rows/Header/Drag
@onready var close: Button = $Rows/Header/Close
@onready var turn_left: Button = %TurnLeft
@onready var turn_right: Button = %TurnRight
@onready var reset: Button = %Reset
@onready var _stage: Ground = %Stage
@onready var _camera: Camera3D = %Camera
@onready var _view: SubViewportContainer = %View
@onready var _fields: GridContainer = %Fields

var slots: Dictionary[String, OptionButton] = {}
var figure: Node3D
var _left_edge: float
var _span: float
var _zoom := 1.0


func open(left_edge: float, sun: DirectionalLight3D) -> void:
	_left_edge = left_edge
	header.panel = self
	header.dragged.connect(func(origin: Vector2) -> void: header.place(origin, _left_edge))
	get_viewport().size_changed.connect(_fit)
	$Rows/Body/Scroll.scroll_deadzone = SettingsSlider.SCROLL_DEADZONE
	_view.resized.connect(_frame_figure)
	_view.gui_input.connect(_inspect)
	for group: String in Catalog.GROUPS:
		_add_slot(group)
	turn_left.pressed.connect(_turn.bind(-PI / 4.0))
	turn_right.pressed.connect(_turn.bind(PI / 4.0))
	reset.pressed.connect(_reset)
	_stage.set_process(false)
	var portrait := _camera.get_viewport()
	portrait.msaa_3d = get_viewport().msaa_3d
	portrait.screen_space_aa = get_viewport().screen_space_aa
	# The shared Pixel shader reserves some of its fill for direct light.
	if sun and sun.is_visible_in_tree():
		var lamp := sun.duplicate(0) as DirectionalLight3D
		lamp.shadow_enabled = false
		_stage.add_child(lamp)
	_camera.look_at(Vector3(0, 0.94, 0))
	_refresh()
	show()
	_fit()


func _add_slot(group: String) -> void:
	var label := Label.new()
	var slot: String = Catalog.SLOT_LABELS.get(group, group)
	label.text = slot
	label.theme_type_variation = &"MapSection"
	_fields.add_child(label)
	var choice := OptionButton.new()
	choice.name = slot
	choice.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	choice.get_popup().auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	choice.custom_minimum_size.y = 44
	choice.size_flags_horizontal = SIZE_EXPAND_FILL
	choice.theme_type_variation = &"SettingChoice"
	choice.mouse_filter = MOUSE_FILTER_PASS
	choice.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	choice.alignment = HORIZONTAL_ALIGNMENT_CENTER
	choice.fit_to_longest_item = false
	choice.clip_text = true
	choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	choice.get_popup().theme_type_variation = &"SettingMenu"
	choice.add_item(tr("Default") if group in ["Armor", "Pants", "Boots"] else tr("None"))
	for path: String in Catalog.GROUPS[group]:
		choice.add_item(tr(path.get_file().get_basename().capitalize()))
		choice.set_item_metadata(choice.item_count - 1, path)
	choice.item_selected.connect(_choose.bind(group))
	_fields.add_child(choice)
	slots[group] = choice


func _choose(index: int, group: String) -> void:
	if index > 0:
		if group == "Two-handed":
			slots["One-handed"].select(0)
			slots["Shields"].select(0)
		elif group in ["One-handed", "Shields"]:
			slots["Two-handed"].select(0)
	_refresh()


func _reset() -> void:
	_zoom = 1.0
	figure.rotation.y = PI
	for choice in slots.values():
		choice.select(0)
	_refresh()


func _refresh() -> void:
	var outfit: Dictionary[String, String] = {}
	for group in slots:
		var choice := slots[group]
		if choice.selected > 0:
			outfit[group] = choice.get_selected_metadata()
	var angle := figure.rotation.y if figure else PI
	if figure:
		figure.free()
	figure = FittingFigure.assemble(outfit)
	figure.rotation.y = angle
	_stage.add_child(figure)
	_stage.apply_paint(figure)
	# At full extension a sword tip reaches 1.19 m from the pivot.
	_span = 2.6 if outfit.has("One-handed") or outfit.has("Two-handed") or outfit.has("Shields") else 1.2
	_frame_figure()


func _turn(angle: float) -> void:
	figure.rotate_y(angle)


func _inspect(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION or _view.size.x <= 0.0 or _view.size.y <= 0.0:
		return
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE):
		_turn(TAU * event.relative.x / _view.size.x)
	elif event is InputEventScreenDrag and event.index == 0:
		_turn(TAU * event.relative.x / _view.size.x)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
		var steps: float = event.factor if event.factor > 0 else 1.0
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			steps = -steps
		_zoom = clampf(_zoom * pow(1.2, steps), 1.0, MAX_ZOOM)
		_frame_figure(0.5 - event.position.y / _view.size.y)
		_view.accept_event()


func _frame_figure(focus := 0.0) -> void:
	if _view.size.x <= 0.0:
		return
	# Keep the inspected height under the cursor, with the rotation axis centered.
	var previous := _camera.size
	_camera.size = maxf(FULL_HEIGHT, _span * _view.size.y / _view.size.x) / _zoom
	var limit := maxf(0.0, (FULL_HEIGHT - _camera.size) / 2.0)
	_camera.v_offset = clampf(_camera.v_offset + focus * (previous - _camera.size), -limit, limit)


func _fit() -> void:
	for choice in slots.values():
		choice.get_popup().hide()
	var viewport := get_viewport_rect().size
	var available := viewport - Vector2(_left_edge + 8.0, 16.0)
	$Rows/Body.vertical = available.x < 460.0
	size = available.min(Vector2(880, 600))
	_fields.columns = 1 if size.x < 700.0 else 2
	$Rows/Note.text = tr("Preview only") if size.x < 460.0 or DisplayServer.is_touchscreen_available() \
		else tr("Preview only  ·  Drag to turn  ·  Scroll to zoom")
	var origin := header.preferred if header.preferred != Vector2.INF else (viewport - size) / 2.0
	header.place(origin, _left_edge)
