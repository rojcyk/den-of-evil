@tool
extends Node3D
## The standing model faces -Z. Rest poses share the furniture's +Z front
## and floor-centred pivot, including the pillow end of a rotated bed.

const Furniture := preload("res://game/world/furniture.gd")

# Each fitted piece replaces the skin or cloth beneath it to avoid clipping.
const COVERS := {
	&"Hood": [&"BodyHair"],  # Includes the shoulder mantle.
	&"Tunic": [&"BodyTorso"],
	&"Belt": [],
	&"Trousers": [&"BodyWrap", &"BodyLegs"],
	&"Boots": [&"BodyFeet"],
	&"Gloves": [&"BodyHands"],
}

@export var paint: ShaderMaterial
@export_flags_3d_render var render_layers := 1
## Visible garments when this scene is instantiated. An empty list leaves the linen wrap.
@export var garments: Array[StringName] = []
## Optional fitted replacements for the selected garments on this instance.
@export var headgear: PackedScene
@export var body_armor: PackedScene
@export var pants: PackedScene
@export var gloves: PackedScene
@export var boots: PackedScene
@export var belt: PackedScene

var _parts: Dictionary[StringName, MeshInstance3D] = {}
var _pose: StringName


func _notification(what: int) -> void:
	# Regions can be painted and culled before their nodes enter the tree.
	if what != NOTIFICATION_SCENE_INSTANTIATED:
		return
	for part: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		_parts[part.name] = part
		part.material_override = paint
		part.layers = render_layers
	fit_garments()


## Fit a newly instantiated traveller before applying its map materials.
func fit_garments() -> void:
	for garment: StringName in COVERS:
		set_garment_visible(garment, garment in garments)
	if headgear:
		fit_garment(&"Hood", headgear, "Headgear")
	if body_armor:
		fit_garment(&"Tunic", body_armor, "Armor")
	if pants:
		fit_garment(&"Trousers", pants, "Pants")
	if gloves:
		fit_garment(&"Gloves", gloves, "Gloves")
	if boots:
		fit_garment(&"Boots", boots, "Boots")
	if belt:
		fit_garment(&"Belt", belt, "Belt")


func fit_garment(garment: StringName, scene: PackedScene, mesh_name: String) -> void:
	# Keep one skeleton and the garment's existing pose, paint and visibility rules.
	var source := scene.instantiate()
	var fitted := source.find_child(mesh_name, true, false) as MeshInstance3D
	if fitted and fitted.mesh and fitted.skin and fitted.find_blend_shape_by_name(&"Seated") >= 0 \
			and fitted.find_blend_shape_by_name(&"Reclining") >= 0:
		set_part(garment, fitted.mesh, fitted.skin)
	else:
		push_error("%s needs a skinned %s mesh with Seated and Reclining poses." % [scene.resource_path, mesh_name])
	source.free()


func set_part(name_of_part: StringName, mesh: Mesh, skin: Skin) -> void:
	var part := _parts[name_of_part]
	part.mesh = mesh
	part.skin = skin
	if not _pose.is_empty():
		_pose_part(part, _pose, 1.0)


func set_garment_visible(garment: StringName, shown: bool) -> void:
	for covered: StringName in COVERS[garment]:
		_parts[covered].visible = not shown
	_parts[garment].visible = shown


func pose(direction: Vector2i, resting: Furniture) -> void:
	var next := &""
	if resting:
		next = &"Reclining" if resting.is_bed else &"Seated"
		rotation.y = atan2(resting.facing.x, resting.facing.y)
	elif direction != Vector2i.ZERO:
		rotation.y = atan2(-direction.x, -direction.y)
	if _pose == next:
		return
	# Keep hidden pieces in the same pose so they can be shown at any time.
	for part: MeshInstance3D in _parts.values():
		if _pose != &"":
			_pose_part(part, _pose, 0.0)
		if next != &"":
			_pose_part(part, next, 1.0)
	_pose = next


func _pose_part(part: MeshInstance3D, posture: StringName, weight: float) -> void:
	# Held-item hands replace the furniture hands when standing up.
	var shape := part.find_blend_shape_by_name(posture)
	if shape >= 0:
		part.set_blend_shape_value(shape, weight)
