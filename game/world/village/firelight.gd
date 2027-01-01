extends Node3D
## SceneTree pause stops both flame motion and the light on nearby surfaces.

@export_storage var flame_height := 0.175
## Shorten and cool a dying flame's bright core independently of the lamp's reach.
@export_range(0.1, 1.0, 0.01) var flame_strength := 1.0

var _mesh: MeshInstance3D
var _lights: Array[OmniLight3D] = []
var _energy: float
var _time: float
var _flare := 1.0
var _ignition: Tween


func _ready() -> void:
	for child in get_children():
		if child is MeshInstance3D:
			_mesh = child
		elif child is OmniLight3D:
			_lights.append(child)
	if not _lights.is_empty():
		_energy = _lights.front().light_energy
	if _mesh.name == &"Hearth":
		flame_height = 0.58
		_mesh.set_instance_shader_parameter(&"has_embers", true)
	_time = fposmod(global_position.x * 2.7 + global_position.z * 1.3, 10.0)
	_process(0.0)


func set_lit(lit: bool, rekindle := false) -> void:
	if _ignition:
		_ignition.kill()
		_ignition = null
	_flare = 1.0
	if rekindle:
		_flare = 1.65
		_ignition = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_ignition.tween_property(self, "_flare", 1.0, 0.24)
	set_process(lit)
	for light in _lights:
		light.visible = lit
	if lit:
		_process(0.0)
	else:
		_mesh.set_instance_shader_parameter(&"flame", Vector3(_time, flame_height, 0.0))


func _process(delta: float) -> void:
	_time += delta
	var pulse := 1.0 + 0.105 * sin(9.0 * _time) + 0.07 * sin(15.7 * _time) + 0.035 * sin(28.3 * _time)
	pulse *= _flare
	for light in _lights:
		light.light_energy = _energy * pulse
	_mesh.set_instance_shader_parameter(&"flame", Vector3(_time, flame_height, pulse * flame_strength))
