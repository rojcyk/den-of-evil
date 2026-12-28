extends CanvasLayer
## The HUD remains interactive while Settings pauses the world.

const ActionMenu := preload("res://game/ui/action_menu.gd")

signal preferences_changed
signal settings_opened

@export_file("*.cfg") var settings_path := "user://settings.cfg"

@onready var gear: Button = $Gear
@onready var panel: PanelContainer = $Settings
@onready var grid_toggle: Button = %Grid
@onready var fps_counter: Button = %FpsCounter
@onready var route_line: Button = %RouteLine
@onready var action_menu: ActionMenu = $ActionMenu
@onready var action_hint: Label = $ActionHint

var _config := ConfigFile.new()
var _last_fps := -1


func _ready() -> void:
	_config.load(settings_path)
	_bind(grid_toggle, "grid", _config.get_value("display", "debug_overlay", OS.is_debug_build()))
	_bind(fps_counter, "fps_counter", true)
	_bind(route_line, "route_line", true)
	$FPS.visible = fps_counter.button_pressed
	gear.draw.connect(_draw_gear)
	gear.toggled.connect(_set_open)
	%Close.pressed.connect(_close_settings)


func _bind(button: Button, key: String, default_value: bool) -> void:
	button.button_pressed = _config.get_value("display", key, default_value)
	button.toggled.connect(_save_option.bind(key))


func _save_option(enabled: bool, key: String) -> void:
	_config.set_value("display", key, enabled)
	var result := _config.save(settings_path)
	if result != OK:
		push_warning("Could not save display settings: " + error_string(result))
	$FPS.visible = fps_counter.button_pressed
	preferences_changed.emit()


func _set_open(open: bool) -> void:
	if open:
		action_menu.hide()
		action_hint.hide()
		settings_opened.emit()
	$Backdrop.visible = open
	panel.visible = open
	get_tree().paused = open


func _close_settings() -> void:
	gear.button_pressed = false


func _unhandled_input(event: InputEvent) -> void:
	if panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_settings()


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
	var color := Color("ffce88") if gear.button_pressed else Color("dce5eb")
	for i in 8:
		var ray := Vector2.RIGHT.rotated(TAU * i / 8.0)
		gear.draw_line(center + ray * 7, center + ray * 11.5, color, 4, true)
	gear.draw_arc(center, 7.0, 0, TAU, 48, color, 4, true)
