@abstract
extends RefCounted
## The simulation owns these objects. Views and menus observe their state.

signal changed
signal actions_changed
## Emit after committing a lasting change, before other observers can
## replace the map. A pose update or a temporary action does not qualify.
signal state_changed
signal removed

const Inventory := preload("res://game/items/inventory.gd")
const EXAMINE := &"Examine"
const ATTACK := &"Attack"
const Health := preload("res://game/characters/resource_pools.gd")
const SINGLE_CELL: Dictionary[Vector2i, bool] = {}
const NO_CONTEXT: Array[Vector2i] = []

class Result:
	var success: bool
	var message: String
	## Only confirmed refusals name a cause. A cancelled approach never touches the lock.
	var refusal: StringName
	## A reward put in the actor's bag by this action, independent of later readings.
	var pickup: Inventory.ItemDefinition

	func _init(ok: bool, text := "", reason: StringName = &"") -> void:
		success = ok
		message = text
		refusal = reason

## An authored pickup can leave the live map index before its result is sent.
## Loose drops and other runtime targets have no placement ID.
var placement_id: StringName
var tile: Vector2i
var layer := 0
var facing: Vector2i
var center: Vector2
var title: String
var damage_owner: Health:
	set(value):
		if damage_owner:
			damage_owner.depleted.disconnect(actions_changed.emit)
		damage_owner = value
		if damage_owner:
			damage_owner.depleted.connect(actions_changed.emit)
## Fixed map features can retire with their region but cannot be destroyed.
var removable := true
# Only the default one-tile placement uses this flag.
var solid := false
var _footprint: Dictionary[Vector2i, bool] = SINGLE_CELL
var _pick_anchor: Vector2i
var _last_query: Vector2i
var _last_owner: Vector2i


# Local offsets map to whether they block movement. Omitted offsets are holes.
func _init(cell: Vector2i, axis: Vector2i, label: String,
		footprint: Dictionary[Vector2i, bool] = SINGLE_CELL) -> void:
	tile = cell
	center = Vector2(cell)
	facing = axis
	title = label
	_pick_anchor = tile
	if not footprint.is_empty():
		_footprint = {}
		for offset in footprint:
			_footprint[world_cell(offset)] = footprint[offset]
		_footprint.make_read_only()
		if not _footprint.has(tile):
			_pick_anchor = _footprint.keys()[0]
		_last_query = _pick_anchor
		_last_owner = _pick_anchor


@abstract func actions() -> Array[StringName]
@abstract func action_cells(action: StringName) -> Array[Vector2i]


# The controller has rechecked the approach and turned the actor. Only
# resolve the current observation here, never while building a menu or hint.
func perform(action: StringName) -> Result:
	if action == EXAMINE and allows(action):
		var text := _observation()
		if not text.is_empty():
			return Result.new(true, text)
	return Result.new(false, tr("Action unavailable"))


func _observation() -> String:
	return ""


# Inventory-dependent actions receive the acting character's current bag
# only after the approach has completed and the action is still valid.
func perform_for(action: StringName, _bag: Inventory) -> Result:
	return perform(action)


func primary_action() -> StringName:
	var choices := actions()
	return choices[0] if not choices.is_empty() else &""


func allows(action: StringName) -> bool:
	return action in actions()


func with_attack(options: Array[StringName]) -> Array[StringName]:
	if damage_owner and damage_owner.health > 0.0:
		options.append(ATTACK)
	return options


func display_title() -> String:
	return tr(title)


func sentence_title() -> String:
	return in_sentence(display_title())


# Keep the English hint style without forcing other languages into lowercase.
static func in_sentence(caption: String) -> String:
	var locale := TranslationServer.get_locale()
	if locale.get_slice("_", 0) == "en" or not TranslationServer.has_translation_for_locale(locale, false):
		return caption.to_lower()
	return caption


func action_caption(action: StringName, include_target: bool) -> String:
	if not include_target:
		return tr(action)
	return tr("{action} {target}").format({"action": tr(action), "target": sentence_title()})


func hint() -> String:
	return action_caption(primary_action(), true)


# Local +Y is the front. Rotate approaches with the same basis as the model.
func world_cell(offset: Vector2i) -> Vector2i:
	return tile + Vector2i(facing.y, -facing.x) * offset.x + facing * offset.y


func world_cells(offsets: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for offset in offsets:
		result.append(world_cell(offset))
	return result


func face_from(cell: Vector2i) -> Vector2i:
	return (nearest_cell(cell) - cell).sign()


func nearest_cell(cell: Vector2i) -> Vector2i:
	if _footprint.size() <= 1:
		return _pick_anchor
	if _footprint.has(cell):
		return cell
	# A stationary pointer can hit the same overhang on every render frame.
	if cell == _last_query:
		return _last_owner
	var nearest := _pick_anchor
	var distance := cell.distance_squared_to(nearest)
	for covered in _footprint:
		var candidate := cell.distance_squared_to(covered)
		if candidate < distance:
			nearest = covered
			distance = candidate
	_last_query = cell
	_last_owner = nearest
	return nearest


func hint_center(cell: Vector2i) -> Vector2:
	# Single-tile models can be offset, for example a door on a tile edge.
	return center if _footprint.is_empty() else Vector2(nearest_cell(cell))


func footprint_cells() -> Dictionary[Vector2i, bool]:
	if _footprint.is_empty():
		return {tile: solid}
	return _footprint


func uses_region(rect: Rect2i) -> bool:
	if _footprint.is_empty():
		return rect.has_point(tile)
	for cell in _footprint:
		if rect.has_point(cell):
			return true
	return false


# Additional menu locations outside the owned footprint. These never block.
func extra_context_cells() -> Array[Vector2i]:
	return NO_CONTEXT


func claims_floor() -> bool:
	return false


# Return true while the object needs another fixed step after a state change.
func advance(_delta: float) -> bool:
	return false
