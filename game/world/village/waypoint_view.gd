extends Node3D
## Only the preview has particles or lights. The cuts in the dormant stone
## use the square's ground material so the destination marker stays visible.

const MapGround := preload("res://game/world/map_ground.gd")
const RADIANCE := preload("res://game/world/village/waypoint_light.tscn")
const GLOW := preload("res://game/world/village/waypoint_glow.gdshader")
# Match the two interaction cues even when audio is muted.
const ACTIVATE_TIME := 0.86
const DEACTIVATE_TIME := 0.66
# Six swells per 12-second loop. The glassy overtone peaks just after each beat.
const HUM_PERIOD := 2.0
const HUM_PEAK := 0.20
const GLOW_PULSE_DEPTH := 0.18
const TRAVELLER_PULSE_DEPTH := 0.32
const PAVING_PULSE_DEPTH := 0.42

var _radiance: Node3D
var _uplights: Node3D
var _energy: float
var _lights: Array[SpotLight3D] = []
var _paving_light: OmniLight3D
var _paving_energy: float
var _vapor: StandardMaterial3D
var _hum: AudioStreamPlayer3D
var _hum_level: float
var _output_latency: float
var _pulse_position := 0.0
var _active := false
var _cue_start := 0.0
var _cue_elapsed := 0.0
var _progress := 0.0
var _time := 0.0


func _ready() -> void:
	# Only the old paving receives the spill beyond the glowing cuts.
	$Stone/BuriedPaving.layers |= MapGround.PAVING_MASK
	set_process(_radiance != null)
	if _radiance:
		_illuminate()


func set_active(enabled: bool, immediate := false) -> void:
	if enabled == _active:
		return
	# Reversals keep the current brightness and play the full incoming cue.
	_active = enabled
	_cue_start = _progress
	_cue_elapsed = 0.0
	if _radiance or not enabled:
		return
	set_process(true)
	if immediate or not is_node_ready():
		_progress = 1.0
		_cue_elapsed = ACTIVATE_TIME
	_time = 0.0
	_radiance = RADIANCE.instantiate()
	_paving_light = _radiance.get_node("PavingLight")
	_paving_energy = _paving_light.light_energy
	_hum = _radiance.get_node("Hum")
	_hum_level = _hum.volume_linear
	_output_latency = AudioServer.get_output_latency()
	_pulse_position = 0.0
	# Both particle draws share this scene-local material on Mobile.
	_vapor = _radiance.get_node("Wisps").material_override
	# Three points around the ring light feet and legs from different sides.
	_uplights = _radiance.get_node("Uplights")
	var first := _uplights.get_node("Light") as SpotLight3D
	_energy = first.light_energy
	_lights.append(first)
	for index in [1, 2]:
		var lamp := first.duplicate() as SpotLight3D
		lamp.transform = first.transform.rotated(Vector3.UP, TAU * index / 3.0)
		_uplights.add_child(lamp)
		_lights.append(lamp)
	var glow := ShaderMaterial.new()
	glow.shader = GLOW
	$Stone/Inlay.material_overlay = glow
	# Set the starting levels before the lights or hum enter the tree.
	_illuminate()
	add_child(_radiance)


func _process(delta: float) -> void:
	_time += delta
	var duration := ACTIVATE_TIME if _active else DEACTIVATE_TIME
	if _cue_elapsed < duration:
		_cue_elapsed = minf(_cue_elapsed + delta, duration)
		var target := 1.0 if _active else 0.0
		_progress = Tween.interpolate_value(_cue_start, target - _cue_start, _cue_elapsed,
				duration, Tween.TRANS_LINEAR if _active else Tween.TRANS_QUAD, Tween.EASE_OUT)
	if not _active and _cue_elapsed >= duration:
		_progress = 0.0
		set_process(false)
		$Stone/Inlay.material_overlay = null
		_lights.clear()
		_uplights = null
		_paving_light = null
		_vapor = null
		_hum = null
		_radiance.free()
		_radiance = null
		return
	_advance_pulse(delta)
	_illuminate()


func _advance_pulse(delta: float) -> void:
	# Continue at the same cadence while the local loop is muted or out of range.
	_pulse_position = fposmod(_pulse_position + delta, HUM_PERIOD)
	if not _hum.playing or _hum.stream_paused:
		return
	# On re-entry the voice starts at a random point. Follow the shortest
	# correction across the loop seam, taking up to half a second to align.
	var heard := _hum.get_playback_position() + AudioServer.get_time_since_last_mix() - _output_latency
	var offset := wrapf(heard - _pulse_position, -HUM_PERIOD * 0.5, HUM_PERIOD * 0.5)
	_pulse_position += clampf(offset, -2.0 * delta, 2.0 * delta)


static func _pulse_at(seconds: float) -> float:
	return cos(TAU * (seconds - HUM_PEAK) / HUM_PERIOD)


func _illuminate() -> void:
	var inlay := $Stone/Inlay as MeshInstance3D
	var fade := 1.0
	if is_inside_tree():
		var paint := inlay.get_active_material(0) as ShaderMaterial
		var player: Vector2 = paint.get_shader_parameter(&"player_position")
		var distance := player.distance_to(Vector2(global_position.x, global_position.z))
		# Follow the traveller halfway to the edge, keeping all three lamps on the stone.
		var offset := to_local(Vector3(player.x, global_position.y, player.y))
		offset.y = 0.0
		_uplights.position = offset.clamp(-Vector3.ONE, Vector3.ONE) * 0.5 * (1.0 - smoothstep(1.42, 2.0, distance))
		fade = 1.0 - smoothstep(MapGround.VIEW_LIMIT - 7.0, MapGround.VIEW_LIMIT - 1.5, distance)
	_radiance.visible = fade > 0.0
	# Light the centre first as the resonance builds.
	var remaining := 1.0 - _progress
	var strength := fade * _progress * (1.0 + 1.6 * remaining * remaining)
	var glow := inlay.material_overlay as ShaderMaterial
	glow.set_shader_parameter(&"phase", _time)
	glow.set_shader_parameter(&"progress", _progress)
	glow.set_shader_parameter(&"strength", strength)
	_hum.volume_linear = _hum_level * strength
	var wave := _pulse_at(_pulse_position)
	var pulse := 1.0 + GLOW_PULSE_DEPTH * wave
	glow.set_shader_parameter(&"pulse", pulse)
	_vapor.albedo_color = Color(pulse, pulse, pulse, strength).linear_to_srgb()
	# Keep the stronger lights rising steadily even as the pulse falls.
	var light_strength := ease(_progress, 1.5) * fade
	var traveller_pulse := 1.0 + TRAVELLER_PULSE_DEPTH * wave
	for lamp in _lights:
		lamp.light_energy = _energy * light_strength * traveller_pulse
	var paving_pulse := 1.0 + PAVING_PULSE_DEPTH * wave
	_paving_light.light_energy = _paving_energy * light_strength * paving_pulse * smoothstep(0.10, 0.48, _progress)
