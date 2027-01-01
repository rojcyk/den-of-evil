extends VBoxContainer
## Register the scene in HUD.plugins. Give Settings tabs a translatable title.
## Sidebar plugins provide their own button and action inside the left strip.

const MapGround := preload("res://game/world/map_ground.gd")
const Preferences := preload("res://game/ui/preferences.gd")

enum Placement { SETTINGS, SIDEBAR }

@export var placement := Placement.SETTINGS
@export var title: String


func configure(_preferences: Preferences) -> void:
	pass


## Delivered after the map and its initial regions are in the scene tree.
func map_displayed(_ground: MapGround, _outdoors: bool) -> void:
	pass
