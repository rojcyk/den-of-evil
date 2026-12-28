extends RefCounted
## A gesture retains its world location and candidates even if the camera moves.

const Interactable := preload("res://game/world/interactable.gd")

var tile: Vector2i
var ground: bool
var primary: Interactable
var targets: Array[Interactable] = []


func _init(cell: Vector2i, floor_available: bool, hit: Interactable = null) -> void:
	tile = cell
	ground = floor_available
	primary = hit
	if hit:
		targets.append(hit)
