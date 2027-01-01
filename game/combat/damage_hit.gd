class_name DamageHit
extends RefCounted
## One supplied action, reusable across targets. Only WorldManager commits
## results. No references to actors or scene nodes survive in a result.

const Stats := preload("res://game/characters/character_stats.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Rolls := preload("res://game/combat/combat_rolls.gd")

enum Type { PHYSICAL, FIRE, COLD, LIGHTNING, POISON, CORRUPTION, HOLY, TRUE }
enum Action { CONNECTED, MELEE, RANGED, WEAPON_ABILITY, SPELL, HAZARD, TICK }
enum Miss { NONE, NO_CONTACT, EVADED }

const RESISTANCE := {
	Type.FIRE: &"fire_resistance", Type.COLD: &"cold_resistance",
	Type.LIGHTNING: &"lightning_resistance", Type.POISON: &"poison_resistance",
	Type.CORRUPTION: &"corruption_resistance", Type.HOLY: &"holy_resistance",
}


## Per-victim inputs. Facing does not affect a block.
class Contact:
	var connected := true
	var evasion := 0.0
	var block_chance := 0.0
	var block_amount := 0.0
	var block_spells := false
	var smited := false
	var incoming_percent := 0.0

	func valid() -> bool:
		return is_finite(evasion) and is_finite(block_chance) and is_finite(block_amount) \
			and is_finite(incoming_percent)


class Result:
	# Empty owner ID means the player. All map-local IDs are nonempty.
	var source_id: StringName
	var target_id: StringName
	var map_id: StringName
	var instance_id: StringName
	var attack_id: StringName
	var origin: int
	var action: Action
	var miss := Miss.NONE
	var critical := false
	var blocked := false
	var amounts: Dictionary[Type, float] = {}
	var total := 0.0
	var removed := 0.0
	var depleted := false


class Part:
	var type: Type
	var low: float
	var high: float

	func _init(kind: Type, minimum: float, maximum: float) -> void:
		type = kind
		low = minimum
		high = maximum


var attack_id: StringName
var action: Action:
	get: return _action
var accuracy := 0.0
var evadable := true
var blockable := true
var can_crit: bool
## Attack-local values only. _resolve reads the character once for each victim.
var critical_chance := float(Stats.Definition.BASE_CRITICAL_CHANCE)
var critical_damage := 150.0
var armor_penetration := 0.0
var penetration: Dictionary[Type, float] = {}
## Optional common bonuses, in percentage points.
var increase_percent := 0.0
var incoming_percent := 0.0

var _action: Action
var _parts: Array[Part] = []
var _increases: Dictionary[Type, float] = {}
var _valid := true


## CONNECTED keeps the already-rolled, fixed hits used by the mitigation API.
func _init(id: StringName = &"supplied", kind := Action.CONNECTED) -> void:
	attack_id = id
	_action = kind
	can_crit = kind not in [Action.CONNECTED, Action.HAZARD, Action.TICK]


func add(type: Type, amount: float) -> DamageHit:
	return add_range(type, amount, amount)


## Base and flat additions roll independently in definition order. True is fixed.
func add_range(type: Type, low: float, high: float) -> DamageHit:
	if type < Type.PHYSICAL or type > Type.TRUE or not is_finite(low) or not is_finite(high) \
			or low < 0.0 or high < low or (type == Type.TRUE and low != high):
		_valid = false
	else:
		_parts.append(Part.new(type, low, high))
	return self


func increase(type: Type, points: float) -> DamageHit:
	if type < Type.PHYSICAL or type > Type.TRUE or not is_finite(points):
		_valid = false
	else:
		_increases[type] = _increases.get(type, 0.0) + points
	return self


## Check when accepting a definition and again against the actual live source.
func valid_for(player_source: bool) -> bool:
	if not _valid or _parts.is_empty() or String(attack_id).strip_edges().is_empty() \
			or action < Action.CONNECTED or action > Action.TICK:
		return false
	for value: float in [accuracy, critical_chance, critical_damage, armor_penetration, increase_percent, incoming_percent]:
		if not is_finite(value):
			return false
	if armor_penetration < 0.0 or critical_damage < 0.0:
		return false
	for type in penetration:
		if not RESISTANCE.has(type) or not is_finite(penetration[type]) or penetration[type] < 0.0:
			return false
	for type in _increases:
		if not is_finite(increase_percent + _increases[type]):
			return false
	for part in _parts:
		if not player_source and part.type == Type.HOLY:
			return false
	return true


## A preview leaves HP and the supplied combat sequence untouched.
func calculate(player_source: bool, stats: Stats, placement: Placement = null,
		contact: Contact = null, rolls: Rolls = null, attacker: Stats = null) -> Result:
	if not valid_for(player_source) or (contact and not contact.valid()):
		return null
	if not rolls:
		if action != Action.CONNECTED:
			return null
		rolls = Rolls.new()
		rolls.rng.seed = Rolls.LEGACY_SEED
	var before := rolls.rng.state
	var result := _resolve(player_source, stats, placement, contact if contact else Contact.new(), rolls, attacker)
	rolls.rng.state = before
	return result


## The caller validates the whole action before drawing anything.
func _resolve(player_source: bool, stats: Stats, placement: Placement, contact: Contact, rolls: Rolls,
		attacker: Stats) -> Result:
	if (stats and placement) or (not stats and (not placement or not placement.destructible())):
		return null
	var incoming := 100.0 + incoming_percent + contact.incoming_percent
	if not is_finite(incoming):
		return null
	var result := Result.new()
	result.attack_id = attack_id
	result.action = action
	var weapon := action in [Action.MELEE, Action.RANGED, Action.WEAPON_ABILITY]
	var evasion := 0.0
	if stats and weapon and evadable:
		var precision := attacker.accuracy(accuracy) if attacker else maxf(0.0, accuracy)
		evasion = clampf(stats.evasion(contact.evasion) - precision, 0.0, 75.0)
	if not contact.connected:
		result.miss = Miss.NO_CONTACT
	elif rolls.passes(evasion):
		result.miss = Miss.EVADED
	else:
		var chance := attacker.critical_chance(critical_chance) if attacker and can_crit else critical_chance
		if not _roll_damage(result, rolls, player_source and contact.smited, chance):
			return null
		var can_block := stats != null and blockable and (weapon or (action == Action.SPELL and contact.block_spells))
		if not _defend(result, stats, placement, contact, rolls, can_block, maxf(0.0, incoming)):
			return null
	result.amounts.make_read_only()
	return result


func _roll_damage(result: Result, rolls: Rolls, smited: bool, chance: float) -> bool:
	var ordinary := false
	var amounts := result.amounts
	for part in _parts:
		var value := part.low if part.low == part.high else lerpf(part.low, part.high, rolls.unit())
		amounts[part.type] = amounts.get(part.type, 0.0) + value
		if not is_finite(amounts[part.type]):
			return false
		if part.type != Type.TRUE:
			ordinary = true
	for type in amounts:
		if type != Type.TRUE:
			var bonus: float = increase_percent + _increases.get(type, 0.0)
			amounts[type] = _percent_of(amounts[type], maxf(0.0, 100.0 + bonus))
	if ordinary and can_crit and rolls.passes(clampf(chance, 0.0, 100.0)):
		result.critical = true
		for type in amounts:
			if type != Type.TRUE:
				amounts[type] = _percent_of(amounts[type], critical_damage)
	if smited and amounts.has(Type.PHYSICAL):
		amounts[Type.HOLY] = amounts.get(Type.HOLY, 0.0) + amounts[Type.PHYSICAL]
		amounts.erase(Type.PHYSICAL)
	return true


func _defend(result: Result, stats: Stats, placement: Placement, contact: Contact,
		rolls: Rolls, can_block: bool, incoming: float) -> bool:
	var amounts := result.amounts
	var eligible := false
	for type in amounts:
		if type == Type.TRUE:
			continue
		if type == Type.PHYSICAL:
			var armor := stats.effective(&"armor") if stats else placement.armor
			amounts[type] = maxf(0.0, amounts[type] - maxf(0.0, armor - armor_penetration))
		else:
			var stat: StringName = RESISTANCE[type]
			var points := stats.effective(stat) if stats else Stats.resistance(
				placement.resistances.get(stat, 0), stat in placement.damage_immunities)
			amounts[type] = _percent_of(amounts[type], 100.0 - points + penetration.get(type, 0.0))
		eligible = eligible or amounts[type] > 0.0
	if can_block and eligible and rolls.passes(clampf(contact.block_chance, 0.0, 75.0)):
		result.blocked = true
	for type in amounts:
		if type != Type.TRUE:
			if result.blocked:
				amounts[type] = _percent_of(amounts[type], 100.0 - clampf(contact.block_amount, 0.0, 100.0))
			amounts[type] = _percent_of(amounts[type], incoming)
		result.total += amounts[type]
	return is_finite(result.total)


## Dividing first can leave a sliver of HP on an exact hit (100 × 29%).
## Change the order only when the intermediate product would overflow.
static func _percent_of(amount: float, percent: float) -> float:
	if percent == 100.0:
		return amount
	var product := amount * percent
	return product / 100.0 if is_finite(product) else (amount / 100.0) * percent
