extends Node3D
## Only the hearth and altar own a clock. SceneTree pause stops both flame
## motion and the corresponding light on nearby surfaces.

var _mesh: MeshInstance3D
var _lights: Array[OmniLight3D] = []
var _energy: float
var _time: float
var _height: float


func _ready() -> void:
	for child in get_children():
		if child is MeshInstance3D:
			_mesh = child
		elif child is OmniLight3D:
			_lights.append(child)
	_energy = _lights.front().light_energy
	_height = 0.58 if _mesh.name == &"Hearth" else 0.175
	_time = fposmod(global_position.x * 2.7 + global_position.z * 1.3, 10.0)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	var pulse := 1.0 + 0.105 * sin(9.0 * _time) + 0.07 * sin(15.7 * _time) + 0.035 * sin(28.3 * _time)
	for light in _lights:
		light.light_energy = _energy * pulse
	_mesh.set_instance_shader_parameter(&"flame", Vector3(_time, _height, pulse))
