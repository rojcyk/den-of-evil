extends Panel
## The same layout drives drawing, hit testing and the drag preview.

const Inventory := preload("res://game/items/inventory.gd")
const COLUMNS := 4
const PADDING := 12
const HEADER := 52
const GAP := 5
const FOOTER := 54

@onready var _title: Label = $Header/Title
@onready var _counter: Label = $Header/Counter

var storage: Inventory
var external := false
var slot_size := 64
var highlighted := -1:
	set(value):
		if highlighted != value:
			highlighted = value
			queue_redraw()

var _icons: Dictionary[String, Texture2D] = {}


func bind(inventory: Inventory) -> void:
	if storage:
		storage.changed.disconnect(_refresh)
	storage = inventory
	highlighted = -1
	if storage:
		storage.changed.connect(_refresh)
	_title.text = "Chest" if external else "Inventory"
	_counter.offset_right = -PADDING if external else -4
	_refresh()


func _refresh() -> void:
	if storage:
		_counter.text = "%d / %d" % [storage.used(), storage.capacity]
		# Keep the count clear of the title and close button on narrow panels.
		var available := _counter.size.x - _title.position.x - GAP
		_counter.visible = _title.get_minimum_size().x + _counter.get_minimum_size().x <= available
	queue_redraw()


func rows() -> int:
	return ceili(float(storage.capacity) / COLUMNS)


func fit(side: int) -> void:
	slot_size = side
	size = Vector2(COLUMNS * (side + GAP) - GAP + PADDING * 2,
		HEADER + rows() * (side + GAP) - GAP + PADDING + (FOOTER if external else 0))
	_title.theme_type_variation = &"WindowTitle" if side >= 54 else (
		&"CompactWindowTitle" if size.x >= 220 else &"SmallWindowTitle")
	_counter.theme_type_variation = &"InventoryCounter" if side >= 54 else &"CompactCounter"
	_refresh()


func slot_rect(index: int) -> Rect2:
	var cell := Vector2(index % COLUMNS, floori(float(index) / COLUMNS))
	return Rect2(global_position + Vector2(PADDING, HEADER) + cell * (slot_size + GAP),
		Vector2.ONE * slot_size)


func slot_at(point: Vector2) -> int:
	if storage and visible and get_global_rect().has_point(point):
		for i in storage.capacity:
			if slot_rect(i).has_point(point):
				return i
	return -1


func icon_at(index: int) -> Texture2D:
	var path: String = storage.definition_at(index).icon
	if not _icons.has(path):
		_icons[path] = load(path)
	return _icons[path]


func _draw() -> void:
	if not storage:
		return
	var empty := get_theme_stylebox(&"empty_slot")
	var filled := get_theme_stylebox(&"filled_slot")
	var focus := get_theme_stylebox(&"highlighted_slot")
	var badge := get_theme_stylebox(&"stack_count")
	var font := get_theme_font(&"stack_count")
	var pixels := get_theme_font_size(&"stack_count" if slot_size >= 54 else &"compact_stack_count")
	var ink := get_theme_color(&"stack_count")
	for i in storage.capacity:
		var rect := slot_rect(i)
		rect.position -= global_position
		var count := storage.quantity_at(i)
		var style := filled if count else empty
		draw_style_box(focus if i == highlighted else style, rect)
		if count:
			var icon := icon_at(i)
			var side := floorf(slot_size * 0.79)
			var origin := rect.position + Vector2(floorf((slot_size - side) / 2.0), 1)
			draw_texture_rect(icon, Rect2(origin, Vector2.ONE * side), false)
			if count > 1:
				var width := ceilf(font.get_string_size(str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x)
				var end := rect.end - Vector2(3, 3)
				draw_style_box(badge, Rect2(end - Vector2(width + 6, pixels + 3), Vector2(width + 6, pixels + 3)))
				draw_string(font, end - Vector2(width + 3, 3), str(count),
					HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, ink)
