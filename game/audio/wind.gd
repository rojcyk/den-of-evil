extends "res://game/audio/ambient_sound.gd"
## Keep a trace of moving leaves between breezes, independent of the loop point.


func _ready() -> void:
	super()
	if stream:
		_breeze()


func _breeze() -> void:
	var lull := db_to_linear(_rng.randf_range(-12.0, -10.0))
	var peak := db_to_linear(_rng.randf_range(-2.0, 0.0))
	var cycle := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cycle.tween_interval(_rng.randf_range(10.0, 26.0))
	cycle.tween_property(self, "variation_gain", lull, _rng.randf_range(4.0, 9.0))
	cycle.tween_interval(_rng.randf_range(3.0, 9.0))
	cycle.tween_property(self, "variation_gain", peak, _rng.randf_range(5.0, 11.0))
	cycle.finished.connect(_breeze)
