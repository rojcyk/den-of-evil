extends SceneTree
## The runtime plugin UI routes input and saves visual preferences without changing a route.

const Main := preload("res://game/main.tscn")
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const Game := preload("res://game/main.gd")
const UIPlugin := preload("res://game/ui/ui_plugin.gd")
const GraphicsFixture := preload("res://tests/graphics_fixture.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const WorldPick := preload("res://game/world/world_pick.gd")
const InteractableView := preload("res://game/world/interactable_view.gd")
const TRAVELLER_LIGHT_LAYER := 1 << 2
const AA_KEYS := ["off", "msaa_2x", "msaa_4x", "smaa"]

var _game: Game
var _settings_path: String
var _selections := 0
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://den-graphics-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.gui_embed_subwindows = true
	await _mount()
	_check(_aa_matches(0), "Fresh Graphics starts with both anti-aliasing methods off")
	_check(_graphics().pixel_textures.button_pressed and _graphics().base_brightness.value == 45.0,
		"Fresh Graphics preferences use Pixel textures and 45% base brightness")
	_check(_graphics().shadows.button_pressed and _graphics().shadow_intensity.value == 85.0
		and _graphics().shadow_color.color == Color("706960") and _world_shadows(true, true),
		"Cold Ashwick startup enables every eligible shadow and initializes daylight")
	_check_post_defaults("Fresh Graphics")
	_check_cel_defaults("Fresh Graphics")
	await _check_graphics_rows()
	await _check_strip(false)
	await _unmount()

	var settings := _pack_plugin(&"AnotherSettingsPage", UIPlugin.Placement.SETTINGS)
	var sidebar := _pack_plugin(&"SidebarExample", UIPlugin.Placement.SIDEBAR)
	var original_msaa := root.msaa_3d
	var original_screen_aa := root.screen_space_aa
	root.msaa_3d = Viewport.MSAA_2X
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	await _mount([settings, sidebar])
	await _check_placement_and_input()
	await _check_anti_aliasing()
	await _check_brightness()
	await _check_extra_lighting()
	await _check_camera_effects()
	await _check_cel_shading()
	var previous_post: WeakRef = weakref(_post())
	await _check_shadows()
	await _unmount()
	_check(previous_post.get_ref() == null, "Removing the game releases its shared view effect")
	_check(root.msaa_3d == Viewport.MSAA_2X and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA,
		"Removing Graphics restores both incoming viewport values")
	root.msaa_3d = original_msaa
	root.screen_space_aa = original_screen_aa

	await _mount()
	_check(_graphics().base_brightness.value == 100.0 and not _graphics().pixel_textures.button_pressed
		and float(_graphics().get_node("Globals").get("params/base_brightness")) == 1.0,
		"Reloading the game restores explicit 100% brightness and the saved Pixel textures choice")
	_check(not _graphics().shadows.button_pressed and _world_shadows(true, false),
		"A saved Shadows-off profile loads without daylight or shadow passes on Ashwick")
	_check(_aa_matches(3), "Reloading applies the saved SMAA choice with multisampling disabled")
	var loaded := _graphics()
	_check(not loaded.ambient_occlusion.button_pressed
		and loaded.occlusion_intensity.value == 65.0 and loaded.film_grain.button_pressed
		and loaded.film_intensity.value == 40.0 and _post_matches(0.0, 0.4, true),
		"Reload restores Film grain alongside Cel shading and keeps AO off")
	_check(loaded.cel_shading.button_pressed and loaded.cel_intensity.value == 80.0
		and loaded.outline_thickness.value == 3.0 and _cel_matches(0.8, 3.0),
		"Reload restores the enabled Cel shading switch and both custom settings")
	_check(loaded.shadow_intensity.value == 40.0 and loaded.shadow_color.color == Color("5278ab")
		and _game.grid.get_shader_parameter("shadow_color") == Color("5278ab")
		and not loaded.light_bloom.button_pressed and loaded.bloom_intensity.value == 65.0
		and loaded.contact_shadows.button_pressed and loaded.contact_intensity.value == 70.0,
		"Reload preserves explicit shadow intensity, color, glow and contact preferences")
	await _unmount()
	await _check_older_and_invalid_preferences()
	var released := await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE)
	_check(released, "The graphics checks release the village ambience")
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	print("Graphics tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _mount(plugins: Array[PackedScene] = []) -> void:
	_game = Main.instantiate() as Game
	var hud: Game.HUD = _game.get_node("HUD")
	hud.settings_path = _settings_path
	hud.plugins.append_array(plugins)
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	_selections = 0
	_game.get_node("WorldPointer").selected.connect(func(_target, _point, _context) -> void:
		_selections += 1)
	await _draw_ui()


func _unmount() -> void:
	_game.queue_free()
	_game = null
	await _draw_ui()


func _graphics() -> GraphicsFixture.Graphics:
	return GraphicsFixture.plugin(_game.hud.settings_tabs)


func _pack_plugin(id: StringName, placement: UIPlugin.Placement) -> PackedScene:
	var entry := UIPlugin.new()
	entry.name = id
	entry.placement = placement
	var action := Button.new()
	action.name = "Action"
	action.text = "Try" if placement == UIPlugin.Placement.SIDEBAR else "Example setting"
	action.custom_minimum_size = Vector2(44, 44)
	action.theme_type_variation = &"ToolbarButton"
	entry.add_child(action)
	action.owner = entry
	var scene := PackedScene.new()
	_check(scene.pack(entry) == OK, "Pack the %s fixture using a native scene" % id)
	entry.free()
	return scene


func _check_strip(populated: bool) -> void:
	var zoom := _game.camera._zoom
	var route_before := _game.walk.route_revision
	var selection_count := _selections
	for point in [Vector2(30, 230), Vector2(30, 360)]:
		Inputs.click(root, point)
		Inputs.touch(root, point, true)
		Inputs.touch(root, point, false)
		_wheel_up(point)
		await _draw_ui()
	_check(_selections == selection_count and _game.camera._zoom == zoom and _game.walk.route_revision == route_before,
		"Mouse, touch and wheel over gaps in the %s sidebar stay out of the world"
		% ("populated" if populated else "empty"))
	# Move the mouse to its next target as a real mouse would before the click.
	var world_point := Vector2(120, 400)
	Inputs.hover(root, world_point)
	Inputs.click(root, world_point)
	Inputs.touch(root, world_point, true)
	Inputs.touch(root, world_point, false)
	_wheel_up(world_point)
	_check(_selections == selection_count + 2 and _game.camera._zoom > zoom,
		"Click, tap and wheel immediately outside the %s sidebar reach the world"
		% ("populated" if populated else "empty"))
	await _draw_ui()


func _check_placement_and_input() -> void:
	var hud := _game.hud
	var tabs := hud.settings_tabs
	var host := hud.get_node("SidebarScroll/SidebarPlugins")
	var action := host.get_node("SidebarExample/Action") as Button
	var title: Label = hud.get_node("Settings/Rows/Header/Drag/Title")
	var pressed := [0]
	action.pressed.connect(func() -> void: pressed[0] += 1)
	_check(tabs.get_tab_count() == 3 and tabs.get_tab_title(1) == "Graphics"
		and tabs.get_tab_title(2) == "AnotherSettingsPage" and host.get_child_count() == 1
		and action.is_visible_in_tree() and not paused,
		"Registered scenes mount to their declared Settings or sidebar placement")
	var point := action.get_global_rect().get_center()
	Inputs.hover(root, point)
	Inputs.click(root, point)
	_check(pressed[0] == 1 and not paused and _selections == 0,
		"The sidebar action is clickable without sending a world command or pausing play")
	await _check_strip(true)

	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, tabs, 2)
	await _draw_ui()
	var current := tabs.get_current_tab_control()
	Inputs.click(root, point)
	_check(paused and hud.panel.visible and current.name == &"AnotherSettingsPage"
		and current.is_visible_in_tree() and not _graphics().is_visible_in_tree()
		and not action.is_visible_in_tree() and pressed[0] == 1
		and hud.get_node("Backdrop").self_modulate.a == 0.0,
		"The second Settings tab has its own page and the sidebar action stays unavailable")
	_click(hud.gear)
	_click(hud.maps)
	await _draw_ui()
	Inputs.click(root, point)
	_check(paused and hud.map_menu.visible and not action.is_visible_in_tree() and pressed[0] == 1
		and hud.get_node("Backdrop").self_modulate.a == 1.0,
		"The Maps modal also excludes sidebar actions")
	hud.close_maps()
	_check(not paused and title.text == "Settings" and action.is_visible_in_tree(),
		"Closing the modal restores the sidebar")
	await _check_menu_layering()


func _check_menu_layering() -> void:
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(320, 568)
	await _draw_ui()
	var target := _game.yard.targets_by_id.get(&"chapel_entry") as WorldPick.Interactable
	if not _check(target != null, "Find the chapel action target for the compact viewport"):
		return
	var menu := _game.hud.action_menu
	var original_title := target.title
	target.title = "Chapel door beside the well"
	var selection := WorldPick.new(_game.actor.location.surface, target.tile, true, target)
	menu.show_for(selection, Vector2(66, 122))
	await _draw_ui()
	var button := menu.find_child("Walk here", true, false) as Button
	var scroll: ScrollContainer = _game.hud.get_node("SidebarScroll")
	var hit := button.get_global_rect().intersection(scroll.get_global_rect())
	var picked: Array[Vector2i] = []
	menu.ground_chosen.connect(func(location: WorldLocation) -> void: picked.append(location.tile))
	if hit.has_area():
		Inputs.hover(root, hit.get_center())
		Inputs.click(root, hit.get_center())
	_check(hit.has_area() and picked == [target.tile] and not menu.visible,
		"A wide action menu in portrait receives clicks where it overlaps the sidebar")
	menu.hide()
	target.title = original_title
	root.size = Vector2i(1280, 720)
	await _draw_ui()


func _check_anti_aliasing() -> void:
	var hud := _game.hud
	var graphics := _graphics()
	var choice := graphics.anti_aliasing
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	var checkpoint := _game.manager.snapshot()
	var position := _game.walk.position
	var selections := _selections
	var labels := ["Off", "MSAA 2×", "MSAA 4×", "SMAA"]
	if not _check(choice.item_count == labels.size() and _aa_matches(0),
			"The Off preference clears both incoming AA methods when Graphics mounts"):
		_click(hud.gear)
		return
	var cfg := ConfigFile.new()
	for mode: int in [1, 2, 3, 0, 3]:
		_click(choice)
		await _draw_ui()
		var popup := choice.get_popup()
		if not _check(popup.visible and choice.get_item_text(mode) == labels[mode],
				"The native anti-aliasing menu offers %s" % labels[mode]):
			popup.hide()
			break
		# The native items have equal heights and no separators.
		var item_center := Vector2(popup.size.x * 0.5, popup.size.y * (mode + 0.5) / choice.item_count)
		Inputs.click(root, Vector2(popup.position) + item_center)
		await _draw_ui()
		_check(not popup.visible and _aa_matches(mode)
			and cfg.load(_settings_path) == OK and cfg.get_value("display", "anti_aliasing") == AA_KEYS[mode],
			"Selecting %s applies only its native AA method and saves the choice" % labels[mode])
	_check(paused and hud.panel.visible and _game.walk.position == position
		and _game.manager.snapshot() == checkpoint and _selections == selections
		and graphics.pixel_textures.button_pressed and graphics.base_brightness.value == 45.0,
		"Changing anti-aliasing leaves the paused world, Pixel textures and brightness alone")
	_click(hud.gear)


func _aa_matches(mode: int) -> bool:
	var msaa := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_DISABLED]
	var screen_aa := Viewport.SCREEN_SPACE_AA_SMAA if mode == 3 else Viewport.SCREEN_SPACE_AA_DISABLED
	return _graphics().anti_aliasing.selected == mode and root.msaa_3d == msaa[mode] and root.screen_space_aa == screen_aa


func _check_brightness() -> void:
	var hud := _game.hud
	var graphics := _graphics()
	var globals := graphics.get_node("Globals")
	# Reset the probe's command and issue a known route to verify the pause boundary.
	_game.actor.move_to(Vector2i(-1, -4))
	await physics_frame
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	var slider := graphics.base_brightness
	var stopped := _game.walk.position
	var destination := _game.walk.destination
	var snapshot := _game.manager.snapshot()
	var bounds := slider.get_global_rect()
	var slider_point := Vector2(bounds.end.x - 3.0, bounds.get_center().y)
	Inputs.hover(root, slider_point)
	Inputs.click(root, slider_point)
	var updated := slider.value
	_check(hud.settings_tabs.current_tab == 1 and updated == 100.0
		and is_equal_approx(float(globals.get("params/base_brightness")), updated / 100.0),
		"Clicking Base brightness updates the shader override while Settings is open")
	_click(graphics.pixel_textures)
	var cfg := ConfigFile.new()
	await physics_frame
	_check(cfg.load(_settings_path) == OK
		and float(cfg.get_value("display", "base_brightness", -1.0)) == updated
		and cfg.get_value("display", "pixel_textures", true) == false
		and globals.get("params/pixel_textures") == false and slider.value == updated
		and _aa_matches(3) and cfg.get_value("display", "anti_aliasing") == "smaa",
		"Pixel textures and Base brightness save independently of the live SMAA choice")
	_check(paused and _game.walk.position == stopped and _game.walk.destination == destination
		and _game.manager.snapshot() == snapshot and not FileAccess.file_exists(_game.saves.current_path),
		"Graphics changes leave the paused route and game checkpoint untouched")
	_click(hud.gear)
	for tick in range(3):
		await physics_frame
	_check(not paused and _game.walk.destination == destination and _game.walk.position != stopped,
		"Closing Graphics resumes the original walk")


func _check_extra_lighting() -> void:
	var hud := _game.hud
	var graphics := _graphics()
	var env: Environment = _game.get_node("WorldEnvironment").environment
	var grid := _game.ground.grid
	var snapshot := _game.manager.snapshot()
	var old_mask: Variant = grid.get_shader_parameter("contact_mask")
	_check(graphics.light_bloom.button_pressed and graphics.contact_shadows.button_pressed
		and graphics.bloom_intensity.value == 35.0 and graphics.contact_intensity.value == 55.0
		and env.glow_enabled and old_mask is ImageTexture,
		"Cold startup enables both enhancements at their separate defaults")
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	var page := hud.settings_tabs.get_current_tab_control() as ScrollContainer
	page.ensure_control_visible(graphics.bloom_intensity)
	await _draw_ui()
	_set_slider(graphics.bloom_intensity, 0.0)
	_check(not env.glow_enabled and graphics.light_bloom.button_pressed
		and grid.get_shader_parameter("contact_mask") == old_mask,
		"Zero bloom disables native glow without changing the contact texture")
	_set_slider(graphics.bloom_intensity, 65.0)
	_check(env.glow_enabled and is_equal_approx(env.glow_intensity, 0.91)
		and graphics.contact_intensity.value == 55.0,
		"Bloom previews a stronger glow while contact intensity is unchanged")
	page.ensure_control_visible(graphics.light_bloom)
	await _draw_ui()
	_click(graphics.light_bloom)
	_check(not env.glow_enabled and not graphics.bloom_intensity.is_visible_in_tree()
		and graphics.bloom_intensity.value == 65.0 and graphics.contact_intensity.is_visible_in_tree(),
		"Turning bloom off preserves its value and keeps the separate contact controls")
	page.ensure_control_visible(graphics.contact_intensity)
	await _draw_ui()
	_set_slider(graphics.contact_intensity, 0.0)
	_check(graphics.contact_shadows.button_pressed and grid.get_shader_parameter("contact_mask") == null
		and float(grid.get_shader_parameter("contact_strength")) == 0.0,
		"Zero contact intensity releases the active mask without turning its switch off")
	_set_slider(graphics.contact_intensity, 70.0)
	_check(grid.get_shader_parameter("contact_mask") is ImageTexture
		and is_equal_approx(float(grid.get_shader_parameter("contact_strength")), 0.364),
		"Contact intensity restores the mask and previews its new strength")
	page.ensure_control_visible(graphics.contact_shadows)
	await _draw_ui()
	_click(graphics.contact_shadows)
	await _draw_ui()
	_check(not graphics.contact_intensity.is_visible_in_tree() and graphics.contact_intensity.value == 70.0
		and grid.get_shader_parameter("contact_mask") == null and not env.glow_enabled,
		"The contact switch hides only its own slider and releases its mask")
	_click(graphics.contact_shadows)
	await _draw_ui()
	var cfg := ConfigFile.new()
	_check(paused and _game.manager.snapshot() == snapshot and cfg.load(_settings_path) == OK
		and cfg.get_value("display", "light_bloom", true) == false
		and cfg.get_value("display", "contact_shadows", false) == true
		and float(cfg.get_value("display", "bloom_intensity", -1.0)) == 65.0
		and float(cfg.get_value("display", "contact_intensity", -1.0)) == 70.0,
		"All four enhancement settings save independently without changing the paused world")
	_click(hud.gear)
	await _check_contact_model()
	await _check_interactive_contact_model()


func _check_camera_effects() -> void:
	var hud := _game.hud
	var graphics := _graphics()
	var post := _post()
	if not _check(post != null, "Graphics has a shared view effect attached to the player"):
		return
	var material := post.material_override as ShaderMaterial
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	var checkpoint := _game.manager.snapshot()
	var position := _game.walk.position
	var page := hud.settings_tabs.get_current_tab_control() as ScrollContainer
	page.ensure_control_visible(graphics.pixel_textures)
	await _draw_ui()
	_click(graphics.pixel_textures)
	_check(graphics.pixel_textures.button_pressed and _post_matches(0.5, 0.2),
		"Enabling Pixel textures does not change the default AO or Film grain")
	_click(graphics.pixel_textures)
	_check(not graphics.pixel_textures.button_pressed and _post_matches(0.5, 0.2),
		"Disabling Pixel textures leaves Film grain active at 20%")

	page.ensure_control_visible(graphics.film_grain)
	await _draw_ui()
	_click(graphics.film_grain)
	await _draw_ui()
	_check(_post_matches(0.5, 0.0), "Disabling Film grain stops its clock and preserves AO")
	page.ensure_control_visible(graphics.occlusion_intensity)
	await _draw_ui()
	_set_slider(graphics.occlusion_intensity, 0.0)
	_check(graphics.ambient_occlusion.button_pressed and _post_matches(0.0, 0.0),
		"Zero AO leaves its switch on but hides the shared pass and leaves the clock stopped")
	page.ensure_control_visible(graphics.film_grain)
	await _draw_ui()
	_click(graphics.film_grain)
	await _draw_ui()
	page.ensure_control_visible(graphics.film_intensity)
	await _draw_ui()
	_check(graphics.film_grain.button_pressed and _post_matches(0.0, 0.2),
		"Enabling Film grain activates the same pass at the saved strength with AO at zero")
	_set_slider(graphics.film_intensity, 0.0)
	_check(graphics.film_grain.button_pressed and _post_matches(0.0, 0.0),
		"Zero film strength hides the otherwise unused pass and stops the film clock")
	_set_slider(graphics.film_intensity, 40.0)
	page.ensure_control_visible(graphics.occlusion_intensity)
	await _draw_ui()
	_set_slider(graphics.occlusion_intensity, 65.0)
	_check(_post() == post and _post_matches(0.65, 0.4) and _aa_matches(3),
		"AO and Film grain use one pass without changing Anti-aliasing")
	page.ensure_control_visible(graphics.ambient_occlusion)
	await _draw_ui()
	_click(graphics.ambient_occlusion)
	await _draw_ui()
	_check(not graphics.occlusion_intensity.is_visible_in_tree() and _post_matches(0.0, 0.4),
		"Turning AO off hides its slider and leaves Film grain active")
	page.ensure_control_visible(graphics.film_grain)
	await _draw_ui()
	_click(graphics.film_grain)
	await _draw_ui()
	_check(not graphics.film_intensity.is_visible_in_tree() and _post_matches(0.0, 0.0),
		"Turning both effects off stops draws and film updates without deleting the shared pass")
	_click(graphics.film_grain)
	await _draw_ui()
	var frozen: Variant = material.get_shader_parameter("film_frame")
	await create_timer(0.12).timeout
	var cfg := ConfigFile.new()
	_check(paused and material.get_shader_parameter("film_frame") == frozen
		and _game.walk.position == position and _game.manager.snapshot() == checkpoint
		and cfg.load(_settings_path) == OK
		and cfg.get_value("display", "ambient_occlusion") == false and cfg.get_value("display", "occlusion_intensity") == 65.0
		and cfg.get_value("display", "film_grain") == true and cfg.get_value("display", "film_intensity") == 40.0,
		"Paused Graphics saves the four separate AO and film preferences without advancing the film clock or world")
	_click(hud.gear)
	await create_timer(0.12).timeout
	_check(not paused and int(material.get_shader_parameter("film_frame")) > int(frozen),
		"Leaving Settings resumes film grain frame changes during play")


func _check_cel_shading() -> void:
	var hud := _game.hud
	var graphics := _graphics()
	var post := _post()
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	var page := hud.settings_tabs.get_current_tab_control() as ScrollContainer
	var checkpoint := _game.manager.snapshot()
	var route_revision := _game.walk.route_revision
	var zoom := _game.camera._zoom
	_check(not graphics.cel_intensity.is_visible_in_tree() and not graphics.outline_thickness.is_visible_in_tree(),
		"Cel shading starts with both dependent sliders hidden")
	page.ensure_control_visible(graphics.cel_shading)
	await _draw_ui()
	_click(graphics.cel_shading)
	await _draw_ui()
	_check(graphics.cel_intensity.is_visible_in_tree() and graphics.outline_thickness.is_visible_in_tree()
		and _cel_matches(1.0, 1.0) and _post_matches(0.0, 0.4, true),
		"Enabling Cel shading previews its default intensity and outline beside Film grain")
	page.ensure_control_visible(graphics.film_grain)
	await _draw_ui()
	_click(graphics.film_grain)
	_check(_post() == post and _post_matches(0.0, 0.0, true),
		"Outlines alone keep the shared camera pass visible with the grain clock stopped")
	page.ensure_control_visible(graphics.outline_thickness)
	await _draw_ui()
	_set_slider(graphics.outline_thickness, 0.0)
	_check(_cel_matches(1.0, 0.0) and _post_matches(0.0, 0.0),
		"Zero outline thickness leaves the shading bands and hides the idle camera pass")
	_set_slider(graphics.outline_thickness, 3.0)
	page.ensure_control_visible(graphics.cel_intensity)
	await _draw_ui()
	_set_slider(graphics.cel_intensity, 0.0)
	_check(graphics.cel_shading.button_pressed and graphics.cel_intensity.is_visible_in_tree()
		and graphics.outline_thickness.is_visible_in_tree() and graphics.outline_thickness.value == 3.0
		and _cel_matches(0.0, 3.0) and _post_matches(0.0, 0.0),
		"Zero intensity stops the bands and outlines while both settings stay available")
	_set_slider(graphics.cel_intensity, 80.0)
	var cel_level := graphics.cel_intensity.get_node("../Level") as Label
	var outline_level := graphics.outline_thickness.get_node("../Level") as Label
	_check(_cel_matches(0.8, 3.0) and _post_matches(0.0, 0.0, true)
		and cel_level.text == "80%" and outline_level.text == "3 px",
		"Adjusting intensity previews the chosen strength with the custom outline thickness")
	page.ensure_control_visible(graphics.cel_shading)
	await _draw_ui()
	_click(graphics.cel_shading)
	await _draw_ui()
	var cfg := ConfigFile.new()
	_check(not graphics.cel_intensity.is_visible_in_tree() and not graphics.outline_thickness.is_visible_in_tree()
		and _cel_matches(0.0, 3.0) and _post_matches(0.0, 0.0) and cfg.load(_settings_path) == OK
		and cfg.get_value("display", "cel_shading", true) == false
		and cfg.get_value("display", "cel_intensity", -1.0) == 80.0
		and cfg.get_value("display", "outline_thickness", -1.0) == 3.0,
		"Turning Cel shading off hides its rows and saves its switch independently of both values")
	_click(graphics.cel_shading)
	await _draw_ui()
	page.ensure_control_visible(graphics.film_grain)
	await _draw_ui()
	_click(graphics.film_grain)
	_check(paused and _game.manager.snapshot() == checkpoint and _game.walk.route_revision == route_revision
		and _game.camera._zoom == zoom and _cel_matches(0.8, 3.0) and _post_matches(0.0, 0.4, true),
		"Re-enabling Cel shading restores the selected strength and thickness without moving the world")
	_click(hud.gear)


func _check_graphics_rows() -> void:
	var hud := _game.hud
	var graphics := _graphics()
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	var page := hud.settings_tabs.get_current_tab_control() as ScrollContainer
	_click(graphics.cel_shading)
	await _draw_ui()
	var controls: Array[Control] = [
		graphics.base_brightness, graphics.anti_aliasing, graphics.pixel_textures, graphics.cel_shading,
		graphics.cel_intensity, graphics.outline_thickness, graphics.shadows, graphics.shadow_intensity,
		graphics.shadow_color, graphics.contact_shadows, graphics.contact_intensity, graphics.ambient_occlusion,
		graphics.occlusion_intensity, graphics.light_bloom, graphics.bloom_intensity,
		graphics.film_grain, graphics.film_intensity,
	]
	var rows: Array[Control] = []
	for control in controls:
		var row := control
		while row.get_parent() != graphics:
			row = row.get_parent() as Control
		rows.append(row)
	var previous_min := root.min_size
	root.min_size = Vector2i.ZERO
	for size in [Vector2i(1280, 720), Vector2i(320, 568), Vector2i(568, 320)]:
		root.size = size
		await _draw_ui()
		var clip := page.get_global_rect()
		var last_bottom := -INF
		var contained := root.get_visible_rect().encloses(hud.panel.get_global_rect())
		var bad_rows := PackedStringArray()
		rows.sort_custom(func(a: Control, b: Control) -> bool: return a.global_position.y < b.global_position.y)
		for row in rows:
			var bounds := row.get_global_rect()
			if (not row.is_visible_in_tree() or bounds.position.y < last_bottom
					or bounds.position.x < clip.position.x or bounds.end.x > clip.end.x):
				bad_rows.append("%s %s" % [row.name, bounds])
			last_bottom = bounds.end.y
		var diagnostic := "" if contained and bad_rows.is_empty() else (
			" (viewport %s, panel %s, clip %s, controls %s)" % [
				root.get_visible_rect(), hud.panel.get_global_rect(), clip, ", ".join(bad_rows)])
		_check(root.size == size and contained and bad_rows.is_empty(),
			"Every Graphics control fits on its own row at %d × %d%s" % [size.x, size.y, diagnostic])
		if size == Vector2i(320, 568):
			var labels := PackedStringArray()
			var distinct := true
			for slider: HSlider in [graphics.cel_intensity, graphics.shadow_intensity,
					graphics.contact_intensity, graphics.occlusion_intensity, graphics.bloom_intensity,
					graphics.film_intensity]:
				var label := slider.get_node_or_null("../Label") as Label
				var caption := label.text.strip_edges().to_lower() if label else ""
				distinct = distinct and not caption.is_empty() and label.is_visible_in_tree() and not labels.has(caption)
				labels.append(caption)
			_check(distinct, "Each compact intensity slider has its own visible label")
	page.scroll_vertical = 0
	await _draw_ui()
	var header: Button = hud.get_node("%Close")
	var close_rect := header.get_global_rect()
	var save_rect := hud.save_exit.get_global_rect()
	var preferences := FileAccess.get_file_as_bytes(_settings_path)
	var bottom := await _wheel_to_graphics_control(page, graphics.film_intensity)
	var bottom_offset := page.scroll_vertical
	var top := await _wheel_to_graphics_control(page, graphics.base_brightness)
	_check(bottom and top and page.scroll_vertical < bottom_offset
		and header.is_visible_in_tree() and hud.save_exit.is_visible_in_tree()
		and header.get_global_rect() == close_rect and hud.save_exit.get_global_rect() == save_rect
		and FileAccess.get_file_as_bytes(_settings_path) == preferences,
		"The short Graphics tab scrolls to the last row and back with its header and Save and Exit fixed")
	root.size = Vector2i(1280, 720)
	root.min_size = previous_min
	await _draw_ui()
	page.ensure_control_visible(graphics.cel_shading)
	await _draw_ui()
	_click(graphics.cel_shading)
	_click(hud.gear)
	await _draw_ui()


func _wheel_to_graphics_control(page: ScrollContainer, control: Control) -> bool:
	var clip := page.get_global_rect()
	Inputs.hover(root, clip.get_center())
	for step in range(60):
		var bounds := control.get_global_rect()
		if clip.encloses(bounds):
			return true
		var direction := MOUSE_BUTTON_WHEEL_UP if bounds.position.y < clip.position.y else MOUSE_BUTTON_WHEEL_DOWN
		Inputs.mouse_button(root, clip.get_center(), direction, true)
		Inputs.mouse_button(root, clip.get_center(), direction, false)
		await _draw_ui()
	return false


func _cel_matches(strength: float, thickness: float) -> bool:
	var post := _post()
	if post == null:
		return false
	var globals := _graphics().get_node("Globals")
	var material := post.material_override as ShaderMaterial
	return is_equal_approx(float(globals.get("params/cel_strength")), strength) \
		and is_equal_approx(float(material.get_shader_parameter("outline_strength")), strength) \
		and (strength == 0.0 or is_equal_approx(float(material.get_shader_parameter("outline_thickness")), thickness))


func _check_cel_defaults(profile: String) -> void:
	var graphics := _graphics()
	_check(not graphics.cel_shading.button_pressed and graphics.cel_intensity.value == 100.0
		and graphics.outline_thickness.value == 1.0 and _cel_matches(0.0, 1.0),
		"%s starts with Cel shading off, intensity at 100%% and outlines at 1 px" % profile)


func _post() -> MeshInstance3D:
	return _game.player.get_node_or_null("PostProcess") as MeshInstance3D


func _post_matches(occlusion: float, film: float, outlines := false) -> bool:
	var post := _post()
	if post == null:
		return false
	var material := post.material_override as ShaderMaterial
	var clock := post.get_node("FilmClock") as Timer
	return post.visible == (occlusion > 0.0 or film > 0.0 or outlines) and clock.is_stopped() == (film == 0.0) \
		and is_equal_approx(float(material.get_shader_parameter("occlusion_strength")), occlusion) \
		and is_equal_approx(float(material.get_shader_parameter("film_strength")), film)


func _check_post_defaults(profile: String) -> void:
	var graphics := _graphics()
	_check(graphics.ambient_occlusion.button_pressed and graphics.occlusion_intensity.value == 50.0
		and graphics.film_grain.button_pressed and graphics.film_intensity.value == 20.0
		and _post_matches(0.5, 0.2), "%s uses AO at 50%% and Film grain on at 20%%" % profile)


func _check_contact_model() -> void:
	var before: Variant = _game.grid.get_shader_parameter("contact_bounds")
	var chair := preload("res://game/world/village/chair.glb").instantiate() as Node3D
	chair.position = Vector3(27.0, _game.ground.height_at(Vector2(27, 24), 0), 24.0)
	_game.ground.add_child(chair)
	_game.ground.apply_paint(chair)
	await _draw_ui()
	_check(_game.grid.get_shader_parameter("contact_bounds") != before,
		"A furniture model arriving on active terrain expands the contact mask")
	chair.free()
	await _draw_ui()
	_check(_game.grid.get_shader_parameter("contact_bounds") == before,
		"Retiring the furniture restores the mask to the resident footprint")


func _check_interactive_contact_model() -> void:
	var target := _game.yard.targets_by_id.get(&"cottage_table") as WorldPick.Interactable
	var view: InteractableView
	for node in _game.yard.find_children("*", "StaticBody3D", true, false):
		if node is InteractableView and node.target == target:
			view = node
			break
	if not _check(view != null, "Find the active cottage table's interactive view"):
		return
	paused = true
	await _draw_ui()
	var initial := _contact_pixels()
	var bounds: Variant = _game.grid.get_shader_parameter(&"contact_bounds")
	var original := view.model.position
	view.hide()
	await _draw_ui()
	var hidden := _contact_pixels()
	view.model.position.x += 1.0
	view.show()
	await _draw_ui()
	var shifted := _contact_pixels()
	_check(not shifted.is_empty() and shifted != initial and shifted != hidden
		and _game.grid.get_shader_parameter(&"contact_bounds") == bounds,
		"Returning furniture at a different position changes the contact pixels within the same mask bounds")
	view.hide()
	view.model.position = original
	view.show()
	await _draw_ui()
	_check(not initial.is_empty() and hidden != initial and _contact_pixels() == initial,
		"The live interactive table adds contact shading that follows its visibility")
	paused = false


func _contact_pixels() -> PackedByteArray:
	var mask := _game.grid.get_shader_parameter("contact_mask") as ImageTexture
	return mask.get_image().get_data() if mask else PackedByteArray()


func _check_shadow_strength(page: ScrollContainer, late: SpotLight3D) -> void:
	var graphics := _graphics()
	var sun := _game.ground.get_node("Sunlight") as DirectionalLight3D
	var globals := graphics.get_node("Globals")
	var normal_share: Vector3 = globals.get("params/daylight_share")
	var normal_energy := sun.light_energy
	page.ensure_control_visible(graphics.shadow_intensity)
	await _draw_ui()
	_set_slider(graphics.shadow_intensity, 0.0)
	_check(graphics.shadows.button_pressed and graphics.shadow_intensity.value == 0.0
		and _world_shadows(true, false)
		and is_zero_approx(sun.light_energy) and not late.shadow_enabled,
		"Zero intensity leaves the switch on with no daylight or native shadow passes")
	_set_slider(graphics.shadow_intensity, 5.0)
	var first_share: Vector3 = globals.get("params/daylight_share")
	_check(graphics.shadow_intensity.value == 5.0 and _world_shadows(true, true) and late.shadow_enabled
		and is_equal_approx(late.shadow_opacity, 0.05)
		and sun.light_energy > 0.0 and sun.light_energy < normal_energy * 0.25
		and first_share.length() < normal_share.length() * 0.25,
		"The 5% step eases in daylight and shadow opacity without a jump")
	_set_slider(graphics.shadow_intensity, 40.0)
	_check(graphics.shadow_intensity.value == 40.0 and _world_shadows(true, true)
		and is_equal_approx(late.shadow_opacity, 0.4)
		and is_equal_approx(sun.light_energy, normal_energy),
		"40% restores the usual daylight with a separately controlled shadow opacity")


func _check_shadow_color(page: ScrollContainer) -> void:
	var graphics := _graphics()
	var swatch := graphics.shadow_color
	var chosen := Color("5278ab")
	var original := swatch.color
	page.ensure_control_visible(swatch)
	await _draw_ui()
	if not await _pick_hex(swatch, chosen):
		return
	var cfg := ConfigFile.new()
	_check(cfg.load(_settings_path) == OK and cfg.get_value("display", "shadow_color") == chosen
		and _game.grid.get_shader_parameter("shadow_color") == chosen,
		"Closing the shadow picker commits the live terrain color")
	_click(graphics.reset_shadow_color)
	_check(swatch.color == original and _game.grid.get_shader_parameter("shadow_color") == original
		and cfg.load(_settings_path) == OK and cfg.get_value("display", "shadow_color") == original,
		"Reset restores and saves the warm default shadow color")
	# Leave an explicit different RGB choice for the map and reload checks.
	await _pick_hex(swatch, chosen)


func _pick_hex(swatch: ColorPickerButton, color: Color) -> bool:
	_click(swatch)
	await _draw_ui()
	var popup := swatch.get_popup()
	var picker := swatch.get_picker()
	var previous := swatch.color.to_html(false).to_lower()
	var field: LineEdit
	for candidate: LineEdit in picker.find_children("*", "LineEdit", true, false):
		if candidate.is_visible_in_tree() and candidate.text.trim_prefix("#").to_lower() == previous:
			field = candidate
			break
	if not _check(popup.visible and field != null and not swatch.edit_alpha,
			"The native RGB shadow picker opens with an editable hex field"):
		popup.hide()
		return false
	field.grab_focus()
	field.text = color.to_html(false)
	for pressed in [true, false]:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = pressed
		popup.push_input(enter, true)
	await _draw_ui()
	var live: bool = swatch.color == color and _game.grid.get_shader_parameter("shadow_color") == color
	popup.hide()
	await _draw_ui()
	return _check(live, "The native RGB hex field previews the chosen color while paused")


func _set_slider(slider: HSlider, amount: float) -> void:
	var bounds := slider.get_global_rect()
	var ratio := (amount - slider.min_value) / (slider.max_value - slider.min_value)
	var inset := slider.get_theme_icon("grabber").get_width() * 0.5
	var x := lerpf(bounds.position.x + inset, bounds.end.x - inset, ratio)
	var point := Vector2(x, bounds.get_center().y)
	Inputs.hover(root, point)
	Inputs.click(root, point)


func _check_shadows() -> void:
	var hud := _game.hud
	var shadow_switch := _graphics().shadows
	var traveller_meshes := _game.figure.find_children("*", "MeshInstance3D", true, false)
	var region: Node3D = _game.ground.regions.values().front()
	var terrain := region.get_node("Terrain") as MeshInstance3D
	_check(not traveller_meshes.is_empty() and traveller_meshes.all(func(mesh: MeshInstance3D) -> bool:
		return mesh.layers & TRAVELLER_LIGHT_LAYER != 0) and terrain.layers & TRAVELLER_LIGHT_LAYER == 0,
		"Traveller lantern casters use a separate render layer from terrain")
	var late := _attach_model_lantern()
	_check(late.shadow_enabled and late.shadow_caster_mask == TRAVELLER_LIGHT_LAYER,
		"A model attached to loaded terrain receives traveller-only lantern shadows")
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	var stopped := _game.walk.position
	var destination := _game.walk.destination
	var snapshot := _game.manager.snapshot()
	var page := hud.settings_tabs.get_current_tab_control() as ScrollContainer
	await _check_shadow_strength(page, late)
	await _check_shadow_color(page)
	page.ensure_control_visible(shadow_switch)
	await _draw_ui()
	_click(shadow_switch)
	var saved := ConfigFile.new()
	_check(not shadow_switch.button_pressed and _world_shadows(true, false)
		and saved.load(_settings_path) == OK and saved.get_value("display", "shadows", true) == false,
		"The Graphics switch immediately disables native shadows and saves while paused")
	var disabled_late := _attach_model_lantern()
	_check(not disabled_late.shadow_enabled and not late.shadow_enabled,
		"Existing and later model lanterns do not render shadows while disabled")
	_check(paused and _game.walk.position == stopped and _game.walk.destination == destination
		and _game.manager.snapshot() == snapshot and _graphics().base_brightness.value == 100.0
		and not _graphics().pixel_textures.button_pressed,
		"Switching Shadows preserves the paused route, world and other Graphics preferences")
	_click(hud.gear)
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	page.ensure_control_visible(shadow_switch)
	await _draw_ui()
	_check(paused and shadow_switch.is_visible_in_tree() and not shadow_switch.button_pressed
		and not _graphics().shadow_color.is_visible_in_tree() and _graphics().shadow_intensity.value == 40.0,
		"Reopening Graphics still shows Shadows off")
	_click(shadow_switch)
	_check(shadow_switch.button_pressed and _world_shadows(true, true)
		and disabled_late.shadow_enabled and late.shadow_enabled,
		"Turning Shadows back on also updates every available lantern")
	_click(hud.gear)
	late.get_parent().free()
	disabled_late.get_parent().free()

	var previous_sun: WeakRef = weakref(_game.ground.get_node("Sunlight"))
	var camera_post := _post()
	var gallery := _game.manager.visit_map(&"asset_map").is_empty()
	await _draw_ui()
	_check(gallery and _world_shadows(true, true) and not previous_sun.get_ref(),
		"Travel to the Asset Map releases Ashwick's sun and applies shadows to the new map")
	var returned := _game.manager.visit_map(&"ashwick").is_empty()
	await _draw_ui()
	if not _check(returned and _world_shadows(true, true),
			"Returning to Ashwick prepares lighting for the new surface"):
		return
	var surface_sun: WeakRef = weakref(_game.ground.get_node("Sunlight"))
	var stairs := CellarFixture.reveal(_game)
	if not _check(stairs != null and _game.actor.interact(stairs, &"Enter"), "Start the cellar approach"):
		return
	for tick in range(900):
		if _game.yard.definition.map_id == &"ashwick_cellar":
			break
		await physics_frame
	await _draw_ui()
	_check(_game.yard.definition.map_id == &"ashwick_cellar" and _world_shadows(false, true)
		and not surface_sun.get_ref()
		and _game.grid.get_shader_parameter("shadow_color") == Color("5278ab")
		and _game.grid.get_shader_parameter("contact_mask") is ImageTexture,
		"The cellar retains its local lantern shadows with no sun or daylight")
	_click(hud.gear)
	await _draw_ui()
	GraphicsFixture.click_tab(root, hud.settings_tabs, 1)
	await _draw_ui()
	page.ensure_control_visible(shadow_switch)
	await _draw_ui()
	_click(shadow_switch)
	_check(not shadow_switch.button_pressed and _world_shadows(false, false),
		"The same setting toggles cellar lantern shadows without adding daylight")
	_check(_post() == camera_post and _post_matches(0.0, 0.4, true) and _cel_matches(0.8, 3.0),
		"The same camera pass and Cel shading values survive surface and cellar travel")
	_click(hud.gear)


func _attach_model_lantern() -> SpotLight3D:
	var model := Node3D.new()
	var lamp := SpotLight3D.new()
	model.add_child(lamp)
	_game.ground.add_child(model)
	# Streaming calls this after attaching a new model to the scene.
	_game.ground.apply_paint(model)
	return lamp


func _world_shadows(outdoors: bool, enabled: bool) -> bool:
	var sun := _game.ground.get_node_or_null("Sunlight") as DirectionalLight3D
	var share: Variant = _graphics().get_node("Globals").get("params/daylight_share")
	var suns := _game.find_children("*", "DirectionalLight3D", true, false).size()
	if not share is Vector3 or suns != int(outdoors) or (sun != null) != outdoors:
		return false
	var expected_opacity := _graphics().shadow_intensity.ratio
	if outdoors and (sun.visible != enabled or sun.shadow_enabled != enabled
			or (enabled and sun.light_energy <= 0.0) or not is_equal_approx(sun.shadow_opacity, expected_opacity)):
		return false
	if outdoors and enabled:
		if share.x <= 0.0 or share.z <= 0.0:
			return false
	elif share != Vector3.ZERO:
		return false
	var lamps := _game.ground.find_children("*", "SpotLight3D", true, false)
	for lamp: SpotLight3D in lamps:
		if (lamp.shadow_enabled != enabled or lamp.light_energy <= 0.0
				or not is_equal_approx(lamp.shadow_opacity, expected_opacity)
				or (enabled and lamp.shadow_caster_mask != TRAVELLER_LIGHT_LAYER)):
			return false
	for light: OmniLight3D in _game.ground.find_children("*", "OmniLight3D", true, false):
		if light.shadow_enabled or light.light_energy <= 0.0:
			return false
	return not lamps.is_empty()


func _check_older_and_invalid_preferences() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "pixel_textures", false)
	cfg.set_value("display", "surface_grain", 0.0)
	_check(cfg.save(_settings_path) == OK, "Create a profile with the original Pixel textures key")
	await _mount()
	_check(not _graphics().pixel_textures.button_pressed and _graphics().base_brightness.value == 45.0,
		"Older preferences retain Pixel textures and use the new brightness default")
	_check(_aa_matches(0), "A profile with no anti-aliasing key defaults to Off")
	_check_post_defaults("An old profile without AO and Film grain settings")
	_check_cel_defaults("An old profile without Cel shading settings")
	_check(_graphics().get_node_or_null("%SurfaceGrain") == null
		and not ProjectSettings.has_setting("shader_globals/surface_grain"),
		"A legacy Surface grain preference has no active control or shader override")
	_check(_graphics().shadows.button_pressed and _graphics().shadow_intensity.value == 85.0
		and _graphics().shadow_color.color == Color("706960") and _world_shadows(true, true),
		"A profile with no Shadows key receives the on default")
	await _unmount()
	cfg.set_value("display", "pixel_textures", "invalid")
	cfg.set_value("display", "base_brightness", "invalid")
	cfg.set_value("display", "anti_aliasing", "invalid")
	cfg.set_value("display", "shadows", "invalid")
	cfg.set_value("display", "shadow_intensity", "invalid")
	cfg.set_value("display", "shadow_color", Color(0.1, 0.2, 0.3, 0.4))
	cfg.set_value("display", "light_bloom", "invalid")
	cfg.set_value("display", "bloom_intensity", "invalid")
	cfg.set_value("display", "ambient_occlusion", "invalid")
	cfg.set_value("display", "occlusion_intensity", "invalid")
	cfg.set_value("display", "film_grain", "invalid")
	cfg.set_value("display", "film_intensity", "invalid")
	cfg.set_value("display", "contact_shadows", "invalid")
	cfg.set_value("display", "contact_intensity", "invalid")
	cfg.set_value("display", "cel_shading", "invalid")
	cfg.set_value("display", "cel_intensity", "invalid")
	cfg.set_value("display", "outline_thickness", "invalid")
	_check(cfg.save(_settings_path) == OK, "Create malformed Graphics values")
	await _mount()
	_check(_graphics().pixel_textures.button_pressed and _graphics().base_brightness.value == 45.0,
		"Malformed values fall back to the Graphics defaults")
	_check(_aa_matches(0), "An unknown anti-aliasing mode falls back to Off")
	_check_post_defaults("Malformed AO and Film grain settings")
	_check_cel_defaults("A profile with malformed Cel shading settings")
	_check(_graphics().shadows.button_pressed and _graphics().shadow_intensity.value == 85.0
		and _graphics().shadow_color.color == Color("706960") and _world_shadows(true, true),
		"Malformed Shadows preference falls back to on")
	_check(_graphics().shadow_intensity.value == 85.0 and _graphics().shadow_color.color == Color("706960")
		and _graphics().light_bloom.button_pressed and _graphics().bloom_intensity.value == 35.0
		and _graphics().contact_shadows.button_pressed and _graphics().contact_intensity.value == 55.0,
		"Invalid color and enhancement strengths fall back to their own defaults")
	await _unmount()
	cfg.set_value("display", "anti_aliasing", 2)
	cfg.set_value("display", "base_brightness", -20)
	cfg.set_value("display", "occlusion_intensity", -25)
	cfg.set_value("display", "film_grain", true)
	cfg.set_value("display", "film_intensity", 200)
	cfg.set_value("display", "cel_shading", true)
	cfg.set_value("display", "cel_intensity", 250.0)
	cfg.set_value("display", "outline_thickness", -1.0)
	_check(cfg.save(_settings_path) == OK, "Create a profile with out-of-range Graphics values")
	await _mount()
	_check(_graphics().base_brightness.value == _graphics().base_brightness.min_value
		and is_equal_approx(float(_graphics().get_node("Globals").get("params/base_brightness")), 0.4),
		"Out-of-range numeric brightness is clamped before applying the shader override")
	_check(_aa_matches(0), "A non-string anti-aliasing preference falls back to Off")
	_check(_graphics().occlusion_intensity.value == 0.0 and _graphics().film_intensity.value == 100.0
		and _post_matches(0.0, 1.0), "Out-of-range AO and Film grain strengths clamp to their own ranges")
	_check(_graphics().cel_intensity.value == 100.0 and _graphics().outline_thickness.value == 0.0
		and _cel_matches(1.0, 0.0), "Out-of-range cel intensity and thickness clamp before preview")
	await _unmount()
	cfg.set_value("display", "film_grain", false)
	cfg.set_value("display", "film_intensity", 65.0)
	cfg.set_value("display", "cel_shading", false)
	cfg.set_value("display", "cel_intensity", 71.0)
	cfg.set_value("display", "outline_thickness", 1.9)
	_check(cfg.save(_settings_path) == OK, "Save explicit Film grain and Cel shading Off choices with custom values")
	await _mount()
	_check(not _graphics().film_grain.button_pressed and _graphics().film_intensity.value == 65.0
		and _post_matches(0.0, 0.0), "Reload retains the explicit Film grain Off choice and its 65% strength")
	_check(not _graphics().cel_shading.button_pressed and _graphics().cel_intensity.value == 70.0
		and _graphics().outline_thickness.value == 2.0 and _cel_matches(0.0, 2.0),
		"An explicit Cel shading Off choice loads with both values snapped to their slider steps")
	await _unmount()


func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	Inputs.hover(root, point)
	Inputs.click(root, point)


func _wheel_up(point: Vector2) -> void:
	Inputs.mouse_button(root, point, MOUSE_BUTTON_WHEEL_UP, true)
	Inputs.mouse_button(root, point, MOUSE_BUTTON_WHEEL_UP, false)


func _draw_ui() -> void:
	await process_frame
	await process_frame


func _check(condition: bool, description: String) -> bool:
	if condition:
		_passed += 1
		print("PASS: ", description)
	else:
		_failed += 1
		push_error("FAIL: " + description)
	return condition
