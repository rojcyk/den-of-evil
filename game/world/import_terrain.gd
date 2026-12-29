@tool
extends EditorScenePostImport
## Bake the same triangles that Godot imports for picking into a fast height lookup.

const Ground := preload("res://game/world/ground.gd")


func _post_import(scene: Node) -> Object:
	var terrain := scene.get_node_or_null("Terrain") as MeshInstance3D
	if not terrain or not terrain.transform.is_equal_approx(Transform3D.IDENTITY):
		return _reject("Export a mesh named Terrain with transforms applied.")
	var shapes := terrain.find_children("*", "CollisionShape3D")
	var shape := shapes[0] as CollisionShape3D if shapes.size() == 1 else null
	if not shape or shape.disabled or not shape.get_parent() is StaticBody3D or not shape.shape is ConcavePolygonShape3D:
		return _reject("Enable Generate Physics with a static triangle mesh on Terrain.")
	if not shape.transform.is_equal_approx(Transform3D.IDENTITY):
		return _reject("Apply transforms to Terrain before generating collision.")
	var mesh := terrain.mesh as ArrayMesh
	if not mesh or mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return _reject("Export Terrain as one triangulated surface.")
	var box := mesh.get_aabb()
	var origin := Vector2(box.position.x, box.position.z)
	var first := origin + Vector2.ONE * 0.5
	var size := Vector2(box.size.x, box.size.z)
	if not first.is_equal_approx(first.round()) or not size.is_equal_approx(size.round()):
		return _reject("Align the outer edges to tile boundaries at half-integer coordinates.")

	var cells := Vector2i(size.round() / Ground.SAMPLE_SPACING)
	# get_faces() snaps coordinates. Read the original heights at full precision.
	var arrays := mesh.surface_get_arrays(0)
	if not arrays[Mesh.ARRAY_INDEX]:
		return _reject("Export Terrain with indexed triangles.")
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if cells.x < 1 or cells.y < 1 or indices.size() != cells.x * cells.y * 6:
		return _reject("Export a complete rectangular grid with two triangles per half-tile quad.")

	var stride := cells.x + 1
	var heights := PackedFloat32Array()
	heights.resize(stride * (cells.y + 1))
	heights.fill(NAN)
	var covered := PackedByteArray()
	covered.resize(heights.size())
	var corners := PackedInt32Array([0, 0, 0])
	for i in range(0, indices.size(), 3):
		for j in 3:
			var vertex := vertices[indices[i + j]]
			var sample := (Vector2(vertex.x, vertex.z) - origin) / Ground.SAMPLE_SPACING
			if not vertex.is_finite() or not sample.is_equal_approx(sample.round()):
				return _reject("Place each vertex on the half-tile grid. Check %s." % vertex)
			var index := roundi(sample.y) * stride + roundi(sample.x)
			if not is_nan(heights[index]) and not is_equal_approx(heights[index], vertex.y):
				return _reject("Use only one height per sample. Check %s." % vertex)
			heights[index] = vertex.y
			corners[j] = index

		# Each triangle must span the same diagonal used by Ground.height_at().
		corners.sort()
		var a := corners[0]
		var side := corners[1] - a
		if a % stride == cells.x or corners[2] != a + stride + 1 or (side != 1 and side != stride):
			return _reject("Split every quad along +X, +Z in Godot coordinates. Check %s." % vertices[indices[i]])
		var half := 1 if side == 1 else 2
		if covered[a] & half:
			return _reject("Remove duplicate terrain triangles near %s." % vertices[indices[i]])
		covered[a] |= half

	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A regular heightmap avoids rebuilding a full concave triangle tree
	# when the physics server receives an imported region. Godot splits
	# each quad on the opposite diagonal, so turn local +X toward world -Z.
	var baked := HeightMapShape3D.new()
	baked.map_width = cells.y + 1
	baked.map_depth = cells.x + 1
	var samples := PackedFloat32Array()
	samples.resize(heights.size())
	for x in cells.x + 1:
		for z in cells.y + 1:
			samples[x * (cells.y + 1) + cells.y - z] = heights[z * stride + x] / Ground.SAMPLE_SPACING
	baked.map_data = samples
	var center := origin + size * 0.5
	var basis := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT).scaled(Vector3.ONE * Ground.SAMPLE_SPACING)
	shape.shape = baked
	shape.transform = Transform3D(basis, Vector3(center.x, 0, center.y))
	scene.set_script(Ground)
	var ground := scene as Ground
	ground.bounds = Rect2i(Vector2i(first.round()), Vector2i(size.round()))
	ground.heights = heights
	return ground


func _reject(message: String) -> Object:
	push_error("%s — %s" % [get_source_file(), message])
	return null
