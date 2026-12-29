extends CanvasLayer
## The HUD remains interactive while Settings pauses the world.

const ActionMenu := preload("res://game/ui/action_menu.gd")
const InventoryView := preload("res://game/ui/inventory_view.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")

signal preferences_changed
signal settings_opened

@export_file("*.cfg") var settings_path := "user://settings.cfg"

@onready var _window_left: float = $Strip.get_rect().end.x
@onready var gear: Button = $Gear
@onready var panel: PanelContainer = $Settings
@onready var settings_header: WindowHeader = $Settings/Rows/Header/Drag
@onready var grid_toggle: CheckButton = %Grid
@onready var fps_counter: CheckButton = %FpsCounter
@onready var route_line: CheckButton = %RouteLine
@onready var actor_collision: CheckButton = %ActorCollision
@onready var save_exit: Button = %SaveExit
@onready var save_message: Label = %Message
@onready var save_primary: Button = %SavePrimary
@onready var save_secondary: Button = %SaveSecondary
@onready var action_menu: ActionMenu = $ActionMenu
@onready var action_hint: Label = $ActionHint
@onready var items: InventoryView = $Items

var _config := ConfigFile.new()
var _last_fps := -1


func _ready() -> void:
	_config.load(settings_path)
	_bind(grid_toggle, "grid", _config.get_value("display", "debug_overlay", OS.is_debug_build()))
	_bind(fps_counter, "fps_counter", true)
	_bind(route_line, "route_line", true)
	actor_collision.visible = OS.is_debug_build()
	$Settings/Rows/Options/RouteDivider.visible = actor_collision.visible
	gear.toggled.connect(_set_open)
	items.layout.left_edge = _window_left
	items.opened.connect(action_menu.hide)
	settings_header.panel = panel
	settings_header.dragged.connect(_place_settings)
	get_viewport().size_changed.connect(_fit_settings)
	_bind_window(settings_header, "settings_position")
	_bind_window(items.layout.bag_header, "inventory_position")
	_bind_window(items.layout.container_header, "container_position")
	items.layout.moved.connect(refresh_status)
	items.bag.visibility_changed.connect(refresh_status)
	items.container.visibility_changed.connect(refresh_status)
	refresh_status()
	%Close.pressed.connect(_close_settings)


func _bind(button: CheckButton, key: String, default_value: bool) -> void:
	button.button_pressed = _config.get_value("display", key, default_value)
	button.toggled.connect(_save_option.bind(key))


func _bind_window(header: WindowHeader, key: String) -> void:
	header.restore(_config.get_value("display", key, Vector2.INF))
	header.committed.connect(_save_display.bind(key))


func _save_option(enabled: bool, key: String) -> void:
	_save_display(enabled, key)
	refresh_status()
	preferences_changed.emit()


func _save_display(value: Variant, key: String) -> void:
	_config.set_value("display", key, value)
	var result := _config.save(settings_path)
	if result != OK:
		push_warning("Could not save display settings: " + error_string(result))


func refresh_status() -> void:
	$FPS.visible = fps_counter.button_pressed and not covered_by_items($FPS)
	$Elevation.visible = not covered_by_items($Elevation)


func covered_by_items(label: Label) -> bool:
	for window: Panel in [items.bag, items.container]:
		if window.is_visible_in_tree() and window.get_global_rect().intersects(label.get_global_rect()):
			return true
	return false


func _set_open(open: bool) -> void:
	if not open and $Settings/Rows/SaveStatus.visible:
		gear.set_pressed_no_signal(true)
		return
	items.visible = not open
	if open:
		action_menu.hide()
		action_hint.hide()
		settings_opened.emit()
	$Backdrop.visible = open
	panel.visible = open
	_fit_settings()
	get_tree().paused = open


func show_save_status(title: String, message: String, primary := "", secondary := "") -> void:
	gear.disabled = true
	%Close.hide()
	$Settings/Rows/Header/Drag/Title.text = title
	$Settings/Rows/Options.hide()
	save_message.text = message
	save_primary.text = primary
	save_secondary.text = secondary
	save_primary.visible = not primary.is_empty()
	save_secondary.visible = not secondary.is_empty()
	$Settings/Rows/SaveStatus.show()
	gear.set_pressed_no_signal(true)
	_set_open(true)


func resume_game() -> void:
	if not $Settings/Rows/SaveStatus.visible:
		return
	$Settings/Rows/SaveStatus.hide()
	$Settings/Rows/Options.show()
	$Settings/Rows/Header/Drag/Title.text = "Settings"
	%Close.show()
	gear.disabled = false
	gear.set_pressed_no_signal(false)
	_set_open(false)


func _fit_settings() -> void:
	if not panel.visible:
		return
	settings_header.cancel()
	var size := get_viewport().get_visible_rect().size
	# Center on the viewport when the themed controls fit between equal margins.
	var width := minf(roundf(size.x * 0.8), size.x - 2.0 * _window_left)
	if $Settings/Rows/SaveStatus.visible:
		width = maxf(width, minf(size.x - _window_left - 8.0, 248.0))
	panel.size = Vector2(width, size.y - 32.0).min(panel.custom_maximum_size)
	var origin := settings_header.preferred
	if origin == Vector2.INF:
		origin = (size - panel.size) / 2.0
	_place_settings(origin)


func _place_settings(origin: Vector2) -> void:
	settings_header.place(origin, _window_left)


func _close_settings() -> void:
	if not gear.disabled:
		gear.button_pressed = false


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_settings()
	elif items.bag.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		items.dismiss()


func _exit_tree() -> void:
	if is_instance_valid(panel) and panel.visible:
		get_tree().paused = false


func _process(_delta: float) -> void:
	var fps := int(Engine.get_frames_per_second())
	if fps != _last_fps:
		$FPS.text = "%d FPS" % fps
		_last_fps = fps
