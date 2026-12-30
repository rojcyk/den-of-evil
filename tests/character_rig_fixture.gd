extends RefCounted
## Check the humanoid hierarchy and mesh bindings as Godot imported them.

const UPPER_BODY_PARENTS := {
	&"Root": &"", &"Chest": &"Spine",
	&"Neck": &"Chest", &"Head": &"Neck",
	&"Shoulder.L": &"Chest", &"UpperArm.L": &"Shoulder.L",
	&"Forearm.L": &"UpperArm.L", &"Hand.L": &"Forearm.L",
	&"Shoulder.R": &"Chest", &"UpperArm.R": &"Shoulder.R",
	&"Forearm.R": &"UpperArm.R", &"Hand.R": &"Forearm.R",
}
const LOWER_BODY_PARENTS := {
	&"Hips": &"Root", &"Spine": &"Hips",
	&"Thigh.L": &"Hips", &"Shin.L": &"Thigh.L", &"Foot.L": &"Shin.L", &"Toe.L": &"Foot.L",
	&"Thigh.R": &"Hips", &"Shin.R": &"Thigh.R", &"Foot.R": &"Shin.R", &"Toe.R": &"Foot.R",
}
const CRAWLER_PARENTS := {&"Spine": &"Root", &"Jaw": &"Head"}
const UPPER_BODY_REGIONS := [
	[&"Head"], [&"Hips", &"Spine", &"Chest"],
	[&"UpperArm.L", &"Forearm.L", &"Hand.L"], [&"UpperArm.R", &"Forearm.R", &"Hand.R"],
]
const LEG_REGIONS := [[&"Thigh.L", &"Shin.L", &"Foot.L"], [&"Thigh.R", &"Shin.R", &"Foot.R"]]


static func is_skinned_humanoid(model: Node3D) -> bool:
	return _is_skinned(model, UPPER_BODY_PARENTS.merged(LOWER_BODY_PARENTS), UPPER_BODY_REGIONS + LEG_REGIONS)


static func is_skinned_crawler(model: Node3D) -> bool:
	return _is_skinned(model, UPPER_BODY_PARENTS.merged(CRAWLER_PARENTS), UPPER_BODY_REGIONS, true)


static func weights_bones(part: MeshInstance3D, names: Array[StringName]) -> bool:
	var skeleton := part.get_node_or_null(part.skeleton) as Skeleton3D
	var used := {}
	return skeleton and _valid_skin(part, skeleton, used) and used.has_all(names)


static func _is_skinned(model: Node3D, parents: Dictionary, regions: Array, exact_bone_count := false) -> bool:
	if not model:
		return false
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.size() != 1:
		return false
	var skeleton := skeletons.front() as Skeleton3D
	if exact_bone_count and skeleton.get_bone_count() != parents.size():
		return false
	for bone_name: StringName in parents:
		var bone := skeleton.find_bone(bone_name)
		var parent_name: StringName = parents[bone_name]
		var parent := -1 if parent_name.is_empty() else skeleton.find_bone(parent_name)
		if bone < 0 or skeleton.get_bone_parent(bone) != parent:
			return false

	var parts := model.find_children("*", "MeshInstance3D", true, false)
	var used := {}
	for part: MeshInstance3D in parts:
		if not _valid_skin(part, skeleton, used):
			return false
	for region: Array in regions:
		if not region.any(func(bone_name: StringName) -> bool: return used.has(bone_name)):
			return false
	return true


static func _valid_skin(part: MeshInstance3D, skeleton: Skeleton3D, used: Dictionary) -> bool:
	if not part.mesh or not part.skin or part.get_node_or_null(part.skeleton) != skeleton:
		return false
	var binds := PackedStringArray()
	for bind in part.skin.get_bind_count():
		var bone_name := part.skin.get_bind_name(bind)
		if bone_name.is_empty():
			var bone := part.skin.get_bind_bone(bind)
			if bone < 0 or bone >= skeleton.get_bone_count():
				return false
			bone_name = skeleton.get_bone_name(bone)
		elif skeleton.find_bone(bone_name) < 0:
			return false
		binds.append(bone_name)
	if part.mesh.get_surface_count() == 0:
		return false
	for surface in part.mesh.get_surface_count():
		var data := part.mesh.surface_get_arrays(surface)
		if not _valid_surface_weights(data, binds, used):
			return false
	return true


static func _valid_surface_weights(data: Array, binds: PackedStringArray, used: Dictionary) -> bool:
	if not data[Mesh.ARRAY_VERTEX] is PackedVector3Array or not data[Mesh.ARRAY_BONES] is PackedInt32Array \
			or not data[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
		return false
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	if vertices.is_empty() or joints.size() != weights.size():
		return false
	var slots := 4 if weights.size() == vertices.size() * 4 else 8
	if weights.size() != vertices.size() * slots:
		return false
	for vertex in vertices.size():
		var total := 0.0
		for slot in slots:
			var index := vertex * slots + slot
			var weight := weights[index]
			var bind := joints[index]
			if not is_finite(weight) or weight < 0.0:
				return false
			if weight > 0.0:
				if bind < 0 or bind >= binds.size():
					return false
				used[StringName(binds[bind])] = true
				total += weight
		if absf(total - 1.0) > 0.01:
			return false
	return true
