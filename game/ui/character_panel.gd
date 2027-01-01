extends PanelContainer
## Keep one row per statistic. Only listen to the current player while visible.

const Stats := preload("res://game/characters/character_stats.gd")
const WindowHeader := preload("res://game/ui/window_header.gd")
const SettingsSlider := preload("res://game/ui/settings_slider.gd")

@onready var header: WindowHeader = $Rows/Header/Drag
@onready var close: Button = $Rows/Header/Close
@onready var scroll: ScrollContainer = $Rows/Scroll
@onready var _content: VBoxContainer = $Rows/Scroll/Stats

var left_edge: float
var _stats: Stats
var _values: Dictionary[StringName, Label] = {}
var _qualifying: Dictionary[StringName, Label] = {}
var _details: Dictionary[StringName, Label] = {}


func _ready() -> void:
	header.panel = self
	header.dragged.connect(func(origin: Vector2) -> void: header.place(origin, left_edge))
	scroll.scroll_deadzone = SettingsSlider.SCROLL_DEADZONE
	for stat: StringName in Stats.ATTRIBUTES:
		var line := _line(%Attributes, stat, String(stat).capitalize())
		_qualifying[stat] = _label(line, &"Qualifying", &"StatDetail")
		_details[stat] = _label(%Attributes, stat + "_sources", &"StatDetail")
		_details[stat].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var divider := HSeparator.new()
		divider.mouse_filter = MOUSE_FILTER_IGNORE
		divider.theme_type_variation = &"RowDivider"
		%Attributes.add_child(divider)
	_section(%Vitals, Stats.Definition.VITALS)
	_section(%Resistances, Stats.PLAYER_RESISTANCES)
	_section(%Combat, Stats.Definition.COMBAT)
	_section(%Exploration, Stats.Definition.EXPLORATION)
	_section(%Loot, Stats.Definition.LOOT)
	_content.minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	visibility_changed.connect(_sync)


func _section(parent: Control, stats: Array) -> void:
	for stat: StringName in stats:
		_line(parent, stat, String(stat).trim_suffix("_resistance").capitalize())


func _line(parent: Control, stat: StringName, title: String) -> HFlowContainer:
	var line := HFlowContainer.new()
	line.name = stat
	line.theme_type_variation = &"StatFlow"
	parent.add_child(line)
	var label := _label(line, &"Name")
	label.text = title
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	_values[stat] = _label(line, &"Value", &"CompactWindowTitle" if stat in Stats.ATTRIBUTES else &"AccentLabel")
	return line


func _label(parent: Control, id: StringName, variation := &"") -> Label:
	var label := Label.new()
	label.name = id
	label.theme_type_variation = variation
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func bind(stats: Stats) -> void:
	if stats == _stats:
		return
	_disconnect_stats()
	_stats = stats
	_sync()


func _disconnect_stats() -> void:
	if _stats and _stats.changed.is_connected(_refresh):
		_stats.changed.disconnect(_refresh)


func _sync() -> void:
	if not is_visible_in_tree() or not _stats:
		_disconnect_stats()
		return
	_stats.changed.connect(_refresh)
	_refresh()
	_fit()


func _refresh() -> void:
	for stat: StringName in Stats.ATTRIBUTES:
		_values[stat].text = str(_stats.effective(stat))
		_qualifying[stat].text = "For gear %d" % _stats.qualifying(stat)
		# Keep each source beside its value when a narrow window wraps the line.
		_details[stat].text = "Base\u00a0%d    Permanent\u00a0%s    Gear\u00a0%s    Temporary\u00a0%s" % [
			_stats.base(stat), _signed(_stats.contribution(Stats.PERMANENT, stat)),
			_signed(_stats.contribution(Stats.EQUIPMENT, stat)), _signed(_stats.contribution(Stats.TEMPORARY, stat))]
	for stat: StringName in Stats.PLAYER_SECONDARY:
		var value := _stats.effective(stat)
		if stat in Stats.Definition.VITALS:
			_values[stat].text = str(value)
		elif stat == &"sight_distance":
			_values[stat].text = "%d tiles" % value
		elif stat in Stats.Definition.COMBAT or stat == &"walking_speed":
			_values[stat].text = "%d%%" % value
		else:
			_values[stat].text = _signed(value) + "%"


static func _signed(value: int) -> String:
	return "%+d" % value if value > 0 else str(value)


func _fit() -> void:
	if not is_visible_in_tree() or header.dragging:
		return
	var viewport := get_viewport_rect().size
	var height := get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	height += _content.get_combined_minimum_size().y
	size = Vector2(minf(452, viewport.x - left_edge - 8), minf(height, viewport.y - 16))
	var origin := header.preferred
	if origin == Vector2.INF:
		origin = Vector2(viewport.x - size.x - 12, (viewport.y - size.y) / 2)
	header.place(origin, left_edge)
