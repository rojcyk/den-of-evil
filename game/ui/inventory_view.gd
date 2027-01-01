extends Control
## Both panels stay non-modal. A press never removes a stack. Only a
## completed tap or drop sends a command to the player's item session.

const Session := preload("res://game/items/item_session.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Chest := preload("res://game/world/chest.gd")
const Slots := preload("res://game/ui/inventory_panel.gd")
const InventoryLayout := preload("res://game/ui/inventory_layout.gd")
const ItemDefinition := preload("res://game/items/item_definition.gd")
const DETAIL_STYLES := {
	ItemDefinition.Rarity.NONE: &"ItemDetail",
	ItemDefinition.Rarity.NORMAL: &"NormalItemDetail",
	ItemDefinition.Rarity.MAGIC: &"MagicItemDetail",
	ItemDefinition.Rarity.RARE: &"RareItemDetail",
	ItemDefinition.Rarity.UNIQUE: &"UniqueItemDetail",
}
const HOLD_TIME := 0.45

signal opened

@onready var backpack: Button = $Backpack
@onready var bag: Slots = $Inventory
@onready var container: Slots = $Container
@onready var layout := InventoryLayout.new(bag, container)
@onready var close: Button = $Inventory/Close
@onready var container_close: Button = $Container/Close
@onready var take_all: Button = $Container/TakeAll
@onready var _detail: Label = $Detail
@onready var drop_button: Button = $Detail/Drop
@onready var _preview: TextureRect = $Preview
@onready var _hold: Timer = $Hold
@onready var _message: Timer = $Message

var _arrival: Tween
var _session: Session
var _closing_container_only := false
var _source: Slots
var _index := -1
var _origin: Vector2
var _touch := false
var _inspecting := false
var _drop_index := -1


func _ready() -> void:
	container.external = true
	for panel: Slots in [bag, container]:
		for control: Control in [panel] + panel.get_children():
			control.gui_input.connect(_raise_on_press.bind(panel))
		panel.gui_input.connect(_slot_input.bind(panel))
		panel.mouse_exited.connect(_clear_highlight)
	for button: Button in [backpack, close, container_close, take_all]:
		button.pressed.connect(_activate.bind(button))
	_hold.timeout.connect(_inspect)
	drop_button.pressed.connect(_drop_stack)
	_message.timeout.connect(_hide_detail)
	layout.moved.connect(_hide_detail)
	resized.connect(_fit)
	hidden.connect(cancel_gesture)
	hidden.connect(clear_pickup)
	get_window().focus_exited.connect(cancel_gesture)


func bind(session: Session) -> void:
	if _session:
		_session.container_changed.disconnect(_change_container)
		bag.storage.changed.disconnect(_refresh)
	_session = session
	bag.bind(session.bag, "Inventory")
	bag.storage.changed.connect(_refresh)
	session.container_changed.connect(_change_container)
	_change_container()


func _change_container() -> void:
	if container.storage:
		container.storage.changed.disconnect(_refresh)
		# Drop GUI presses on the old window before reusing its buttons.
		container.hide()
	var target := _session.container
	container.bind(_session.active_storage, target.title if target else "",
		target.letter if target is Chest else "")
	container_close.tooltip_text = "Close %s" % target.title if target else ""
	container.visible = target != null
	if target:
		_raise_panel(container)
		container.storage.changed.connect(_refresh)
	elif _closing_container_only:
		_refresh()
		_fit()
		return
	_set_open(container.visible)


func _set_open(show_items: bool) -> void:
	_refresh()
	backpack.set_pressed_no_signal(show_items)
	bag.visible = show_items
	if show_items:
		container.visible = _session.container != null
		opened.emit()
		_fit()
	elif _session.container:
		_session.close()


## Switching to Character must not issue a container Close command.
func hide_for_character() -> void:
	cancel_gesture()
	backpack.set_pressed_no_signal(false)
	bag.hide()
	container.hide()


func resume_container() -> void:
	if not bag.visible and _session and _session.container:
		_set_open(true)


func dismiss() -> void:
	if _source or layout.dragging:
		cancel_gesture()
	else:
		_set_open(false)


func _activate(button: Button) -> void:
	if not button.is_visible_in_tree() or button.disabled or _source or layout.dragging:
		return
	if button == take_all:
		var moved := _session.take_all()
		if container.storage and container.storage.used():
			var text := "Took %d · Inventory full" % moved if moved else "Inventory full"
			_show_detail(text, take_all.get_global_rect())
	elif button == container_close:
		# Only this button keeps the bag open during the session's container_changed signal.
		_closing_container_only = true
		_session.close()
		_closing_container_only = false
	else:
		_set_open(button == backpack and not bag.visible)


func show_pickup(slots := PackedInt32Array()) -> void:
	clear_pickup()
	_arrival = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if bag.visible and not slots.is_empty():
		bag.arrivals = slots
		bag.arrival_strength = 1.0
		_arrival.tween_property(bag, "arrival_strength", 0.0, 0.48)
	else:
		var accent := backpack.get_theme_color(&"font_color", &"AccentLabel")
		backpack.self_modulate = Color(accent.r * 1.8, accent.g * 1.8, accent.b * 1.8)
		_arrival.tween_property(backpack, "self_modulate", Color.WHITE, 0.42)


func clear_pickup() -> void:
	if _arrival:
		_arrival.kill()
		_arrival = null
		backpack.self_modulate = Color.WHITE
		bag.arrivals.clear()
		bag.arrival_strength = 0.0


func _refresh() -> void:
	clear_pickup()
	cancel_gesture()
	take_all.disabled = not container.storage or container.storage.used() == 0


func _fit() -> void:
	if not is_node_ready() or not bag.visible:
		return
	cancel_gesture()
	layout.fit(size)


func _input(event: InputEvent) -> void:
	# Leave the popup in place until the native touch can consume the press.
	if event.device == InputEvent.DEVICE_ID_EMULATION or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch and event.pressed and event.index != 0 and (_source or _drop_index >= 0):
		cancel_gesture()
		get_viewport().set_input_as_handled()
	elif _drop_index >= 0 and (event is InputEventMouseButton or event is InputEventScreenTouch) \
			and event.pressed and not drop_button.get_global_rect().has_point(event.position):
		if _detail.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
		_hide_detail()


func _raise_on_press(event: InputEvent, panel: Slots) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]) or (
			event is InputEventScreenTouch and event.pressed and event.index == 0):
		_raise_panel(panel)


func _raise_panel(panel: Slots) -> void:
	_clear_highlight()
	# Keep GUI picking and drawing in the same order, below Preview and Detail.
	move_child(panel, maxi(bag.get_index(), container.get_index()))


func _panel_at(point: Vector2) -> Slots:
	# A drag keeps GUI focus on its source. Hit the front window before
	# testing slots so its header, buttons and gaps also block the back grid.
	var panels := [bag, container] if bag.get_index() > container.get_index() else [container, bag]
	for panel: Slots in panels:
		if panel.visible and panel.get_global_rect().has_point(point):
			return panel
	return null


func _slot_input(event: InputEvent, panel: Slots) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenDrag and event.index != 0:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var point: Vector2 = panel.global_position + event.position
		if _source:
			if _touch == (event is InputEventScreenDrag):
				_drag(point)
		elif event is InputEventMouseMotion and _drop_index < 0:
			_hover(panel, point)
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		var touch := event is InputEventScreenTouch
		var point: Vector2 = panel.global_position + event.position
		if not touch and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			cancel_gesture()
			var index := panel.slot_at(point)
			if panel.storage.quantity_at(index):
				_show_item(panel, index, true)
			return
		if (touch and event.index != 0) or (not touch and event.button_index != MOUSE_BUTTON_LEFT):
			return
		if event.pressed:
			_begin(panel, point, touch)
		elif _source and _touch == touch:
			if event.canceled:
				_hide_detail()
			elif not _inspecting:
				_drop(point)
			_end_press()


func _begin(panel: Slots, point: Vector2, touch: bool) -> void:
	cancel_gesture()
	var index := panel.slot_at(point)
	if panel.storage.quantity_at(index) == 0:
		return
	_origin = point
	_touch = touch
	_source = panel
	_index = index
	panel.highlighted = index
	if touch:
		_hold.start(HOLD_TIME)


func _is_drag(point: Vector2) -> bool:
	return _preview.visible or _origin.distance_to(point) >= get_viewport().gui_drag_threshold


func _drag(point: Vector2) -> void:
	if not _is_drag(point):
		return
	_hold.stop()
	_inspecting = false
	_hide_detail()
	if not _preview.visible:
		_preview.texture = _source.storage.definition_at(_index).icon
		_preview.show()
	_preview.position = point - _preview.size / 2.0 - Vector2(0, 40 if _touch else 20)
	var target := _panel_at(point)
	for panel: Slots in [bag, container]:
		panel.highlighted = panel.slot_at(point) if panel == target else -1


func _drop(point: Vector2) -> void:
	var destination := bag if _source == container else container
	var slot := Inventory.AUTO
	if _is_drag(point):
		destination = _panel_at(point)
		if not destination:
			return
		slot = destination.slot_at(point)
		if slot == -1 or (destination == _source and slot == _index):
			return
	elif _source.slot_at(point) != _index:
		return
	elif not container.visible:
		_inspect()
		return
	var rect := _source.slot_rect(_index)
	var count := _source.storage.quantity_at(_index)
	var moved := _session.transfer(_source.storage, _index, destination.storage, slot)
	if moved < count and bag.visible:
		var text := "Moved %d · %d left" % [moved, count - moved] if moved else "No room for this stack"
		_show_detail(text, rect)


func _hover(panel: Slots, point: Vector2) -> void:
	var index := panel.slot_at(point)
	panel.highlighted = index
	if panel.storage.quantity_at(index):
		_show_item(panel, index)
	else:
		_detail.hide()


func _inspect() -> void:
	if _source:
		_inspecting = true
		_show_item(_source, _index, true)


func _show_item(panel: Slots, index: int, inspect := false) -> void:
	var item := panel.storage.definition_at(index)
	var details := panel.storage.instance_at(index)
	var slot := panel.slot_rect(index)
	_show_detail(item.inventory_text(panel.storage.quantity_at(index), details),
		slot, item.rarity(details), inspect, index if inspect and panel == bag else -1)
	if panel == container:
		_avoid_take_all(slot)


func _avoid_take_all(slot: Rect2) -> void:
	var action := take_all.get_global_rect()
	if not action.intersects(_detail.get_global_rect()):
		return
	var limit := size - _detail.size - Vector2.ONE * 4
	limit.x = maxf(4, limit.x)
	var left := minf(layout.left_edge + 4, limit.x)
	if action.end.y <= limit.y:
		_detail.position.y = minf(action.end.y + 6, limit.y)
	elif action.end.x + 6 <= limit.x:
		_detail.position.x = action.end.x + 6
	elif action.position.x - 6 - _detail.size.x >= left:
		_detail.position.x = action.position.x - 6 - _detail.size.x
	elif action.position.y - _detail.size.y >= 4:
		# A moved window can leave room only above the button. Favor the
		# far side of the screen to keep neighboring slots within reach.
		_detail.position.y = maxf(4, action.position.y - 6 - _detail.size.y)
		_detail.position.x = limit.x if slot.get_center().x < (layout.left_edge + size.x) / 2 else left


func _show_detail(text: String, rect: Rect2, rarity := ItemDefinition.Rarity.NONE,
		inspect := false, drop_index := -1) -> void:
	_detail.theme_type_variation = DETAIL_STYLES[rarity]
	_drop_index = drop_index
	drop_button.visible = drop_index >= 0
	# An explicit inspection blocks taps through the text. Hover and feedback stay passive.
	_detail.mouse_filter = MOUSE_FILTER_STOP if inspect else MOUSE_FILTER_IGNORE
	_detail.text = text
	_detail.reset_size()
	var extent := _detail.size
	if drop_button.visible:
		extent.y += drop_button.offset_bottom
	var y := rect.position.y - extent.y - 6
	if y < 4:
		y = rect.end.y + 6
	var limit := size - extent - Vector2.ONE * 4
	limit.x = maxf(4, limit.x)
	var left := minf(layout.left_edge + 4, limit.x)
	_detail.position = Vector2(rect.get_center().x - _detail.size.x / 2.0, y).clamp(
		Vector2(left, 4), limit).floor()
	_detail.show()
	if drop_button.visible:
		bag.highlighted = drop_index
		_message.stop()
	else:
		_message.start()


func _drop_stack() -> void:
	if _drop_index < 0 or not drop_button.is_visible_in_tree() or _source or layout.dragging:
		return
	var index := _drop_index
	_hide_detail()
	if not _session.drop(index):
		_show_detail("No space to drop here", bag.slot_rect(index))


func detail_overlaps(rect: Rect2) -> bool:
	return _detail.is_visible_in_tree() and (_detail.get_global_rect().intersects(rect) \
		or (drop_button.visible and drop_button.get_global_rect().intersects(rect)))


func _hide_detail() -> void:
	if _drop_index >= 0:
		bag.highlighted = -1
	_drop_index = -1
	drop_button.hide()
	_detail.hide()


func _clear_highlight() -> void:
	if not _source and _drop_index < 0:
		bag.highlighted = -1
		container.highlighted = -1
		if _detail.mouse_filter == MOUSE_FILTER_IGNORE:
			_detail.hide()


func cancel_gesture() -> void:
	layout.cancel()
	_end_press()
	_hide_detail()


func _end_press() -> void:
	_source = null
	_inspecting = false
	_hold.stop()
	_preview.hide()
	bag.highlighted = _drop_index
	container.highlighted = -1
