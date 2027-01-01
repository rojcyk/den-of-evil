extends SceneTree
## Exercise real equipment inputs and owners in the ordinary Ashwick scene.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Inputs := preload("res://tests/viewport_input.gd")
const CellarFixture := preload("res://tests/cellar_fixture.gd")
const Results := preload("res://tests/suite_result.gd")
const Snapshot := preload("res://game/world/world_snapshot.gd")
const HudItems := preload("res://game/ui/inventory_view.gd")
const GroundItem := preload("res://game/world/ground_item.gd")
const Target := preload("res://game/world/interactable.gd")
const Placement := preload("res://game/world/map_placement.gd")
const Melee := preload("res://game/combat/melee.gd")
const Hit := preload("res://game/combat/damage_hit.gd")
const Cut := preload("res://game/characters/animations/traveller_melee.glb")

const DESKTOP := Vector2i(1280, 720)
const SMITHY := Vector2i(11, 4)
const RING := &"smithy_strength"
const PLATE := &"smithy_plate"
const SWORD := &"smithy_sword"
const SHIELD := &"smithy_shield"
const LONG := &"smithy_longsword"
const FIRST := &"smithy_ring_a"
const SECOND := &"smithy_ring_b"
const UNKNOWN := &"smithy_unknown"
const STEP := 1.0 / 60.0

var _game: Game
var _ui: HudItems
var _folder: String
var _touch := false
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "restart":
		_folder = args[1]
		await _mount(DESKTOP)
		await _restart_check()
		await _unmount()
	else:
		_folder = ProjectSettings.globalize_path("user://equipment-view-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
		if _check(DirAccess.make_dir_absolute(_folder) == OK, "Isolate settings and checkpoints from the player's profile"):
			for dimensions in [Vector2i(320, 568), Vector2i(568, 320), DESKTOP]:
				await _mount(dimensions)
				var ready := await _ui_journey(dimensions)
				var saved := false
				if dimensions == DESKTOP and ready:
					saved = await _world_journey()
				await _unmount()
				if saved:
					_read_in_new_process()
			_clean()
	print("Equipment view tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _mount(dimensions: Vector2i) -> void:
	_touch = dimensions != DESKTOP
	root.min_size = Vector2i.ZERO
	root.size = dimensions
	_game = Main.instantiate() as Game
	_game.can_quit = false
	_game.autosave_interval = 0.0
	_game.get_node("HUD").settings_path = _folder.path_join("settings.cfg")
	_game.saves.directory = _folder.path_join("profile")
	root.add_child(_game)
	current_scene = _game
	root.min_size = Vector2i.ZERO
	root.size = dimensions
	_game.set_physics_process(false)
	_game.hud.music_volume.value = 0.0
	_game.hud.effects_volume.value = 0.0
	_ui = _game.hud.items
	await _frames()


func _unmount() -> void:
	current_scene = null
	_game.queue_free()
	await _frames()
	_game = null
	_ui = null
	paused = false


func _ui_journey(dimensions: Vector2i) -> bool:
	await _button(_ui.backpack)
	_check(root.size == dimensions and _windows_fit() and _game.items.bag.used() == 0
		and _game.manager.session.stats.loadout().is_empty() and _ui.gear_grid.buttons.size() == 10
		and _ui.gear_grid.buttons.values().all(func(slot: Button) -> bool: return slot.icon != null and slot.theme_type_variation == &"EmptyGearSlot"),
		"%s opens separate carried Bag and ten empty worn silhouettes" % dimensions)
	await _button(_ui.backpack)
	if not await _collect(dimensions):
		return false
	if not await _equip_ring(RING, false) or not await _equip_ring(FIRST, true):
		return false
	var pools := _game.manager.session.pools
	pools.heal(15)
	pools.restore_mana(15)
	var before := _state()
	if not _check(await _choose_ring(SECOND) and _state() == before and _vitals() == Vector4(115, 120, 65, 70)
			and _fits(_ui.ring_one) and _fits(_ui.ring_two), "Ring choices leave owners, bonuses and pools untouched before commit"):
		return false
	if _touch:
		var point := _ui.ring_two.get_global_rect().get_center()
		Inputs.touch(root, point, true, 1)
		Inputs.touch(root, point, false, 1)
		await _frames()
	else:
		await _key(KEY_ESCAPE)
	_check(not _ui.ring_two.is_visible_in_tree() and _state() == before, "Cancel ring choice atomically")
	if not await _equip_ring(SECOND, true):
		return false
	_check(_vitals() == Vector4(115, 120, 65, 70) and _bag_index(FIRST) >= 0 and _owned_once(FIRST),
		"Equal direct replacement preserves HP and mana and returns one displaced ring")
	_check(await _unequip(&"ring_2") and _vitals() == Vector4(100, 100, 50, 50),
		"Separate removal clamps HP and mana")
	_check(await _equip_ring(SECOND, true) and _vitals() == Vector4(100, 120, 50, 70),
		"Re-equipping after removal raises limits without refilling either pool")

	if not await _drag_item(PLATE, &"body", true) or not await _drag_item(SHIELD, &"pants", false):
		return false
	var from := _ui.bag.slot_rect(_bag_index(SWORD)).get_center()
	var dest := _ui.gear_grid.buttons[&"main_hand"].get_global_rect().get_center()
	before = _state()
	await _begin_drag(from, dest)
	var visible := _ui.get_node("Preview") as Control
	_check(visible.visible and _state() == before, "A pending weapon drag leaves the item in its original owner")
	if _touch:
		var cancel := InputEventScreenTouch.new()
		cancel.position = dest
		cancel.canceled = true
		root.push_input(cancel, true)
	else:
		await _key(KEY_ESCAPE)
		Inputs.mouse_button(root, dest, MOUSE_BUTTON_LEFT, false)
	await _frames()
	_check(_state() == before and not visible.visible, "Cancel a compatible drag without moving the player or item")
	if not await _drag_item(SWORD, &"main_hand", true) or not await _drag_item(SHIELD, &"off_hand", true):
		return false
	_check(_gear_ready(), "Armored traveller and both held models agree with the live worn slots")
	if not await _eligibility():
		return false
	if dimensions == DESKTOP:
		await _saved_bag_position()
	return _gear_ready()


func _collect(dimensions: Vector2i) -> bool:
	if not _check(_game.actor.move_to(Vector2i(11, 3)) and await _settle(), "Approach the village smithy"):
		return false
	var ground := _game.world.pick(SMITHY).primary as GroundItem
	if not _check(ground and ground.contents.used() == 8, "Find the eight authored copies once at the normal smithy"):
		return false
	var point := await _pick(ground, [0.18, 0.32, 0.45, 0.05, 0.0])
	if not _check(point != Vector2.INF, "The smithy bag is reachable through the viewport"):
		return false
	await _press(point)
	if not _check(await _settle() and _game.items.container == ground and not _ui.inventory.visible,
			"Open the real loot with only the carried window available"):
		return false
	if dimensions == Vector2i(568, 320):
		var start := _ui.layout.container_header.get_global_rect().get_center()
		var end := start + Vector2(213, 9) - _ui.container.position
		await _begin_drag(start, end)
		await _end_drag(end)
		_check(_ui.container.position == Vector2(213, 9), "Touch moves Loot bag to the compact regression origin")
	var before := _game.manager.snapshot()
	var known := _ui.container.slot_rect(2).get_center()
	if _touch:
		await _hold(known)
	else:
		Inputs.hover(root, known)
		await _frames()
	_check(_ui.detail.is_visible_in_tree() and "Iron sword" in _ui.detail.text and "12–20 damage" in _ui.values.text
		and "Requires 25 Strength" in _ui.values.text and "Level" not in _ui.detail.text and _fits(_ui.details)
		and not _ui.details.get_global_rect().intersects(_ui.take_all.get_global_rect())
		and _game.manager.snapshot() == before, "Known Loot sword preserves both owners and leaves Take All clear")
	if dimensions == Vector2i(568, 320):
		var scroll := _ui.details.get_node("Scroll") as ScrollContainer
		var bar := scroll.get_v_scroll_bar()
		var overflowing := bar.visible and bar.max_value - bar.page > 0.5
		if overflowing:
			var start := scroll.get_global_rect().get_center() + Vector2(0, 40)
			await _begin_drag(start, start - Vector2(0, 68))
			await _end_drag(start - Vector2(0, 68))
		_check((not overflowing or scroll.scroll_vertical > 0)
			and scroll.get_global_rect().end.y + 0.5 >= _ui.values.get_global_rect().end.y
			and not _ui.details.get_global_rect().intersects(_ui.take_all.get_global_rect())
			and _game.manager.snapshot() == before,
			"The full requirement is readable and Take All stays clear, using native scroll when needed")
	await _button(_ui.take_all)
	if not _check(_game.items.bag.used() == 8 and _game.items.container == null and not _game.world.has_target(ground),
			"Take All moves all eight records once and retires the empty source"):
		return false
	if not _ui.bag.visible or not _ui.inventory.visible:
		await _button(_ui.gear_button if _ui.bag.visible else _ui.backpack)
	return _check(_windows_fit(), "The Bag and paper-doll Inventory are both reachable")


func _eligibility() -> bool:
	var armor := _tunic()
	var fitted := armor.mesh
	if not await _unequip(&"ring_1"):
		return false
	var stats := _game.manager.session.stats
	var warning: Control = _ui.gear_grid.buttons[&"main_hand"].get_node("Warning")
	_check(_worn(&"body") == PLATE and _worn(&"main_hand") == SWORD and stats.effective(&"armor") == 5
		and _ui.gear_grid.inactive == {PLATE: &"body", SWORD: &"main_hand"} and warning.visible and _fits(warning)
		and armor.visible and armor.mesh == fitted, "Supporting ring removal keeps dormant armor and sword visibly worn")
	await _button(_ui.gear_grid.buttons[&"body"])
	_check("Strength required 25, available 10" in _ui.values.text and _fits(_ui.equip_button),
		"Inactive item inspection shows both Strength values and a usable Unequip")
	await _button(_ui.layout.inventory_header)
	if not await _inspect(UNKNOWN):
		return false
	var content := _ui.detail.text + "\n" + _ui.values.text
	_check("Unidentified" in content and "Identify before equipping" in content and "Level" not in content
		and "+2 Strength" not in content and "damage" not in content, "Unknown item inspection keeps rolls, level and exact values hidden")
	var before := _state()
	await _button(_ui.equip_button)
	var result := _ui.detail.text
	if not _touch:
		Inputs.hover(root, _ui.bag.slot_rect(_bag_index(LONG)).get_center())
		await _frames()
	_check(_state() == before and armor.mesh == fitted and _ui.details.visible and _ui.detail.text == result
		and "Identify" in result, "The unknown refusal changes no owner or model and survives pointer movement")
	if not await _equip_ring(RING, false):
		return false
	_check(_ui.gear_grid.inactive.is_empty() and not warning.visible and stats.effective(&"armor") == 17
		and armor.mesh == fitted, "Replacing support removes both warnings and restores armor once")
	return true


func _saved_bag_position() -> void:
	var from := _ui.layout.bag_header.get_global_rect().get_center()
	var saved := Vector2(130, 130)
	var other := _ui.inventory.position
	var dest := from + saved - _ui.bag.position
	await _begin_drag(from, dest)
	await _end_drag(dest)
	var preferences := ConfigFile.new()
	var result := preferences.load(_folder.path_join("settings.cfg"))
	_check(_ui.bag.position == saved and _ui.inventory.position == other and result == OK
		and preferences.get_value("display", "inventory_position", Vector2.INF) == saved
		and _ui.layout.inventory_header.preferred == Vector2.INF,
		"Moving Bag saves only its origin and leaves Inventory in place during the drag")
	await _button(_ui.backpack)
	await _button(_ui.backpack)
	_check(_ui.bag.position == saved and _windows_fit()
		and not _ui.bag.get_global_rect().intersects(_ui.inventory.get_global_rect())
		and _ui.layout.inventory_header.preferred == Vector2.INF,
		"Reopened Inventory avoids the saved Bag without saving an automatic origin")
	await _button(_ui.close)
	_check(not _ui.bag.visible and _ui.inventory.visible and _ui.bag_button.is_visible_in_tree(), "Bag can close independently")
	await _button(_ui.bag_button)
	await _button(_ui.inventory_close)
	_check(_ui.bag.visible and not _ui.inventory.visible and _ui.gear_button.is_visible_in_tree(), "Inventory can close independently")
	await _button(_ui.gear_button)


func _world_journey() -> bool:
	await _button(_ui.backpack)
	var original := _state()
	if not _check(_game.manager.visit_map(&"ashwick", &"graveyard").is_empty(), "Travel to the live practice encounter"):
		return false
	await _frames()
	if not _check(_game.practice != null and _gear_ready() and _owners() == original.slice(0, 2),
			"Practice entry preserves the paired gear and exact owners"):
		return false
	var sword := _game.manager.session.stats.active_weapon()
	var clip: Animation = _game.practice.get("_cut").get_animation(&"Cut")
	var authored: Animation = Cut.get_animation(&"Cut")
	_check(_fixed_tracks(clip, false) and _fixed_tracks(authored, false, true), "Paired practice protects only the left grip on its local Cut")
	var target: Target = _game.yard.practice_target
	if not await _practice_hit(target):
		return false
	_check(_gear_ready() and _game.manager.session.stats.active_weapon() == sword and sword.damage == Vector2i(12, 20)
		and is_equal_approx(sword.attack_speed, 1.0), "Practice hit leaves the ordinary sword base and both held grips intact")
	await _button(_ui.backpack)
	if not await _drag_item(LONG, &"main_hand", true):
		return false
	var stats := _game.manager.session.stats
	var weapon := stats.active_weapon()
	_check(_fixed_tracks(clip, true) and _fixed_tracks(authored, false, true)
		and _game.equipment.meshes.size() == 1 and _ui.gear_grid.buttons[&"off_hand"].text == "2H"
		and stats.owning_slot(&"off_hand") == &"main_hand" and _owned_once(LONG),
		"Switching during practice updates the native mask and reserves both hands through one owner")
	await _button(_ui.backpack)
	if not await _practice_hit(target):
		return false
	_check(stats.active_weapon() == weapon and weapon.damage == Vector2i(20, 30) and is_equal_approx(weapon.attack_speed, 0.8)
		and _game.equipment.meshes.size() == 1, "A two-handed practice hit keeps the ordinary weapon values and one visible longsword")
	_game.actor.move_to(Vector2i(-11, -12))
	await _settle()
	_advance(60)
	if not await _preview():
		return false
	if not _check(_game.manager.visit_map(&"ashwick").is_empty() and _game.actor.move_to(Vector2i(-12, 1))
			and await _settle(), "Return to Ashwick and reach the western cottage with the live outfit"):
		return false
	await _furniture(Placement.Kind.CHAIR, &"Sit", &"Seated")
	await _furniture(Placement.Kind.BED, &"Lie down", &"Reclining")
	if not _check(await _character(), "Character reports equipped armor and Strength before cellar travel"):
		return false
	var equipment := _owners()
	var stairs := CellarFixture.reveal(_game)
	if not _check(stairs != null and not stairs.concealed and &"Enter" in stairs.actions(),
			"The fireplace actions reveal the actual cellar steps"):
		return false
	var passage_id := stairs.placement_id
	if not _check(await _passage(passage_id, &"Enter", &"ashwick_cellar")
			and _game.yard.surface.instance_id == passage_id and _game.walk.tile == _game.yard.spawn
			and _owners() == equipment and _tunic().visible and _game.equipment.meshes.size() == 1 and await _character(),
			"Actual cellar travel preserves owners, fitted appearance and Character values"):
		return false
	_game.request_save_and_exit()
	for frame in 90:
		if _game.phase != Game.Phase.SAVING:
			break
		await process_frame
	return _check(_game.phase == Game.Phase.SAVED and FileAccess.file_exists(_game.saves.current_path),
		"Save and Exit publishes the equipped traveller in the cellar")


func _practice_hit(target: Target) -> bool:
	var hits: Array[Hit.Result] = []
	var watch := func(_target: Target, result: Hit.Result) -> void: hits.append(result)
	_game.actor.melee.resolved.connect(watch)
	var point := await _pick(target, [1.12, 0.8, 0.5])
	if point != Vector2.INF:
		await _press(point)
	else:
		_check(false, "Practice target is pickable through the viewport")
	for tick in 360:
		if not hits.is_empty():
			break
		_advance(1)
	_game.actor.melee.resolved.disconnect(watch)
	return _check(not hits.is_empty() and hits[0].attack_id == &"practice_sword",
		"An actual practice command resolves with the authored practice attack")


func _fixed_tracks(clip: Animation, two: bool, all_enabled := false) -> bool:
	var enabled := {".L": 0, ".R": 0}
	var disabled := enabled.duplicate()
	for index in clip.get_track_count():
		var track := clip.track_get_path(index)
		if track.get_subname_count() == 0:
			continue
		var bone := String(track.get_subname(0))
		if bone.trim_suffix(".L").trim_suffix(".R") not in ["UpperArm", "Forearm", "Hand"]:
			continue
		var side := bone.right(2)
		if clip.track_is_enabled(index):
			enabled[side] += 1
		else:
			disabled[side] += 1
	return (enabled[".L"] > 0 and enabled[".R"] > 0 and disabled[".L"] == 0 and disabled[".R"] == 0) if all_enabled \
		else (disabled[".L"] > 0 and enabled[".L"] == 0
			and (disabled[".R"] > 0 and enabled[".R"] == 0 if two else disabled[".R"] == 0 and enabled[".R"] > 0))


func _preview() -> bool:
	var problem := _game.manager.visit_map(&"equipment")
	if not _check(problem.is_empty(), "Leave practice for the ordinary fitting Anvil %s" % problem):
		return false
	await _frames()
	if not _game.hud.fitting_prompt.visible:
		var station: Target = _game.yard.targets_by_id.get(&"fitting_station")
		if station:
			var screen := await _pick(station, [0.8, 0.5, 0.3])
			if screen != Vector2.INF:
				Inputs.hover(root, screen)
				await _frames()
	if not _check(_game.hud.fitting_prompt.visible, "The mounted fitting Anvil offers its on-screen prompt"):
		return false
	await _button(_game.hud.fitting_prompt)
	if not _check(await _settle() and paused and _game.hud.equipment_preview != null, "Open the separate fitting preview"):
		return false
	var picker := _game.hud.equipment_preview
	var before := _game.manager.snapshot()
	var worn_mesh := _tunic().mesh
	var head: OptionButton = picker.slots["Headgear"]
	await _button(head)
	var popup := head.get_popup()
	if not _check(popup.visible, "Open the native preview headgear menu"):
		return false
	var point := Vector2(popup.position) + Vector2(popup.size.x / 2.0, popup.size.y * 4.5 / head.item_count)
	Inputs.click(root, point)
	await _frames()
	_check(head.selected == 4 and _game.manager.snapshot() == before and _tunic().mesh == worn_mesh,
		"Changing the preview outfit leaves real equipment, backpack and model untouched")
	await _key(KEY_ESCAPE)
	return _check(not paused and not _game.hud.equipment_preview and _game.manager.snapshot() == before
		and _tunic().mesh == worn_mesh, "Closing Anvil keeps the live outfit and all owners")


func _furniture(kind: int, action: StringName, morph: StringName) -> void:
	for placement in _game.yard.definition.placements:
		if placement.kind != kind or not Rect2i(-14, -1, 7, 5).has_point(placement.tile):
			continue
		var target: Target = _game.yard.targets_by_id.get(placement.id)
		if not target or not _game.actor.interact(target, action):
			continue
		var armor := _tunic()
		var fitted := armor.mesh
		var original := _owners()
		var blend := armor.find_blend_shape_by_name(morph)
		if _check(await _settle() and _game.actor.resting == target and armor.visible and armor.mesh == fitted
				and _game.equipment.meshes.is_empty() and blend >= 0 and armor.get_blend_shape_value(blend) == 1.0
				and _owners() == original, "%s keeps the fitted armor morph and stows the held weapon" % action):
			_check(_game.actor.interact(target, &"Stand up") and await _settle() and not _game.actor.resting
				and _game.equipment.meshes.size() == 1 and _owners() == original,
				"Standing restores the active grip without changing owners")
		return
	_check(false, "Find a reachable cottage fixture for %s" % action)


func _character() -> bool:
	await _button(_game.hud.character)
	var panel := _game.hud.character_panel
	var strength := panel.get_node("%Attributes/strength/Value") as Label
	var armor := panel.get_node("%Vitals/armor/Value") as Label
	var visible := panel.visible and strength.text == "25" and armor.text == "12"
	await _button(panel.close)
	return visible


func _passage(id: StringName, action: StringName, map: StringName) -> bool:
	var target: Target = _game.yard.targets_by_id.get(id)
	if not target or not _game.actor.interact(target, action):
		return false
	for tick in 1800:
		_advance(1)
		if _game.yard.definition.map_id == map:
			await _frames()
			return true
		if tick % 8 == 0:
			OS.delay_usec(1000)
			await process_frame
	return false


func _restart_check() -> void:
	var saved := {}
	var stats := _game.manager.session.stats
	if not _check(_game.phase == Game.Phase.PLAYING and _game.yard.definition.map_id == &"ashwick_cellar"
			and Snapshot.read(_game.saves.current_path, saved).is_empty() and _game.manager.snapshot() == saved,
			"A fresh process resumes the exact cellar checkpoint"):
		return
	_check(_worn(&"body") == PLATE and _worn(&"main_hand") == LONG and _worn(&"off_hand") == LONG
		and _owned_once(LONG) and _owned_once(SWORD) and _owned_once(SHIELD)
		and _vitals() == Vector4(100, 120, 50, 70) and stats.effective(&"armor") == 12
		and _tunic().visible and _game.equipment.meshes.size() == 1 and await _character(),
		"Fresh process rebuilds the exact fitted owner, attributes and vitals once")
	var owners := _owners()
	_check(await _passage(&"stairs", &"Exit", &"ashwick") and _game.walk.tile == _game.yard.entrances[&"cellar_return"]
		and _owners() == owners and _game.equipment.meshes.size() == 1 and await _character(),
		"Returning from the restored cellar keeps the same equipment")
	var armor := _tunic()
	await _button(_ui.backpack)
	var held := await _unequip(&"main_hand")
	var body := await _unequip(&"body")
	_check(held and body and _game.equipment.meshes.is_empty() and not armor.visible and _owned_once(LONG)
		and _owned_once(PLATE), "Explicit removal restores bare hands and the base outfit after restarting")


func _read_in_new_process() -> void:
	var path := _folder.path_join("restart.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", path, "--fixed-fps", "60", "--quit-after", "10000", "--script",
		get_script().resource_path, "--", "restart", _folder])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if not _check(pid > 0, "Launch a fresh Godot process for the cellar save"):
		return
	var deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		OS.delay_msec(10)
	var timed_out := OS.is_process_running(pid)
	if timed_out:
		OS.kill(pid)
	var log := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var code := -1 if timed_out else OS.get_process_exit_code(pid)
	var result := Results.new(log, code)
	for raw in log.split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("FAIL "):
			_check(line.begins_with("PASS "), line.substr(5))
	for diagnostic in result.diagnostics:
		print("Restart diagnostic: ", diagnostic)
	_check(not timed_out and result.error.is_empty(), "The fresh process exits cleanly (%s)" %
		("timeout" if timed_out else result.error if not result.error.is_empty() else "exit 0"))


func _drag_item(id: StringName, slot: StringName, compatible: bool) -> bool:
	var index := _bag_index(id)
	if not _check(index >= 0, "Find carried copy %s" % id):
		return false
	var target: Button = _ui.gear_grid.buttons[slot]
	var before := _state()
	var point := target.get_global_rect().get_center()
	await _begin_drag(_ui.bag.slot_rect(index).get_center(), point)
	_check(_state() == before and target.theme_type_variation == (&"GearTarget" if compatible else &"GearRefusal"),
		"Drag to %s marks compatibility before ownership changes" % slot)
	await _end_drag(point)
	if compatible:
		return _check(_worn(slot) == id and _bag_index(id) < 0 and _owned_once(id), "Release equips %s in one place" % id)
	return _check(_state() == before and _owned_once(id) and "does not fit" in _ui.detail.text,
		"Wrong-slot release rejects the whole transaction without moving the player")


func _begin_drag(from: Vector2, dest: Vector2) -> void:
	if _touch:
		Inputs.touch(root, from, true)
	else:
		Inputs.mouse_button(root, from, MOUSE_BUTTON_LEFT, true)
	await process_frame
	var previous := from
	for step in range(1, 5):
		var point := from.lerp(dest, float(step) / 4.0)
		if _touch:
			var move := InputEventScreenDrag.new()
			move.position = point
			move.relative = point - previous
			move.screen_relative = move.relative
			root.push_input(move, true)
		else:
			var move := InputEventMouseMotion.new()
			move.position = point
			move.global_position = point
			move.relative = point - previous
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(move, true)
		previous = point
		await process_frame


func _end_drag(point: Vector2) -> void:
	if _touch:
		Inputs.touch(root, point, false)
	else:
		Inputs.mouse_button(root, point, MOUSE_BUTTON_LEFT, false)
	await _frames()


func _equip_ring(id: StringName, second: bool) -> bool:
	if not await _choose_ring(id):
		return false
	await _button(_ui.ring_two if second else _ui.ring_one)
	return _check(_worn(&"ring_2" if second else &"ring_1") == id and _bag_index(id) < 0 and _owned_once(id),
		"Explicit Equip chooses one owner for %s" % id)


func _choose_ring(id: StringName) -> bool:
	if not await _inspect(id):
		return false
	await _button(_ui.equip_button)
	return _ui.ring_one.is_visible_in_tree() and _ui.ring_two.is_visible_in_tree()


func _unequip(slot: StringName) -> bool:
	var id := _worn(slot)
	await _button(_ui.gear_grid.buttons[slot])
	if not _check(_ui.equip_button.is_visible_in_tree() and _ui.equip_button.text == "Unequip" and _fits(_ui.equip_button),
			"Worn %s exposes a reachable Unequip" % slot):
		return false
	await _button(_ui.equip_button)
	return _check(_worn(slot).is_empty() and _bag_index(id) >= 0 and _owned_once(id), "Unequip %s returns one copy to Bag" % slot)


func _inspect(id: StringName) -> bool:
	var index := _bag_index(id)
	if not _check(index >= 0, "Find %s for inspection" % id):
		return false
	var point := _ui.bag.slot_rect(index).get_center()
	if _touch:
		await _hold(point)
	else:
		Inputs.click(root, point, MOUSE_BUTTON_RIGHT)
		await _frames()
	return _check(_ui.equip_button.is_visible_in_tree() and _fits(_ui.equip_button)
		and _ui.get("_selected_id") == id, "%s exposes a reachable Equip for %s" %
		["Native hold" if _touch else "Right-click", id])


func _hold(point: Vector2) -> void:
	Inputs.touch(root, point, true)
	await create_timer(0.53).timeout
	Inputs.touch(root, point, false)
	await _frames()


func _pick(target: Target, heights: Array) -> Vector2:
	await physics_frame
	for height: float in heights:
		var pos := target.center
		var point := _game.camera.unproject_position(Vector3(pos.x, _game.ground.height_at(pos) + height, pos.y))
		var hit := _game._pick(point)
		if root.get_visible_rect().has_point(point) and hit and hit.primary == target:
			return point
	return Vector2.INF


func _advance(count: int) -> void:
	for tick in count:
		_game.manager.stream()
		_game.manager.advance(STEP)
	_game._previous_position = _game.walk.position
	_game._place_player(_game.walk.position)


func _settle() -> bool:
	for batch in 150:
		_advance(8)
		await process_frame
		if not _game.walk.is_moving() and not _game.actor.passage:
			await _frames()
			return true
	return false


func _tunic() -> MeshInstance3D:
	return _game.figure.get_node("Model/Rig/Skeleton3D/Tunic") as MeshInstance3D


func _gear_ready() -> bool:
	return (_tunic().visible and _game.equipment.meshes.size() == 2 and _worn(&"body") == PLATE
		and _worn(&"main_hand") == SWORD and _worn(&"off_hand") == SHIELD and _owned_once(PLATE)
		and _owned_once(SWORD) and _owned_once(SHIELD) and _game.manager.session.stats.effective(&"armor") == 17)


func _worn(slot: StringName) -> StringName:
	var copy := _game.manager.session.stats.equipped(slot)
	return &"" if copy.is_empty() else copy[2].instance_id


func _bag_index(id: StringName) -> int:
	for index in _game.items.bag.capacity:
		if _game.items.bag.instance_at(index).get("instance_id") == id:
			return index
	return -1


func _owned_once(id: StringName) -> bool:
	var copies := _game.items.bag.snapshot() + _game.manager.session.stats.loadout().values()
	var owners := 0
	for copy in copies:
		if copy is Array and copy.size() == 3 and copy[2].instance_id == id:
			owners += 1
	return owners == 1


func _owners() -> Array:
	return [_game.items.bag.snapshot(), _game.manager.session.stats.loadout()]


func _vitals() -> Vector4:
	var pools := _game.manager.session.pools
	return Vector4(pools.health, pools.max_health, pools.mana, pools.max_mana)


func _state() -> Array:
	var stats := _game.manager.session.stats
	return _owners() + [_vitals(), stats.effective(&"armor"), stats.effective(&"strength"),
		_game.actor.location.key(), _game.actor.destination.key()]


func _button(control: Control) -> void:
	if control and control.is_visible_in_tree():
		await _press(control.get_global_rect().get_center())


func _press(point: Vector2) -> void:
	if _touch:
		for down in [true, false]:
			var event := InputEventScreenTouch.new()
			event.position = point
			event.pressed = down
			Input.parse_input_event(event)
			await process_frame
	else:
		Inputs.click(root, point)
	await _frames()


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
	await _frames()


func _windows_fit() -> bool:
	return _ui.bag.visible and _ui.inventory.visible and _fits(_ui.close) and _fits(_ui.inventory_close) \
		and _fits(_ui.bag) and _fits(_ui.inventory)


func _fits(control: Control) -> bool:
	return root.get_visible_rect().grow(0.5).encloses(control.get_global_rect())


func _frames() -> void:
	for frame in 4:
		await process_frame


func _clean() -> void:
	var profile := _folder.path_join("profile")
	if DirAccess.dir_exists_absolute(profile):
		for file in DirAccess.get_files_at(profile):
			DirAccess.remove_absolute(profile.path_join(file))
		DirAccess.remove_absolute(profile)
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return condition
