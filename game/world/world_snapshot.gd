extends RefCounted
## A complete checkpoint uses only Godot values. Never deserialize objects
## or accept scene paths from a save.

const WorldChanges := preload("res://game/world/world_changes.gd")
const Location := preload("res://game/world/world_location.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Stash := preload("res://game/world/stash.gd")
const Catalog := preload("res://game/world/map_catalog.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Pools := preload("res://game/characters/resource_pools.gd")
const CombatRolls := preload("res://game/combat/combat_rolls.gd")
const VERSION := 25
const VAULT_RETURNS := {&"west_vault": &"west_return", &"east_vault": &"east_return"}
const MAGIC := 0x53454f44 # DOES in little-endian order.
const DIGEST_BYTES := 32
const HEADER_BYTES := 8 + DIGEST_BYTES
const MAX_BYTES := 64 * 1024 * 1024

var location: Location
var bag: Array
var stash: Array
var stats: Stats
var pools: Pools
var combat := CombatRolls.new()
var melee := {}
var attack := {}
var changes := WorldChanges.new()
var old_layout := false
var relocated := false


func decode(data: Dictionary, capacity: int, catalog: Catalog, stash_capacity := Stash.SLOTS) -> String:
	if not data.get("version") is int:
		return "Unsupported save version."
	if data.version == 1 and data.size() == 4:
		# Only surface saves existed in version 1. Migrate the envelope
		# on a copy and leave both the file and supplied values untouched.
		data = data.duplicate()
		data.version = 2
		data.return_point = []
	if data.version < 2 or data.version > VERSION:
		return "Unsupported save version."
	var fields := 5 + int(data.version >= 17) + int(data.version >= 18) \
		+ int(data.version >= 19) + int(data.version >= 20) + int(data.version >= 21) + int(data.version >= 23)
	if data.size() != fields or not data.get("changes") is Dictionary or not data.get("return_point") is Array:
		return "Invalid snapshot format."
	if data.version < 23:
		# Old saves had no combat rolls. Loading one twice starts the same sequence.
		combat.rng.seed = CombatRolls.LEGACY_SEED
		combat.origin = 0
	else:
		var sequence: Variant = data.get("combat")
		if data.version >= 25 and sequence is Dictionary and sequence.has("attack"):
			if not sequence.attack is Dictionary or sequence.attack.is_empty() or sequence.attack.is_typed():
				return "Invalid practice attack."
			attack = sequence.attack.duplicate(true)
			sequence = sequence.duplicate()
			sequence.erase("attack")
		if data.version >= 24 and sequence is Dictionary and sequence.has("melee"):
			if not sequence.melee is Dictionary or sequence.melee.is_empty() or sequence.melee.is_typed():
				return "Invalid melee state."
			melee = sequence.melee.duplicate(true)
			sequence = sequence.duplicate()
			sequence.erase("melee")
		if not combat.restore(sequence):
			return "Invalid combat sequence."
	var run_id: StringName
	if data.version >= 19:
		if not data.get("run_id") is StringName:
			return "Missing or invalid dungeon run ID."
		run_id = data.run_id
	var routes: Array = []
	if data.version >= 20:
		if not data.get("routes") is Array:
			return "Missing or invalid permanent routes."
		routes = data.routes
	# Pre-17 saves have no modifiers. Only versions 17–21 could grant the player Holy resistance.
	stats = Stats.create()
	if not stats or (data.version >= 17 and not stats._load_sources(data.get("stats"), data.version < 22)):
		return "Invalid character statistics."
	# Pre-21 saves start once, using the restored effective limits.
	pools = Pools.character(stats)
	var world_pools := {}
	if data.version >= 21:
		if not data.get("pools") is Dictionary or data.pools.is_typed() or data.pools.size() != 2 \
				or not data.pools.get("world") is Dictionary or not pools._load_amounts(data.pools.get("player")):
			return "Invalid saved health or mana."
		world_pools = data.pools.world
	var address: Variant = data.get("location")
	if not address is Array or address.size() != 4 or not address[0] is StringName \
			or not address[1] is StringName or not address[2] is StringName or not address[3] is Vector2i:
		return "Invalid saved location."
	var surface := Location.Surface.new(address[0], address[1], address[2])
	if not attack.is_empty():
		var layout := catalog.definition_for(surface.map_id)
		if not layout or not layout.practice_hit or not melee.is_empty():
			return "Unexpected practice attack."
	if not melee.is_empty():
		var layout := catalog.definition_for(surface.map_id)
		if not layout or not layout.encounter:
			return "Unexpected melee state."
	if not surface.is_valid():
		return "Invalid saved location IDs."
	var origin: Array = data.return_point
	# Only migrate changed layouts in the current catalog. Historical
	# catalogs that still provide the yard restore their original records.
	var prior: int = data.version if data.version < VERSION and catalog.path_for(&"test_yard").is_empty() else 0
	relocated = prior in [2, 3] and surface.map_id in [&"test_yard", &"toll_fork", &"watch_vault"]
	var bounds := WorldChanges.previous_bounds(prior, surface.map_id)
	old_layout = surface.surface_id == &"ground" and WorldChanges.can_relocate(prior, surface.map_id, address[3])
	if relocated:
		if not _retired_address(surface, address[3], origin):
			return "Invalid location on a retired map."
		surface = Location.Surface.new(&"ashwick", surface.instance_id, &"ground")
		origin = []
	elif bounds.has_area() and (surface.surface_id != &"ground" or not bounds.has_point(address[3])):
		return "Invalid location on the previous map."
	var link := catalog.floor_entry(surface.map_id)
	if not link:
		link = catalog.dungeons.get(surface.instance_id) as DungeonLink
	if link and link.dungeon_map == surface.map_id:
		if origin.size() != 2 or not origin[0] is StringName or not origin[1] is StringName \
				or origin != link.return_point():
			return "The dungeon has no matching return entrance."
	elif not origin.is_empty():
		return "Unexpected return entrance."
	# Pre-16 slots already have the current compact shape. No individual IDs
	# existed in these saves, even in a catalog that keeps historical maps.
	var ownership := Inventory.Ownership.new() if data.version >= 16 else null
	if data.version >= 17:
		for id in data.stats.equipment:
			if not ownership.claim(id):
				return "Duplicate gear ID."
		for copy in data.stats.get(&"gear", []):
			if not ownership.claim(copy[2].instance_id):
				return "Duplicate gear ID."
	if not Inventory.valid_slots(data.get("bag"), capacity, Inventory.Catalog.items, ownership):
		return "Invalid saved inventory."
	if data.version >= 18:
		if not Inventory.valid_slots(data.get("stash"), stash_capacity, Inventory.Catalog.items, ownership):
			return "Invalid saved stash."
		stash = data.stash.duplicate(true)
	else:
		stash = []
		stash.resize(stash_capacity)
	var tile := WorldChanges.updated_tile(prior, surface.map_id, address[3])
	location = surface.at(Vector2i.ZERO if relocated else tile)
	bag = data.bag.duplicate(true)
	var error := changes.restore(data.changes, catalog, location if data.version == 2 else null,
		prior, ownership, run_id, routes, world_pools)
	if tile != address[3]:
		changes.migrated_on_load = true
	return error


# Keep the old address contract without loading retired terrain or scenes.
static func _retired_address(surface: Location.Surface, tile: Vector2i, origin: Array) -> bool:
	if surface.map_id == &"watch_vault":
		return surface.surface_id == &"ground" and Rect2i(-4, -4, 9, 9).has_point(tile) \
			and VAULT_RETURNS.has(surface.instance_id) and origin.size() == 2 \
			and origin[0] is StringName and origin[1] is StringName \
			and origin == [&"test_yard", VAULT_RETURNS[surface.instance_id]]
	if not origin.is_empty():
		return false
	if surface.map_id == &"test_yard":
		if surface.surface_id == &"bridge":
			return Rect2i(58, 4, 1, 13).has_point(tile)
		if Rect2i(33, 2, 48, 17).has_point(tile):
			return surface.surface_id == &"ground"
	return surface.surface_id == &"ground" and Rect2i(-32, -32, 65, 65).has_point(tile)


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()


static func write_new(path: String, data: Dictionary) -> String:
	if path.is_empty() or FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		return "A new checkpoint needs an unused file path."
	var bytes := var_to_bytes(data)
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return "Cannot encode this checkpoint within the save size limit."
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return "Cannot create checkpoint. " + error_string(FileAccess.get_open_error())
	var complete := file.store_32(MAGIC) and file.store_32(bytes.size()) \
		and file.store_buffer(_digest(bytes)) and file.store_buffer(bytes)
	file.flush()
	var status := file.get_error()
	file.close()
	if not complete or status != OK:
		return "Could not finish saving. Check available storage."
	var verified := {}
	var error := read(path, verified)
	if not error.is_empty() or verified != data:
		return "Could not verify the new checkpoint."
	return ""


static func read(path: String, result: Dictionary) -> String:
	if path.is_empty():
		return "The checkpoint needs a file path."
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return "Cannot open checkpoint. " + error_string(FileAccess.get_open_error())
	var length := file.get_length() - HEADER_BYTES
	if length <= 0 or length > MAX_BYTES or file.get_32() != MAGIC or file.get_32() != length:
		return "Invalid checkpoint header or size."
	var digest := file.get_buffer(DIGEST_BYTES)
	var bytes := file.get_buffer(length)
	file.close()
	if bytes.size() != length or digest != _digest(bytes):
		return "Incomplete or damaged checkpoint."
	if bytes.decode_var_size(0, false) != length:
		return "Invalid checkpoint data."
	var data: Variant = bytes.decode_var(0, false)
	if not data is Dictionary:
		return "Invalid checkpoint format."
	result.clear()
	result.merge(data)
	return ""
