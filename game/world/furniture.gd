extends "res://game/world/furnishing.gd"
## Resting occupies the furniture until the actor stands or gives another command.

const STAND := &"Stand up"

var is_bed: bool
var occupied := false


func _init(p: Placement, walls: Dictionary) -> void:
	is_bed = p.kind == Placement.Kind.BED
	super(p, walls, "Bed" if is_bed else "Chair")


func actions() -> Array[StringName]:
	return [primary_action()]


func primary_action() -> StringName:
	if occupied:
		return STAND
	return &"Lie down" if is_bed else &"Sit"


func hint() -> String:
	if occupied:
		return tr(STAND)
	return tr("Lie down on bed") if is_bed else tr("Sit on chair")


func perform(action: StringName) -> Result:
	if not allows(action):
		return Result.new(false, tr("Action unavailable"))
	occupied = action != STAND
	actions_changed.emit()
	return Result.new(true)
