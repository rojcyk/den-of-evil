extends RefCounted

const MODEL := "res://game/characters/ashwick_traveller.glb"
const SHADER := "res://game/characters/player.gdshader"
const BRUSHWORK := "res://game/world/brushwork.png"


static func model(figure: Node3D) -> Node3D:
	var visual := figure.get_node_or_null("Model") as Node3D
	return visual if visual and visual.scene_file_path == MODEL else null


static func materials(figure: Node3D) -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	var visual := model(figure)
	if not visual:
		return result
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var material := part.get_active_material(surface) as ShaderMaterial
			if not material or not material.shader or material.shader.resource_path != SHADER:
				return []
			var brushwork := material.get_shader_parameter(&"brushwork") as Texture2D
			if not brushwork or brushwork.resource_path != BRUSHWORK or material.get_shader_parameter(&"finish") != null:
				return []
			result.append(material)
	return result
