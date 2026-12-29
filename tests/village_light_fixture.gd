extends RefCounted
## Verify the native lights stay with the imported world models, not the HUD.

static func local_lights(game: Node3D, map: Node3D, omni_count: int, spot_count: int) -> bool:
	var omnis := 0
	var spots := 0
	for light: Light3D in game.find_children("*", "Light3D", true, false):
		if light is DirectionalLight3D:
			continue
		if not map.is_ancestor_of(light) or light.light_energy <= 0.0:
			return false
		if light is OmniLight3D and light.omni_range > 0.0:
			omnis += 1
		elif light is SpotLight3D and light.spot_range > 0.0:
			spots += 1
		else:
			return false
	return omnis == omni_count and spots == spot_count

