extends RefCounted
## Dress the existing traveller from committed slots. Eligibility changes
## don't change what's worn. Furniture and practice only affect the pose.

const Catalog := preload("res://game/items/catalog.gd")
const Stats := preload("res://game/characters/character_stats.gd")
const Figure := preload("res://game/characters/player_figure.gd")
const Fitting := preload("res://game/characters/fitting_figure.gd")

signal grip_changed

var meshes: Array[MeshInstance3D] = []
var _figure: Figure
var _rig: Skeleton3D
var _hands: MeshInstance3D
var _base_hands: Mesh
var _base_skin: Skin
var _base_skeleton: NodePath
var _tunic: Mesh
var _tunic_skin: Skin
var _stats: Stats
var _armor := ""
var _main := ""
var _off := ""
var _sockets: Array[BoneAttachment3D] = []
var _resting := false
var _practice := false


func _init(figure: Figure) -> void:
	_figure = figure
	_rig = figure.get_node("Model/Rig/Skeleton3D")
	_hands = _rig.get_node("BodyHands")
	_base_hands = _hands.mesh
	_base_skin = _hands.skin
	_base_skeleton = _hands.skeleton
	var garment: MeshInstance3D = _rig.get_node("Tunic")
	_tunic = garment.mesh
	_tunic_skin = garment.skin


func bind(stats: Stats) -> void:
	if _stats == stats:
		return
	if _stats:
		_stats.changed.disconnect(_refresh)
	_stats = stats
	_stats.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var slots := _stats.loadout()
	var armor := _model(slots, &"body")
	if _armor != armor:
		_armor = armor
		if armor.is_empty():
			_figure.set_part(&"Tunic", _tunic, _tunic_skin)
		else:
			_figure.fit_garment(&"Tunic", load(armor), "Armor")
		_figure.set_garment_visible(&"Tunic", not armor.is_empty() or &"Tunic" in _figure.garments)
	var main := _model(slots, &"main_hand")
	var off := _model(slots, &"off_hand")
	if main != _main or off != _off:
		_main = main
		_off = off
		_fit_hands()


func _model(slots: Dictionary, slot: StringName) -> String:
	return Catalog.items[slots[slot][0]].fitted_model if slots.has(slot) else ""


func set_resting(resting: bool) -> void:
	if resting != _resting:
		_resting = resting
		_fit_hands()


func set_practice(active: bool) -> void:
	if active != _practice:
		_practice = active
		_fit_hands()


func _fit_hands() -> void:
	meshes.clear()
	for socket in _sockets:
		socket.free()
	_sockets.clear()
	_rig.reset_bone_poses()
	_hands.skeleton = _base_skeleton
	_figure.set_part(&"BodyHands", _base_hands, _base_skin)
	if _resting:
		grip_changed.emit()
		return
	var weapon := _main
	if _practice and weapon.is_empty():
		weapon = Catalog.items[&"iron_sword"].fitted_model
	var paired := not weapon.is_empty() and not _off.is_empty()
	var bare := &"Gloves" not in _figure.garments
	# Only the static pair has no skin. During a cut use the sword's
	# articulated hands and keep the buckler arm in its authored pose.
	if paired and bare and not _practice:
		Fitting.pair_hands(_figure)
	if not weapon.is_empty():
		_hold(weapon, bare and (not paired or _practice))
	if not _off.is_empty():
		_hold(_off, bare and not paired)
	grip_changed.emit()


func _hold(model: String, fit_hands: bool) -> void:
	var socket := Fitting.hold(_figure, load(model), fit_hands, true)
	_sockets.append(socket)
	for part: MeshInstance3D in socket.find_children("*", "MeshInstance3D", true, false):
		meshes.append(part)
		part.material_override = _figure.paint
		part.layers = _figure.render_layers
		part.material_overlay = _hands.material_overlay
		part.set_instance_shader_parameter(&"floor_slope", _hands.get_instance_shader_parameter(&"floor_slope"))


## Keep the authored buckler pose, or both grips for a two-handed swing.
func fixed_grip_bones() -> Array[StringName]:
	var bones: Array[StringName] = []
	var both := _stats.owning_slot(&"off_hand") == &"main_hand"
	if not _resting and (both or not _off.is_empty()):
		for joint: String in Fitting.ARM_JOINTS:
			bones.append(joint + ".L")
			if both:
				bones.append(joint + ".R")
	return bones
