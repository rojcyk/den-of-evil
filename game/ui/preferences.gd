extends ConfigFile
## One preferences file per HUD, separate from gameplay checkpoints.

const SettingsSlider := preload("res://game/ui/settings_slider.gd")

var _path: String


func _init(path: String) -> void:
	_path = path
	self.load(path)


func apply_language() -> void:
	# Without a supported override, keep Godot's startup locale and English fallback.
	var saved: Variant = get_value("display", "language", "")
	if saved is String and (saved == "en" or saved in TranslationServer.get_loaded_locales()):
		TranslationServer.set_locale(saved)


func store_language(locale: String) -> bool:
	var previous: Variant = get_value("display", "language") if has_section_key("display", "language") else null
	if store(locale, "display", "language") == OK:
		return true
	# Don't let the next unrelated settings write commit a rejected choice.
	set_value("display", "language", previous)
	return false


func store(value: Variant, section: String, key: String) -> Error:
	set_value(section, key, value)
	var result := save(_path)
	if result != OK:
		push_warning("Could not save settings: " + error_string(result))
	return result


func bind_switch(button: CheckButton, key: String, default_value: bool) -> void:
	var saved: Variant = get_value("display", key, default_value)
	button.set_pressed_no_signal(saved if saved is bool else default_value)
	button.toggled.connect(store.bind("display", key))


func bind_slider(slider: SettingsSlider, label: Label, section: String, key: String, unit := "%") -> void:
	var saved: Variant = get_value(section, key, slider.value)
	if (saved is float or saved is int) and is_finite(saved):
		slider.set_value_no_signal(saved)
	var template := tr("{value} px") if unit == " px" else tr("{value}%")
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = template.format({"value": int(slider.value)})
	slider.preview_changed.connect(func(value: float) -> void:
		label.text = template.format({"value": int(value)}))
	slider.adjusted.connect(store.bind(section, key))
