extends CanvasLayer
## The HUD remains interactive while Settings pauses the world.

const ActionMenu := preload("res://game/ui/action_menu.gd")
const InventoryView := preload("res://game/ui/inventory_view.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")

signal preferences_changed
signal settings_opened

@export_file("*.cfg") var settings_path := "user://settings.cfg"

@onready var gear: Button = $Gear
@onready var panel: PanelContainer = $Settings
@onready var settings_header: WindowHeader = $Settings/Rows/Header/Drag
@onready var grid_toggle: Button = %Grid
@onready var fps_counter: Button = %FpsCounter
@onready var route_line: Button = %RouteLine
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
	gear.draw.connect(_draw_gear)
	gear.toggled.connect(_set_open)
	items.opened.connect(action_menu.hide)
	settings_header.panel = panel
	settings_header.dragged.connect(_place_settings)
	get_viewport().size_changed.connect(_fit_settings)
	_bind_window(settings_header, "settings_position")
	_bind_window(items.layout.bag_header, "inventory_position")
	_bind_window(items.layout.chest_header, "container_position")
	items.layout.prefer_chest = _config.get_value("display", "last_item_window", "") == "container_position"
	items.layout.moved.connect(refresh_status)
	items.bag.visibility_changed.connect(refresh_status)
	items.chest.visibility_changed.connect(refresh_status)
	refresh_status()
	%Close.pressed.connect(_close_settings)


func _bind(button: Button, key: String, default_value: bool) -> void:
	button.button_pressed = _config.get_value("display", key, default_value)
	button.toggled.connect(_save_option.bind(key))


func _bind_window(header: WindowHeader, key: String) -> void:
	header.restore(_config.get_value("display", key, Vector2.INF))
	header.committed.connect(_save_window.bind(key))


func _save_window(origin: Vector2, key: String) -> void:
	if key != "settings_position":
		# If saved rectangles overlap, honor the last one the player moved.
		_config.set_value("display", "last_item_window", key)
		items.layout.prefer_chest = key == "container_position"
	_save_display(origin, key)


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
	$Elevation.visible = %UnevenTerrain.button_pressed and not covered_by_items($Elevation)


func covered_by_items(label: Label) -> bool:
	for window: Panel in [items.bag, items.chest]:
		if window.is_visible_in_tree() and window.get_global_rect().intersects(label.get_global_rect()):
			return true
	return false


func _set_open(open: bool) -> void:
	items.visible = not open
	if open:
		action_menu.hide()
		action_hint.hide()
		settings_opened.emit()
	$Backdrop.visible = open
	panel.visible = open
	_fit_settings()
	get_tree().paused = open


func _fit_settings() -> void:
	if not panel.visible:
		return
	settings_header.cancel()
	var size := get_viewport().get_visible_rect().size
	var width := size.x * 0.8
	if size.y < panel.custom_maximum_size.y + 120.0:
		width = minf(width, size.x - 120.0)
	panel.size = Vector2(width, size.y - 32.0).min(panel.custom_maximum_size)
	var origin := settings_header.preferred
	if origin == Vector2.INF:
		origin = (size - panel.size) / 2.0
	_place_settings(origin)


func _place_settings(origin: Vector2) -> void:
	var limit := get_viewport().get_visible_rect().size - panel.size
	var pos := origin.clamp(Vector2.ZERO, limit).round()
	# Keep the gear available even when a narrow screen leaves no room
	# for a full-width strip beside the modal.
	var corner := gear.get_rect().end + Vector2(6, 6)
	if pos.x < corner.x and pos.y < corner.y:
		if limit.x >= corner.x and (limit.y < corner.y or pos.x >= pos.y):
			pos.x = corner.x
		else:
			pos.y = corner.y
	panel.position = pos


func _close_settings() -> void:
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


func _draw_gear() -> void:
	var center := gear.size / 2
	var color := gear.get_theme_color(&"gear_active" if gear.button_pressed else &"gear")
	for i in 8:
		var ray := Vector2.RIGHT.rotated(TAU * i / 8.0)
		gear.draw_line(center + ray * 7, center + ray * 11.5, color, 4, true)
	gear.draw_arc(center, 7.0, 0, TAU, 48, color, 4, true)
