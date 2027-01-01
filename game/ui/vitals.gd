extends PanelContainer
## Both meters follow the same owner through travel. Restore replaces that owner.

const Pools := preload("res://game/characters/resource_pools.gd")

@onready var health: ProgressBar = %Health
@onready var mana: ProgressBar = %Mana
@onready var health_value: Label = %HealthValue
@onready var mana_value: Label = %ManaValue
var _pools: Pools


func _ready() -> void:
	minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_refresh)
	get_viewport().size_changed.connect(_fit)


func _fit() -> void:
	reset_size()
	if get_rect().end.x > get_viewport_rect().size.x:
		# Keep both exact values on very narrow screens.
		for label: Label in [health_value, mana_value]:
			label.text = label.text.replace(" / ", " /\n")


func bind(owner: Pools) -> void:
	if _pools == owner:
		return
	if _pools:
		_pools.changed.disconnect(_refresh)
	_pools = owner
	_pools.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if not _pools:
		return
	health.max_value = _pools.max_health
	health.value = _pools.health
	mana.max_value = _pools.max_mana
	mana.value = _pools.mana
	health_value.text = "%d / %d" % [ceili(_pools.health), _pools.max_health]
	mana_value.text = "%s / %d" % [_mana_text(_pools.mana), _pools.max_mana]


static func _mana_text(amount: float) -> String:
	if amount > 0.0 and amount < 0.01:
		return "<0.01"
	# Compare the nearest hundredth in mana units. Flooring amount * 100
	# directly can take a whole hundredth off an exact cost such as 0.29.
	var hundredths := roundf(amount * 100.0)
	if hundredths / 100.0 > amount:
		hundredths -= 1.0
	return String.num(hundredths / 100.0, 2).trim_suffix(".0")
