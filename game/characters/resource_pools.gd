class_name ResourcePools
extends RefCounted
## One simulation owner's current amounts. Only characters have statistics and mana.
## Depletion reports a crossing, leaving death or destruction to the caller.

const Stats := preload("res://game/characters/character_stats.gd")

signal changed
signal depleted

## Map-local ID. The player and standalone pools have no placement ID.
var owner_id: StringName:
	get: return _owner_id
var stats: Stats:
	get: return _stats
var health: float:
	get: return _health
var mana: float:
	get: return _mana
var max_health: int:
	get: return _max_health
var max_mana: int:
	get: return _max_mana

var _owner_id: StringName
var _stats: Stats
var _health := 0.0
var _mana := 0.0
var _max_health := 0
var _max_mana := 0


static func character(source: Stats) -> ResourcePools:
	if not source:
		return null
	var pools := ResourcePools.new()
	pools._stats = source
	pools._health = INF if source.definition.starting_health == -1.0 else source.definition.starting_health
	pools._mana = INF if source.definition.starting_mana == -1.0 else source.definition.starting_mana
	pools._refresh_limits()
	source.changed.connect(pools._refresh_limits)
	return pools


static func object(maximum: int) -> ResourcePools:
	if maximum <= 0:
		return null
	var pools := ResourcePools.new()
	pools._max_health = maximum
	pools._health = maximum
	return pools


func _refresh_limits() -> void:
	_max_health = stats.effective(&"max_health")
	_max_mana = stats.effective(&"max_mana")
	_health = minf(health, max_health)
	_mana = minf(mana, max_mana)
	# NPCs also persist the source change when neither amount was clamped.
	changed.emit()


func damage(amount: float) -> float:
	if not is_finite(amount) or amount <= 0.0:
		return 0.0
	var previous := health
	_health = maxf(0.0, previous - amount)
	var removed := previous - health
	if removed > 0.0:
		var reached_zero := health == 0.0
		changed.emit()
		if reached_zero:
			depleted.emit()
	return removed


func heal(amount: float) -> float:
	if not is_finite(amount) or amount <= 0.0:
		return 0.0
	var previous := health
	_health = minf(max_health, previous + amount)
	var restored := health - previous
	if restored > 0.0:
		changed.emit()
	return restored


func can_spend_mana(cost: float) -> bool:
	return stats != null and is_finite(cost) and cost >= 0.0 and cost <= mana


func spend_mana(cost: float) -> float:
	if not can_spend_mana(cost):
		return 0.0
	return _change_mana(-cost)


func restore_mana(amount: float) -> float:
	if not stats or not is_finite(amount) or amount <= 0.0:
		return 0.0
	return _change_mana(amount)


func _change_mana(delta: float) -> float:
	var previous := mana
	_mana = minf(max_mana, previous + delta)
	var actual := absf(mana - previous)
	if actual > 0.0:
		changed.emit()
	return actual


func snapshot() -> Dictionary:
	return {"health": health, "mana": mana} if stats else {"health": health}


## Decode only on a fresh owner, after restoring its sources. Never signal damage.
func _load_amounts(data: Variant) -> bool:
	if not data is Dictionary or data.is_typed() or data.size() != (2 if stats else 1) \
			or not _valid(data.get("health"), max_health) \
			or (stats and not _valid(data.get("mana"), max_mana)):
		return false
	_health = data.health
	if stats:
		_mana = data.mana
	return true


static func _valid(value: Variant, maximum: int) -> bool:
	return value is float and is_finite(value) and value >= 0.0 and value <= maximum
