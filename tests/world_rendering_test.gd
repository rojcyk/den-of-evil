extends SceneTree
## Run with Godot --headless --script res://tests/run.gd -- world_rendering.

const Ground := preload("res://game/world/map_ground.gd")
const Placement := preload("res://game/world/map_placement.gd")
const WINDOW_LAYER := 1 << 7
const PICK_LAYER := 1 << 3

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_metadata_ground()
	_check_horizon()
	_check_staged_prop()
	_check_wall_groups()
	print("World rendering tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_metadata_ground() -> void:
	var rendered := Ground.new()
	var metadata := Ground.new(true)
	_record(rendered.grid != null and rendered._brushwork != null
		and metadata.grid == null and metadata._brushwork == null,
		"Ordinary terrain owns its grid and brushwork while checkpoint metadata allocates neither")
	rendered.free()
	metadata.free()


func _check_horizon() -> void:
	var ground := _ground()
	root.add_child(ground)
	var boundary := Ground.VIEW_LIMIT
	var near := _box(Vector3(3.0, 40.0, 0.0))
	var diagonal := _box(Vector3(boundary * 0.8, 0.0, boundary * 0.8))
	var straddling := _box(Vector3(0.0, 0.0, boundary + 2.0), Vector3(8.0, 1.0, 1.0))
	straddling.rotation.y = PI / 2.0
	var fringe := _box(Vector3(boundary + 0.75, 0.0, 0.0))
	var extent := _box(Vector3(boundary + 2.0, 0.0, 0.0))
	extent.get_child(0).extra_cull_margin = 2.0
	var custom := _box(extent.position)
	custom.get_child(0).custom_aabb = AABB(Vector3(-3.5, -0.5, -0.5), Vector3(4, 1, 1))

	var far := _box(Vector3(boundary + 6.0, 0.0, 0.0))
	var far_mesh := far.get_child(0) as MeshInstance3D
	var lamp := OmniLight3D.new()
	far.add_child(lamp)
	var body := _collider(far)
	var hidden := _box(far.position)
	hidden.get_child(0).hide()
	var mixed := _box(far.position)
	var mixed_mesh := mixed.get_child(0) as MeshInstance3D
	var source := mixed_mesh.mesh as BoxMesh
	var surfaces := ArrayMesh.new()
	surfaces.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.get_mesh_arrays())
	surfaces.surface_set_material(0, source.material)
	surfaces.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.get_mesh_arrays())
	var emissive := StandardMaterial3D.new()
	emissive.emission_enabled = true
	surfaces.surface_set_material(1, emissive)
	mixed_mesh.mesh = surfaces
	var overlay := _box(far.position)
	overlay.get_child(0).material_overlay = emissive
	var override := _box(far.position)
	override.get_child(0).material_override = StandardMaterial3D.new()
	var movable := _box(far.position)
	ground.add_child(movable)
	ground.apply_paint(movable)

	for model: Node3D in [near, far, hidden, mixed, overlay, override, diagonal, straddling, fringe, extent, custom]:
		ground.add_child(model)
		ground.apply_paint(model, true)
	ground.follow(Vector3(0.49, 0.0, 0.0), 0)
	_record(_layers(near) == WINDOW_LAYER and _layers(diagonal) == 0,
		"The horizon uses radial X/Z distance and ignores elevation")
	_record(_layers(straddling) == WINDOW_LAYER and _layers(fringe) == WINDOW_LAYER
		and _layers(extent) == WINDOW_LAYER and _layers(custom) == WINDOW_LAYER,
		"Bounds, rotation, renderer margin and a fractional player position keep visible edges submitted")
	_record(_layers(mixed) == WINDOW_LAYER and _layers(overlay) == WINDOW_LAYER
		and _layers(override) == WINDOW_LAYER and _layers(movable) == WINDOW_LAYER,
		"Mixed materials, overrides, overlays and movable views remain submitted beyond the horizon")
	_record(far_mesh.layers == 0 and far_mesh.is_visible_in_tree() and lamp.is_visible_in_tree()
		and body.collision_layer == PICK_LAYER,
		"Culling removes only the distant paint draw and keeps scene visibility, lighting and collision")
	ground.follow(far.position, 0)
	_record(far_mesh.layers == WINDOW_LAYER and far_mesh.is_visible_in_tree()
		and _layers(hidden) == WINDOW_LAYER and not hidden.get_child(0).visible,
		"Approaching restores the original render layers and preserves an authored hidden mesh")
	ground.follow(Vector3.ZERO, 0)
	ground.forget_prop(far)
	var restored_layers := far_mesh.layers
	ground.follow(far.position, 0)
	ground.follow(Vector3.ZERO, 0)
	_record(restored_layers == WINDOW_LAYER and far_mesh.layers == WINDOW_LAYER,
		"Retiring the prop restores its layers and ends its horizon updates")
	ground.free()


func _check_staged_prop() -> void:
	var ground := _ground()
	var region := Node3D.new()
	region.position = Vector3(5, 0, 0)
	region.hide()
	ground.add_child(region)
	var staged := _box(Vector3(Ground.VIEW_LIMIT - 2.0, 0, 0))
	region.add_child(staged)
	ground.apply_paint(staged, true)
	root.add_child(ground)
	ground.follow(Vector3.ZERO, 0)
	_record(_layers(staged) == 0 and not staged.is_visible_in_tree(),
		"An off-tree prop uses its staged parent's transform and begins hidden beyond the horizon")
	region.show()
	var later := _box(staged.position + Vector3.BACK)
	region.add_child(later)
	ground.apply_paint(later, true)
	ground.follow(Vector3.ZERO, 0)
	_record(_layers(staged) == 0 and _layers(later) == 0 and later.is_visible_in_tree(),
		"Publishing the region and attaching more scenery culls distant meshes while the player stands still")
	ground.follow(region.position + staged.position, 0)
	_record(_layers(staged) == WINDOW_LAYER and _layers(later) == WINDOW_LAYER,
		"Staged and later scenery both return when the player approaches")
	ground.free()


func _check_wall_groups() -> void:
	var ground := _ground()
	root.add_child(ground)
	var camera := Camera3D.new()
	ground.add_child(camera)
	camera.make_current()
	var house := Placement.new()
	house.tile = Vector2i(-2, -2)
	house.size = Vector2i(5, 5)
	var area := Ground.RoofArea.new(house)
	var roof := _box(Vector3(0, 3, 0))
	ground.add_child(roof)
	ground.add_roof(roof, area)
	var east := _wall(ground, area, Vector3(2.5, 0, 0), Vector2i.RIGHT)
	var west := _wall(ground, area, Vector3(-2.5, 0, 0), Vector2i.LEFT)
	house.tile = Vector2i(8, -2)
	var separate := _wall(ground, Ground.RoofArea.new(house), Vector3(12.5, 0, 0), Vector2i.RIGHT)
	camera.position = Vector3(15, 5, 0)
	ground.follow(Vector3.ZERO, 0)
	var overhead := roof.get_child(0) as MeshInstance3D
	_record(_wall_matches(east, true) and _wall_matches(west, false)
		and _wall_matches(separate, false) and ground.sheltered
		and overhead.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
		"Only the obstructing wall in the occupied group lowers while its roof still casts shadows")
	camera.position.x = -15.0
	ground.follow(Vector3.ZERO, 0)
	_record(_wall_matches(east, false) and _wall_matches(west, true),
		"Orbiting while stationary recomputes the obstructing wall and restores the former picking layer")

	var later := _wall(ground, area, Vector3(-2.5, 0, 1), Vector2i.LEFT)
	ground.follow(Vector3.ZERO, 0)
	_record(_wall_matches(later, true) and _wall_matches(west, true),
		"A wall attached to an already occupied group immediately participates on the next follow")
	ground.forget_prop(west)
	west.free()
	camera.position.x = 15.0
	ground.follow(Vector3.ZERO, 0)
	_record(_wall_matches(east, true) and _wall_matches(later, false),
		"Retiring one wall keeps the other walls and their active group working")
	ground.follow(Vector3(0, 3, 0), 1)
	_record(_wall_matches(east, false) and not ground.sheltered
		and overhead.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		"Changing floors at the same X/Z restores picking and the visible roof")
	ground.follow(Vector3.ZERO, 0)
	ground.follow(Vector3(10, 0, 0), 0)
	_record(_wall_matches(east, false) and _wall_matches(separate, true),
		"Leaving one group restores its walls while entering another group")
	ground.forget_prop(separate)
	separate.free()
	ground.follow(Vector3(10, 0, 0), 0)
	var replacement := _wall(ground, Ground.RoofArea.new(house), Vector3(12.5, 0, 0), Vector2i.RIGHT)
	ground.follow(Vector3(10, 0, 0), 0)
	_record(_wall_matches(replacement, true), "Replacing the last wall in an occupied area starts a fresh cutaway")
	ground.free()


func _ground() -> Ground:
	var ground := Ground.new()
	ground.grid.shader = preload("res://game/world/grid.gdshader")
	return ground


func _box(position: Vector3, size := Vector3.ONE) -> Node3D:
	var model := Node3D.new()
	model.position = position
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = StandardMaterial3D.new()
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.layers = WINDOW_LAYER
	model.add_child(visual)
	return model


func _collider(model: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PICK_LAYER
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	body.add_child(collision)
	model.add_child(body)
	return body


func _wall(ground: Ground, area: Ground.RoofArea, position: Vector3, side: Vector2i) -> Node3D:
	var model := _box(position)
	_collider(model)
	ground.add_child(model)
	ground.apply_paint(model)
	ground.add_cutaway_wall(model, area, side, null)
	return model


func _wall_matches(model: Node3D, cut: bool) -> bool:
	var visual := model.get_child(0) as MeshInstance3D
	var body := model.get_child(1) as StaticBody3D
	return (visual.get_instance_shader_parameter(&"wall_cutaway") == true) == cut \
		and body.collision_layer == (0 if cut else PICK_LAYER) \
		and visual.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _layers(model: Node3D) -> int:
	return (model.get_child(0) as MeshInstance3D).layers


func _record(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
