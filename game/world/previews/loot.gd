@tool
extends "res://game/world/village/village_plan.gd"
## Spilled cargo and the two comparison rows use the same floor models.
## These are passable decorations so no item can enter the player's bag.

const Gallery := preload("res://game/world/previews/central_rows.gd")


func _init() -> void:
	_place(&"scene", Placement.Kind.ENTRANCE, 2, 6)
	_place(&"rows", Placement.Kind.ENTRANCE, 1, 0)
	_prop("abandoned_cart", -4, 2, WEST, 2, 3)
	_prop("crates", -2, 4)
	_prop("grain_sacks", -1, 2)
	_name_scenery()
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

	var spill := {
		&"rope": Vector2(-1.1, 3.2),
		&"loot_bag": Vector2(0.1, 2.8),
		&"coins": Vector2(0.85, 3.3),
		&"house_key": Vector2(-0.2, 3.9),
		&"chest_key": Vector2(1.15, 4.1),
	}
	for id: StringName in spill:
		var point: Vector2 = spill[id]
		var tile := Vector2i(point.round())
		var prop := _place("spill_" + id, Placement.Kind.DECORATION, tile.x, tile.y)
		prop.model_path = samples[id].model_path
		prop.offset = point - Vector2(tile)
