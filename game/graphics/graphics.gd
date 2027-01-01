extends "res://game/ui/ui_plugin.gd"
## Scene-owned overrides apply to every resident or incoming region.
## Leaving the scene restores the shader defaults from project.godot.

signal _lantern_shadows(enabled: bool)
signal _lantern_opacity(parameter: Light3D.Param, opacity: float)

const ContactMask := preload("res://game/graphics/contact_mask.gd")
const SUNLIGHT := preload("res://game/graphics/sunlight.tscn")
const POST_PROCESS := preload("res://game/graphics/post_process.tscn")
const DAYLIGHT_SHARE := 0.4
const AA_MODES := ["off", "msaa_2x", "msaa_4x", "smaa"]
const DEFAULT_SHADOW_COLOR := Color("#706960")
# Layer 2 belongs to terrain. Layer 3 is set on the traveller in player_figure.tscn.
const TRAVELLER_MASK := 1 << 2
const SettingsSlider := preload("res://game/ui/settings_slider.gd")

@onready var pixel_textures: CheckButton = %PixelTextures
@onready var anti_aliasing: OptionButton = %AntiAliasing
@onready var base_brightness: SettingsSlider = %BaseBrightness
@onready var cel_shading: CheckButton = %CelShading
@onready var cel_intensity: SettingsSlider = %CelIntensity/Slider
@onready var outline_thickness: SettingsSlider = %OutlineThickness/Slider
@onready var shadows: CheckButton = %Shadows
@onready var shadow_intensity: SettingsSlider = %Intensity/Slider
@onready var shadow_color: ColorPickerButton = %ShadowColor
@onready var reset_shadow_color: Button = %ResetShadowColor
@onready var light_bloom: CheckButton = %LightBloom
@onready var bloom_intensity: SettingsSlider = %Bloom/Slider
@onready var contact_shadows: CheckButton = %ContactShadows
@onready var contact_intensity: SettingsSlider = %Contact/Slider
@onready var ambient_occlusion: CheckButton = %AmbientOcclusion
@onready var occlusion_intensity: SettingsSlider = %Occlusion/Slider
@onready var film_grain: CheckButton = %FilmGrain
@onready var film_intensity: SettingsSlider = %Film/Slider
@onready var _globals: ShaderGlobalsOverride = $Globals

var _ground: MapGround
var _sun: DirectionalLight3D
var _environment: Environment
var _contacts: ContactMask
var _contact_cache := ContactMask.Cache.new()
var _post: MeshInstance3D


func configure(preferences: Preferences) -> void:
	preferences.bind_switch(pixel_textures, "pixel_textures", true)
	_bind_anti_aliasing(preferences)
	_bind_effect(preferences, cel_shading, "cel_shading", %CelIntensity, "cel_intensity",
		100, _refresh_post, false)
	_bind_outline(preferences)
	_bind_effect(preferences, shadows, "shadows", %Intensity, "shadow_intensity",
		85, _refresh_shadows)
	_bind_shadow_color(preferences)
	_bind_effect(preferences, light_bloom, "light_bloom", %Bloom, "bloom_intensity",
		35, _refresh_bloom)
	_bind_effect(preferences, contact_shadows, "contact_shadows", %Contact, "contact_intensity",
		55, _refresh_contacts)
	_bind_effect(preferences, ambient_occlusion, "ambient_occlusion", %Occlusion, "occlusion_intensity",
		50, _refresh_post)
	_bind_effect(preferences, film_grain, "film_grain", %Film, "film_intensity",
		20, _refresh_post)
	preferences.bind_slider(base_brightness, %BrightnessLevel, "display", "base_brightness")
	for label: Label in [$Brightness/Label, %OutlineThickness/Label, $ShadowColorRow/Label]:
		label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	get_parent_control().theme_type_variation = &"GraphicScroll"
	resized.connect(_fit_rows)
	_fit_rows()
	_refresh_post()
	_set_pixel_textures(pixel_textures.button_pressed)
	_set_brightness(base_brightness.value)
	pixel_textures.toggled.connect(_set_pixel_textures)
	base_brightness.preview_changed.connect(_set_brightness)


func _fit_rows() -> void:
	# Leave the controls and their values together on narrow screens.
	var compact := size.x < 350.0
	$Brightness/Label.text = tr("Brightness") if compact else tr("Base brightness")
	%OutlineThickness/Label.text = tr("Outline") if compact else tr("Outline thickness")
	$ShadowColorRow/Label.text = tr("Color") if compact else tr("Shadow color")
	%ColorHex.visible = not compact
	# Translators can choose a compact caption independently of the slider's full name.
	_intensity_label(%CelIntensity, compact, tr("Cel intensity"), tr("Cel"))
	_intensity_label(%Intensity, compact, tr("Shadow intensity"), tr("Shadow"))
	_intensity_label(%Contact, compact, tr("Contact intensity"), tr("Contact"))
	_intensity_label(%Occlusion, compact, tr("Occlusion intensity"), tr("Occlusion"))
	_intensity_label(%Bloom, compact, tr("Bloom intensity"), tr("Bloom"))
	_intensity_label(%Film, compact, tr("Grain intensity"), tr("Grain"))


func _intensity_label(row: HBoxContainer, compact: bool, full: String, short: String) -> void:
	var slider: SettingsSlider = row.get_node("Slider")
	slider.accessibility_name = full
	slider.tooltip_auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	slider.tooltip_text = full
	row.get_node("Label").text = short if compact else full


func _bind_anti_aliasing(preferences: Preferences) -> void:
	# The viewport can outlive the HUD, including across game restarts.
	var viewport := get_viewport()
	tree_exiting.connect(viewport.set_msaa_3d.bind(viewport.msaa_3d))
	tree_exiting.connect(viewport.set_screen_space_aa.bind(viewport.screen_space_aa))
	anti_aliasing.get_popup().theme_type_variation = &"SettingMenu"
	var saved: Variant = preferences.get_value("display", "anti_aliasing", "off")
	var mode := AA_MODES.find(saved) if saved is String else -1
	anti_aliasing.select(maxi(mode, 0))
	_set_anti_aliasing(AA_MODES[anti_aliasing.selected])
	anti_aliasing.item_selected.connect(func(index: int) -> void:
		_set_anti_aliasing(AA_MODES[index])
		preferences.store(AA_MODES[index], "display", "anti_aliasing"))


func _set_anti_aliasing(mode: String) -> void:
	var samples := Viewport.MSAA_DISABLED
	if mode == "msaa_2x":
		samples = Viewport.MSAA_2X
	elif mode == "msaa_4x":
		samples = Viewport.MSAA_4X
	get_viewport().msaa_3d = samples
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if mode == "smaa" \
		else Viewport.SCREEN_SPACE_AA_DISABLED


func _bind_effect(preferences: Preferences, toggle: CheckButton, key: String, row: HBoxContainer,
		intensity_key: String, initial: float, refresh: Callable, enabled := true) -> void:
	var slider: SettingsSlider = row.get_node("Slider")
	slider.value = initial
	row.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	preferences.bind_switch(toggle, key, enabled)
	preferences.bind_slider(slider, row.get_node("Level"), "display", intensity_key)
	row.visible = toggle.button_pressed
	toggle.toggled.connect(row.set_visible)
	toggle.toggled.connect(refresh.unbind(1))
	slider.preview_changed.connect(refresh.unbind(1))


func _bind_outline(preferences: Preferences) -> void:
	outline_thickness.max_value = 3.0
	outline_thickness.step = 1.0
	outline_thickness.value = 1.0
	outline_thickness.accessibility_name = tr("Outline thickness")
	outline_thickness.tooltip_auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	outline_thickness.tooltip_text = tr("Set the width of cel outlines. Choose 0 px for shading alone")
	preferences.bind_slider(outline_thickness, %OutlineThickness/Level, "display", "outline_thickness", " px")
	%OutlineThickness.visible = cel_shading.button_pressed
	cel_shading.toggled.connect(%OutlineThickness.set_visible)
	outline_thickness.preview_changed.connect(_refresh_post.unbind(1))


func _bind_shadow_color(preferences: Preferences) -> void:
	var saved: Variant = preferences.get_value("display", "shadow_color", DEFAULT_SHADOW_COLOR)
	if saved is Color and saved.a == 1.0 and saved == saved.clamp():
		shadow_color.color = saved
	else:
		shadow_color.color = DEFAULT_SHADOW_COLOR
	$ShadowColorRow.visible = shadows.button_pressed
	shadows.toggled.connect($ShadowColorRow.set_visible)
	shadow_color.picker_created.connect(_setup_picker)
	shadow_color.color_changed.connect(_preview_color)
	shadow_color.popup_closed.connect(_save_color.bind(preferences))
	reset_shadow_color.pressed.connect(func() -> void:
		shadow_color.color = DEFAULT_SHADOW_COLOR
		_save_color(preferences))
	_preview_color(shadow_color.color)


func _setup_picker() -> void:
	# Leave the hue strip, saturation/value square and editable hex field.
	var picker := shadow_color.get_picker()
	picker.theme_type_variation = &"ShadowPicker"
	picker.sliders_visible = false
	picker.sampler_visible = false
	picker.presets_visible = false
	picker.color_modes_visible = false


func _preview_color(color: Color) -> void:
	%ColorHex.text = "#" + color.to_html(false).to_upper()
	if _ground:
		_ground.grid.set_shader_parameter(&"shadow_color", color)


func _save_color(preferences: Preferences) -> void:
	# Commit once when the popup closes, at the same precision as the hex field.
	var color := Color(shadow_color.color.to_html(false))
	shadow_color.color = color
	_preview_color(color)
	preferences.store(color, "display", "shadow_color")


func _set_pixel_textures(enabled: bool) -> void:
	_globals.set("params/pixel_textures", enabled)


func _set_brightness(percent: float) -> void:
	var brightness := percent / 100.0
	_globals.set("params/base_brightness", brightness)
	var share := Vector3.ZERO
	if _sun:
		# Ease in directional shading on faces turned away from the sun.
		# Lambert on level ground returns energy times its vertical component.
		var strength := minf(shadow_intensity.ratio, DAYLIGHT_SHARE)
		_sun.light_energy = brightness * strength / _sun.basis.z.y
		if _sun.shadow_enabled:
			var tint := _sun.light_color.srgb_to_linear()
			share = Vector3(tint.r, tint.g, tint.b) * strength
	_globals.set("params/daylight_share", share)


func map_displayed(ground: MapGround, outdoors: bool) -> void:
	# The full-screen shader uses its world origin to fade ink at the traveller's horizon.
	var camera := ground.get_viewport().get_camera_3d()
	if camera and not _post:
		_post = POST_PROCESS.instantiate()
		var traveller := camera.get_parent_node_3d()
		if not traveller:
			traveller = camera
		traveller.add_child(_post)
		var material := _post.material_override as ShaderMaterial
		material.set_shader_parameter(&"view_limit", MapGround.VIEW_LIMIT)
		_post.get_node("FilmClock").timeout.connect(_advance_film)
		tree_exiting.connect(_post.queue_free)
		_refresh_post()
	_ground = ground
	_preview_color(shadow_color.color)
	_sun = null
	if outdoors:
		_sun = SUNLIGHT.instantiate()
		ground.add_child(_sun)
	# Initial models can be staged before map activation. Later ones arrive
	# in streaming batches. Lamp connections expire when their region unloads.
	_configure_lanterns(ground)
	ground.model_attached.connect(_configure_lanterns)
	_environment = ground.get_world_3d().environment
	_contacts = ContactMask.new()
	ground.add_child(_contacts)
	_contacts.setup(ground, _contact_cache)
	_refresh_shadows()
	_refresh_bloom()
	_refresh_contacts()


func _refresh_shadows() -> void:
	var opacity := shadow_intensity.ratio
	var enabled := shadows.button_pressed and opacity > 0.0
	if _sun:
		_sun.visible = enabled
		_sun.shadow_enabled = enabled
		_sun.shadow_opacity = opacity
	_set_brightness(base_brightness.value)
	_lantern_shadows.emit(enabled)
	_lantern_opacity.emit(Light3D.PARAM_SHADOW_OPACITY, opacity)


func _configure_lanterns(model: Node3D) -> void:
	for lamp: Light3D in model.find_children("*", "Light3D", true, false):
		# Only glass-bearing meshes use the glass palette as an emission mask.
		var mount := lamp.get_parent()
		match mount.scene_file_path.get_file():
			"cottage_door.glb", "croft_door.glb", "plank_door.glb", "stone_door.glb", "chapel_door.glb":
				mount.get_node("Portal").set_instance_shader_parameter(&"lantern_glass", true)
			"provisions.glb", "cellar_steps.glb", "cellar_exit.glb":
				mount.get_node("Model").set_instance_shader_parameter(&"lantern_glass", true)
		if not lamp is SpotLight3D:
			continue
		if _lantern_shadows.is_connected(lamp.set_shadow):
			continue
		# The lantern's own housing would otherwise block its cone.
		lamp.shadow_caster_mask = TRAVELLER_MASK
		lamp.shadow_bias = 0.04
		lamp.shadow_normal_bias = 1.0
		lamp.shadow_opacity = shadow_intensity.ratio
		lamp.shadow_enabled = shadows.button_pressed and shadow_intensity.value > 0.0
		_lantern_shadows.connect(lamp.set_shadow)
		_lantern_opacity.connect(lamp.set_param)


func _refresh_bloom() -> void:
	var strength := bloom_intensity.ratio if light_bloom.button_pressed else 0.0
	_globals.set("params/light_bloom", strength)
	if _environment:
		_environment.glow_enabled = strength > 0.0
		_environment.glow_intensity = strength * 1.4


func _refresh_contacts() -> void:
	if _contacts:
		_contacts.set_strength(contact_intensity.ratio if contact_shadows.button_pressed else 0.0)


func _refresh_post() -> void:
	var cel := cel_intensity.ratio if cel_shading.button_pressed else 0.0
	_globals.set("params/cel_strength", cel)
	if not _post:
		return
	var ao := occlusion_intensity.ratio if ambient_occlusion.button_pressed else 0.0
	var film := film_intensity.ratio if film_grain.button_pressed else 0.0
	var material := _post.material_override as ShaderMaterial
	material.set_shader_parameter(&"occlusion_strength", ao)
	material.set_shader_parameter(&"film_strength", film)
	material.set_shader_parameter(&"outline_strength", cel)
	material.set_shader_parameter(&"outline_thickness", outline_thickness.value)
	_post.visible = ao > 0.0 or film > 0.0 or (cel > 0.0 and outline_thickness.value > 0.0)
	var clock: Timer = _post.get_node("FilmClock")
	if film == 0.0:
		clock.stop()
	elif clock.is_stopped():
		clock.start()


func _advance_film() -> void:
	var material := _post.material_override as ShaderMaterial
	var frame: int = material.get_shader_parameter(&"film_frame")
	material.set_shader_parameter(&"film_frame", frame + 1)
