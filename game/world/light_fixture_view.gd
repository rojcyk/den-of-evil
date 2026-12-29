extends "res://game/world/interactable_view.gd"

const LightFixture := preload("res://game/world/light_fixture.gd")


func _apply_state() -> void:
	model.set_lit((target as LightFixture).lit)
