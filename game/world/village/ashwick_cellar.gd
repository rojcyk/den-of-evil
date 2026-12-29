@tool
extends "res://game/world/village/village_plan.gd"
## A clear central aisle runs between the stair and the stores.


func _init() -> void:
	_place(&"landing", Placement.Kind.ENTRANCE, 0, -1)
	_place(&"stairs", Placement.Kind.STAIRS, 0, -2, SOUTH, "cellar_exit")
	var chest := _place(&"stores_chest", Placement.Kind.CHEST, -2, -2)
	chest.starting_coins = 3
	chest.starting_items = [&"rope"]

	_place(&"joists", Placement.Kind.ROOF, -4, -3, SOUTH, "cellar_ceiling").size = Vector2i(9, 7)
	for z in [-3, 3]:
		for x in [-4, -1, 2]:
			_wall(&"joists", "cellar_wall", x, z, NORTH if z < 0 else SOUTH, 3)
	for x in [-4, 4]:
		var facing := WEST if x < 0 else EAST
		_wall(&"joists", "cellar_post", x, -2, facing)
		_wall(&"joists", "cellar_wall", x, -1, facing, 3)
		_wall(&"joists", "cellar_post", x, 2, facing)

	_prop("provisions", 2, -2, SOUTH, 2)
	_prop("provisions", -3, 0, EAST, 2)
	_prop("grain_sacks", 1, -2)
	_prop("grain_sacks", -2, 2, NORTH)
	_prop("grain_sacks", -3, 2, EAST)
	_prop("cask", 3, 2, NORTH)
	_prop("cask", 3, 1, WEST)
	_prop("cask", 2, 2)
	_name_scenery()
