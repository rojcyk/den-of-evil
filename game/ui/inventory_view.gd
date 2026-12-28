extends Control
## Both panels stay non-modal. A press never removes a stack. Only a
## completed tap or drop sends a command to the player's item session.

const Session := preload("res://game/items/item_session.gd")
const Inventory := preload("res://game/items/inventory.gd")
const Slots := preload("res://game/ui/inventory_panel.gd")
const InventoryLayout := preload("res://game/ui/inventory_layout.gd")
const DRAG_DISTANCE := 10.0
const HOLD_TIME := 0.45

signal opened

@onready var backpack: Button = $Backpack
@onready var bag: Slots = $Inventory
@onready var chest: Slots = $Chest
@onready var layout := InventoryLayout.new(bag, chest)
@onready var close: Button = $Inventory/Close
@onready var take_all: Button = $Chest/TakeAll
@onready var _detail: Label = $Detail
@onready var _preview: TextureRect = $Preview
@onready var _hold: Timer = $Hold
@onready var _message: Timer = $Message

var _session: Session
var _source: Slots
var _index := -1
var _origin: Vector2
var _touch := false
var _inspecting := false


func _ready() -> void:
	chest.external = true
	for panel: Slots in [bag, chest]:
		panel.gui_input.connect(_slot_input.bind(panel))
		panel.mouse_exited.connect(_clear_highlight)
	for button: Button in [backpack, close, take_all]:
		button.pressed.connect(_activate.bind(button))
	_hold.timeout.connect(_inspect)
	_message.timeout.connect(_detail.hide)
	layout.moved.connect(_detail.hide)
	resized.connect(_fit)
	hidden.connect(_cancel)
	get_window().focus_exited.connect(_cancel)


func bind(session: Session) -> void:
	_session = session
	bag.bind(session.bag)
	bag.storage.changed.connect(_refresh)
	session.container_changed.connect(_change_container)


func _change_container() -> void:
	if chest.storage:
		chest.storage.changed.disconnect(_refresh)
	var container := _session.chest
	chest.bind(container.contents if container else null)
	chest.visible = container != null
	if container:
		container.contents.changed.connect(_refresh)
	_set_open(chest.visible)


func _set_open(show_items: bool) -> void:
	_cancel()
	backpack.set_pressed_no_signal(show_items)
	bag.visible = show_items
	if show_items:
		opened.emit()
		_refresh()
		_fit()
	elif _session.chest:
		_session.close()


func dismiss() -> void:
	if _source or layout.dragging:
		_cancel()
	else:
		_set_open(false)


func _activate(button: Button) -> void:
	if not is_visible_in_tree() or button.disabled or _source or layout.dragging:
		return
	if button == take_all:
		_session.take_all()
		if chest.storage and chest.storage.used():
			_show_detail("Inventory full", take_all.get_global_rect())
	else:
		_set_open(button == backpack and not bag.visible)


func _refresh() -> void:
	_cancel()
	take_all.disabled = not chest.storage or chest.storage.used() == 0


func _fit() -> void:
	if not is_node_ready() or not bag.visible:
		return
	_cancel()
	layout.fit(size)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch and event.pressed and event.index != 0 and _source:
		_cancel()
		get_viewport().set_input_as_handled()
		return
	# Godot's Button already handles native touch. Suppress its second
	# emulated mouse press, while keeping normal mouse input intact.
	if event is InputEventMouseButton and event.pressed and event.device == InputEvent.DEVICE_ID_EMULATION:
		for button: Button in [backpack, close, take_all]:
			if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
				return


func _slot_input(event: InputEvent, panel: Slots) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var point: Vector2 = panel.global_position + event.position
		if _source:
			if _touch == (event is InputEventScreenDrag):
				_drag(point)
		elif event is InputEventMouseMotion:
			_hover(panel, point)
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		var touch := event is InputEventScreenTouch
		var point: Vector2 = panel.global_position + event.position
		if not touch and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_cancel()
			_hover(panel, point)
			return
		if (touch and event.index != 0) or (not touch and event.button_index != MOUSE_BUTTON_LEFT):
			return
		if event.pressed:
			_begin(panel, point, touch)
		elif _source and _touch == touch:
			if not event.canceled and not _inspecting:
				_drop(point)
			_end_press()


func _begin(panel: Slots, point: Vector2, touch: bool) -> void:
	_cancel()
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


func _drag(point: Vector2) -> void:
	if not _preview.visible and _origin.distance_to(point) < DRAG_DISTANCE:
		return
	_hold.stop()
	_inspecting = false
	_detail.hide()
	if not _preview.visible:
		_preview.texture = _source.icon_at(_index)
		_preview.show()
	_preview.position = point - _preview.size / 2.0 - Vector2(0, 40 if _touch else 20)
	for panel: Slots in [bag, chest]:
		panel.highlighted = panel.slot_at(point)


func _drop(point: Vector2) -> void:
	var destination := bag if _source == chest else chest
	var slot := Inventory.AUTO
	if _preview.visible or _origin.distance_to(point) >= DRAG_DISTANCE:
		destination = chest if chest.slot_at(point) != -1 else bag
		slot = destination.slot_at(point)
		if slot == -1 or (destination == _source and slot == _index):
			return
	elif _source.slot_at(point) != _index:
		return
	elif not chest.visible:
		_inspect()
		return
	var rect := _source.slot_rect(_index)
	var count := _source.storage.quantity_at(_index)
	if _session.transfer(_source.storage, _index, destination.storage, slot) < count and bag.visible:
		_show_detail("No room for this stack", rect)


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
		_show_item(_source, _index)


func _show_item(panel: Slots, index: int) -> void:
	var item := panel.storage.definition_at(index)
	_show_detail("%s  × %d\n%s" % [item.name, panel.storage.quantity_at(index), item.description],
		panel.slot_rect(index))


func _show_detail(text: String, rect: Rect2) -> void:
	_detail.text = text
	_detail.reset_size()
	var y := rect.position.y - _detail.size.y - 6
	if y < 4:
		y = rect.end.y + 6
	var limit := size - _detail.size - Vector2.ONE * 4
	limit.x = maxf(4, limit.x)
	var left := minf(InventoryLayout.STRIP + 4, limit.x)
	_detail.position = Vector2(rect.get_center().x - _detail.size.x / 2.0, y).clamp(
		Vector2(left, 4), limit).floor()
	_detail.show()
	_message.start()


func _clear_highlight() -> void:
	if not _source:
		bag.highlighted = -1
		chest.highlighted = -1
		_detail.hide()


func _cancel() -> void:
	layout.cancel()
	_end_press()
	_detail.hide()


func _end_press() -> void:
	_source = null
	_inspecting = false
	_hold.stop()
	_preview.hide()
	bag.highlighted = -1
	chest.highlighted = -1
