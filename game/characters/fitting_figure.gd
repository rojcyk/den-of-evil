extends RefCounted
## Assemble one temporary traveller using the same fitted meshes and wrist
## poses as the gallery. The player's model and loaded scenes stay untouched.

const PlayerFigure := preload("res://game/characters/player_figure.gd")
const BASE := preload("res://game/characters/armor/preview.tscn")
const ARM_JOINTS := ["UpperArm", "Forearm", "Hand"]
const WEARABLES := {
	"Headgear": [&"headgear", &"Hood"],
	"Armor": [&"body_armor", &"Tunic"],
	"Gloves": [&"gloves", &"Gloves"],
	"Belts": [&"belt", &"Belt"],
	"Pants": [&"pants", &"Trousers"],
	"Boots": [&"boots", &"Boots"],
}


static func assemble(outfit: Dictionary[String, String]) -> PlayerFigure:
	var figure := BASE.instantiate() as PlayerFigure
	figure.garments = figure.garments.duplicate()
	for slot: String in WEARABLES:
		if not outfit.has(slot):
			continue
		# Each garment scene and its fitted GLB share a basename.
		var part: Array = WEARABLES[slot]
		figure.set(part[0], load(outfit[slot].get_basename() + ".glb"))
		if part[1] not in figure.garments:
			figure.garments.append(part[1])
	figure.fit_garments()
	var paired := outfit.has("One-handed") and outfit.has("Shields")
	if paired and not figure.gloves:
		pair_hands(figure)
	for slot: String in ["One-handed", "Two-handed", "Shields"]:
		if outfit.has(slot):
			hold(figure, load(outfit[slot]), not paired and not figure.gloves)
	return figure


static func pair_hands(figure: PlayerFigure) -> void:
	var pair := (load("res://game/characters/weapons/grip_pair_hands.glb") as PackedScene).instantiate()
	_fit_hands(figure, pair.find_child("BodyHands", true, false).mesh)
	pair.free()


static func hold(figure: PlayerFigure, sample: PackedScene, bare_hands: bool,
		skinned_hands := false) -> BoneAttachment3D:
	var pose := sample.instantiate()
	var source: Skeleton3D = pose.get_node("Traveller/Rig/Skeleton3D")
	var rig: Skeleton3D = figure.get_node("Model/Rig/Skeleton3D")
	# Only move the arms in use. A second selection can pose the other arm
	# independently without changing the bind pose of any worn garment.
	for side: String in [".L", ".R"]:
		if source.find_bone("Grip" + side) < 0:
			continue
		for joint: String in ARM_JOINTS:
			var bone := joint + side
			rig.set_bone_pose(rig.find_bone(bone), source.get_bone_rest(source.find_bone(bone)))
	var grip: BoneAttachment3D = pose.get_node("Grip")
	var grip_id := source.find_bone(grip.bone_name)
	var socket := BoneAttachment3D.new()
	socket.name = grip.bone_name.replace(".", "_")
	socket.bone_name = source.get_bone_name(source.get_bone_parent(grip_id))
	rig.add_child(socket)
	var item: Node3D = grip.get_node("Item")
	item.owner = null
	item.reparent(socket, false)
	item.transform = source.get_bone_rest(grip_id) * item.transform
	if bare_hands:
		var hands: MeshInstance3D = source.get_node("BodyHands")
		if not skinned_hands:
			_fit_hands(figure, hands.mesh)
		else:
			# The source skin includes unweighted Grip markers absent from
			# the base rig. Preserve the mesh's bind indices on a local skin.
			var skin := hands.skin.duplicate() as Skin
			for index in skin.get_bind_count():
				var marker := skin.get_bind_name(index)
				if marker.begins_with("Grip."):
					var parent := source.get_bone_parent(source.find_bone(marker))
					skin.set_bind_name(index, source.get_bone_name(parent))
					skin.set_bind_pose(index, source.get_bone_global_rest(parent).affine_inverse())
			figure.set_part(&"BodyHands", hands.mesh, skin)
	pose.free()
	return socket


static func _fit_hands(figure: PlayerFigure, posed: Mesh) -> void:
	# Closed fingers are sculpted in the authored pose, without finger bones.
	var hands: MeshInstance3D = figure.get_node("Model/Rig/Skeleton3D/BodyHands")
	hands.skeleton = NodePath()
	hands.skin = null
	hands.mesh = posed
