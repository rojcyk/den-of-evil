class_name MapRegion
extends Resource
## Lightweight catalog data. A terrain scene is only needed while loading a region.

const Surface := preload("res://game/world/map_surface.gd")
const Score := preload("res://game/audio/music_score.gd")
const Cue := preload("res://game/audio/sound_cue.gd")

@export var id: StringName
@export var bounds: Rect2i
@export_file("*.glb") var terrain_path: String
@export var surfaces: Array[Surface] = []
## Leave unset to continue the map score. An empty score gives a quiet region.
@export var music: Score
## Leave unset to continue the map ambience.
@export_file("*.tscn") var ambience_path: String
@export var audio_cues: Array[Cue] = []


## Index rectangles in world coordinates, without allocating tiles in the gaps.
## Signed shifts also place tiles west and north of zero in the correct bucket.
class Index:
	const SHIFT := 4
	const EMPTY := []
	var bounds: Rect2i
	var by_id: Dictionary[StringName, Rect2i] = {}
	var tile_count := 0
	# Includes raised floors for streaming and graph capacity estimates.
	var nav_tiles: Dictionary[StringName, int] = {}
	# Index zero is always the continuous base surface.
	var floors: Array[Surface] = [null]
	var layers: Dictionary[StringName, Array] = {}
	var _floor_ids: Dictionary[StringName, int] = {}
	var _buckets: Dictionary[Vector2i, Array] = {}

	func _init(single := Rect2i()) -> void:
		if single.has_area():
			add(&"standalone", single)

	static func _bucket(tile: Vector2i) -> Vector2i:
		return Vector2i(tile.x >> SHIFT, tile.y >> SHIFT)

	func add(id: StringName, rect: Rect2i) -> void:
		bounds = rect if by_id.is_empty() else bounds.merge(rect)
		by_id[id] = rect
		tile_count += rect.get_area()
		nav_tiles[id] = rect.get_area()
		var first := _bucket(rect.position)
		var last := _bucket(rect.end - Vector2i.ONE)
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				_buckets.get_or_add(Vector2i(x, y), []).append(id)

	func at(tile: Vector2i) -> StringName:
		for id: StringName in _buckets.get(_bucket(tile), EMPTY):
			if by_id[id].has_point(tile):
				return id
		return &""

	func add_surface(region: StringName, floor: Surface) -> String:
		if not floor or _floor_ids.has(floor.id):
			return "Missing or duplicate walkable surface in '%s'." % region
		var error := floor.validation_error(by_id[region])
		if not error.is_empty():
			return error
		var layer := floors.size()
		_floor_ids[floor.id] = layer
		layers.get_or_add(region, []).append(layer)
		nav_tiles[region] += floor.bounds.get_area()
		floors.append(floor)
		return ""

	func on_layer(tile: Vector2i, layer: int) -> bool:
		if layer == 0:
			return has_point(tile)
		return layer > 0 and layer < floors.size() and floors[layer].bounds.has_point(tile)

	func layer_of(surface_id: StringName) -> int:
		return _floor_ids.get(surface_id, -1)

	func has_point(tile: Vector2i) -> bool:
		return not at(tile).is_empty()

	func intersecting(rect: Rect2i) -> Array:
		var found := {}
		var first := _bucket(rect.position)
		var last := _bucket(rect.end - Vector2i.ONE)
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				for id: StringName in _buckets.get(Vector2i(x, y), EMPTY):
					if by_id[id].intersects(rect):
						found[id] = true
		return found.keys()

	func covers(rect: Rect2i) -> bool:
		if rect.size == Vector2i.ONE:
			return has_point(rect.position)
		if not rect.has_area() or rect.get_area() > tile_count or not bounds.encloses(rect):
			return false
		var remaining := rect.get_area()
		for id: StringName in intersecting(rect):
			remaining -= rect.intersection(by_id[id]).get_area()
		return remaining == 0
