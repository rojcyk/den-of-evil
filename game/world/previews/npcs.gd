@tool
extends "res://game/world/village/village_plan.gd"
## A separate band for each of the three families of resting figures.

const Gallery := preload("res://game/world/previews/central_rows.gd")


func _init() -> void:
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
