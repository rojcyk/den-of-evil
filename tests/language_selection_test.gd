extends SceneTree
## Exercise language choices through the real Settings menu and isolated startup.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Inputs := preload("res://tests/viewport_input.gd")
const THEME := preload("res://game/ui/theme/default_theme.tres")
const TEST_LOCALE := "qaa" # Private-use language code.

var _game: Game
var _folder: String
var _settings: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var original := TranslationServer.get_locale()
	_folder = "user://language-selection-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_settings = _folder.path_join("settings.cfg")
	if _check(_seed_preferences(), "Create isolated preferences with an unavailable language"):
		TranslationServer.set_locale("en")
		await _check_startup_and_selection()
	TranslationServer.set_locale(original)
	_clean()
	print("Language selection tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check_startup_and_selection() -> void:
	_mount()
	var choice := _language()
	if not _check(_game.phase == Game.Phase.PLAYING and choice != null,
			"An unavailable saved locale still opens the game with a language selector"):
		await _unmount()
		return
	var available := TranslationServer.get_loaded_locales()
	if not "en" in available:
		available.append("en")
	_check(TranslationServer.get_locale() == "en" and choice.selected >= 0
		and choice.get_item_text(choice.selected) == "English"
		and _item_code(choice, choice.selected) == "en" and choice.item_count == available.size()
		and not _game.hud.grid_toggle.button_pressed,
		"Settings falls back to English, lists shipped locales and keeps the existing grid preference")
	await _open_settings(choice)
	_check(_game.hud.settings_scroll.get_global_rect().encloses(choice.get_global_rect())
		and _game.hud.settings_tabs.current_tab == 0 and paused
		and choice.get_theme_stylebox(&"normal") == THEME.get_stylebox(&"normal", &"SettingChoice")
		and choice.get_popup().get_theme_stylebox(&"panel") == THEME.get_stylebox(&"panel", &"SettingMenu"),
		"The selector is reachable in General and uses the shared choice and menu styles")
	await _portrait_settings(choice)
	_check(_game.hud.settings_scroll.get_global_rect().encloses(choice.get_global_rect())
		and root.get_visible_rect().encloses(_game.hud.save_exit.get_global_rect()),
		"Portrait Settings keeps the Language selector and Save and Exit reachable")
	await _choose(choice, choice.selected)
	if not _check(_game.saves.commit(_game.manager).is_empty(), "Create a verified checkpoint in the test profile"):
		await _unmount()
		return
	var checkpoint := _game.saves.current_path
	var bytes := FileAccess.get_file_as_bytes(checkpoint)
	var world := _game.manager.snapshot()
	await _unmount()

	var translation := Translation.new()
	translation.locale = TEST_LOCALE
	translation.add_message("Settings", "Test interface settings")
	TranslationServer.add_translation(translation)
	_mount()
	choice = _language()
	var test_index := -1
	for index in choice.item_count:
		if _item_code(choice, index) == TEST_LOCALE:
			test_index = index
			break
	if _check(test_index >= 0 and choice.item_count == available.size() + 1
			and not choice.get_item_text(test_index).is_empty(),
			"A newly registered translation appears without modifying the Settings scene"):
		await _open_settings(choice)
		await _portrait_settings(choice)
		await _check_failed_write(choice, test_index)
		await _portrait_settings(choice)
		await _choose(choice, test_index)
		var config := ConfigFile.new()
		var restart := _game.hud.get_node("%LanguageRestart") as Label
		var error := _game.hud.get_node("%LanguageError") as Label
		_check(_item_code(choice, choice.selected) == TEST_LOCALE and TranslationServer.get_locale() == "en"
			and restart.is_visible_in_tree() and not error.is_visible_in_tree()
			and _game.hud.settings_scroll.get_global_rect().encloses(restart.get_global_rect())
			and config.load(_settings) == OK
			and config.get_value("display", "language") == TEST_LOCALE and not config.get_value("display", "grid"),
			"Retry saves the locale code, keeps other options and replaces the error with a restart notice")
		_check(_game.manager.snapshot() == world and _game.saves.current_path == checkpoint
			and FileAccess.get_file_as_bytes(checkpoint) == bytes,
			"Selecting a language leaves the paused world and checkpoint bytes intact")
	await _unmount()

	# Recreate startup with the system language still set to English.
	TranslationServer.set_locale("en")
	_mount()
	choice = _language()
	await _open_settings(choice)
	var title := _game.hud.get_node("Settings/Rows/Header/Drag/Title") as Label
	var restart := _game.hud.get_node("%LanguageRestart") as Label
	_check(TranslationServer.get_locale() == TEST_LOCALE and title.atr(title.text) == "Test interface settings"
		and _item_code(choice, choice.selected) == TEST_LOCALE and not restart.is_visible_in_tree(),
		"Restart loads the saved locale before the interface opens and clears the restart notice")
	_check(_game.manager.snapshot() == world and FileAccess.get_file_as_bytes(checkpoint) == bytes,
		"Restart reads the same checkpoint independently of the display preference")
	await _unmount()
	TranslationServer.remove_translation(translation)


func _check_failed_write(choice: OptionButton, index: int) -> void:
	var backup := _settings + ".previous"
	if not _check(DirAccess.rename_absolute(_settings, backup) == OK,
			"Set aside the isolated preferences before testing a failed write"):
		return
	var blocked := DirAccess.make_dir_absolute(_settings) == OK
	if _check(blocked, "Block the preferences file with an empty directory"):
		await _choose(choice, index)
		var error := _game.hud.get_node("%LanguageError") as Label
		var restart := _game.hud.get_node("%LanguageRestart") as Label
		_check(_item_code(choice, choice.selected) == "en" and TranslationServer.get_locale() == "en"
			and error.is_visible_in_tree() and "Try again" in error.text and not restart.is_visible_in_tree()
			and _game.hud.settings_scroll.get_global_rect().encloses(error.get_global_rect()),
			"A failed write keeps the previous choice and scrolls the retry hint into view")
		DirAccess.remove_absolute(_settings)
	if not _check(DirAccess.rename_absolute(backup, _settings) == OK, "Restore the writable preferences file"):
		return
	var fps_counter := _game.hud.fps_counter
	_game.hud.settings_scroll.ensure_control_visible(fps_counter)
	await _settle()
	Inputs.click(root, fps_counter.get_global_rect().get_center())
	await _settle()
	var config := ConfigFile.new()
	_check(config.load(_settings) == OK and not config.get_value("display", "fps_counter", true)
		and config.get_value("display", "language") == "unavailable_locale",
		"Saving another preference does not save the previously rejected language")


func _seed_preferences() -> bool:
	if DirAccess.make_dir_absolute(_folder) != OK:
		return false
	var config := ConfigFile.new()
	config.set_value("display", "language", "unavailable_locale")
	config.set_value("display", "grid", false)
	return config.save(_settings) == OK


func _mount() -> void:
	_game = Main.instantiate() as Game
	_game.get_node("HUD").settings_path = _settings
	_game.saves.directory = _folder.path_join("checkpoint")
	_game.autosave_interval = 0.0
	root.size = Vector2i(1280, 720)
	root.add_child(_game)


func _unmount() -> void:
	_game.queue_free()
	await _settle()
	_game = null
	paused = false


func _language() -> OptionButton:
	return _game.hud.get_node_or_null("%Language") as OptionButton


func _item_code(choice: OptionButton, index: int) -> String:
	return str(choice.get_item_metadata(index)) if index >= 0 else ""


func _open_settings(choice: OptionButton) -> void:
	await _settle()
	Inputs.click(root, _game.hud.gear.get_global_rect().get_center())
	await _settle()
	_game.hud.settings_scroll.ensure_control_visible(choice)
	await _settle()


func _portrait_settings(choice: OptionButton) -> void:
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(320, 568)
	await _settle()
	_game.hud.settings_scroll.ensure_control_visible(choice)
	await _settle()


func _choose(choice: OptionButton, index: int) -> void:
	Inputs.click(root, choice.get_global_rect().get_center())
	await _settle()
	var popup := choice.get_popup()
	if _check(popup.visible and root.get_visible_rect().encloses(Rect2(popup.position, popup.size)),
			"The native dropdown opens fully within the viewport"):
		# The choice rows have equal heights and no separators.
		var center := Vector2(popup.size.x * 0.5, popup.size.y * (index + 0.5) / choice.item_count)
		Inputs.click(root, Vector2(popup.position) + center)
		await _settle()


func _settle() -> void:
	for frame in 5:
		await process_frame


func _clean() -> void:
	var folder := DirAccess.open(_folder)
	if folder == null:
		return
	var checkpoint := DirAccess.open(_folder.path_join("checkpoint"))
	if checkpoint:
		for file in checkpoint.get_files():
			checkpoint.remove(file)
		folder.remove("checkpoint")
	for file in folder.get_files():
		folder.remove(file)
	if folder.dir_exists("settings.cfg"):
		folder.remove("settings.cfg")
	DirAccess.remove_absolute(_folder)


func _check(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
