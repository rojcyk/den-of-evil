extends "res://game/world/furnishing.gd"
## All flames on the same fixture share one saved state.

const PULL := &"Pull lever"

var kind: Placement.Kind
var starts_lit: bool
var lit: bool
var _observations: Placement.Observations
var lever: Placement.Lever
var discovered := false
var operated := false
var request_pull: Callable


func _init(p: Placement, walls: Dictionary, initially_lit: bool) -> void:
	super(p, walls, Placement.LIGHT_KINDS[p.kind])
	kind = p.kind
	starts_lit = p.starts_lit
	lit = initially_lit
	_observations = p.light_observations
	lever = p.lever


func actions() -> Array[StringName]:
	var choices: Array[StringName] = [&"Extinguish" if lit else &"Light"]
	if _observations:
		choices.append(EXAMINE)
	if lever and discovered and not operated and not lit:
		choices.append(PULL)
	return choices


func _observation() -> String:
	if lever and not lit and operated:
		return tr(lever.spent)
	return tr(_observations.lit if lit else _observations.extinguished)


func perform(action: StringName) -> Result:
	if action == EXAMINE:
		if lever and not lit and not discovered:
			discovered = true
			state_changed.emit()
			actions_changed.emit()
			return Result.new(true, tr(lever.found))
		return super(action)
	if not allows(action):
		return Result.new(false, tr("Action unavailable"))
	if action == PULL:
		if not request_pull.is_valid():
			return Result.new(false, tr("Action unavailable"))
		return request_pull.call(self)
	lit = action == &"Light"
	state_changed.emit()
	actions_changed.emit()
	changed.emit()
	return Result.new(true)
