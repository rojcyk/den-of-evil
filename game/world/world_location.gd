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

	func _init(map: StringName, instance: StringName, floor_id: StringName) -> void:
		_ids = [map, instance, floor_id]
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


# Godot compares Array keys by value, even after rebuilding a location.
func key() -> Array:
	var result := [surface.map_id, surface.instance_id, surface.surface_id, tile]
	result.make_read_only()
	return result
