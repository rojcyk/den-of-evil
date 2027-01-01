extends Panel
## The same layout drives drawing, hit testing and the drag preview.

const Inventory := preload("res://game/items/inventory.gd")
const COLUMNS := 4
const PADDING := 12
const HEADER := 60
const GAP := 5
const FOOTER := 54

@onready var _title: Label = $Header/Title
@onready var _letter: Label = get_node_or_null("Letter")

var storage: Inventory
var external := false
var slot_size := 64
var letter_size := Vector2.ZERO
var _grid_origin := Vector2(PADDING, HEADER)
var arrivals: PackedInt32Array
var arrival_strength := 0.0:
	set(value):
		arrival_strength = value
		queue_redraw()
var highlighted := -1:
	set(value):
		if highlighted != value:
			highlighted = value
			queue_redraw()


func bind(inventory: Inventory, title: String, letter := "") -> void:
	if storage:
		storage.changed.disconnect(queue_redraw)
	storage = inventory
	highlighted = -1
	if storage:
		storage.changed.connect(queue_redraw)
	_title.text = title
	if _letter:
		_letter.text = letter
		_letter.visible = not letter.is_empty()
		letter_size = _letter.get_combined_minimum_size() + Vector2(0, PADDING) if _letter.visible else Vector2.ZERO
	queue_redraw()


func rows() -> int:
	return ceili(float(storage.capacity) / COLUMNS)


func fit(side: int, minimum_width := 0.0) -> void:
	slot_size = side
	var width := COLUMNS * (side + GAP) - GAP
	size = Vector2(maxf(minimum_width, maxf(width, letter_size.x) + PADDING * 2),
		HEADER + letter_size.y + rows() * (side + GAP) - GAP + PADDING + (FOOTER if external else 0))
	_grid_origin = Vector2(floorf((size.x - width) / 2.0), HEADER + letter_size.y)
	_title.theme_type_variation = &"WindowTitle" if side >= 54 else (
		&"CompactWindowTitle" if size.x >= 250 else &"SmallWindowTitle")
	queue_redraw()


func slot_rect(index: int) -> Rect2:
	var cell := Vector2(index % COLUMNS, floori(float(index) / COLUMNS))
	return Rect2(global_position + _grid_origin + cell * (slot_size + GAP),
		Vector2.ONE * slot_size)


func slot_at(point: Vector2) -> int:
	if storage and visible and get_global_rect().has_point(point):
		for i in storage.capacity:
			if slot_rect(i).has_point(point):
				return i
	return -1


func _draw() -> void:
	if not storage:
		return
	var empty := get_theme_stylebox(&"empty_slot")
	var filled := get_theme_stylebox(&"filled_slot")
	var focus := get_theme_stylebox(&"highlighted_slot")
	var badge := get_theme_stylebox(&"stack_count")
	var font := get_theme_font(&"stack_count")
	var count_size := get_theme_font_size(&"stack_count" if slot_size >= 54 else &"compact_stack_count")
	var ink := get_theme_color(&"stack_count")
	for i in storage.capacity:
		var rect := slot_rect(i)
		rect.position -= global_position
		var count := storage.quantity_at(i)
		var style := filled if count else empty
		var lift := arrival_strength if i in arrivals else 0.0
		draw_style_box(focus if i == highlighted or lift > 0.1 else style, rect)
		if count:
			var icon := storage.definition_at(i).icon
			var side := floorf(slot_size * 0.79)
			var origin := rect.position + Vector2(floorf((slot_size - side) / 2.0), 1)
			origin.y -= roundf(side * 0.10 * lift)
			draw_texture_rect(icon, Rect2(origin, Vector2.ONE * side), false)
			if count > 1:
				var text := str(count)
				var pixels := count_size
				var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x)
				var badge_width := width + 6
				var end := rect.end - Vector2(3, 3)
				if badge_width > slot_size - 3:
					# Keep every digit inside a compact slot, even for a full stack.
					end.x = rect.end.x - 1
					badge_width = maxi(1, slot_size - 2)
					pixels = clampi(floori(count_size * (badge_width - 3) / width), 1, count_size)
				var badge_size := Vector2(badge_width, pixels + 3)
				draw_style_box(badge, Rect2(end - badge_size, badge_size))
				draw_string(font, end - Vector2(badge_width, 3), text,
					HORIZONTAL_ALIGNMENT_CENTER, badge_width, pixels, ink)
