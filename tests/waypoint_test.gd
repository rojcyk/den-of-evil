extends SceneTree
## Exercise the preview through the same picks and context menu as play.

const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Ground := preload("res://game/world/ground.gd")
const Waypoint := preload("res://game/world/waypoint.gd")
const WaypointView := preload("res://game/world/village/waypoint_view.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const ASHWICK := &"ashwick"
const GALLERY := &"asset_map"
const WAYPOINT := &"waypoint"
const MODEL := "res://game/world/village/waypoint.tscn"
const FOOTPRINT := Rect2i(-1, -1, 3, 3)
const HUM := "res://game/audio/ashwick/waypoint_hum.ogg"
const ACTIVATE_CUE := "res://game/audio/interaction/waypoint_activate.ogg"
const DEACTIVATE_CUE := "res://game/audio/interaction/waypoint_deactivate.ogg"
const STEP := 1.0 / 60.0

var _game: Game
var _folder: String
var _toggle_cues: Array[String] = []
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = OS.get_temp_dir().path_join("den-waypoint-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate the waypoint preview profile"):
		_game = Main.instantiate() as Game
		_game.saves.directory = _folder
		_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
		root.size = Vector2i(1280, 720)
		root.add_child(_game)
		_game.set_process(false)
		_game.set_physics_process(false)
		_game.get_node("Cues").child_entered_tree.connect(_hear_toggle)
		root.focus_entered.emit()
		await process_frame
		if _check(_game.yard and _game.yard.definition.map_id == ASHWICK, "Begin in Ashwick"):
			await _exercise()
		_game.hud.effects_volume.value = 0.0
		_game.queue_free()
		await process_frame
		_game = null
		paused = false
		for file in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(file))
		_check(DirAccess.remove_absolute(_folder) == OK, "Remove the isolated profile")
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE + [HUM, ACTIVATE_CUE, DEACTIVATE_CUE]),
		"Release the village ambience and waypoint recordings")
	print("Waypoint tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _exercise() -> void:
	var waypoint := _waypoint()
	var placement := _game.yard.placements.get(WAYPOINT) as Placement
	if not _check(waypoint and placement and placement.footprint() == FOOTPRINT
			and placement.model_path == MODEL and _preview_matches(false),
			"The inactive 3 × 3 waypoint shares the square's ground grid material"):
		return
	var floor := true
	for x in range(-1, 2):
		for z in range(-1, 2):
			var pick := _game.world.pick(Vector2i(x, z))
			floor = floor and pick and pick.ground and pick.primary == null and waypoint in pick.targets
	_check(floor, "All nine tiles offer the waypoint in their context menu and keep ground as the primary pick")
	_check(_decorative_border(waypoint),
		"The buried stones extend at most one tile beyond the waypoint and leave all border tiles walkable without an activation action")
	if not _check(_game.actor.move_to(Vector2i(-2, 0)) and await _settle(),
			"Walk to the west edge of the square"):
		return
	var goal := Vector2i(1, 0)
	var point := await _point_at(goal)
	if not _check(point != Vector2.INF, "The camera picks the ground on the far side of the waypoint"):
		return
	Inputs.click(root, point)
	var crosses_center := Vector2i.ZERO in _game.walk.remaining_route(true)
	if not _check(crosses_center and await _settle() and _game.walk.tile == goal and _preview_matches(false),
			"A left click walks over the center and does not activate the preview"):
		return
	var rise := _cue_length(ACTIVATE_CUE)
	var fall := _cue_length(DEACTIVATE_CUE)
	if not _check(absf(rise - 0.86) < STEP and absf(fall - 0.66) < STEP,
			"The activation and deactivation recordings last about 0.86 and 0.66 seconds"):
		return
	var before := _game.manager.snapshot()
	var view := _waypoint_view()
	if not await _check_muted_light_build(goal, view, rise, fall):
		return
	if not _check(view and await _choose(goal, "Activate", true) and waypoint.active
			and _toggle_cues == [ACTIVATE_CUE] and _game.manager.snapshot() == before,
			"Right-click Activate starts the cue without changing the saved player or world state"):
		return
	if not _check_fade_in(view, rise):
		return
	_check_uplight_follow(view)
	_check(await _paving_spill_matches(),
		"An active blue light reaches the exposed inner paving and excludes the traveller and terrain")
	_check(await _wait_for_hum() and _toggle_cues == [ACTIVATE_CUE],
		"Activation emits one Effects cue and starts the nearby loop on Ambience")
	_check_hum_phase()
	view.call(&"_process", STEP)
	var hum := _hum()
	_check_playback_lock(view as WaypointView, hum)
	var gain := hum.volume_linear if hum else 0.0
	var effects := _game.hud.effects_volume
	var volume := effects.value
	effects.value = 0.0
	_check(hum and not hum.playing and _preview_matches(true), "Muting Effects stops the hum while the preview stays active")
	_check_muted_pulse(view, hum, gain)
	effects.value = volume
	_check(await _wait_for_hum() and _toggle_cues == [ACTIVATE_CUE]
		and is_equal_approx(_hum().volume_linear, gain),
		"Unmuting restores the hum at the same gain without replaying the activation cue")
	var former_hum: WeakRef = weakref(_hum())
	var full := _light_levels(view)
	if not _check(await _choose(goal, "Deactivate", true) and not waypoint.active
			and _toggle_cues == [ACTIVATE_CUE, DEACTIVATE_CUE],
			"Right-click Deactivate plays one cue and starts the fade"):
		return
	_check_fade_out(view, fall, full)
	_check(former_hum and not former_hum.get_ref() and _game.manager.snapshot() == before,
		"The finished fade releases the hum and leaves the saved world unchanged")
	if not await _check_reversal(goal, view, rise, fall):
		return
	waypoint = null
	_check(await _wait_for_hum(), "The reversed fade keeps a working local hum")
	former_hum = weakref(_hum())
	var former_view: WeakRef = weakref(view)
	var heard := _toggle_cues.duplicate()
	if not _check(_game.manager.visit_map(GALLERY).is_empty() and _gallery_sample(),
			"The Asset Map displays its own inactive copy while Ashwick was still fading in"):
		return
	await process_frame
	_check(former_hum and not former_hum.get_ref() and not former_view.get_ref() and _toggle_cues == heard,
		"Travel during the fade releases the old visual and hum without triggering a toggle cue")
	if not _check(_game.manager.visit_map(ASHWICK).is_empty() and _preview_matches(false),
			"Returning from the Asset Map starts the Ashwick waypoint inactive"):
		return
	await _check_reload(rise)


func _check_hum_phase() -> void:
	var bright := WaypointView._pulse_at(0.20)
	var dim := WaypointView._pulse_at(1.20)
	_check(is_equal_approx(bright, 1.0) and is_equal_approx(dim, -1.0)
		and bright > maxf(WaypointView._pulse_at(0.10), WaypointView._pulse_at(0.30))
		and dim < minf(WaypointView._pulse_at(1.10), WaypointView._pulse_at(1.30))
		and is_equal_approx(bright, WaypointView._pulse_at(2.20))
		and is_equal_approx(dim, WaypointView._pulse_at(3.20))
		and absf(WaypointView._pulse_at(11.999) - WaypointView._pulse_at(0.001)) < 0.01,
		"The glow peaks on the hum swell, dims at the trough, and keeps phase across the loop boundary")


func _check_playback_lock(view: WaypointView, hum: AudioStreamPlayer3D) -> void:
	if not _check(view and hum and hum.playing and not hum.stream_paused,
			"The hum is playing before testing phase correction"):
		return
	var heard := hum.get_playback_position() + AudioServer.get_time_since_last_mix() - view._output_latency
	var period := WaypointView.HUM_PERIOD
	# Without correction, the quarter-second offset and this update would leave the glow 0.85 s ahead.
	view._pulse_position = fposmod(heard + 0.25, period)
	view._process(0.60)
	heard = hum.get_playback_position() + AudioServer.get_time_since_last_mix() - view._output_latency
	var error := absf(wrapf(view._pulse_position - heard, -period * 0.5, period * 0.5))
	_check(error < 0.15, "The glow locks back onto live hum playback after a deliberate phase offset (%.3f s error)" % error)


func _check_muted_pulse(view: Node3D, hum: AudioStreamPlayer3D, gain: float) -> void:
	var overlay := (view.get_node("Stone/Inlay") as MeshInstance3D).material_overlay as ShaderMaterial
	var radiance := view.get_node("Radiance")
	var spots := radiance.find_children("*", "SpotLight3D", true, false)
	var paving := radiance.get_node_or_null("PavingLight") as OmniLight3D
	var initial := float(overlay.get_shader_parameter(&"pulse"))
	if not _check(initial > 0.0 and spots.size() >= 3 and paving, "The active runes, uplights and paving have a pulse"):
		return
	var samples: Array[float] = []
	var stones: Array[float] = []
	var traveller_lights: Array[Array] = []
	for index in spots.size():
		traveller_lights.append([])
	var same_gain := true
	# Muting leaves the visual running, so exact simulated time can be sampled without a mixer clock.
	for step in 9:
		view.call(&"_process", 0.0 if step == 0 else 0.25)
		var pulse := float(overlay.get_shader_parameter(&"pulse"))
		samples.append(pulse)
		stones.append(paving.light_energy)
		for index in spots.size():
			var spot := spots[index] as SpotLight3D
			traveller_lights[index].append(spot.light_energy)
		same_gain = same_gain and hum and is_equal_approx(hum.volume_linear, gain)
	var bright: float = samples.max()
	var dim: float = samples.min()
	var rune_swing := (bright - dim) / (bright + dim)
	_check(same_gain and absf(samples[0] - initial) < 0.01 and absf(samples[0] - samples[8]) < 0.01
		and rune_swing > 0.12 and rune_swing < 0.25,
		"The runes keep their two-second pulse without changing hum gain")
	var high_beat := samples.find(bright)
	var low_beat := samples.find(dim)
	var largest_traveller_swing := 0.0
	for levels in traveller_lights:
		var high: float = levels.max()
		var low: float = levels.min()
		var swing := (high - low) / maxf(high + low, 0.01)
		largest_traveller_swing = maxf(largest_traveller_swing, swing)
		_check(low > 4.8 and (high + low) * 0.5 > 6.5
			and swing > 0.24 and swing < 0.42 and swing > rune_swing * 1.25
			and is_equal_approx(levels[high_beat], high) and is_equal_approx(levels[low_beat], low),
			"The traveller uplight stays bright at its trough and follows the rune beat with a stronger pulse")
	var stone_bright: float = stones.max()
	var stone_dim: float = stones.min()
	var stone_swing := (stone_bright - stone_dim) / maxf(stone_bright + stone_dim, 0.01)
	_check(stone_swing > 0.28 and stone_swing < 0.56 and stone_swing > largest_traveller_swing
		and is_equal_approx(stones[high_beat], stone_bright) and is_equal_approx(stones[low_beat], stone_dim),
		"The surrounding paving keeps the strongest pulse with the same bright and dim beats")


func _check_muted_light_build(tile: Vector2i, view: Node3D, rise: float, fall: float) -> bool:
	var effects := _game.hud.effects_volume
	var volume := effects.value
	effects.value = 0.0
	if not _check(view and await _choose(tile, "Activate", true), "Start a silent fade to sample the falling beat"):
		effects.value = volume
		return false
	# Muting leaves the starting phase deterministic as the pulse falls during the rest of the rise.
	view.call(&"_process", rise * 0.60)
	var middle := _light_levels(view)
	view.call(&"_process", rise * 0.20)
	var late := _light_levels(view)
	view.call(&"_process", rise * 0.20)
	var full := _light_levels(view)
	_check(middle.y > 0.0 and middle.y < late.y and late.y < full.y
		and middle.z > 0.0 and middle.z < late.z and late.z < full.z,
		"The traveller and paving lights keep brightening through the falling pulse until activation finishes")
	var released := await _choose(tile, "Deactivate", true)
	if released:
		view.call(&"_process", fall + STEP)
	effects.value = volume
	return _check(released and _preview_matches(false) and _toggle_cues.is_empty(),
		"The muted fade completes without a cue or leftover lights")


func _check_fade_in(view: Node3D, duration: float) -> bool:
	_check(_light_levels(view).is_equal_approx(Vector3.ZERO),
		"The cue begins without an initial flash from the lights or inlay")
	view.call(&"_process", duration * 0.25)
	var early := _light_levels(view)
	view.call(&"_process", duration * 0.68)
	var late := _light_levels(view)
	view.call(&"_process", duration * 0.15)
	var full := _light_levels(view)
	_check(_between_levels(Vector3.ZERO, early, full)
		and early.x < late.x and late.x < 1.0,
		"The inlay, uplights and paving brighten gradually while the activation cue runs")
	return _check(_preview_matches(true) and is_equal_approx(full.x, 1.0)
		and full.y > 0.0 and full.z > 0.0,
		"The inlay and both sets of lights reach full strength by the end of activation")


func _check_fade_out(view: Node3D, duration: float, full: Vector3) -> void:
	_check(_light_levels(view).is_equal_approx(full), "Deactivation starts from the current brightness")
	view.call(&"_process", duration * 0.50)
	var middle := _light_levels(view)
	view.call(&"_process", duration * 0.45)
	var late := _light_levels(view)
	_check(_between_levels(Vector3.ZERO, middle, full) and late.x > 0.0 and late.x < middle.x
		and _hum() != null, "The lights and inlay fade throughout the cue while the hum still has an owner")
	view.call(&"_process", duration * 0.13)
	var inlay := view.get_node("Stone/Inlay") as MeshInstance3D
	_check(_preview_matches(false) and inlay.material_overlay == null and _light_levels(view).is_equal_approx(Vector3.ZERO),
		"The completed fade removes the lights, particles, and emissive overlay")


func _check_reversal(tile: Vector2i, view: Node3D, rise: float, fall: float) -> bool:
	if not _check(await _choose(tile, "Activate", true), "Start another fade to exercise quick reversals"):
		return false
	view.call(&"_process", rise * 0.36)
	var rising := _light_levels(view)
	var radiance := view.get_node_or_null("Radiance")
	var hum := _hum()
	if not _check(radiance and hum and await _choose(tile, "Deactivate", true)
			and _light_levels(view).is_equal_approx(rising),
			"Reversing the rise starts fading from the current brightness"):
		return false
	view.call(&"_process", fall * 0.42)
	var fading := _light_levels(view)
	if not _check(fading.x > 0.0 and fading.x < rising.x and await _choose(tile, "Activate", true)
			and _light_levels(view).is_equal_approx(fading),
			"The shortened brightness range still fades until reversed into a smooth rise"):
		return false
	_check(view.get_node_or_null("Radiance") == radiance and _hum() == hum
		and view.find_children("Radiance*", "Node3D", true, false).size() == 1
		and _toggle_cues == [ACTIVATE_CUE, DEACTIVATE_CUE, ACTIVATE_CUE, DEACTIVATE_CUE, ACTIVATE_CUE],
		"Quick reversals reuse one visual and hum and play exactly one cue per toggle")
	var effects := _game.hud.effects_volume
	var volume := effects.value
	effects.value = 0.0
	view.call(&"_process", rise * 0.20)
	var resumed := _light_levels(view).x
	_check(resumed > fading.x and resumed < 1.0 and not hum.playing,
		"While muted, the reversed fade continues smoothly toward full brightness")
	effects.value = volume
	view.call(&"_process", rise * 0.73)
	var late := _light_levels(view).x
	return _check(late > resumed and late < 1.0,
		"The reversed rise is still brightening near the end of its full activation cue")


func _between_levels(low: Vector3, sample: Vector3, high: Vector3) -> bool:
	return low.x < sample.x and sample.x < high.x and low.y < sample.y and sample.y < high.y \
		and low.z < sample.z and sample.z < high.z


func _light_levels(view: Node3D) -> Vector3:
	var inlay := view.get_node_or_null("Stone/Inlay") as MeshInstance3D
	var overlay := inlay.material_overlay as ShaderMaterial if inlay else null
	var levels := Vector3.ZERO
	if overlay:
		levels.x = float(overlay.get_shader_parameter(&"strength"))
	var radiance := view.get_node_or_null("Radiance")
	if radiance:
		for light: Light3D in radiance.find_children("*", "Light3D", true, false):
			if light.is_visible_in_tree() and light is SpotLight3D:
				levels.y = maxf(levels.y, light.light_energy)
			elif light.is_visible_in_tree() and light is OmniLight3D:
				levels.z = maxf(levels.z, light.light_energy)
	return levels


func _cue_length(path: String) -> float:
	var clip := load(path) as AudioStream
	return clip.get_length() if clip else 0.0


func _check_reload(rise: float) -> void:
	var tile := _game.walk.tile
	if not _check(await _choose(tile, "Activate", true), "Start activating the waypoint before saving"):
		return
	_waypoint_view().call(&"_process", rise * 0.45)
	var path := _folder.path_join("waypoint.save")
	var saved := _game.manager.snapshot()
	var old: WeakRef = weakref(_waypoint())
	var heard := _toggle_cues.duplicate()
	if not _check(_game.manager.write_snapshot(path).is_empty() and _game.manager.load_snapshot(path).is_empty(),
			"Write and read a checkpoint while the preview is active"):
		return
	await process_frame
	if not _check(not old.get_ref() and _preview_matches(false) and _game.manager.snapshot() == saved
			and _toggle_cues == heard,
			"Reload recreates the waypoint inactive without changing the saved state or replaying a cue"):
		return

	var view := _waypoint_view()
	if not _check(await _choose(tile, "Activate") and view.is_processing(),
			"Clicking Activate starts the normal frame updates"):
		return
	await process_frame
	await process_frame
	_check(_light_levels(view).x > 0.0, "Normal frame updates raise the waypoint light")
	if not _check(await _choose(tile, "Deactivate") and view.is_processing(),
			"Clicking Deactivate keeps frame updates running through the fade"):
		return
	for tick in 60:
		if not view.is_processing():
			break
		await physics_frame
	_check(not view.is_processing() and _preview_matches(false),
		"Normal frame updates finish the fade and stop processing once the waypoint is dark")


func _gallery_sample() -> bool:
	var exhibit := _game.yard.placements.get(WAYPOINT) as Placement
	var waypoint := _waypoint()
	return exhibit and exhibit.footprint() == Rect2i(-1, 41, 3, 3) and exhibit.model_path == MODEL \
		and waypoint and waypoint.actions() == [&"Activate"] and _preview_matches(false)


func _waypoint() -> Waypoint:
	return _game.yard.targets_by_id.get(WAYPOINT) as Waypoint


func _preview_matches(active: bool) -> bool:
	var waypoint := _waypoint()
	if not waypoint or waypoint.active != active or not waypoint.primary_action().is_empty():
		return false
	var model := _waypoint_view()
	return model and _stones_share_grid(model) and _effects_match(model, active)


func _waypoint_view() -> Node3D:
	for node: Node3D in _game.yard.find_children("*", "Node3D", true, false):
		if node.scene_file_path == MODEL:
			return node
	return null


func _decorative_border(waypoint: Waypoint) -> bool:
	var band := FOOTPRINT.grow(1)
	for x in range(band.position.x, band.end.x):
		for z in range(band.position.y, band.end.y):
			var tile := Vector2i(x, z)
			if FOOTPRINT.has_point(tile):
				continue
			var pick := _game.world.pick(tile)
			if not pick or not pick.ground or waypoint in pick.targets:
				return false
	var model := _waypoint_view()
	var stones := model.find_child("BuriedPaving", true, false) as MeshInstance3D if model else null
	if not stones:
		return false
	var bounds := model.global_transform.affine_inverse() * stones.global_transform * stones.get_aabb()
	var extends_core := bounds.position.x < -1.5 or bounds.position.z < -1.5 or bounds.end.x > 1.5 or bounds.end.z > 1.5
	return extends_core and bounds.position.x >= -2.501 and bounds.position.z >= -2.501 \
		and bounds.end.x <= 2.501 and bounds.end.z <= 2.501


func _stones_share_grid(model: Node3D) -> bool:
	var stone := model.get_node_or_null("Stone")
	if not stone:
		return false
	var expected := [&"Waystones", &"Inlay"]
	for mesh: MeshInstance3D in stone.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_active_material(0) != _game.ground.grid:
			return false
		expected.erase(mesh.name)
	return expected.is_empty()


func _effects_match(model: Node3D, active: bool) -> bool:
	var radiance := model.get_node_or_null("Radiance") as Node3D
	if not active:
		return radiance == null
	if not radiance:
		return false
	var wisps := radiance.get_node_or_null("Wisps") as GPUParticles3D
	return wisps and wisps.emitting and _uplights_match(model, radiance)


func _paving_spill_matches() -> bool:
	var model := _waypoint_view()
	if not model:
		return false
	var paving := model.find_child("BuriedPaving", true, false) as MeshInstance3D
	var radiance := model.get_node_or_null("Radiance")
	if not paving or not paving.mesh or not radiance:
		return false
	var inner := _inner_exposed_paving(model, paving)
	if not inner.is_finite():
		return false
	var excluded := _game.figure.render_layers | Ground.TERRAIN_MASK
	for tick in 45:
		for light: OmniLight3D in radiance.find_children("*", "OmniLight3D", true, false):
			var color := light.light_color
			if light.is_visible_in_tree() and light.light_energy > 0.0 and color.b > maxf(color.g, color.r) \
					and (light.light_cull_mask & excluded) == 0 and (light.light_cull_mask & paving.layers) != 0 \
					and inner.distance_to(light.global_position) < light.omni_range:
				return true
		await physics_frame
	return false


func _inner_exposed_paving(model: Node3D, paving: MeshInstance3D) -> Vector3:
	var nearest := Vector3.INF
	var best := INF
	var center := Vector2(model.global_position.x, model.global_position.z)
	for surface in paving.mesh.get_surface_count():
		var vertices: PackedVector3Array = paving.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var point := paving.to_global(vertex)
			var ground := Vector2(point.x, point.z)
			if point.y < _game.ground.height_at(ground):
				continue
			var distance := center.distance_squared_to(ground)
			if distance < best:
				best = distance
				nearest = point
	return nearest


func _uplights_match(stone: Node3D, radiance: Node3D) -> bool:
	var lights := radiance.find_children("*", "SpotLight3D", true, false)
	if lights.size() < 2:
		return false
	var figure_top := 0.0
	for part: MeshInstance3D in _game.figure.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree():
			var bounds := _game.figure.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
			figure_top = maxf(figure_top, bounds.end.y)
	for light: SpotLight3D in lights:
		var height := light.global_position.y - stone.global_position.y
		var up := -light.global_basis.z.normalized().y
		var reach := light.spot_range
		if not light.is_visible_in_tree() or light.light_energy <= 0.0 \
				or (light.light_cull_mask & _game.figure.render_layers) == 0 \
				or height < -0.15 or height > 0.03 or up < 0.7 or reach < 1.45 or reach > 1.8 \
				or height + up * reach < figure_top * 0.45 or height + reach >= figure_top:
			return false
	return true


func _check_uplight_follow(view: Node3D) -> void:
	var ring := view.get_node_or_null("Radiance/Uplights") as Node3D
	var paving := view.get_node_or_null("Radiance/PavingLight") as OmniLight3D
	if not _check(ring and paving, "The traveller ring and paving have separate lights"):
		return
	var lights := ring.find_children("*", "SpotLight3D", true, false)
	var paving_pose := paving.global_transform
	var paving_fixed := true
	var follows := lights.size() == 3
	var stays_on_stone := true
	var all_lit := true
	for x in range(-1, 2):
		for z in range(-1, 2):
			_game._place_player(Vector2(x, z))
			view.call(&"_process", STEP)
			follows = follows and ring.position.distance_to(Vector3(x, 0, z) * 0.5) < 0.05
			paving_fixed = paving_fixed and paving.global_transform.is_equal_approx(paving_pose)
			var shin := _game.player.global_position + Vector3.UP * 0.3
			var lit := false
			for lamp: SpotLight3D in lights:
				var radial := Vector2(lamp.position.x, lamp.position.z).length()
				var source := view.to_local(lamp.global_position)
				stays_on_stone = stays_on_stone and absf(radial - 0.93) < 0.05 \
					and maxf(absf(source.x), absf(source.z)) < 1.5
				var ray := shin - lamp.global_position
				lit = lit or (ray.length() < lamp.spot_range
					and ray.angle_to(-lamp.global_basis.z) < deg_to_rad(lamp.spot_angle))
			all_lit = all_lit and lit
	_check(follows and stays_on_stone, "The three lamps follow the traveller halfway while remaining on the waypoint")
	_check(all_lit, "The traveller's legs reach a beam at the centre, edges, and corners")
	var corner_shift := ring.position.length()
	_game._place_player(Vector2(1.2, 1.2))
	view.call(&"_process", STEP)
	var departing_shift := ring.position.length()
	_game._place_player(Vector2(3.0, 0.0))
	view.call(&"_process", STEP)
	_check(departing_shift > 0.05 and departing_shift < corner_shift - 0.05 and ring.position.length() < 0.05,
		"The uplights ease back to the centre as the traveller leaves the waypoint")
	_game._place_player(_game.walk.position)
	view.call(&"_process", STEP)
	_check(paving_fixed and paving.global_transform.is_equal_approx(paving_pose),
		"The paving light stays fixed as the traveller moves")


func _hear_toggle(node: Node) -> void:
	var voice := node as AudioStreamPlayer
	if not voice or not voice.stream:
		return
	var path := voice.stream.resource_path
	if path in [ACTIVATE_CUE, DEACTIVATE_CUE]:
		_toggle_cues.append(path if voice.bus == &"Effects" else "")


func _hum() -> AudioStreamPlayer3D:
	var model := _waypoint_view()
	return model.get_node_or_null("Radiance/Hum") as AudioStreamPlayer3D if model else null


func _wait_for_hum() -> bool:
	for frame in 240:
		_game._place_player(_game.walk.position)
		var voice := _hum()
		var stream := voice.stream as AudioStreamOggVorbis if voice else null
		if voice and voice.playing and voice.bus == &"Ambience" and stream and stream.loop and stream.resource_path == HUM:
			return true
		OS.delay_usec(1000)
		await process_frame
	return false


func _point_at(tile: Vector2i) -> Vector2:
	await physics_frame
	for offset: Vector2 in [Vector2(0.13, -0.17), Vector2(-0.15, 0.21), Vector2.ZERO]:
		var ground := Vector2(tile) + offset
		var point := _game.camera.unproject_position(Vector3(ground.x, _game.ground.height_at(ground), ground.y))
		if root.get_visible_rect().has_point(point):
			var pick := _game._pick(point)
			if pick and pick.tile == tile and pick.ground and pick.primary == null and _waypoint() in pick.targets:
				return point
	return Vector2.INF


func _choose(tile: Vector2i, action: String, manual_preview := false) -> bool:
	var point := await _point_at(tile)
	if point == Vector2.INF:
		return false
	Inputs.click(root, point, MOUSE_BUTTON_RIGHT)
	await process_frame
	var menu := _game.hud.action_menu
	var buttons := menu.find_children("*", "Button", true, false)
	if not menu.visible or buttons.size() != 2 or buttons[0].text != action or buttons[1].text != "Walk here":
		return false
	Inputs.click(root, buttons[0].get_global_rect().get_center())
	return await _settle(manual_preview) and not menu.visible


func _settle(manual_preview := false) -> bool:
	for tick in 240:
		_game.manager.advance(STEP)
		_game._place_player(_game.walk.position)
		if manual_preview:
			# Freeze right after the command resolves, before the next render update.
			var view := _waypoint_view()
			if view:
				view.set_process(false)
		if tick % 8 == 0:
			await process_frame
		if not _game.walk.is_moving():
			return true
	return false


func _check(passed: bool, label: String) -> bool:
	print(("PASS " if passed else "FAIL ") + label)
	if passed:
		_passed += 1
	else:
		_failed += 1
	return passed
