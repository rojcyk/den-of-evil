extends CanvasLayer
## The HUD remains interactive while Settings or Maps pauses the world.

const ActionMenu := preload("res://game/ui/action_menu.gd")
const CharacterPanel := preload("res://game/ui/character_panel.gd")
const EquipmentPreview := preload("res://game/ui/equipment_preview.gd")
const FITTING_WINDOW := preload("res://game/ui/equipment_preview.tscn")
const GroundItemLabels := preload("res://game/ui/ground_item_labels.gd")
const InventoryView := preload("res://game/ui/inventory_view.gd")
const MapMenu := preload("res://game/ui/map_menu.gd")
const Preferences := preload("res://game/ui/preferences.gd")
const UIPlugin := preload("res://game/ui/ui_plugin.gd")
const SettingsSlider := preload("res://game/ui/settings_slider.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")
const Vitals := preload("res://game/ui/vitals.gd")

signal preferences_changed
signal modal_opened
signal map_displayed(ground: UIPlugin.MapGround, outdoors: bool)

enum SaveOptions { NONE, DESKTOP_FAILURE, SAVED_COPY, ORIGINAL_FOLDER }

const SAVE_HEIGHT := 340.0

@export_file("*.cfg") var settings_path := "user://settings.cfg"
@export var plugins: Array[PackedScene] = []

@onready var _window_left: float = $Strip.get_rect().end.x
@onready var gear: Button = $Gear
@onready var maps: Button = $Maps
@onready var map_menu: MapMenu = $MapMenu
@onready var character: Button = $Character
@onready var character_panel: CharacterPanel = $CharacterPanel
@onready var panel: PanelContainer = $Settings
@onready var settings_header: WindowHeader = $Settings/Rows/Header/Drag
@onready var _settings_title: Label = $Settings/Rows/Header/Drag/Title
@onready var _header_height := settings_header.custom_minimum_size.y
@onready var settings_tabs: TabContainer = %SettingsTabs
@onready var settings_scroll: ScrollContainer = %General
@onready var grid_toggle: CheckButton = %Grid
@onready var grid_opacity: SettingsSlider = %GridOpacity/Slider
@onready var fps_counter: CheckButton = %FpsCounter
@onready var route_line: CheckButton = %RouteLine
@onready var player_outline: CheckButton = %PlayerOutline
@onready var music_volume: SettingsSlider = %MusicVolume
@onready var effects_volume: SettingsSlider = %EffectsVolume
@onready var language: OptionButton = %Language
@onready var actor_collision: CheckButton = %ActorCollision
@onready var save_exit: Button = %SaveExit
@onready var save_message: Label = %Message
@onready var save_primary: Button = %SavePrimary
@onready var save_secondary: Button = %SaveSecondary
@onready var save_elsewhere: Button = %SaveElsewhere
@onready var quit_without_saving: Button = %QuitWithoutSaving
@onready var open_save_folder: Button = %OpenSaveFolder
@onready var use_original_folder: Button = %UseOriginalFolder
@onready var action_menu: ActionMenu = $ActionMenu
@onready var action_hint: Label = $ActionHint
@onready var fitting_prompt: Button = $FittingPrompt
@onready var ground_labels: GroundItemLabels = $GroundItemLabels
@onready var items: InventoryView = $Items
@onready var vitals: Vitals = $Vitals

var _preferences: Preferences
var _saved_language: int
var _last_fps := -1
var _settings_open_event: InputEvent
var equipment_preview: EquipmentPreview


func _enter_tree() -> void:
	# Child panels build translated text in their own _ready(), before the HUD's.
	_preferences = Preferences.new(settings_path)
	_preferences.apply_language()


func _ready() -> void:
	_settings_title.minimum_size_changed.connect(_fit_header)
	_settings_title.text = tr("Settings")
	_bind_language()
	_bind(grid_toggle, "grid", _preferences.get_value("display", "debug_overlay", OS.is_debug_build()))
	_preferences.bind_slider(grid_opacity, %GridOpacity/Level, "display", "grid_opacity")
	%GridOpacity.visible = grid_toggle.button_pressed
	grid_toggle.toggled.connect(%GridOpacity.set_visible)
	_bind(fps_counter, "fps_counter", true)
	_bind(route_line, "route_line", true)
	_bind(player_outline, "player_outline", true)
	_bind_volume(music_volume, "music_volume", %MusicLevel)
	_bind_volume(effects_volume, "effects_volume", %EffectsLevel)
	_mount_plugins()
	actor_collision.visible = OS.is_debug_build()
	%AppearanceDivider.visible = actor_collision.visible
	gear.toggled.connect(_set_open)
	maps.toggled.connect(_set_maps_open)
	map_menu.left_edge = _window_left
	map_menu.close.pressed.connect(close_maps)
	_bind_window(map_menu.header, "map_position")
	character.toggled.connect(_set_character_open)
	character_panel.left_edge = _window_left
	character_panel.close.pressed.connect(_close_character)
	character_panel.visibility_changed.connect(refresh_status)
	character_panel.item_rect_changed.connect(refresh_status)
	_bind_window(character_panel.header, "character_position")
	items.layout.left_edge = _window_left
	ground_labels.offset_left = _window_left
	ground_labels.hud_labels = [$FPS, $Elevation, action_hint, vitals]
	for overlay: Control in [action_menu, items.details]:
		overlay.visibility_changed.connect(_refresh_vitals)
		overlay.item_rect_changed.connect(_refresh_vitals)
	vitals.item_rect_changed.connect(_refresh_vitals)
	items.opened.connect(action_menu.hide)
	items.opened.connect(_close_character)
	settings_header.panel = panel
	settings_header.dragged.connect(_place_settings)
	get_viewport().size_changed.connect(_fit_settings)
	# Compact labels and wrapped save messages settle after the viewport resize.
	panel.minimum_size_changed.connect(_fit_settings)
	_bind_window(settings_header, "settings_position")
	_bind_window(items.layout.bag_header, "inventory_position")
	_bind_window(items.layout.inventory_header, "equipment_position")
	_bind_window(items.layout.container_header, "container_position")
	items.layout.moved.connect(refresh_status)
	items.bag.visibility_changed.connect(refresh_status)
	items.container.visibility_changed.connect(refresh_status)
	items.inventory.visibility_changed.connect(refresh_status)
	refresh_status()
	%Close.pressed.connect(_close_settings)


func _mount_plugins() -> void:
	for scene in plugins:
		if not scene or not scene.can_instantiate():
			continue
		var plugin := scene.instantiate()
		if not plugin is UIPlugin:
			push_warning("Expected a UI plugin in " + scene.resource_path)
			plugin.free()
			continue
		if plugin.placement == UIPlugin.Placement.SETTINGS:
			var page := ScrollContainer.new()
			page.name = plugin.name
			settings_tabs.add_child(page)
			if not plugin.title.is_empty():
				settings_tabs.set_tab_title(page.get_index(), plugin.title)
			plugin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			page.add_child(plugin)
		else:
			%SidebarPlugins.add_child(plugin)
		plugin.configure(_preferences)
		map_displayed.connect(plugin.map_displayed)
	for page: ScrollContainer in settings_tabs.get_children():
		page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		page.mouse_force_pass_scroll_events = false
		page.follow_focus = true
		page.scroll_deadzone = SettingsSlider.SCROLL_DEADZONE


func _bind(button: CheckButton, key: String, default_value: bool) -> void:
	_preferences.bind_switch(button, key, default_value)
	button.toggled.connect(func(_value: bool) -> void:
		refresh_status()
		preferences_changed.emit())


func _bind_window(header: WindowHeader, key: String) -> void:
	header.restore(_preferences.get_value("display", key, Vector2.INF))
	header.committed.connect(_preferences.store.bind("display", key))


func _bind_volume(slider: SettingsSlider, key: String, label: Label) -> void:
	_preferences.bind_slider(slider, label, "audio", key)
	slider.adjusted.connect(preferences_changed.emit.unbind(1))


func _bind_language() -> void:
	language.get_popup().theme_type_variation = &"SettingMenu"
	# English lives in the source files and needs no registered catalog.
	var locales := TranslationServer.get_loaded_locales()
	locales.sort()
	locales.erase("en")
	locales.insert(0, "en")
	var current := TranslationServer.get_locale()
	var best := 0
	for locale in locales:
		var index := language.item_count
		language.add_item(TranslationServer.get_locale_name(locale))
		language.set_item_metadata(index, locale)
		var score := TranslationServer.compare_locales(current, locale)
		if score > best:
			language.select(index)
			best = score
	if language.item_count == 1:
		return
	_saved_language = language.selected
	language.item_selected.connect(_select_language.bind(language.selected))


func _select_language(index: int, active: int) -> void:
	var saved := _preferences.store_language(language.get_item_metadata(index))
	if saved:
		_saved_language = index
	else:
		language.select(_saved_language)
	%LanguageError.visible = not saved
	%LanguageRestart.visible = _saved_language != active
	var notice: Label = %LanguageRestart if saved else %LanguageError
	if notice.visible:
		# Let the wrapping label and the scroll range settle before revealing it.
		await get_tree().process_frame
		settings_scroll.ensure_control_visible(notice)


func refresh_status() -> void:
	$FPS.visible = fps_counter.button_pressed and not covered_by_items($FPS)
	$Elevation.visible = not covered_by_items($Elevation)
	_refresh_vitals()


func _refresh_vitals() -> void:
	var rect := vitals.get_global_rect()
	vitals.visible = not $Backdrop.visible and not covered_by_items(vitals) and not items.detail_overlaps(rect) \
		and not (action_menu.visible and action_menu.get_global_rect().intersects(rect))


func avoid_vitals(hint: Control) -> void:
	if vitals.visible and vitals.get_global_rect().intersects(hint.get_global_rect()):
		hint.position.y = maxf(6.0, vitals.position.y - hint.size.y - 6.0)


func covered_by_items(label: Control) -> bool:
	for window: Control in [items.bag, items.container, items.inventory, character_panel]:
		if window.is_visible_in_tree() and window.get_global_rect().intersects(label.get_global_rect()):
			return true
	return false


func _set_character_open(open: bool) -> void:
	if open:
		items.hide_for_character()
		action_menu.hide()
		character_panel.scroll.scroll_vertical = 0
		character_panel.show()
	else:
		character_panel.hide()
		items.resume_container()


func _close_character() -> void:
	character.button_pressed = false


func _set_open(open: bool) -> void:
	if not open and $Settings/Rows/SaveStatus.visible:
		gear.set_pressed_no_signal(true)
		return
	# Save and Exit can take over from another dialog without resuming play.
	if open:
		close_equipment_preview(false)
		map_menu.hide()
		maps.set_pressed_no_signal(false)
		gear.show()
		settings_tabs.current_tab = 0
		settings_scroll.scroll_vertical = 0
	maps.visible = not open
	panel.visible = open
	_fit_settings()
	_pause_world(open)


func _set_maps_open(open: bool) -> void:
	if panel.visible or (open and get_tree().paused and not equipment_preview):
		maps.set_pressed_no_signal(false)
		return
	gear.visible = not open
	if open:
		close_equipment_preview(false)
		map_menu.open()
	else:
		map_menu.hide()
	_pause_world(open)


func close_maps() -> void:
	maps.button_pressed = false


func open_equipment_preview(sun: DirectionalLight3D) -> void:
	if get_tree().paused:
		return
	gear.hide()
	_pause_world(true)
	equipment_preview = FITTING_WINDOW.instantiate()
	add_child(equipment_preview)
	_bind_window(equipment_preview.header, "equipment_preview_position")
	equipment_preview.close.pressed.connect(close_equipment_preview)
	equipment_preview.open(_window_left, sun)


func close_equipment_preview(resume := true) -> void:
	if not equipment_preview:
		return
	equipment_preview.hide()
	equipment_preview.queue_free()
	equipment_preview = null
	if resume:
		gear.show()
		_pause_world(false)


func _pause_world(open: bool) -> void:
	items.visible = not open
	character.visible = not open
	character_panel.visible = not open and character.button_pressed
	$SidebarScroll.visible = not open
	if open:
		action_menu.hide()
		action_hint.hide()
		fitting_prompt.hide()
		modal_opened.emit()
	# Keep the input barrier, but show graphics adjustments in the actual light.
	var preview: bool = $Settings/Rows/Options.is_visible_in_tree()
	$Backdrop.self_modulate.a = 0.0 if preview else 1.0
	$Backdrop.visible = open
	_refresh_vitals()
	get_tree().paused = open


func show_save_status(title: String, message: String, primary := "", secondary := "",
		options := SaveOptions.NONE) -> void:
	gear.disabled = true
	%Close.hide()
	_settings_title.text = title
	$Settings/Rows/Options.hide()
	save_message.text = message
	save_primary.text = primary
	save_secondary.text = secondary
	save_primary.visible = not primary.is_empty()
	save_secondary.visible = not secondary.is_empty()
	%SaveActions.visible = save_primary.visible
	save_elsewhere.visible = options == SaveOptions.DESKTOP_FAILURE
	quit_without_saving.visible = options == SaveOptions.DESKTOP_FAILURE
	open_save_folder.visible = options == SaveOptions.SAVED_COPY
	use_original_folder.visible = options == SaveOptions.ORIGINAL_FOLDER
	$Settings/Rows/SaveStatus.show()
	gear.set_pressed_no_signal(true)
	_set_open(true)


func resume_game() -> void:
	if not $Settings/Rows/SaveStatus.visible:
		return
	$Settings/Rows/SaveStatus.hide()
	$Settings/Rows/Options.show()
	_settings_title.text = tr("Settings")
	%Close.show()
	gear.disabled = false
	gear.set_pressed_no_signal(false)
	_set_open(false)


func _fit_header() -> void:
	# Drag is a plain Control. Reserve the height Godot measured for the
	# wrapped title so its second line cannot overlap the message or tabs.
	settings_header.custom_minimum_size.y = maxf(_header_height, _settings_title.get_combined_minimum_size().y)


func _fit_settings() -> void:
	if not panel.visible:
		return
	settings_header.cancel()
	var size := get_viewport().get_visible_rect().size
	# Center on the viewport when the themed controls fit between equal margins.
	var width := minf(roundf(size.x * 0.8), size.x - 2.0 * _window_left)
	width = maxf(width, minf(size.x - _window_left - 8.0, 248.0))
	var height := size.y - 32.0
	if $Settings/Rows/SaveStatus.visible:
		height = minf(height, SAVE_HEIGHT)
		%SaveActions.vertical = height >= SAVE_HEIGHT or size.x <= size.y
		if not %SaveActions.vertical:
			# Short landscape windows need room for two translated actions side by side.
			width = size.x - _window_left - 8.0
	panel.size = Vector2(width, height).min(panel.custom_maximum_size)
	var origin := settings_header.preferred
	if origin == Vector2.INF:
		origin = (size - panel.size) / 2.0
	_place_settings(origin)


func _place_settings(origin: Vector2) -> void:
	settings_header.place(origin, _window_left)


func _close_settings() -> void:
	if not gear.disabled:
		gear.button_pressed = false


func _input(event: InputEvent) -> void:
	_settings_open_event = null
	if not event.is_action_pressed("ui_cancel") or get_tree().paused or event.is_action_pressed("toggle_maps"):
		return
	if not gear.is_visible_in_tree() or gear.disabled or get_viewport().gui_is_dragging():
		return
	if action_menu.visible or character_panel.visible or items.bag.visible or items.inventory.visible:
		return
	# Let the GUI dismiss any tooltip, even when it consumes this Escape.
	# Remember the press so it cannot also close the newly opened panel.
	_settings_open_event = event
	gear.button_pressed = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_maps"):
		get_viewport().set_input_as_handled()
		if maps.visible:
			maps.button_pressed = not maps.button_pressed
	elif event.is_action_pressed("ui_cancel"):
		if map_menu.visible:
			close_maps()
		elif equipment_preview:
			close_equipment_preview()
		elif panel.visible:
			if event != _settings_open_event:
				_close_settings()
		elif character_panel.visible:
			_close_character()
		elif items.bag.visible or items.inventory.visible:
			items.dismiss()
		else:
			return
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if (is_instance_valid(panel) and panel.visible) or (is_instance_valid(map_menu) and map_menu.visible) \
			or is_instance_valid(equipment_preview):
		get_tree().paused = false


func _process(_delta: float) -> void:
	var fps := int(Engine.get_frames_per_second())
	if fps != _last_fps:
		$FPS.text = tr("{fps} FPS").format({"fps": fps})
		_last_fps = fps
