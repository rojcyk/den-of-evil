extends "res://game/combat/melee_target.gd"
## A stationary opponent uses its own NPC pool. Reset only restores its HP.

const RESET := &"Reset"


func _init(id: StringName, cell: Vector2i, axis: Vector2i, owner: Health) -> void:
	super(id, cell, owner, owner.stats.definition.name)
	description = owner.stats.definition.description
	facing = axis
	removable = false


func actions() -> Array[StringName]:
	if damage_owner.health <= 0.0:
		return [EXAMINE, RESET]
	return super()


func _observation() -> String:
	if damage_owner.health <= 0.0:
		return tr("It no longer moves. Choose Reset to practice again.")
	return tr(description)


func perform(action: StringName) -> Result:
	if action == RESET and allows(RESET):
		damage_owner.heal(damage_owner.max_health)
		actions_changed.emit()
		return Result.new(true, tr("{target} restored to full health.").format({"target": display_title()}))
	return super(action)
