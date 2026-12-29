extends SceneTree
## Drive the real game viewport with mouse and synthesized touch events.

const YardCatalog := preload("res://tests/yard_catalog_fixture.gd")
const Main := preload("res://game/main.tscn")
const Game := preload("res://game/main.gd")
const Door := preload("res://game/world/door.gd")
const YardFixture := preload("res://tests/yard_fixture.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const Inputs := preload("res://tests/viewport_input.gd")
const ROPE_ID := &"house_rope"
const ROPE := Vector2i(-5, 2)
const NEXT := Vector2i(-4, 2)
const ROPE_CELL := Vector3i(-5, 2, 0)

var _game: Game
var _settings: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	YardCatalog.install()
	_run.call_deferred()


func _run() -> void:
	_settings = "user://ground-item-view-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _mount(Vector2i(1280, 720))
	await _locked_door()
	await _desktop()
	await _mount(Vector2i(1280, 720))
	await _shallow_view()
	await _mount(Vector2i(320, 568))
	await _touch_sequence(false)
	await _mount(Vector2i(568, 320))
	await _touch_sequence(true)
	_game.queue_free()
	await process_frame
	if FileAccess.file_exists(_settings):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings))
	print("Ground item viewport tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _locked_door() -> void:
	var door := _game.yard.targets_by_id.get(&"house_door") as Door
	door.locked = true
	var rope := _rope()
	var outside := Vector2i(-5, 1)
	if not _record(rope and _game.actor.move_to(outside) and await _at(outside),
			"Approach the rope wall from outside the locked house"):
		return
	_game.actor.interact(rope, &"Take")
	await _rest()
	_record(door.locked and _game.walk.tile != ROPE and _game.items.bag.used() == 0
		and _game.yard.targets_by_id.get(ROPE_ID) == rope,
		"Take cannot cross a wall or enter the locked house from the adjacent outside tile")
	door.locked = false
	_record(_game.actor.move_to(Vector2i.ZERO) and await _at(Vector2i.ZERO), "Return to spawn and retry with the door unlocked")


func _desktop() -> void:
	var rope := _rope()
	if not _record(rope and _picks(_project(rope), rope), "The spawn view can select the authored coil"):
		return
	var point := _project(rope)
	Inputs.click(root, point, MOUSE_BUTTON_RIGHT)
	await _settle()
	_record(_has_rope_actions() and _game.items.bag.used() == 0 and not _game.walk.is_moving(),
		"Right-click offers Take, Examine and Walk here without issuing a command")
	_escape()
	Inputs.click(root, point)
	if not _record(_game.walk.is_moving() and _game.items.bag.used() == 0 and await _at(ROPE)
			and _game.items.bag.item_at(0) == &"rope" and not _game.yard.ground_items.has(ROPE_CELL)
			and _game.hud.action_hint.text == "Took rope",
			"Primary click approaches through the unlocked door, then takes the rope and reports it"):
		return
	var ui := _game.hud.items
	_click(ui.backpack)
	await _settle()
	var slot := ui.bag.slot_rect(0).get_center()
	Inputs.hover(root, slot)
	await _settle()
	_record(not ui.drop_button.is_visible_in_tree() and _game.items.bag.quantity_at(0) == 1,
		"Hovering a stack cannot arm Drop")
	var outside := Vector2(640, 450)
	Inputs.mouse_button(root, slot, MOUSE_BUTTON_LEFT, true)
	var event := InputEventMouseMotion.new()
	event.position = outside
	event.global_position = outside
	event.relative = outside - slot
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)
	Inputs.mouse_button(root, outside, MOUSE_BUTTON_LEFT, false)
	_record(_game.items.bag.quantity_at(0) == 1 and not _game.yard.ground_items.has(ROPE_CELL)
		and not _game.walk.is_moving(), "Dragging outside inventory cancels instead of dropping or walking")
	Inputs.click(root, slot)
	await _settle()
	if not _record(ui.drop_button.is_visible_in_tree(), "Clicking the personal stack makes Drop explicit"):
		return
	_click(ui.drop_button)
	await _settle()
	_record(_game.items.bag.used() == 0 and _game.yard.ground_items.has(ROPE_CELL)
		and _game.hud.action_hint.visible and _game.hud.action_hint.text == "Dropped rope",
		"Drop places the stack and immediately replaces the pickup feedback")
	_click(ui.close)
	if not _record(_game.actor.move_to(NEXT) and await _at(NEXT), "Walk one tile aside to expose the dropped coil"):
		return
	_game.camera._orbit(Vector2(1024, 400))
	await _settle()
	var drop := _game.world.pick(ROPE).primary as GroundItem
	if not drop:
		_record(false, "The dropped coil remains available in the overhead view")
		return
	point = _project(drop)
	var hint := _game.hud.action_hint
	var coil := Rect2(point - Vector2(9, 9), Vector2(18, 18))
	_record(_picks(point, drop) and hint.visible and hint.text == "Dropped rope"
		and not hint.get_global_rect().intersects(coil),
		"Overhead feedback leaves the dropped coil visible and selectable")


func _shallow_view() -> void:
	var bag := _game.world.spawn_loot(_game.actor.location, [[&"coins", 7], [&"rope", 1]])
	var position := Vector2i(2, 1)
	if not _record(bag and _game.actor.move_to(position) and await _at(position),
			"Place a loot bag in the shallow-view fixture"):
		return
	var camera := _game.camera
	camera._orbit(Vector2(camera._yaw - 512.0, camera.MIN_PITCH - camera._pitch))
	await _settle()
	var view := _game.yard.ground_items[bag.cell]
	var selected := Vector2.INF
	for height: float in [0.20, 0.17, 0.185, 0.215, 0.23]:
		var point := camera.unproject_position(view.global_position + Vector3.UP * height)
		var ray := camera.project_ray_normal(point)
		var ray_origin := camera.project_ray_origin(point)
		var floor := ray_origin + ray * (view.global_position.y - ray_origin.y) / ray.y
		var tile := Vector2i((Vector2(floor.x, floor.z) + Vector2(0.5, 0.5)).floor())
		if tile != bag.tile and _picks(point, bag):
			selected = point
			break
	if not _record(selected.is_finite(), "At 22.5 degrees the visible bag silhouette selects its own tile over the adjacent floor"):
		return
	Inputs.click(root, selected, MOUSE_BUTTON_RIGHT)
	await _settle()
	_record(_choice("Open") and _choice("Examine") and _choice("Walk here"),
		"Shallow silhouette selection opens the bag's context choices")
	_click(_choice("Open"))
	if not _record(await _at(bag.tile) and _game.items.container == bag, "Clicking Open grants access to the selected loot bag"):
		return
	var ui := _game.hud.items
	Inputs.click(root, ui.container.slot_rect(0).get_center(), MOUSE_BUTTON_RIGHT)
	await _settle()
	_record(not ui.drop_button.is_visible_in_tree() and bag.contents.quantity_at(0) == 7,
		"An inspected loot bag stack cannot use the personal Drop action")


func _touch_sequence(hold_slot: bool) -> void:
	var viewport := str(root.size)
	var door := _game.yard.targets_by_id.get(&"house_door") as Door
	door.locked = false
	var rope := _rope()
	if not _record(rope and _game.actor.move_to(NEXT) and await _at(NEXT),
			"Set up the fresh house rope at touch viewport %s" % viewport):
		return
	var point := _project(rope)
	Inputs.touch(root, point, true)
	await _ticks(31)
	Inputs.touch(root, point, false)
	await _settle()
	if not _record(_has_rope_actions() and _game.items.bag.used() == 0
			and root.get_visible_rect().encloses(_game.hud.action_menu.get_global_rect()),
			"Holding the world touch offers an on-screen menu at %s" % viewport):
		return
	_tap(_choice("Take").get_global_rect().get_center())
	if not _record(await _at(ROPE) and _game.items.bag.item_at(0) == &"rope",
			"Touch selects Take without leaving an extra movement command at %s" % viewport):
		return
	var ui := _game.hud.items
	_tap(ui.backpack.get_global_rect().get_center())
	await _settle()
	var slot := ui.bag.slot_rect(0).get_center()
	Inputs.touch(root, slot, true)
	if hold_slot:
		await _ticks(31)
	Inputs.touch(root, slot, false)
	await _settle()
	var hint := _game.hud.action_hint
	if not _record(ui.drop_button.is_visible_in_tree()
			and root.get_visible_rect().encloses(ui.drop_button.get_global_rect())
			and (not hint.visible or not ui.detail_overlaps(hint.get_global_rect())),
			"A touch inspection keeps its text and Drop clear of world feedback at %s" % viewport):
		return
	var detail_button := ui.drop_button.get_global_rect().get_center()
	Inputs.touch(root, detail_button, true, 1)
	Inputs.touch(root, detail_button, false, 1)
	await _settle()
	_record(not ui.drop_button.is_visible_in_tree() and _game.items.bag.quantity_at(0) == 1
		and not _game.yard.ground_items.has(ROPE_CELL), "A secondary touch cancels an armed Drop at %s" % viewport)
	_tap(slot)
	await _settle()
	if not ui.drop_button.is_visible_in_tree():
		_record(false, "The player can re-arm Drop at %s" % viewport)
		return
	_tap(ui.drop_button.get_global_rect().get_center())
	await _settle()
	_record(_game.items.bag.used() == 0 and _game.yard.ground_items.has(ROPE_CELL)
		and _game.walk.tile == ROPE and not _game.walk.is_moving()
		and _game.hud.action_hint.text == "Dropped rope", "Confirm Drop by touch once at %s" % viewport)


func _mount(size: Vector2i) -> void:
	if _game:
		_game.queue_free()
		await _settle()
	root.size = size
	_game = Main.instantiate() as Game
	YardFixture.add_unkeyed_yard(_game)
	_game.get_node("HUD").settings_path = _settings
	root.add_child(_game)
	root.min_size = Vector2i.ZERO
	root.size = size
	await _ticks(2)
	await _settle()


func _rope() -> GroundItem:
	return _game.yard.targets_by_id.get(ROPE_ID) as GroundItem


func _project(target: GroundItem) -> Vector2:
	var view := _game.yard.ground_items[target.cell]
	return _game.camera.unproject_position(view.global_position + Vector3.UP * 0.02)


func _picks(point: Vector2, target: GroundItem) -> bool:
	var pick := _game._pick(point)
	return pick and pick.primary == target and pick.location.tile == target.tile


func _has_rope_actions() -> bool:
	return _choice("Take") and _choice("Examine") and _choice("Walk here")


func _choice(name: String) -> Button:
	for button: Button in _game.hud.action_menu.get_node("Rows/Scroll/Choices").get_children():
		if button.text == name and button.is_visible_in_tree():
			return button
	return null


func _escape() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)


func _click(control: Control) -> void:
	Inputs.click(root, control.get_global_rect().get_center())


func _tap(point: Vector2) -> void:
	Inputs.touch(root, point, true)
	Inputs.touch(root, point, false)


func _at(tile: Vector2i) -> bool:
	return await _rest() and _game.walk.tile == tile


func _rest() -> bool:
	await _ticks(2)
	for i in 360:
		if not _game.walk.is_moving():
			await _settle()
			return true
		await physics_frame
	return false


func _settle() -> void:
	await process_frame
	await process_frame


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame


func _record(condition: bool, message: String) -> bool:
	print(("PASS " if condition else "FAIL ") + message)
	if condition:
		_passed += 1
	else:
		_failed += 1
	return condition
