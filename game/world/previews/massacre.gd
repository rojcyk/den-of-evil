@tool
extends "res://game/world/previews/gallery.gd"
## Keep the basement route and its interactive fixtures identical across both
## previews. Only the aftermath is placed separately in massacre.tres.

const Gallery := preload("res://game/world/previews/gallery.gd")
const Kit := preload("res://game/world/massacre/kit.gd")
# Keep the strongest marks around the clerk, the breached threshold and
# the last two work stations. Repeated pieces elsewhere show only damage.
const BLOODIED := [
	&"split_n10_1", &"shelf_archive", &"chair_high", &"table_clerk", &"loose_leaves",
	&"west_pall", &"west_basket", &"chantry", &"ledger_tomb", &"chantry_east",
	&"screen", &"breach_10_n7", &"reading_table", &"book_open", &"spill_edge",
	&"shored_1_0", &"cellarer_table", &"principal_pier", &"barrel_breached",
]


func _init() -> void:
	var basement := load("res://game/world/undercroft.tres") as Gallery
	if not basement:
		push_error("Cannot build Basement Massacre without the Church Basement floor plan.")
		return
	for original in basement.authored_placements:
		var copy := original.duplicate() as Placement
		copy.model_path = Kit.model_path(original.model_path, original.id in BLOODIED)
		_layout.append(copy)
