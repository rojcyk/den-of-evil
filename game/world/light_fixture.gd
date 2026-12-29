extends "res://game/world/furnishing.gd"
## All flames on the same fixture share one saved state.

var kind: Placement.Kind
var lit: bool


func _init(p: Placement, walls: Dictionary, initially_lit: bool) -> void:
	super(p, walls, Placement.LIGHT_KINDS[p.kind])
	kind = p.kind
	lit = initially_lit


func actions() -> Array[StringName]:
	return [&"Extinguish" if lit else &"Light"]


func perform(action: StringName) -> Result:
	if not allows(action):
		return Result.new(false, "Action unavailable")
	lit = action == &"Light"
	state_changed.emit()
	actions_changed.emit()
	changed.emit()
	return Result.new(true)
