extends HBoxContainer
## Worn items are views into the loadout. Empty silhouettes and reservations
## are hints only. These buttons inspect without moving the selected copy.

const Catalog := preload("res://game/items/catalog.gd")
const Item := preload("res://game/items/item_definition.gd")
const StatLabels := preload("res://game/characters/stat_labels.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const TITLES := {
	&"head": "Head", &"amulet": "Amulet", &"body": "Body", &"gloves": "Gloves",
	&"pants": "Pants", &"shoes": "Shoes", &"ring_1": "Ring 1", &"ring_2": "Ring 2",
	&"main_hand": "Main hand", &"off_hand": "Off hand",
}

const COLUMNS := [
	[&"gloves", &"main_hand", &"ring_1"],
	[&"head", &"body", &"pants", &"shoes"],
	[&"amulet", &"off_hand", &"ring_2"],
]
const MASKS := {
	&"amulet": preload("res://game/ui/icons/slot_amulet.svg"),
	&"body": preload("res://game/ui/icons/slot_body.svg"),
	&"gloves": preload("res://game/ui/icons/slot_gloves.svg"),
	&"head": preload("res://game/ui/icons/slot_head.svg"),
	&"main_hand": preload("res://game/ui/icons/slot_main_hand.svg"),
	&"off_hand": preload("res://game/ui/icons/slot_off_hand.svg"),
	&"pants": preload("res://game/ui/icons/slot_pants.svg"),
	&"ring_1": preload("res://game/ui/icons/slot_ring.svg"),
	&"ring_2": preload("res://game/ui/icons/slot_ring.svg"),
	&"shoes": preload("res://game/ui/icons/slot_shoes.svg"),
}

signal selected(slot: StringName)
var buttons: Dictionary[StringName, Button] = {}
var inactive: Dictionary[StringName, StringName] = {}
var _styles: Dictionary[StringName, StringName] = {}
var _target: StringName


func _ready() -> void:
	for slots: Array in COLUMNS:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		add_child(column)
		for slot: StringName in slots:
			var button := Button.new()
			button.name = slot
			button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
			button.tooltip_auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
			button.focus_mode = Control.FOCUS_NONE
			button.toggle_mode = true
			button.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
			button.size_flags_vertical = Control.SIZE_EXPAND_FILL
			button.size_flags_stretch_ratio = 2 if slot in [&"main_hand", &"off_hand"] else 1
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.pressed.connect(selected.emit.bind(slot))
			column.add_child(button)
			buttons[slot] = button
			var warning := Label.new()
			warning.name = "Warning"
			warning.theme_type_variation = &"GearWarning"
			warning.text = "!"
			warning.mouse_filter = MOUSE_FILTER_IGNORE
			button.add_child(warning)
			warning.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			warning.position += Vector2(-4, 2)
			warning.hide()


func refresh(stats: Stats) -> void:
	inactive = {}
	var slots := stats.loadout()
	for slot in buttons:
		var button := buttons[slot]
		var owner := stats.owning_slot(slot)
		var copy: Array = slots.get(owner, [])
		var warning := not copy.is_empty() and not stats.gear_active(copy[2].instance_id)
		var caption := tr(TITLES[slot])
		button.text = ""
		if copy.is_empty():
			button.icon = MASKS[slot]
			_styles[slot] = &"EmptyGearSlot"
		elif owner != slot:
			button.icon = null
			button.text = tr("2H")
			caption = tr("Reserved by two-handed weapon")
			_styles[slot] = &"ReservedGearSlot"
		else:
			var item: Item = Catalog.items[copy[0]]
			button.icon = item.icon
			caption = tr("{slot} · {item}").format({"slot": caption, "item": item.localized_name(copy[2])})
			_styles[slot] = &"GearSlot"
		button.get_node("Warning").visible = warning
		if warning:
			inactive[copy[2].instance_id] = owner
			caption = tr("Inactive · {item}").format({"item": caption})
		button.tooltip_text = caption
		button.accessibility_name = caption
		button.theme_type_variation = _styles[slot]
	_target = &""


func slot_at(point: Vector2) -> StringName:
	for slot in buttons:
		if buttons[slot].get_global_rect().has_point(point):
			return slot
	return &""


func mark_target(slot: StringName = &"", compatible := false) -> void:
	if _target == slot:
		return
	if not _target.is_empty():
		buttons[_target].theme_type_variation = _styles[_target]
	_target = slot
	if not slot.is_empty():
		buttons[slot].theme_type_variation = &"GearTarget" if compatible else &"GearRefusal"


func values(item: Item, details: Dictionary, missing: Dictionary, compare: Stats) -> String:
	if not details.identified:
		return tr("Identify before equipping.")
	var lines := PackedStringArray()
	if not missing.is_empty():
		lines.append(tr("Inactive"))
		lines.append(Stats.requirement_message(self, missing))
	elif compare and item.equip_kind == &"ring":
		for slot: StringName in item.equipment_slots():
			var ring := compare.equipped(slot)
			var summary := tr("Empty")
			if not ring.is_empty():
				var worn: Item = Catalog.items[ring[0]]
				summary = worn.magical_summary(ring[2])
			lines.append(tr("{slot} · {value}").format({"slot": tr(TITLES[slot]), "value": summary}))
	elif item.equip_kind == &"two_handed":
		lines.append(tr("Both hands"))
	elif item.equip_kind in [&"main_hand", &"off_hand"]:
		lines.append(tr(TITLES[item.equip_kind]))
	if item.armor:
		lines.append(tr("Armor {value}").format({"value": item.armor}))
	if item.damage.y:
		lines.append(tr("{min}–{max} damage · {rate} attacks/s").format({
			"min": item.damage.x, "max": item.damage.y, "rate": String.num(item.attack_speed, 2),
		}))
	if missing.is_empty():
		var effects := item.resolve(details)
		for attribute in effects.requirements:
			if effects.requirements[attribute]:
				lines.append(tr("Requires {value} {stat}").format({
					"value": effects.requirements[attribute], "stat": StatLabels.title(self, attribute),
				}))
	return "\n".join(lines)
