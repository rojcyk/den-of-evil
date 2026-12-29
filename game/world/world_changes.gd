extends RefCounted
## Only changed placements survive unloading. These values never reference
## a live target, its inventory, a scene or a shared map resource.

const Definition := preload("res://game/world/map_definition.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Door := preload("res://game/world/door.gd")
const Chest := preload("res://game/world/chest.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Catalog := preload("res://game/world/map_catalog.gd")
const Kind := preload("res://game/world/map_placement.gd").Kind

signal placement_removed(key: Array, id: StringName)

class Record:
	var kind: int
	var removed := false
	var locked := false
	var is_open := false
	var slots: Array = []


var _maps: Dictionary[Array, Dictionary] = {}


static func scope(definition: Definition, instance_id: StringName) -> Array:
	# Surface visits share changes but each live visit keeps its own pick ID.
	# A placement ID is already unique across its entire map.
	var key := [definition.map_id, instance_id if definition.kind == Definition.Kind.DUNGEON else &""]
	key.make_read_only()
	return key


func lookup(key: Array, id: StringName) -> Record:
	return _maps[key].get(id) if _maps.has(key) else null


func record(key: Array, id: StringName, target: Interactable) -> void:
	var state := Record.new()
	if target is Door:
		if not target.locked and not target.is_open:
			if _maps.has(key) and _maps[key].erase(id) and _maps[key].is_empty():
				_maps.erase(key)
			return
		state.locked = target.locked
		state.kind = Kind.EDGE_DOOR if target.is_edge else Kind.STONE_DOOR
		state.is_open = target.is_open
	elif target is Chest:
		state.kind = Kind.CHEST
		state.locked = target.locked
		state.slots = target.contents.snapshot()
	else:
		return
	_maps.get_or_add(key, {})[id] = state


func remove(key: Array, id: StringName, kind := -1) -> void:
	if not _valid_scope(key) or String(id).strip_edges().is_empty():
		return
	# A caller can supply a kind for an extra placement in a custom layout.
	# It cannot override the authored kind of a fixed feature such as stairs.
	var catalog := preload("res://game/world/maps.tres") as Catalog
	var definition := catalog.definition_for(key[0])
	if not definition or not _matches(key, definition, catalog):
		return
	for placement in definition.placements:
		if placement and placement.id == id:
			if kind != -1 and kind != placement.kind:
				return
			kind = placement.kind
			break
	_remove(scope(definition, key[1]), id, kind)


# Live maps already know the authored kind and can skip the catalog scan.
func _remove(key: Array, id: StringName, kind: int) -> void:
	if kind not in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.CHEST]:
		return
	var state := Record.new()
	state.kind = kind
	state.removed = true
	_maps.get_or_add(key, {})[id] = state
	placement_removed.emit(key, id)


static func _valid_scope(key: Variant) -> bool:
	return key is Array and key.size() == 2 and key[0] is StringName and key[1] is StringName \
		and not String(key[0]).strip_edges().is_empty() \
		and (key[1] == &"" or not String(key[1]).strip_edges().is_empty())


static func _matches(key: Array, definition: Definition, catalog: Catalog) -> bool:
	if definition.kind != Definition.Kind.DUNGEON:
		return key[1] == &""
	var link := catalog.dungeons.get(key[1]) as DungeonLink
	return link and link.dungeon_map == definition.map_id


func snapshot() -> Dictionary:
	var maps := {}
	for key in _maps:
		var records := {}
		for id in _maps[key]:
			var state: Record = _maps[key][id]
			records[id] = {
				"kind": state.kind, "removed": state.removed, "locked": state.locked,
				"is_open": state.is_open, "slots": state.slots.duplicate(true),
			}
		maps[key.duplicate()] = records
	return maps


# Validate all saved IDs against catalog resources, without instantiating
# terrain, navigation or objects for any inactive area.
func restore(maps: Dictionary, catalog: Catalog) -> String:
	var restored: Dictionary[Array, Dictionary] = {}
	# All instances of the same layout share its authored placement IDs.
	var layouts: Dictionary[StringName, Definition] = {}
	var kinds_by_map: Dictionary[StringName, Dictionary] = {}
	for key in maps:
		if not _valid_scope(key) or not maps[key] is Dictionary or maps[key].is_empty():
			return "Invalid saved map changes."
		var definition := layouts.get(key[0]) as Definition
		if not definition:
			definition = catalog.definition_for(key[0])
		if not definition or not _matches(key, definition, catalog):
			return "Unknown or incompatible map '%s'." % key[0]
		if not layouts.has(key[0]):
			layouts[key[0]] = definition
			var index: Dictionary[StringName, int] = {}
			for placement in definition.placements:
				if not placement or index.has(placement.id):
					return "Invalid placements on '%s'." % key[0]
				index[placement.id] = placement.kind
			kinds_by_map[key[0]] = index
		var kinds := kinds_by_map[key[0]]
		var records := {}
		for id in maps[key]:
			if not id is StringName or not kinds.has(id):
				return "Unknown placement on '%s'." % key[0]
			var state := _decode(maps[key][id], kinds[id])
			if not state:
				return "Invalid saved state for '%s' on '%s'." % [id, key[0]]
			records[id] = state
		restored[scope(definition, key[1])] = records
	_maps = restored
	return ""


static func _decode(data: Variant, kind: int) -> Record:
	if kind not in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.CHEST] or not data is Dictionary \
			or data.size() != 5 or not data.get("kind") is int or data.kind != kind \
			or not data.get("removed") is bool or not data.get("locked") is bool \
			or not data.get("is_open") is bool or not data.get("slots") is Array:
		return null
	if data.removed:
		if data.locked or data.is_open or not data.slots.is_empty():
			return null
	elif kind == Kind.CHEST:
		if data.is_open or not Inventory.valid_slots(data.slots, Chest.SLOTS):
			return null
	elif not data.slots.is_empty() or (data.is_open and data.locked):
		return null
	var state := Record.new()
	state.kind = kind
	state.removed = data.removed
	state.locked = data.locked
	state.is_open = data.is_open
	state.slots = data.slots.duplicate(true)
	return state
