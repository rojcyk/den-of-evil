@tool
extends "res://game/world/village/village_plan.gd"
## These floor models stay passable and never enter the player’s bag.

const Gallery := preload("res://game/world/previews/central_rows.gd")


func _init() -> void:
	_place(&"rows", Placement.Kind.ENTRANCE, 1, 0)
	var samples := Gallery.samples()
	var rows := {
		&"house_key": Vector2i(-2, -5),
		&"chest_key": Vector2i(2, -5),
		&"rope": Vector2i(-4, -2),
		&"loot_bag": Vector2i(0, -2),
		&"coins": Vector2i(4, -2),
	}
	for id: StringName in rows:
		var tile: Vector2i = rows[id]
		_place(id, Placement.Kind.DECORATION, tile.x, tile.y).model_path = samples[id].model_path
