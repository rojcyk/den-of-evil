class_name WorldLocation
extends RefCounted
## A logical address has no reference to a loaded map, actor or scene.

class Surface:
	var _ids: Array[StringName]
	var map_id: StringName:
		get: return _ids[0]
	var instance_id: StringName:
		get: return _ids[1]
	var surface_id: StringName:
		get: return _ids[2]

	func _init(map: StringName, instance: StringName, walkable_surface: StringName) -> void:
		_ids = [map, instance, walkable_surface]
		_ids.make_read_only()

	func is_valid() -> bool:
		for id in _ids:
			if String(id).strip_edges().is_empty():
				return false
		return true

	func at(tile: Vector2i) -> WorldLocation:
		return WorldLocation.new(self, tile)

	func contains(location: WorldLocation) -> bool:
		return location != null and location.surface != null and _ids == location.surface._ids


## Shared by the map, simulation and actors. Matching IDs suffice on restore.
## Gestures additionally require object identity to reject stale scene hits.
class Surfaces:
	var _ordered: Array[Surface] = []
	var _indices: Dictionary[StringName, int] = {}

	func _init(base: Surface, floors: Array = []) -> void:
		_ordered.append(base)
		_indices[base.surface_id] = 0
		for i in range(1, floors.size()):
			var id: StringName = floors[i].id
			_indices[id] = i
			_ordered.append(Surface.new(base.map_id, base.instance_id, id))

	func get_surface(id: StringName) -> Surface:
		return _ordered[_indices[id]] if _indices.has(id) else null

	func surface_at(layer: int) -> Surface:
		return _ordered[layer]

	func layer_of(id: StringName) -> int:
		return _indices.get(id, -1)

	func at(layer: int, tile: Vector2i) -> WorldLocation:
		return _ordered[layer].at(tile)

	func layer_for(location: WorldLocation, require_live := false) -> int:
		if not location or not location.surface:
			return -1
		var layer := layer_of(location.surface.surface_id)
		if layer < 0 or not _ordered[layer].contains(location):
			return -1
		if require_live and _ordered[layer] != location.surface:
			return -1
		return layer


var surface: Surface:
	get: return _surface
var tile: Vector2i:
	get: return _tile
var _surface: Surface
var _tile: Vector2i


func _init(scope: Surface, cell: Vector2i) -> void:
	_surface = scope
	_tile = cell


# Generate once for a new instance. Supply the original ID when reloading it.
static func fresh_instance_id() -> StringName:
	return StringName(Crypto.new().generate_random_bytes(16).hex_encode())


# On a run floor the first two fields are its authored floor ID and the
# active run ID. The third still distinguishes e.g. a bridge from the ground.
func key() -> Array:
	var result := [surface.map_id, surface.instance_id, surface.surface_id, tile]
	result.make_read_only()
	return result
