extends Node3D
## One decoration per terrain region. Group nearby clumps so the camera
## can cull distant grass without a scene, collision or save entry per tile.

const Woods := preload("res://game/world/village/ashwick_woods.gd")
const Ground := preload("res://game/world/ground.gd")
const PATCH_SIZE := 12
const EDGES := "v>^<"
const CORNERS := "1234"


func _ready() -> void:
	# MapGround paints the three hidden examples on attachment. Reuse those
	# materials, including Ashwick's player-relative horizon and Pixel finish.
	_grow.call_deferred()


func _grow() -> void:
	var region := get_parent() as Ground
	if not region or not is_inside_tree():
		return
	var samples: Array[MeshInstance3D] = []
	for example in [$Thick, $Edge, $Corner]:
		samples.append(example.find_children("*", "MeshInstance3D")[0])
	var area := region.bounds
	for z in range(area.position.y, area.end.y, PATCH_SIZE):
		for x in range(area.position.x, area.end.x, PATCH_SIZE):
			_fill(region, area.intersection(Rect2i(x, z, PATCH_SIZE, PATCH_SIZE)), samples)


func _fill(region: Ground, area: Rect2i, samples: Array[MeshInstance3D]) -> void:
	var batches := [[], [], []]
	for z in range(area.position.y, area.end.y):
		var row: String = Woods.GROUND[z + 48]
		for x in range(area.position.x, area.end.x):
			var mark := row[x + 48]
			if mark == ".":
				continue
			var sample := 0
			var turn := posmod(x * 7 + z * 3 + (x * z >> 2), 4)
			if mark in EDGES:
				sample = 1
				turn = EDGES.find(mark)
			elif mark in CORNERS:
				sample = 2
				turn = CORNERS.find(mark)
			var facing := Basis(Vector3.UP, turn * PI * 0.5)
			var height := region.height_at(Vector2(x, z))
			batches[sample].append(Transform3D(facing, Vector3(x, height, z) - position))

	for i in samples.size():
		var transforms: Array = batches[i]
		if transforms.is_empty():
			continue
		var clumps := MultiMesh.new()
		clumps.transform_format = MultiMesh.TRANSFORM_3D
		clumps.mesh = samples[i].mesh
		clumps.instance_count = transforms.size()
		for j in transforms.size():
			clumps.set_instance_transform(j, transforms[j])
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = clumps
		patch.material_override = samples[i].get_active_material(0)
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)
