extends "res://game/world/interactable.gd"
## A pickable, non-blocking face for a mobile actor. GridWalk owns collision.

var hostile: bool
var description: String
var evasion := 0.0
var block_chance := 0.0
var block_amount := 0.0


func _init(id: StringName, cell: Vector2i, owner: Health, label: String, enemy := true) -> void:
	super(cell, Vector2i.DOWN, label)
	placement_id = id
	damage_owner = owner
	hostile = enemy


func relocate(cell: Vector2i, floor_layer: int) -> void:
	tile = cell
	_pick_anchor = cell
	center = Vector2(cell)
	layer = floor_layer


func actions() -> Array[StringName]:
	if hostile and damage_owner.health > 0.0:
		return [ATTACK, EXAMINE]
	return with_attack([EXAMINE])


func action_cells(_action: StringName) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			if x or y:
				cells.append(tile + Vector2i(x, y))
	return cells


func claims_floor() -> bool:
	return true


func _observation() -> String:
	return tr(description) if damage_owner.health > 0.0 else tr("The bones are still.")
