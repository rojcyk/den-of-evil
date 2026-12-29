extends Node3D
## The standing model faces -Z. Rest poses share the furniture's +Z front
## and floor-centred pivot, including the pillow end of a rotated bed.

const Furniture := preload("res://game/world/furniture.gd")

var _pose := -1

@onready var _body: MeshInstance3D = $Model/AshwickTraveller
@onready var _seated := _body.find_blend_shape_by_name(&"Seated")
@onready var _reclining := _body.find_blend_shape_by_name(&"Reclining")


func pose(direction: Vector2i, resting: Furniture) -> void:
	var next := -1
	if resting:
		next = _reclining if resting.is_bed else _seated
		rotation.y = atan2(resting.facing.x, resting.facing.y)
	elif direction != Vector2i.ZERO:
		rotation.y = atan2(-direction.x, -direction.y)
	if _pose == next:
		return
	if _pose >= 0:
		_body.set_blend_shape_value(_pose, 0.0)
	_pose = next
	if _pose >= 0:
		_body.set_blend_shape_value(_pose, 1.0)
