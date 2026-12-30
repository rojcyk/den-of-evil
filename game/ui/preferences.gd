extends ConfigFile
## One preferences file per HUD, separate from gameplay checkpoints.

const SettingsSlider := preload("res://game/ui/settings_slider.gd")

var _path: String


func _init(path: String) -> void:
	_path = path
	self.load(path)


func store(value: Variant, section: String, key: String) -> void:
	set_value(section, key, value)
	var result := save(_path)
	if result != OK:
		push_warning("Could not save settings: " + error_string(result))


func bind_switch(button: CheckButton, key: String, default_value: bool) -> void:
	var saved: Variant = get_value("display", key, default_value)
	button.set_pressed_no_signal(saved if saved is bool else default_value)
	button.toggled.connect(store.bind("display", key))


func bind_slider(slider: SettingsSlider, label: Label, section: String, key: String, unit := "%") -> void:
	var saved: Variant = get_value(section, key, slider.value)
	if (saved is float or saved is int) and is_finite(saved):
		slider.set_value_no_signal(saved)
	label.text = "%d" % slider.value + unit
	slider.preview_changed.connect(func(value: float) -> void: label.text = "%d" % value + unit)
	slider.adjusted.connect(store.bind(section, key))
