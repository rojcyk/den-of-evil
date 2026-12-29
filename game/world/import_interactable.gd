@tool
extends EditorScenePostImport
## Bake one picking shape per moving part. Each live view poses these
## independently without reading mesh data back from the rendering server.

const View := preload("res://game/world/interactable_view.gd")


func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D"):
		if not part.mesh.has_meta(View.PICK_SHAPE):
			part.mesh.set_meta(View.PICK_SHAPE, part.mesh.create_trimesh_shape())
	return scene
