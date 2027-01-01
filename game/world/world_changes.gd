extends RefCounted
## Changed placements and player drops survive unloading. These values never reference
## a live target, its inventory, a scene or a shared map resource.

const Definition := preload("res://game/world/map_definition.gd")
const Pools := preload("res://game/characters/resource_pools.gd")
const Interactable := preload("res://game/world/interactable.gd")
const Door := preload("res://game/world/door.gd")
const Chest := preload("res://game/world/chest.gd")
const Stash := preload("res://game/world/stash.gd")
const ExaminableScenery := preload("res://game/world/examinable_scenery.gd")
const LightFixture := preload("res://game/world/light_fixture.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Catalog := preload("res://game/world/map_catalog.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Kind := Placement.Kind
const GroundItem := preload("res://game/world/ground_item.gd")
const Region := preload("res://game/world/map_region.gd")
const Location := preload("res://game/world/world_location.gd")

# Former forest solids by Z, including the rock at (6, 37). Old rows
# translate intact, so only open ground in the grove can need a fallback.
const V13_GROVE_SOLIDS := {
	34: [-2, 5, 9, 16, 19, 25, 29],
	35: [0, 6, 11, 13, 17, 22, 30],
	36: [4, 7, 10, 20, 24, 27],
	37: [-1, 6, 7, 12, 16, 23],
	38: [5, 19, 24],
	41: [9, 18, 25],
	42: [-1, 6, 12, 17, 22, 27],
	43: [8, 14, 23],
	44: [-2, 5, 13, 19, 29],
	45: [0, 8, 22, 27],
	46: [4, 11, 18, 28],
	47: [-1, 14, 20, 29],
}
const V4_GALLERY_DOORS := {&"house_door": Kind.EDGE_DOOR, &"door": Kind.STONE_DOOR}
const RETIRED_SCOPES := [
	[&"test_yard", &""], [&"toll_fork", &""],
	[&"watch_vault", &"west_vault"], [&"watch_vault", &"east_vault"],
]

signal placement_removed(key: Array, id: StringName)

class Record:
	var kind: int
	var discovery_id: StringName
	var lit := false
	var removed := false
	var locked := false
	var is_open := false
	var slots: Array = []


## The original checkpoint is the only copy of retired records or old drop positions.
var migrated_on_load := false
var retired_maps_on_load := false
## One active church descent per world, including while visiting the surface.
var run_id: StringName:
	get: return _run_id
var _run_id: StringName
var _routes: Dictionary[StringName, bool] = {}
var _maps: Dictionary[Array, Dictionary] = {}
var _drops: Dictionary[Array, Dictionary] = {}
## Pool changes are independent of locks and contents, which can return to
## authored defaults even while the placement is still wounded.
var _pools: Dictionary[Array, Dictionary] = {}


func has_route(id: StringName) -> bool:
	return _routes.has(id)


func unlocked_routes() -> Array:
	return _routes.keys()


func _unlock_route(id: StringName) -> void:
	_routes[id] = true


static func _fresh_run_id() -> StringName:
	return StringName("run_" + String(Location.fresh_instance_id()))


func _ensure_run() -> StringName:
	if _run_id.is_empty():
		_run_id = _fresh_run_id()
	return _run_id


## The manager has ruled out live or staged floors. Commit without callbacks
## so existing village targets can keep tracking this journal throughout.
func _replace_run(expected: StringName, catalog: Catalog) -> bool:
	var next := _fresh_run_id()
	if expected.is_empty() or expected != _run_id or next == expected or not _valid_run(next, catalog):
		return false
	for records in [_maps, _drops, _pools]:
		for key in records.keys():
			if key[1] == expected:
				records.erase(key)
	_run_id = next
	return true


static func _valid_run(id: StringName, catalog: Catalog) -> bool:
	return is_run_id(id) and not catalog.dungeons.has(id) and catalog.path_for(id).is_empty()


## The first descent stages its own empty world. Leave all town changes
## made during the approach in place when adopting the new floor.
func _commit_first_run(staged: RefCounted) -> void:
	_run_id = staged.run_id
	_maps.merge(staged._maps)
	_drops.merge(staged._drops)
	_pools.merge(staged._pools)


## Reserve run tokens separately from permanent links and surface visit IDs.
static func is_run_id(id: StringName) -> bool:
	var name := String(id)
	return name.begins_with("run_") and name.length() == 36 and name.is_valid_identifier() \
		and name.substr(4).is_valid_hex_number() and name == name.to_lower()


func drops_for(key: Array) -> Array:
	return _drops[key].values() if _drops.has(key) else []


## A late placement or drop notification must never recreate a retired scope.
func _accepts_write(key: Array) -> bool:
	return _valid_scope(key) and (key[1] == _run_id or not is_run_id(key[1]))


func add_drop(key: Array, entry: GroundItem.Entry) -> void:
	if _accepts_write(key):
		_drops.get_or_add(key, {})[entry.address] = entry


func remove_drop(key: Array, entry: GroundItem.Entry) -> void:
	if not _drops.has(key) or _drops[key].get(entry.address) != entry:
		return
	if _drops[key].erase(entry.address) and _drops[key].is_empty():
		_drops.erase(key)


static func scope(definition: Definition, instance_id: StringName) -> Array:
	# Surface visits share changes but each live visit keeps its own pick ID.
	# A placement ID is already unique across its entire map.
	var key := [definition.map_id, &"" if definition.kind == Definition.Kind.SURFACE else instance_id]
	key.make_read_only()
	return key


func lookup(key: Array, id: StringName) -> Record:
	return _maps[key].get(id) if _maps.has(key) else null


func pool_snapshot() -> Dictionary:
	return _pools.duplicate(true)


func _load_pools(key: Array, id: StringName, definition: Definition, placement: Placement) -> Pools:
	return _make_pools(definition, id, placement, _pools.get(key, {}).get(id))


static func _make_pools(definition: Definition, id: StringName, placement: Placement, data: Variant) -> Pools:
	var owner: Pools
	if definition.npcs.has(id):
		var npc := definition.npcs[id]
		if placement or not npc or npc.player or String(id).strip_edges().is_empty():
			return null
		var stats := Pools.Stats.create(npc)
		if not stats:
			return null
		if data != null:
			if not data is Dictionary or data.is_typed() or data.size() != 4 or not data.get("definition") is StringName \
					or data.definition != npc.id or not stats.restore(data.get("stats")):
				return null
			data = {"health": data.get("health"), "mana": data.get("mana")}
		owner = Pools.character(stats)
	elif placement and placement.destructible():
		owner = Pools.object(placement.max_health)
	if owner and data != null and not owner._load_amounts(data):
		return null
	return owner


func _record_pools(key: Array, id: StringName, owner: Pools) -> void:
	var state := lookup(key, id)
	if not _accepts_write(key) or (state and state.removed):
		return
	var data := owner.snapshot()
	if owner.stats:
		data.definition = owner.stats.definition.id
		data.stats = owner.stats.snapshot()
	_pools.get_or_add(key, {})[id] = data


## Commit the release even when the linked door or stairs are unloaded.
func _release_gate(key: Array, placement: Placement) -> bool:
	var link := placement.lever
	var hearth := lookup(key, link.hearth_id)
	if not hearth or hearth.kind != Kind.HEARTH or hearth.lit \
			or hearth.discovery_id != link.id or lookup(key, link.gate_id):
		return false
	var gate := Record.new()
	gate.kind = placement.kind
	if gate.kind == Kind.STAIRS:
		gate.discovery_id = link.id
	else:
		gate.is_open = true
	_maps[key][link.gate_id] = gate
	return true


func record(key: Array, id: StringName, target: Interactable, starts_locked := false) -> void:
	if not _accepts_write(key):
		return
	# Only a discovery survives returning a fixture to its authored state.
	if (target is LightFixture and target.lit == target.starts_lit and not target.discovered) \
			or (target is Door and target.locked == starts_locked and not target.is_open):
		if _maps.has(key) and _maps[key].erase(id) and _maps[key].is_empty():
			_maps.erase(key)
		return
	var state := Record.new()
	if target is ExaminableScenery and target.discovery and target.discovered:
		state.kind = Kind.SCENERY
		state.discovery_id = target.discovery.id
	elif target is LightFixture:
		state.kind = target.kind
		state.lit = target.lit
		if target.discovered:
			state.discovery_id = target.lever.id
	elif target is Door:
		state.locked = target.locked
		state.kind = Kind.EDGE_DOOR if target.is_edge else Kind.STONE_DOOR
		state.is_open = target.is_open
	elif target is Chest:
		state.kind = Kind.CHEST
		state.locked = target.locked
		state.slots = target.contents.snapshot()
	elif target is Stash and target.preview:
		state.kind = Kind.STASH_PREVIEW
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
	if not definition or not _matches(key, definition, catalog, _run_id):
		return
	for placement in definition.placements:
		if placement and placement.id == id:
			if placement.lever or (kind != -1 and kind != placement.kind):
				return
			kind = placement.kind
			break
	_remove(scope(definition, key[1]), id, kind)


# Live maps already know the authored kind and can skip the catalog scan.
func _remove(key: Array, id: StringName, kind: int) -> void:
	if not _accepts_write(key) or kind not in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.CHEST, Kind.GROUND_ITEM]:
		return
	var state := Record.new()
	state.kind = kind
	state.removed = true
	_maps.get_or_add(key, {})[id] = state
	if _pools.has(key) and _pools[key].erase(id) and _pools[key].is_empty():
		_pools.erase(key)
	placement_removed.emit(key, id)


static func _valid_scope(key: Variant) -> bool:
	return key is Array and key.size() == 2 and key[0] is StringName and key[1] is StringName \
		and not String(key[0]).strip_edges().is_empty() \
		and (key[1] == &"" or not String(key[1]).strip_edges().is_empty())


static func _matches(key: Array, definition: Definition, catalog: Catalog, active_run: StringName) -> bool:
	if definition.kind == Definition.Kind.RUN_FLOOR:
		return not active_run.is_empty() and key[1] == active_run
	if definition.kind == Definition.Kind.SURFACE:
		return key[1] == &""
	var link := catalog.dungeons.get(key[1]) as DungeonLink
	return link and link.dungeon_map == definition.map_id


func snapshot() -> Dictionary:
	var maps := {}
	for key in _maps:
		var records := {}
		for id in _maps[key]:
			var state: Record = _maps[key][id]
			if state.kind in [Kind.SCENERY, Kind.STAIRS]:
				records[id] = {"kind": state.kind, "discovery_id": state.discovery_id}
				continue
			if state.kind == Kind.STASH_PREVIEW:
				records[id] = {"kind": state.kind, "slots": state.slots.duplicate(true)}
				continue
			if state.kind in Placement.LIGHT_KINDS:
				records[id] = {"kind": state.kind, "lit": state.lit}
				if not state.discovery_id.is_empty():
					records[id]["discovery_id"] = state.discovery_id
				continue
			records[id] = {
				"kind": state.kind, "removed": state.removed, "locked": state.locked,
				"is_open": state.is_open, "slots": state.slots.duplicate(true),
			}
		maps[key.duplicate()] = records
	# A dynamic ground slot is identified by its floor and tile, never by
	# a generated placement name that could collide with authored content.
	for key in _drops:
		var records: Dictionary = maps.get_or_add(key.duplicate(), {})
		for entry: GroundItem.Entry in _drops[key].values():
			records[entry.address.duplicate()] = entry.slots.duplicate(true)
	return maps


# Validate saved positions against the entire former map, even for a local change.
static func previous_bounds(version: int, map_id: StringName) -> Rect2i:
	if version == 13:
		if map_id == &"houses":
			return Rect2i(-41, -44, 83, 89)
		if map_id == &"forest":
			return Rect2i(-48, 33, 81, 16)
	if version in [2, 3] and map_id == &"ashwick":
		return Rect2i(-32, -32, 65, 65)
	if version >= 4 and version <= 14 and map_id == &"ashwick":
		return Rect2i(-48, -48, 97, 97)
	if version >= 4 and version <= 12:
		if map_id == &"asset_map":
			# The gallery widened during v4, before the next save version.
			return Rect2i(-41, -44, 83, 89)
	return Rect2i()


# Move the player and loose items with the two detached preview floors.
# The other half of each old map keeps its original coordinates.
static func updated_tile(version: int, map_id: StringName, tile: Vector2i) -> Vector2i:
	if version == 13:
		if map_id == &"houses" and tile.y < -26:
			return tile + Vector2i(0, -44)
		if map_id == &"forest" and tile.x < -4:
			return tile + Vector2i(28, -68)
	return tile


# From version 5 onward, only move positions that were open in that layout.
# Exclude the old briar and fence under the smithy, the thorn beneath the
# grave's spoil pile and the byre table tiles that used to hold the hearth.
static func can_relocate(version: int, map_id: StringName, tile: Vector2i) -> bool:
	# Both previews gained the locker on open ground. The one in Ashwick
	# replaced an existing solid tree, so the village needs no exception.
	if tile == Vector2i(8, 12) and version <= 17:
		if (map_id == &"asset_map" and version >= 4) or (map_id == &"houses" and version >= 13):
			return true
	# The reading table extends one tile beyond the former west pew.
	if version >= 5 and version <= 14 and map_id == &"ashwick":
		if tile == Vector2i(-1, -15):
			return true
		if version >= 13:
			return false
	if version == 13 and map_id == &"forest":
		return Rect2i(-4, 33, 37, 16).has_point(tile) and tile.x not in V13_GROVE_SOLIDS.get(tile.y, [])
	if version == 13 and map_id == &"houses":
		return tile.y == 16 and tile.x in [-6, -5, -1, 3, 7]
	if version < 5 or version > 12:
		return previous_bounds(version, map_id).has_point(tile)
	# In v13 the longer enemy row occupies three more tiles.
	if map_id == &"asset_map" and tile.y == -11 and tile.x in [-18, -14, 18]:
		return true
	if version == 12:
		return false
	# In v12 the two character rows, bushes and trees moved to open tiles.
	# Grass is decorative and leaves its row walkable.
	if map_id == &"asset_map":
		match tile.y:
			-7: return tile.x in [-2, 2, 6]
			-11: return tile.x in [-10, -6, -2, 2, 6, 10, 14]
			-19: return tile.x in [-6, -2, 2, 6]
			-24: return tile.x in [-16, -9, -3, 4, 10, 16, 22]
	if version >= 10:
		return false
	# The shrine display arrived in v10.
	if map_id == &"asset_map" and tile == Vector2i(-21, 20):
		return true
	if version == 9:
		return false
	# The abandoned cart and its display arrived in v9.
	if map_id == &"ashwick" and Rect2i(4, 3, 3, 2).has_point(tile):
		return true
	if map_id == &"asset_map" and Rect2i(-17, 19, 3, 2).has_point(tile):
		return true
	if version == 8:
		return false
	if map_id == &"ashwick":
		return tile in [
			Vector2i(10, 2), Vector2i(11, 2), Vector2i(13, 2), Vector2i(14, 2),
			Vector2i(14, 3), Vector2i(14, 4), Vector2i(14, 5), Vector2i(12, 4),
			Vector2i(-14, 8), Vector2i(-14, 9), Vector2i(-11, 8), Vector2i(-11, 9),
			Vector2i(-14, 13), Vector2i(-14, 14), Vector2i(-14, 15), Vector2i(-14, 16),
			Vector2i(-12, 16), Vector2i(-12, 15), Vector2i(-10, 15),
			Vector2i(-13, -11), Vector2i(-12, -11),
			Vector2i(-14, -10), Vector2i(-13, -10), Vector2i(-12, -10),
			Vector2i(-14, -9), Vector2i(-13, -9), Vector2i(-12, -9),
			Vector2i(14, 16), Vector2i(14, 17), Vector2i(13, 17), Vector2i(12, 17), Vector2i(14, 14),
		]
	if map_id == &"asset_map":
		if Rect2i(10, 7, 3, 3).has_point(tile):
			return true  # Fresh grave display.
		if version == 5 and Rect2i(11, 34, 3, 1).has_point(tile):
			return true  # The church front was added in version 6.
		return tile in [
			Vector2i(17, 18), Vector2i(21, 18), Vector2i(17, 21), Vector2i(21, 21),
			Vector2i(25, 20), Vector2i(26, 20), Vector2i(30, 20), Vector2i(34, 20),
		]
	return false


# Validate all saved IDs against catalog resources, without instantiating
# terrain, navigation or objects for any inactive area.
func restore(maps: Dictionary, catalog: Catalog, legacy_location: Location = null,
		prior_version := 0, ownership: Inventory.Ownership = Inventory.Ownership.new(),
		active_run: StringName = &"", routes: Array = [], world_pools: Dictionary = {}) -> String:
	if not active_run.is_empty() and not _valid_run(active_run, catalog):
		return "Invalid active dungeon run."
	var earned: Dictionary[StringName, bool] = {}
	for id in routes:
		if not id is StringName or not catalog.defines_route(id) or earned.has(id):
			return "Invalid or duplicate permanent route."
		earned[id] = true
	var migrated := false
	var retired := false
	var restored: Dictionary[Array, Dictionary] = {}
	var drops: Dictionary[Array, Dictionary] = {}
	var pools: Dictionary[Array, Dictionary] = {}
	# All instances of the same layout share its authored placement IDs.
	var layouts: Dictionary[StringName, Definition] = {}
	var placements_by_map: Dictionary[StringName, Dictionary] = {}
	if maps.get_typed_key_builtin() not in [TYPE_NIL, TYPE_ARRAY] \
			or world_pools.get_typed_key_builtin() not in [TYPE_NIL, TYPE_ARRAY]:
		return "Invalid saved map keys."
	var scopes := {}
	scopes.merge(maps)
	for key in world_pools:
		if not _valid_scope(key) or not world_pools[key] is Dictionary or world_pools[key].is_empty():
			return "Invalid saved pool owner."
		scopes.get_or_add(key, {})
	for key in scopes:
		if not _valid_scope(key) or not scopes[key] is Dictionary or (maps.has(key) and maps[key].is_empty()):
			return "Invalid saved map changes."
		if prior_version in [2, 3] and key in RETIRED_SCOPES:
			retired = true
			continue
		var definition := layouts.get(key[0]) as Definition
		if not definition:
			definition = catalog.definition_for(key[0])
		if not definition or not _matches(key, definition, catalog, active_run):
			return "Unknown or incompatible map '%s'." % key[0]
		if not layouts.has(key[0]):
			layouts[key[0]] = definition
			var index: Dictionary[StringName, Placement] = {}
			for placement in definition.placements:
				if not placement or index.has(placement.id):
					return "Invalid placements on '%s'." % key[0]
				index[placement.id] = placement
			placements_by_map[key[0]] = index
		var placements := placements_by_map[key[0]]
		var records := {}
		var gates: Array[Placement] = []
		var loose := {}
		var bounds := previous_bounds(prior_version, definition.map_id)
		for id in scopes[key]:
			if id is Array:
				var slots: Variant = maps[key][id]
				if id.size() != 2 or not id[0] is StringName or not id[1] is Vector2i \
						or not slots is Array or slots.size() not in [1, GroundItem.BAG_SLOTS] \
						or not Inventory.valid_slots(slots, slots.size(), Inventory.Catalog.items, ownership) \
						or slots.count(null) == slots.size():
					return "Invalid saved ground item on '%s'." % key[0]
				if bounds.has_area() and (id[0] != definition.surface_id or not bounds.has_point(id[1])):
					return "Invalid drop on the previous map."
				var tile := updated_tile(prior_version, definition.map_id, id[1])
				var entry := GroundItem.Entry.new(id[0], tile, slots.duplicate(true))
				loose[entry.address] = entry
				continue
			if prior_version == 4 and definition.map_id == &"asset_map" and id is StringName \
					and V4_GALLERY_DOORS.has(id):
				if not _decode(maps[key][id], V4_GALLERY_DOORS[id]):
					return "Invalid saved state for retired door '%s'." % id
				migrated = true
				continue
			if not id is StringName or not placements.has(id):
				return "Unknown placement on '%s'." % key[0]
			var placement: Placement = placements[id]
			if placement.kind == Kind.STASH_PREVIEW and prior_version > 0 and prior_version < 18:
				return "Display lockers did not exist in this save version."
			if placement.lever:
				if not placement.lever_error(placements).is_empty():
					return "Invalid lever link for '%s' on '%s'." % [id, key[0]]
				if placement.kind in [Kind.EDGE_DOOR, Kind.STAIRS]:
					gates.append(placement)
			var state := _decode(maps[key][id], placement.kind, placement, ownership)
			if not state:
				return "Invalid saved state for '%s' on '%s'." % [id, key[0]]
			records[id] = state
		# Validate both halves after decoding, regardless of record order.
		for gate in gates:
			var hearth := records.get(gate.lever.hearth_id) as Record
			if (gate.kind == Kind.EDGE_DOOR and not records[gate.id].is_open) \
					or not hearth or hearth.discovery_id != gate.lever.id:
				return "Invalid saved lever gate '%s' on '%s'." % [gate.id, key[0]]
		var address := scope(definition, key[1])
		if world_pools.has(key):
			for id in world_pools[key]:
				var amounts: Variant = world_pools[key][id]
				if not id is StringName or not amounts is Dictionary or (records.has(id) and records[id].removed) \
						or not _make_pools(definition, id, placements.get(id), amounts):
					return "Invalid saved health or mana on '%s'." % key[0]
			var owners := {}
			owners.merge(world_pools[key].duplicate(true))
			pools[address] = owners
		if legacy_location and definition.map_id == &"test_yard":
			_upgrade_yard(records, loose)
		if not records.is_empty():
			restored[address] = records
		if not loose.is_empty():
			if not _valid_drops(definition, records, loose, prior_version):
				return "A saved ground item has no free floor on '%s'." % key[0]
			if prior_version > 0 and not maps[key].has_all(loose.keys()):
				migrated = true
			drops[address] = loose
	# A player could previously save inside after locking the only exit.
	# Keep all other saved door state, including open or permanently removed.
	if legacy_location and legacy_location.surface.map_id == &"test_yard" \
			and legacy_location.surface.surface_id == &"ground" \
			and Rect2i(-6, 2, 4, 4).has_point(legacy_location.tile):
		_unlock_house(restored.get_or_add([&"test_yard", &""], {}))
	retired_maps_on_load = retired
	migrated_on_load = migrated or retired
	_run_id = active_run
	_routes = earned
	_maps = restored
	_drops = drops
	_pools = pools
	return ""


# Versions 1 and 2 predate the two yard keys. Work on decoded copies before
# validating floor slots, since a prior drop can occupy the new key's tile.
static func _upgrade_yard(records: Dictionary, loose: Dictionary) -> void:
	if loose.has([&"ground", Vector2i(1, -1)]):
		var removed := Record.new()
		removed.kind = Kind.GROUND_ITEM
		removed.removed = true
		records[&"courtyard_chest_key"] = removed
		if not _place_legacy_key(loose, &"chest_key"):
			# Even a completely packed yard must remain playable.
			var chest: Record = records.get_or_add(&"courtyard_chest", Record.new())
			chest.kind = Kind.CHEST
			chest.locked = false
			if not chest.removed and chest.slots.is_empty():
				chest.slots = [[&"coins", 100], [&"house_key", 1]]
				chest.slots.resize(Chest.SLOTS)
				return
	# Explicit chest contents, including empty slots and removal, must win
	# over the new starting stock. Place the house key outside in that case.
	if records.has(&"courtyard_chest") and not _place_legacy_key(loose, &"house_key"):
		_unlock_house(records)


static func _unlock_house(records: Dictionary) -> void:
	var door: Record = records.get_or_add(&"house_door", Record.new())
	door.kind = Kind.EDGE_DOOR
	door.locked = false


static func _place_legacy_key(loose: Dictionary, item: StringName) -> bool:
	# Start beside the new pickup. Leave the key tile, two rocks and
	# the east pillar clear if old drops force us farther afield.
	for z in range(-1, 33):
		for x in range(33):
			var tile := Vector2i(x, z)
			if tile in [Vector2i(1, -1), Vector2i(3, -1), Vector2i(4, 0), Vector2i(1, 3)]:
				continue
			if loose.has([&"ground", tile]):
				continue
			var entry := GroundItem.Entry.new(&"ground", tile, [[item, 1]])
			loose[entry.address] = entry
			return true
	return false


# Validate distant drops using only catalog metadata. The stone door replaces
# its wall tile, so a permanently removed door makes that tile available.
static func _valid_drops(definition: Definition, records: Dictionary, drops: Dictionary,
		prior_version: int) -> bool:
	var coverage := Region.Index.new()
	var blocked := {}
	for region in definition.regions:
		if not region or not region.bounds.has_area():
			return false
		coverage.add(region.id, region.bounds)
		for upper in region.surfaces:
			if not coverage.add_surface(region.id, upper).is_empty():
				return false
			for tile in upper.supports:
				blocked[tile] = true
	var openings := {}
	for p in definition.placements:
		var removed: bool = records.has(p.id) and records[p.id].removed
		if p.kind in [Kind.WALL, Kind.SCENERY] or p.is_furnishing():
			for x in range(p.tile.x, p.tile.x + p.size.x):
				for z in range(p.tile.y, p.tile.y + p.size.y):
					blocked[Vector2i(x, z)] = true
		elif p.kind == Kind.STONE_DOOR and removed:
			openings[p.tile] = true
		elif p.kind in [Kind.ROCK, Kind.PILLAR, Kind.STAIRS, Kind.CHEST, Kind.GROUND_ITEM] and not removed:
			blocked[p.tile] = true
	for address in drops.keys():
		var tile: Vector2i = address[1]
		if address[0] == definition.surface_id:
			if not coverage.has_point(tile) or (blocked.has(tile) and not openings.has(tile)):
				if not can_relocate(prior_version, definition.map_id, tile) \
						or not _move_drop(drops, address, coverage, blocked):
					return false
		else:
			var layer := coverage.layer_of(address[0])
			if not coverage.on_layer(tile, layer):
				return false
	return true


# A new house or tree can cover an old drop. Reserve every surviving
# stack first, then move each displaced one intact to the nearest free tile.
static func _move_drop(drops: Dictionary, address: Array, coverage: Region.Index, blocked: Dictionary) -> bool:
	var start: Vector2i = address[1]
	var best := Vector2i.MAX
	var distance := INF
	for area: Rect2i in [Rect2i(start, Vector2i.ONE).grow(3), coverage.bounds]:
		for z in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var tile := Vector2i(x, z)
				var d := start.distance_squared_to(tile)
				if d >= distance or blocked.has(tile) or not coverage.has_point(tile) or drops.has([address[0], tile]):
					continue
				best = tile
				distance = d
		if distance < 16:
			break
	if best == Vector2i.MAX:
		return false
	var moved := GroundItem.Entry.new(address[0], best, drops[address].slots)
	drops.erase(address)
	drops[moved.address] = moved
	return true


static func _decode(data: Variant, kind: int, placement: Placement = null,
		ownership: Inventory.Ownership = null) -> Record:
	if not data is Dictionary or not data.get("kind") is int or data.kind != kind:
		return null
	if kind == Kind.STASH_PREVIEW:
		if data.size() != 2 or not Inventory.valid_slots(data.get("slots"), Stash.SLOTS,
				Inventory.Catalog.items, ownership):
			return null
		var locker := Record.new()
		locker.kind = kind
		locker.slots = data.slots.duplicate(true)
		return locker
	if kind in [Kind.SCENERY, Kind.STAIRS]:
		var discovery: StringName
		if kind == Kind.SCENERY and placement.key_discovery:
			discovery = placement.key_discovery.id
		elif kind == Kind.STAIRS and placement.lever:
			discovery = placement.lever.id
		if String(discovery).strip_edges().is_empty() or data.size() != 2 \
				or not data.get("discovery_id") is StringName or data.discovery_id != discovery:
			return null
		var found := Record.new()
		found.kind = kind
		found.discovery_id = discovery
		return found
	if kind in Placement.LIGHT_KINDS:
		if not data.get("lit") is bool:
			return null
		var fixture := Record.new()
		fixture.kind = kind
		fixture.lit = data.lit
		if data.size() == 2 and data.lit != placement.starts_lit:
			return fixture
		if data.size() != 3 or not placement.lever or not data.get("discovery_id") is StringName \
				or data.discovery_id != placement.lever.id:
			return null
		fixture.discovery_id = data.discovery_id
		return fixture
	if kind not in [Kind.STONE_DOOR, Kind.EDGE_DOOR, Kind.CHEST, Kind.GROUND_ITEM] or data.size() != 5 \
			or not data.get("removed") is bool or not data.get("locked") is bool \
			or not data.get("is_open") is bool or not data.get("slots") is Array:
		return null
	if data.removed:
		if data.locked or data.is_open or not data.slots.is_empty():
			return null
	elif kind == Kind.GROUND_ITEM:
		return null  # An authored collectible can only be removed, never modified.
	elif kind == Kind.CHEST:
		if data.is_open or not Inventory.valid_slots(data.slots, Chest.SLOTS, Inventory.Catalog.items, ownership):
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
