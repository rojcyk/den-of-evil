extends RefCounted
## A gesture retains its world location and candidates even if the camera moves.

const Interactable := preload("res://game/world/interactable.gd")
const Location := preload("res://game/world/world_location.gd")

var _surface: Location.Surface
var surface: Location.Surface:
	get: return _surface
# Most picks are hover checks. Only materialize an address for a command.
var location: Location:
	get: return _surface.at(tile)
var tile: Vector2i
var ground: bool
var primary: Interactable
var targets: Array[Interactable] = []


func _init(scope: Location.Surface, cell: Vector2i, floor_available: bool, hit: Interactable = null) -> void:
	_surface = scope
	tile = cell
	ground = floor_available
	primary = hit
	if hit:
		targets.append(hit)


func uses_region(rect: Rect2i) -> bool:
	if rect.has_point(tile):
		return true
	for target in targets:
		if target.uses_region(rect):
			return true
	return false
