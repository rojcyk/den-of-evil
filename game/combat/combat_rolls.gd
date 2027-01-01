extends RefCounted
## One independent combat sequence for the entire player session, including
## NPC attacks. Map changes, floor generation and loot never reseed it.

const LEGACY_SEED := 0x444F4523
const LAST_ORIGIN := 9_999_999_999_999_999

var rng := RandomNumberGenerator.new()
var origin := 0


## Override this single draw for deterministic boundary checks.
func unit() -> float:
	return rng.randf()


func passes(percent: float) -> bool:
	if percent <= 0.0:
		return false
	var roll := unit()
	# Godot's randf can return 1.0.
	return percent >= 100.0 or roll < percent / 100.0


func snapshot() -> Dictionary:
	return {"seed": rng.seed, "state": rng.state, "origin": origin}


func restore(data: Variant) -> bool:
	if not data is Dictionary or data.is_typed() or data.size() != 3 \
			or not data.get("seed") is int or not data.get("state") is int \
			or not data.get("origin") is int or data.origin < 0 or data.origin > LAST_ORIGIN:
		return false
	rng.seed = data.seed
	rng.state = data.state
	origin = data.origin
	return true
