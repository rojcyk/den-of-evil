extends "res://game/world/interactable_view.gd"

const LightFixture := preload("res://game/world/light_fixture.gd")

const SMOKE := preload("res://game/world/village/wick_smoke.tscn")
const HEARTH_SMOKE := preload("res://game/world/village/hearth_smoke.tscn")
const CRACKLE := preload("res://game/audio/ashwick/fireplace.tscn")
# Three differently worn candles on either side of the cross in altar.glb.
const ALTAR_WICKS := [Vector3(0.765, 1.58, 0), Vector3(1.035, 1.76, 0), Vector3(1.25, 1.496, 0)]

var _lit: bool
var _smoke: Array[CPUParticles3D] = []
var _crackle: AudioStreamPlayer3D


func _ready() -> void:
	if target.kind == LightFixture.Placement.Kind.HEARTH:
		_crackle = CRACKLE.instantiate()
		add_child(_crackle)
	_lit = target.lit
	super()


func _apply_state() -> void:
	var fixture := target as LightFixture
	var changed := fixture.lit != _lit
	_lit = fixture.lit
	model.set_lit(_lit, changed and _lit)
	if _crackle:
		_crackle.visible = _lit
	if not changed:
		return
	if _lit:
		for plume in _smoke:
			if is_instance_valid(plume):
				plume.queue_free()
		_smoke.clear()
	elif fixture.kind == LightFixture.Placement.Kind.HEARTH:
		_smoke.append(_burst(HEARTH_SMOKE, Vector3(0, 0.35, 0.34)))
	elif fixture.kind == LightFixture.Placement.Kind.ALTAR:
		for wick: Vector3 in ALTAR_WICKS:
			_smoke.append(_burst(SMOKE, wick))
			_smoke.append(_burst(SMOKE, Vector3(-wick.x, wick.y, wick.z)))
	else:
		# The three table sizes already carry a local light just above their wick.
		for child in model.get_children():
			if child is OmniLight3D:
				_smoke.append(_burst(SMOKE, child.position - Vector3.UP * 0.05))
