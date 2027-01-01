extends "res://game/world/interactable.gd"
## A stair is a solid target. Only an explicit action from its front
## can request a change of map.

const Link := preload("res://game/world/dungeon_link.gd")

var link: Link
var instance_id: StringName
var action: StringName
var ascending: bool


func _init(cell: Vector2i, axis: Vector2i, route: Link, instance: StringName, leaving: bool,
		between_floors := false) -> void:
	super(cell, axis, route.title)
	solid = true
	removable = false
	link = route
	instance_id = instance
	ascending = leaving
	if between_floors:
		action = &"Ascend" if leaving else &"Descend"
	else:
		action = &"Exit" if leaving else &"Enter"


func actions() -> Array[StringName]:
	return [action]


func action_cells(_action: StringName) -> Array[Vector2i]:
	return [tile + facing]


func perform(choice: StringName) -> Result:
	if choice != action:
		return Result.new(false, "Action unavailable")
	return Result.new(true)
