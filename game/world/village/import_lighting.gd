@tool
extends "res://game/world/import_interactable.gd"
## Light positions in the local coordinates of the Blender exports. Baking the
## nodes into the scene lets a streamed model own its entire lighting lifetime.

const Ground := preload("res://game/world/ground.gd")
const Firelight := preload("res://game/world/village/firelight.gd")


func _post_import(scene: Node) -> Object:
	match get_source_file().get_file():
		"hearth.glb":
			super._post_import(scene)
			# Cast from the lip of the firebox to keep the glow inside the cottage.
			_ember(scene, Vector3(0, 0.46, 0.46), 1.45, 2.3)
			scene.set_script(Firelight)
		"table_small.glb":
			_table_candle(scene, Vector3(-0.148, 0.941, -0.205), 0.51)
		"table.glb", "table_abandoned.glb":
			_table_candle(scene, Vector3(0, 1.062, -0.128), 0.62)
		"table_long.glb":
			_table_candle(scene, Vector3(-0.156, 1.070, -0.310), 0.62)
		"forge.glb":
			# The painted coal bed needs no extra light.
			scene.set_script(Firelight)
			scene.set(&"flame_height", 0.31)
		"altar.glb":
			super._post_import(scene)
			for side in [-1, 1]:
				_ember(scene, Vector3(side, 1.68, 0), 2.55, 1.3)
			scene.set_script(Firelight)
		"cottage_door.glb", "croft_door.glb", "plank_door.glb", "stone_door.glb":
			super._post_import(scene)
			_lantern(scene, Vector3(-0.656, 1.568, 0.366))
		"chapel_door.glb":
			super._post_import(scene)
			for side in [-1, 1]:
				_lantern(scene, Vector3(0.91 * side, 1.73, 0.676))
		"cellar_steps.glb":
			super._post_import(scene)
			_ember(scene, Vector3(-0.371, 0.712, -0.17), 1.9, 1.25)
		"cellar_exit.glb":
			super._post_import(scene)
			_ember(scene, Vector3(-0.345, 1.093, 0.371), 2.35, 1.8)
		"provisions.glb":
			_lantern(scene, Vector3(0.618, 1.609, 0.032))
	return scene


# Keep the light on the meal and reserve the terrain’s eight omni lights for larger sources.
func _table_candle(scene: Node, at: Vector3, radius: float) -> void:
	super._post_import(scene)
	var candle := _ember(scene, at, radius, 1.35)
	candle.light_cull_mask &= ~Ground.TERRAIN_MASK
	scene.set_script(Firelight)
	scene.set(&"flame_height", 0.14)


func _ember(scene: Node, at: Vector3, radius: float, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.omni_range = radius
	light.omni_attenuation = 0.7
	_mount(scene, light, at, energy)
	return light


# Hooded lanterns cast down towards the sill. The commons mesh can receive
# eight spots alongside the eight open sources on the Mobile renderer.
func _lantern(scene: Node, at: Vector3) -> void:
	var light := SpotLight3D.new()
	light.spot_range = 3.2
	light.spot_angle = 77.0
	light.spot_angle_attenuation = 0.55
	light.spot_attenuation = 0.7
	light.rotation_degrees.x = -99.0
	_mount(scene, light, at, 2.6)


func _mount(scene: Node, light: Light3D, at: Vector3, energy: float) -> void:
	light.position = at
	light.light_color = Color("ffac51")
	light.light_energy = energy
	light.light_specular = 0.0
	scene.add_child(light, true)
	light.owner = scene
