class_name SceneryDefinition
extends "res://game/entity_definition.gd"
## Assign to a scenery placement to offer Examine on its footprint.

## Optional picking above ground, centred on the base. Leave overhangs clear.
@export var pick_base: CylinderShape3D


func category() -> Category:
	return Category.SCENERY
