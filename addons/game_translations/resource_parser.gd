@tool
extends EditorTranslationParserPlugin
## Supplement Godot's scene and script parsers with authored Resource fields.
## Only inspect the selected definitions. Never follow a map or model path.

const TEXT_FIELDS := [
	"name", "description", "item_category", "title", "preview_action",
	"name_override", "description_override", "letter",
	"gate_name", "bolted", "found", "pulled", "spent", "no_room", "lit", "extinguished",
]
# These English source labels are also stable action IDs or initial titles.
# The standard parser only sees tr(action) and tr(title) at presentation time.
const Interactable := preload("res://game/world/interactable.gd")
const Waypoint := preload("res://game/world/waypoint.gd")
const LightFixture := preload("res://game/world/light_fixture.gd")
const PracticeTarget := preload("res://game/combat/practice_target.gd")
const ACTIONS := [
	Interactable.EXAMINE, "Take", "Open", "Search", "Close", "Lock", "Unlock",
	Interactable.ATTACK, PracticeTarget.RESET, Waypoint.ACTIVATE, Waypoint.DEACTIVATE,
	"Lie down", "Sit", "Extinguish", "Light", LightFixture.PULL, "Ascend", "Descend", "Enter", "Exit",
]
const TITLES := [
	"Locked door", "Door", "Display", "Stash", "Bed", "Chair", "Waypoint", "Loot bag",
	"Anvil", "Grave watch",
]


func _get_recognized_extensions() -> PackedStringArray:
	return ["tres"]


func _parse_file(path: String) -> Array[PackedStringArray]:
	return messages_for(path)


func _customize_strings(strings: Array[PackedStringArray]) -> Array[PackedStringArray]:
	const Catalog := preload("res://game/world/previews/equipment_catalog.gd")
	const Slots := preload("res://game/ui/equipment_grid.gd").TITLES
	const SaveText := preload("res://game/world/save_messages.gd").MESSAGES
	for action in ACTIONS:
		strings.append(PackedStringArray([action, "", "",
			"Action verb in the menu and in the hint {action} {target}."]))
	for title in TITLES + MapPlacement.LIGHT_KINDS.values() + Slots.values() + SaveText.values():
		strings.append(PackedStringArray([title]))
	for group in Catalog.GROUPS:
		strings.append(PackedStringArray([Catalog.SLOT_LABELS.get(group, group)]))
		for path: String in Catalog.GROUPS[group]:
			strings.append(PackedStringArray([path.get_file().get_basename().capitalize()]))
	return strings


static func messages_for(path: String) -> Array[PackedStringArray]:
	var messages: Array[PackedStringArray] = []
	var definition := ResourceLoader.load(path)
	if not definition:
		push_error("Cannot extract game text from " + path)
		return messages
	_collect(definition, messages)
	# Catalog entries and authored map overrides live inside the selected resource.
	for field in ["maps", "dungeons", "placements", "npcs"]:
		var entries: Variant = definition.get(field)
		if entries is Dictionary:
			entries = entries.values()
		if entries is Array:
			for entry in entries:
				if entry is Resource:
					_collect(entry, messages)
	return messages


static func _collect(data: Resource, messages: Array[PackedStringArray]) -> void:
	for field in TEXT_FIELDS:
		var value: Variant = data.get(field)
		if value is String and not value.strip_edges().is_empty():
			messages.append(PackedStringArray([value]))
	if "destinations" in data:
		for title: String in data.destinations.values():
			messages.append(PackedStringArray([title]))
	if "unique_properties" in data:
		# Match ItemDefinition.display_name for identified Unique items.
		for id in data.unique_properties:
			messages.append(PackedStringArray([String(id).capitalize()]))
		if data.inherent_property:
			_collect(data.inherent_property, messages)
		for property in data.magical_properties:
			_collect(property, messages)
	for field in ["ability", "family"]:
		var id: Variant = data.get(field)
		if id is StringName and not id.is_empty():
			messages.append(PackedStringArray([String(id).capitalize()]))
