@abstract
extends "res://game/world/interactable.gd"
## A fixed rectangular model. The authored tile is its northwest corner,
## even after rotation. Never reach through a thin wall from the next tile.

const Placement := preload("res://game/world/map_placement.gd")

var _approaches: Array[Vector2i] = []


func _init(p: Placement, walls: Dictionary, label: String, blocks_movement := true) -> void:
	super(p.tile, Placement.DIRECTIONS[p.facing], label, p.local_footprint(blocks_movement))
	center = p.footprint_center()
	removable = false
	_approaches = p.furnishing_approaches(footprint_cells(), walls)


func action_cells(_action: StringName) -> Array[Vector2i]:
	return _approaches


func claims_floor() -> bool:
	return true
