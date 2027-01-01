extends Control
## Item windows stay non-modal. A press never removes a stack. Only a
## completed tap or drop sends a command to the player's item session.

const Session := preload("res://game/items/item_session.gd")
const Manager := preload("res://game/world/world_manager.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const EquipmentGrid := preload("res://game/ui/equipment_grid.gd")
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
@onready var bag: Slots = $Bag
@onready var inventory: Panel = $Inventory
@onready var container: Slots = $Container
@onready var layout := InventoryLayout.new(bag, container, inventory)
@onready var close: Button = $Bag/Close
@onready var inventory_close: Button = $Inventory/Close
@onready var container_close: Button = $Container/Close
@onready var take_all: Button = $Container/TakeAll
@onready var gear_button: Button = $Bag/OpenInventory
@onready var bag_button: Button = $Inventory/OpenBag
@onready var gear_grid: EquipmentGrid = $Inventory/Equipment
@onready var details: VBoxContainer = $Details
@onready var _scroll: ScrollContainer = $Details/Scroll
@onready var _description: VBoxContainer = $Details/Scroll/Description
@onready var detail: Label = $Details/Scroll/Description/Detail
@onready var values: Label = $Details/Scroll/Description/Values
@onready var _actions: HBoxContainer = $Details/Actions
@onready var drop_button: Button = $Details/Actions/Drop
@onready var equip_button: Button = $Details/Actions/Equip
@onready var ring_one: Button = $Details/Actions/Ring1
@onready var ring_two: Button = $Details/Actions/Ring2
@onready var _preview: TextureRect = $Preview
@onready var _hold: Timer = $Hold
@onready var _message: Timer = $Message

var _arrival: Tween
var _session: Session
var _closing_container_only := false
var _source: Slots
var _index := -1
var _drag_id: StringName
var _origin: Vector2
var _touch := false
var _inspecting := false
var _drop_index := -1
var _manager: Manager
var _stats: Stats
var _worn_slot: StringName
var _selected_id: StringName
var _detail_origin: Rect2
var _detail_bounds: Rect2
var _notice := false


func _ready() -> void:
	# These captions are translated in code. Scene actions keep their own text.
	detail.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	values.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	equip_button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	gear_button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	drop_button.auto_translate_mode = AUTO_TRANSLATE_MODE_ALWAYS
	container_close.tooltip_auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	container.external = true
	for panel: Control in [bag, inventory, container]:
		for control: Control in [panel] + panel.find_children("*", "Control", true, false):
			control.gui_input.connect(_raise_on_press.bind(panel))
	for panel: Slots in [bag, container]:
		panel.gui_input.connect(_slot_input.bind(panel))
		panel.mouse_exited.connect(_clear_highlight)
	for button: Button in [backpack, close, inventory_close, container_close, take_all, gear_button, bag_button]:
		button.pressed.connect(_activate.bind(button))
	_hold.timeout.connect(_inspect)
	drop_button.pressed.connect(_drop_stack)
	gear_grid.selected.connect(_inspect_worn)
	equip_button.pressed.connect(_equipment_action)
	ring_one.pressed.connect(_equipment_action.bind(&"ring_1"))
	ring_two.pressed.connect(_equipment_action.bind(&"ring_2"))
	_message.timeout.connect(_hide_detail)
	details.minimum_size_changed.connect(_position_detail)
	_description.minimum_size_changed.connect(_position_detail)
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
	bag.bind(session.bag, "Bag")
	bag.storage.changed.connect(_refresh)
	session.container_changed.connect(_change_container)
	_change_container()


func bind_equipment(manager: Manager) -> void:
	if _stats:
		_stats.changed.disconnect(_refresh_gear)
	_manager = manager
	_stats = manager.session.stats
	_stats.changed.connect(_refresh_gear)
	_refresh_gear()


func _refresh_gear() -> void:
	if not _stats:
		return
	gear_grid.refresh(_stats)
	gear_button.text = tr("Inventory") if gear_grid.inactive.is_empty() else tr("Inventory !")
	if not _worn_slot.is_empty():
		_inspect_worn(_worn_slot)


func _inspect_worn(slot: StringName) -> void:
	var copy := _stats.equipped(slot)
	var button := gear_grid.buttons[slot]
	var rect := button.get_global_rect()
	if copy.is_empty():
		button.set_pressed_no_signal(false)
		_show_detail(tr(EquipmentGrid.TITLES[slot]), rect)
		return
	var item: ItemDefinition = Inventory.Catalog.items[copy[0]]
	button.set_pressed_no_signal(true)
	_show_detail(item.inventory_text(1, copy[2]), rect, item.rarity(copy[2]), true, -1,
		item, copy[2], slot)


func _equipment_action(choice: StringName = &"") -> void:
	if _selected_id.is_empty() or not _actions.is_visible_in_tree() or _source or layout.dragging:
		return
	var index := _drop_index
	var id := _selected_id
	var worn := _worn_slot
	var target := worn
	var rect: Rect2
	if worn.is_empty():
		var item := bag.storage.definition_at(index)
		if not item:
			_hide_detail()
			return
		var slots := item.equipment_slots()
		if slots.size() > 1 and choice.is_empty():
			equip_button.hide()
			drop_button.hide()
			ring_one.show()
			ring_two.show()
			return
		target = slots[0] if choice.is_empty() else choice
		rect = bag.slot_rect(index)
	else:
		rect = gear_grid.buttons[worn].get_global_rect()
	_commit_equipment(index, target, id, rect)


func _commit_equipment(index: int, slot: StringName, id: StringName, rect: Rect2) -> void:
	var before := gear_grid.inactive
	_hide_detail()
	var problem := _manager.equip(index, slot, id) if index >= 0 else _manager.unequip(slot, id)
	if not problem.is_empty():
		_show_detail(problem, rect)
		return
	var warnings := PackedStringArray()
	for key in gear_grid.inactive:
		if not before.has(key):
			var retained := gear_grid.inactive[key]
			var item: ItemDefinition = Inventory.Catalog.items[_stats.equipped(retained)[0]]
			warnings.append(tr("Inactive · {item}\n{reason}").format({
				"item": tr(item.name), "reason": Stats.requirement_message(self, _stats.missing_requirements(retained)),
			}))
	if not warnings.is_empty():
		_show_detail("\n".join(warnings), rect)
	elif index >= 0:
		_show_detail(tr("Equipped · {slot}").format({"slot": tr(EquipmentGrid.TITLES[slot])}), rect)
	else:
		_show_detail(tr("Returned to Bag"), rect)


func _change_container() -> void:
	if container.storage:
		container.storage.changed.disconnect(_refresh)
		# Drop GUI presses on the old window before reusing its buttons.
		container.hide()
	var target := _session.container
	container.bind(_session.active_storage, target.title if target else "",
		target.letter if target is Chest else "")
	container_close.tooltip_text = tr("Close {container}").format({"container": target.display_title()}) if target else ""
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
	inventory.visible = show_items and not _session.container and _stats != null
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
	inventory.hide()
	container.hide()


func resume_container() -> void:
	if not bag.visible and _session and _session.container:
		_set_open(true)


func dismiss() -> void:
	if _source or layout.dragging or _actions.visible:
		cancel_gesture()
	else:
		_set_open(false)


func _activate(button: Button) -> void:
	if not button.is_visible_in_tree() or button.disabled or _source or layout.dragging:
		return
	if button == take_all:
		var moved := _session.take_all()
		if container.storage and container.storage.used():
			var text := tr("Took {count} · Bag full").format({"count": moved}) if moved else tr("Bag full")
			_show_detail(text, take_all.get_global_rect())
	elif button == container_close:
		# Only this button keeps the bag open during the session's container_changed signal.
		_closing_container_only = true
		_session.close()
		_closing_container_only = false
	elif button == backpack:
		_set_open(not bag.visible)
	elif button == close and container.visible:
		_set_open(false)
	else:
		cancel_gesture()
		if button == inventory_close or button == gear_button:
			inventory.visible = button == gear_button
		else:
			bag.visible = button == bag_button
		backpack.set_pressed_no_signal(bag.visible)
		_fit()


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
	if not is_node_ready() or not (bag.visible or inventory.visible):
		return
	cancel_gesture()
	gear_button.visible = _stats != null and not inventory.visible and not container.visible
	bag_button.visible = not bag.visible
	layout.bag_header.offset_right = -152 if gear_button.visible else -48
	layout.inventory_header.offset_right = -108 if bag_button.visible else -48
	layout.inventory_header.get_node("Title").theme_type_variation = &"CompactWindowTitle" if bag_button.visible else &"WindowTitle"
	layout.fit(size)


func _input(event: InputEvent) -> void:
	# Leave the popup in place until the native touch can consume the press.
	if event.device == InputEvent.DEVICE_ID_EMULATION or not is_visible_in_tree():
		return
	if _notice and ((event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]) \
			or (event is InputEventScreenTouch and event.pressed and event.index == 0)):
		_hide_detail()
	if event is InputEventScreenTouch and event.pressed and event.index != 0 and (_source or _actions.visible):
		cancel_gesture()
		get_viewport().set_input_as_handled()
	elif _actions.visible and (event is InputEventMouseButton or event is InputEventScreenTouch) \
			and event.pressed and not _actions.get_global_rect().has_point(event.position):
		if details.get_global_rect().has_point(event.position):
			if _scroll.get_v_scroll_bar().visible:
				return
			get_viewport().set_input_as_handled()
		_hide_detail()


func _raise_on_press(event: InputEvent, panel: Control) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]) or (
			event is InputEventScreenTouch and event.pressed and event.index == 0):
		_raise_panel(panel)


func _raise_panel(panel: Control) -> void:
	_clear_highlight()
	# Keep GUI picking and drawing in the same order, below Preview and Detail.
	move_child(panel, _preview.get_index() - 1)


func _panel_at(point: Vector2) -> Control:
	# A drag keeps GUI focus on its source. Use the same draw order for
	# dropping so a front window's header or gap shields all slots below.
	var front: Control
	for panel: Control in [bag, inventory, container]:
		if panel.visible and panel.get_global_rect().has_point(point):
			if not front or panel.get_index() > front.get_index():
				front = panel
	return front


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
		elif event is InputEventMouseMotion and not _actions.visible:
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
	_drag_id = panel.storage.instance_at(index).get("instance_id", &"")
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
	var slot := gear_grid.slot_at(point) if target == inventory else &""
	if slot.is_empty():
		gear_grid.mark_target()
	else:
		var item := _source.storage.definition_at(_index)
		gear_grid.mark_target(slot, slot in item.equipment_slots() and _source.storage.instance_at(_index).identified)
	for panel: Slots in [bag, container]:
		panel.highlighted = panel.slot_at(point) if panel == target else -1


func _drop(point: Vector2) -> void:
	var destination := bag if _source == container else container
	var slot := Inventory.AUTO
	if _is_drag(point):
		var panel := _panel_at(point)
		if panel == inventory:
			var target := gear_grid.slot_at(point)
			if not target.is_empty() and _source == bag:
				var button_rect := gear_grid.buttons[target].get_global_rect()
				if _drag_id.is_empty():
					_show_detail(tr("That item does not fit this slot."), button_rect)
				else:
					_commit_equipment(_index, target, _drag_id, button_rect)
			return
		destination = panel as Slots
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
		var text := tr("Moved {moved} · {left} left").format({
			"moved": moved, "left": count - moved}) if moved else tr("No room for this stack")
		_show_detail(text, rect)


func _hover(panel: Slots, point: Vector2) -> void:
	var index := panel.slot_at(point)
	panel.highlighted = index
	if _notice:
		return
	if panel.storage.quantity_at(index):
		_show_item(panel, index)
	else:
		_hide_detail()


func _inspect() -> void:
	if _source:
		_inspecting = true
		_show_item(_source, _index, true)


func _show_item(panel: Slots, index: int, inspect := false) -> void:
	var item := panel.storage.definition_at(index)
	var copy := panel.storage.instance_at(index)
	var slot := panel.slot_rect(index)
	_show_detail(item.inventory_text(panel.storage.quantity_at(index), copy),
		slot, item.rarity(copy), inspect, index if inspect and panel == bag else -1, item, copy)


func _show_detail(text: String, rect: Rect2, rarity := ItemDefinition.Rarity.NONE,
		inspect := false, drop_index := -1, item: ItemDefinition = null,
		copy: Dictionary = {}, worn: StringName = &"") -> void:
	# Command results survive passive pointer movement, but consume no input.
	_notice = item == null
	_detail_origin = rect
	_drop_index = drop_index
	_worn_slot = worn
	_selected_id = copy.get("instance_id", &"")
	detail.theme_type_variation = DETAIL_STYLES[rarity]
	detail.text = text
	detail.show()
	drop_button.visible = drop_index >= 0
	var gear := _manager and item and not item.equipment_slots().is_empty()
	equip_button.visible = gear and (drop_button.visible or not worn.is_empty())
	equip_button.text = tr("Equip") if worn.is_empty() else tr("Unequip")
	ring_one.hide()
	ring_two.hide()
	_actions.visible = equip_button.visible or drop_button.visible
	drop_button.theme_type_variation = &"ToolbarButton" if equip_button.visible else &"PrimaryButton"
	values.hide()
	if gear:
		var missing := _stats.missing_requirements(worn)
		values.theme_type_variation = &"GearValues" if missing.is_empty() else &"InactiveGear"
		values.text = gear_grid.values(item, copy, missing, _stats if drop_button.visible else null)
		if not worn.is_empty() and values.text.is_empty():
			values.text = tr(EquipmentGrid.TITLES[worn])
		values.visible = not values.text.is_empty()
	# Only deliberate inspection blocks taps through the card.
	details.mouse_filter = MOUSE_FILTER_STOP if inspect else MOUSE_FILTER_IGNORE
	_scroll.mouse_filter = details.mouse_filter
	_scroll.scroll_vertical = 0
	_detail_bounds = Rect2(Vector2(layout.left_edge, 0), size - Vector2(layout.left_edge, 0)).grow(-4)
	var minimum_width := 128.0
	if gear and worn.is_empty():
		if _actions.visible:
			# The ring choice replaces Equip and Drop without resizing the card.
			var ring_width := ring_one.get_combined_minimum_size().x + ring_two.get_combined_minimum_size().x
			minimum_width = maxf(180, maxf(_actions.get_combined_minimum_size().x,
				ring_width + _actions.get_theme_constant(&"separation")))
		# Keep the source grid and its drag handle accessible between
		# inspections. On narrow portrait screens use the stacked placement.
		var source := _panel_at(rect.get_center())
		if source:
			var window := source.get_global_rect().grow(4)
			var left := window.position.x - _detail_bounds.position.x
			var right := _detail_bounds.end.x - window.end.x
			if maxf(left, right) >= minimum_width:
				if left > right:
					_detail_bounds.size.x = left
				else:
					_detail_bounds.position.x = window.end.x
					_detail_bounds.size.x = right
	var width := minf(340 if gear else 270, _detail_bounds.size.x)
	if container.visible and size.y < 480:
		var action := take_all.get_global_rect()
		var free := maxf(action.position.x - layout.left_edge, size.x - action.end.x) - 10
		if free >= maxf(156, minimum_width):
			width = minf(width, free)
	details.custom_minimum_size.x = width
	details.show()
	_position_detail()
	if _actions.visible:
		bag.highlighted = drop_index
		_message.stop()
	else:
		_message.start()


func _position_detail() -> void:
	if not details.visible:
		return
	var rect := _detail_origin
	var bounds := _detail_bounds
	# Keep actions reachable even beside a manually moved storage window.
	# Native containers wrap and, only if necessary, scroll the description.
	var height := bounds.size.y
	if container.visible:
		var action := take_all.get_global_rect().grow(4)
		var side_space := maxf(action.position.x - bounds.position.x, bounds.end.x - action.end.x)
		if details.get_combined_minimum_size().x > side_space:
			# When neither side fits, reserve the larger strip above or below
			# Take All before measuring the scrollable part of the card.
			height = floorf(maxf(action.position.y - bounds.position.y, bounds.end.y - action.end.y))
	if _actions.visible:
		height -= _actions.get_combined_minimum_size().y + details.get_theme_constant(&"separation")
	_scroll.custom_minimum_size.y = minf(height, _description.get_combined_minimum_size().y)
	details.reset_size()
	var limit := (bounds.end - details.size).max(bounds.position)
	var x := rect.get_center().x - details.size.x / 2.0
	var y := rect.position.y - details.size.y - 6
	if y < bounds.position.y:
		y = rect.end.y + 6
	var point := Vector2(x, y).clamp(bounds.position, limit)
	# Prioritize leaving Take All usable, including after moving a window.
	if container.visible:
		var action := take_all.get_global_rect().grow(4)
		if action.intersects(Rect2(point, details.size)):
			if action.end.y <= limit.y:
				point.y = action.end.y
			elif action.position.y - details.size.y >= bounds.position.y:
				point.y = action.position.y - details.size.y
			elif action.end.x <= limit.x:
				point.x = action.end.x
			else:
				point.x = maxf(bounds.position.x, action.position.x - details.size.x)
	details.position = point.floor()


func _drop_stack() -> void:
	if _drop_index < 0 or not drop_button.is_visible_in_tree() or _source or layout.dragging:
		return
	var index := _drop_index
	_hide_detail()
	if not _session.drop(index):
		_show_detail(tr("No space to drop here"), bag.slot_rect(index))


func detail_overlaps(rect: Rect2) -> bool:
	return details.is_visible_in_tree() and details.get_global_rect().intersects(rect)


func _hide_detail() -> void:
	_notice = false
	if _drop_index >= 0:
		bag.highlighted = -1
	if not _worn_slot.is_empty():
		gear_grid.buttons[_worn_slot].set_pressed_no_signal(false)
	_drop_index = -1
	_selected_id = &""
	_worn_slot = &""
	values.hide()
	_actions.hide()
	drop_button.hide()
	detail.hide()
	details.hide()


func _clear_highlight() -> void:
	if not _source and not _actions.visible:
		bag.highlighted = -1
		container.highlighted = -1
		if not _notice and details.mouse_filter == MOUSE_FILTER_IGNORE:
			_hide_detail()


func cancel_gesture() -> void:
	layout.cancel()
	_end_press()
	_hide_detail()


func _end_press() -> void:
	_source = null
	_drag_id = &""
	gear_grid.mark_target()
	_inspecting = false
	_hold.stop()
	_preview.hide()
	bag.highlighted = _drop_index
	container.highlighted = -1
