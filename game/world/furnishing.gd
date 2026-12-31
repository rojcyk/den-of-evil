@abstract
extends "res://game/world/interactable.gd"
## A fixed rectangular model. The authored tile is its northwest corner,
## even after rotation. Never reach through a thin wall from the next tile.

const Placement := preload("res://game/world/map_placement.gd")

var _approaches: Array[Vector2i] = []


func _init(p: Placement, walls: Dictionary, label: String, blocks_movement := true) -> void:
	var axis := Placement.DIRECTIONS[p.facing]
	var footprint: Dictionary[Vector2i, bool] = {}
	for x in p.size.x:
		for z in p.size.y:
			# Express every covered tile in the model's right/forward basis.
			var local := Vector2i(x * axis.y - z * axis.x, x * axis.x + z * axis.y)
			footprint[local] = blocks_movement
	super(p.tile, axis, label, footprint)
	center += Vector2(p.size - Vector2i.ONE) * 0.5
	removable = false
	var cells := footprint_cells()
	for cell in cells:
		for side in Placement.DIRECTIONS:
			if p.kind == Placement.Kind.HEARTH and side != facing:
				continue
			var approach := cell + side
			if not cells.has(approach) and side not in walls.get(cell, []) and -side not in walls.get(approach, []):
				_approaches.append(approach)
	_approaches.make_read_only()


func action_cells(_action: StringName) -> Array[Vector2i]:
	return _approaches


func claims_floor() -> bool:
	return true
