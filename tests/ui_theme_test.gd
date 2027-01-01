extends SceneTree
## Run with Godot --headless --path . --script res://tests/ui_theme_test.gd.

const HUD := preload("res://game/ui/hud.gd")
const GraphicsFixture := preload("res://tests/graphics_fixture.gd")
const HUDScene := preload("res://game/ui/hud.tscn")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var theme_path: String = ProjectSettings.get_setting("gui/theme/custom", "")
	var theme := load(theme_path) as Theme if not theme_path.is_empty() else null
	_check(theme != null, "The project loads an editable native Theme")
	if theme == null:
		quit(1)
		return

	var hud := HUDScene.instantiate() as HUD
	hud.settings_path = "user://den-of-evil-theme-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(hud)
	var frame := hud.panel.get_theme_stylebox(&"panel")
	_check(theme.has_stylebox(&"panel", hud.panel.theme_type_variation)
		and frame == theme.get_stylebox(&"panel", hud.panel.theme_type_variation),
		"Settings gets its frame from the project Theme")
	_check(hud.action_menu.get_theme_stylebox(&"panel") == frame
		and hud.items.bag.get_theme_stylebox(&"panel") == frame
		and hud.items.inventory.get_theme_stylebox(&"panel") == frame
		and hud.items.container.get_theme_stylebox(&"panel") == frame,
		"Settings, the action menu, Bag, Inventory and Chest use the same frame")
	_check(frame is StyleBoxFlat and frame.shadow_size == 0,
		"The shared window frame has no shadow")

	var settings_title: Label = hud.get_node("Settings/Rows/Header/Drag/Title")
	var title_size := theme.get_font_size(&"font_size", settings_title.theme_type_variation)
	var title_color := settings_title.get_theme_color(&"font_color")
	_check(theme.has_font_size(&"font_size", settings_title.theme_type_variation)
		and settings_title.get_theme_font_size(&"font_size") == title_size,
		"Settings gets its title typography from the project Theme")
	for title: Label in [hud.action_menu.get_node("Rows/Title"),
			hud.items.bag.get_node("Header/Title"), hud.items.inventory.get_node("Header/Title"),
			hud.items.container.get_node("Header/Title")]:
		_check(title.get_theme_color(&"font_color") == title_color
			and title.get_theme_font_size(&"font_size") == title_size,
			"%s uses the shared window title typography" % title.get_parent().get_path())

	var gear: Button = hud.gear
	var backpack: Button = hud.items.backpack
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		_check(theme.has_stylebox(state, &"ToolbarButton")
			and gear.get_theme_stylebox(state) == theme.get_stylebox(state, &"ToolbarButton")
			and gear.get_theme_stylebox(state) == backpack.get_theme_stylebox(state),
			"Both toolbar buttons use the same project Theme style for %s" % state)
	_check(gear.icon != null, "Settings uses the toolbar button icon for its gear")
	var graphics := GraphicsFixture.plugin(hud.settings_tabs)
	_check(hud.settings_tabs.get_theme_stylebox(&"tab_selected")
		== theme.get_stylebox(&"tab_selected", &"SettingsTabs"),
		"Settings tabs use the shared native Theme")
	_check(graphics.base_brightness.get_theme_stylebox(&"slider")
		== hud.music_volume.get_theme_stylebox(&"slider"),
		"Base brightness and Music use the shared slider style")
	for slider: HSlider in [graphics.occlusion_intensity, graphics.film_intensity,
			graphics.cel_intensity, graphics.outline_thickness]:
		_check(slider.get_theme_stylebox(&"slider") == graphics.base_brightness.get_theme_stylebox(&"slider"),
			"%s shares the Settings slider style" % slider.tooltip_text)
	var anti_aliasing := graphics.anti_aliasing
	_check(anti_aliasing.get_theme_stylebox(&"normal") == theme.get_stylebox(&"normal", &"SettingChoice")
		and anti_aliasing.get_popup().get_theme_stylebox(&"panel") == theme.get_stylebox(&"panel", &"SettingMenu"),
		"The Anti-aliasing selector and its native menu use the shared Theme")
	var checked := theme.get_icon(&"checked", &"SettingSwitch")
	var unchecked := theme.get_icon(&"unchecked", &"SettingSwitch")
	for toggle: Button in [hud.grid_toggle, hud.fps_counter, hud.route_line, hud.player_outline,
			graphics.pixel_textures, graphics.shadows, graphics.light_bloom, graphics.contact_shadows,
			graphics.ambient_occlusion, graphics.film_grain, graphics.cel_shading,
			hud.actor_collision]:
		_check(toggle is CheckButton and toggle.toggle_mode and toggle.focus_mode == Control.FOCUS_ALL
			and checked != null and unchecked != null and checked != unchecked
			and toggle.get_theme_icon(&"checked") == checked and toggle.get_theme_icon(&"unchecked") == unchecked,
			"%s uses the shared native switch icons and can take keyboard focus" % toggle.text)

	var settings_close: Button = hud.get_node("%Close")
	_check(theme.has_font_size(&"font_size", settings_close.theme_type_variation)
		and settings_close.get_theme_font_size(&"font_size") ==
			theme.get_font_size(&"font_size", settings_close.theme_type_variation),
		"Settings Close gets its typography from the project Theme")
	for close: Button in [hud.items.close, hud.items.container_close]:
		_check(close.theme_type_variation == settings_close.theme_type_variation
			and close.get_theme_font_size(&"font_size") == settings_close.get_theme_font_size(&"font_size")
			and close.get_theme_stylebox(&"normal") == settings_close.get_theme_stylebox(&"normal"),
			"%s Close uses the shared close button typography and frame" % close.get_parent().name)

	hud.queue_free()
	await process_frame
	print("UI theme tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
