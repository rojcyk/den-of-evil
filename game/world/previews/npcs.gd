@tool
extends "res://game/world/village/village_plan.gd"
## The smith holds the road while two villagers fall back. The two sides
## leave a clear lane north to the three lines of figures in their rest poses.

const Gallery := preload("res://game/world/previews/central_rows.gd")


func _init() -> void:
	_place(&"scene", Placement.Kind.ENTRANCE, 64, 10)
	_place(&"rows", Placement.Kind.ENTRANCE, 62, 1)
	var samples := Gallery.samples()
	var next := {
		"villager": Vector2i(58, -3),
		"skeleton": Vector2i(50, -8),
		"zombie": Vector2i(61, -13),
	}
	for sample in samples.values():
		if not sample.model_path.begins_with("res://game/characters/"):
			continue
		var family := String(sample.id).get_slice("_", 0)
		if not next.has(family):
			family = "villager"
		var tile: Vector2i = next[family]
		_place(sample.id, Placement.Kind.SCENERY, tile.x, tile.y, sample.facing).model_path = sample.model_path
		next[family] += Vector2i(4, 0)

	var formation := {
		&"skeleton_sword_shield": Vector2i(62, 7),
		&"skeleton_priest": Vector2i(60, 6),
		&"skeleton_archer": Vector2i(60, 9),
		&"zombie_crawler": Vector2i(63, 8),
		&"blacksmith": Vector2i(66, 7),
		&"priest": Vector2i(67, 9),
		&"merchant": Vector2i(68, 6),
	}
	for id: StringName in formation:
		var tile: Vector2i = formation[id]
		var facing := EAST if tile.x < 64 else WEST
		var actor := _place("road_" + id, Placement.Kind.SCENERY, tile.x, tile.y, facing)
		actor.model_path = samples[id].model_path
