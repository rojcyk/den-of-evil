@tool
extends "res://game/world/village/village_plan.gd"
## Both chambers share a footprint. The hatch above the tomb lines up with
## its ladder, so the two ends of the descent have the same approach.

const BASEMENT := "res://game/world/undercroft/"
enum Chamber { UNSET, ARCHIVE, TOMB }

@export var chamber: Chamber:
	set(value):
		chamber = value
		placements.clear()
		if chamber == Chamber.UNSET:
			return
		_perimeter()
		var chest := _place(&"stores_chest", Placement.Kind.CHEST, -4, 1, EAST)
		if chamber == Chamber.ARCHIVE:
			_archive()
			chest.starting_coins = 7
			chest.starting_items = [&"rope"]
		else:
			_tomb()
			chest.starting_coins = 13
		_name_scenery()


func _archive() -> void:
	_ladder(-3)
	_place(&"stairs_down", Placement.Kind.STAIRS, 3, -4, SOUTH, "cellar_steps")
	_place(&"lower_return", Placement.Kind.ENTRANCE, 3, -3)

	# The arch at the south end stays passable even with the oak door locked.
	_piece("wall_ashlar.glb", 0, -4, WEST, 3)
	_place(&"archive_sill", Placement.Kind.WALL, 0, -1)
	var door := _place(&"archive_door", Placement.Kind.STONE_DOOR, 0, -1, WEST)
	door.model_path = BASEMENT + "door_oak.glb"
	_piece("torch_basket.tscn", 0, -2, WEST).kind = Placement.Kind.DECORATION
	var divider := _piece("wall_ashlar.glb", 0, 0, EAST, 3)
	_piece("arch_lancet.glb", 0, 3, WEST).kind = Placement.Kind.DECORATION
	var end := _piece("wall_short.glb", 0, 4, WEST)
	for panel: Placement in [divider, end]:
		panel.roof_id = &"vault"
		panel.interior_wall = true

	_piece("shelf_archive.glb", -4, -2, EAST, 2).offset = Vector2(-0.37, 0)
	_piece("table_clerk.glb", 4, 1, WEST, 2)


func _tomb() -> void:
	_ladder(3)
	_piece("shelf_stripped.glb", -4, -2, EAST, 2).offset = Vector2(-0.37, 0)
	_piece("ledger_tomb.glb", -1, -1, SOUTH, 3)
	_piece("votive_stand.tscn", 2, -1, NORTH)


func _ladder(x: int) -> void:
	_place(&"stairs_up", Placement.Kind.STAIRS, x, -4, SOUTH, "cellar_exit")
	_place(&"landing", Placement.Kind.ENTRANCE, x, -3)


func _perimeter() -> void:
	var roof := _place(&"vault", Placement.Kind.ROOF, -5, -5)
	roof.size = Vector2i(11, 11)
	roof.model_path = BASEMENT + "vault.glb"
	_outer("corner_cluster.glb", -5, -5, SOUTH)
	_outer("corner_ashlar.glb", 5, -5, WEST)
	_outer("corner_shored.glb", 5, 5, NORTH)
	_outer("corner_seep.glb", -5, 5, EAST)

	for z in [-5, 5]:
		var facing := SOUTH if z < 0 else NORTH
		_outer("wall_ashlar.glb", -4, z, facing, 3)
		if chamber == Chamber.ARCHIVE:
			_outer("wall_short.glb", -1, z, facing)
			_outer("corner_tee.glb", 0, z, facing)
			_outer("wall_short.glb", 1, z, facing)
		else:
			_outer("wall_reliquary.glb" if z < 0 else "wall_fresco.glb", -1, z, facing, 3)
		_outer("wall_ashlar.glb" if z < 0 else "wall_shored.glb", 2, z, facing, 3)

	var west := "wall_seep.glb" if chamber == Chamber.TOMB else "wall_ashlar.glb"
	_outer(west, -5, -4, EAST, 3)
	_outer(west, -5, -1, EAST, 3)
	_outer("wall_scoured.glb" if chamber == Chamber.TOMB else "wall_split.glb", -5, 2, EAST, 3)
	_outer("wall_ashlar.glb", 5, -4, WEST, 3)
	_outer("wall_grille.glb", 5, -1, WEST, 3)
	_outer("wall_slump.glb" if chamber == Chamber.TOMB else "wall_ashlar.glb", 5, 2, WEST, 3)


func _outer(model: String, x: int, z: int, facing: Placement.Facing, width := 1) -> void:
	_piece(model, x, z, facing, width).roof_id = &"vault"


func _piece(model: String, x: int, z: int, facing: Placement.Facing, width := 1) -> Placement:
	var piece := _prop("", x, z, facing, width)
	piece.model_path = BASEMENT + model
	return piece
