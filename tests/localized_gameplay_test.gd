extends SceneTree
## Exercise translated gameplay and save feedback with a catalog held in memory.

const Game := preload("res://game/main.gd")
const Main := preload("res://game/main.tscn")
const Inputs := preload("res://tests/viewport_input.gd")
const AudioFixture := preload("res://tests/audio_fixture.gd")
const Samples := preload("res://game/items/sword_samples.gd")
const Waypoint := preload("res://game/world/waypoint.gd")
const Target := preload("res://game/world/interactable.gd")
const Location := preload("res://game/world/world_location.gd")
const PORTRAIT := Vector2i(320, 568)
const LANDSCAPE := Vector2i(568, 320)
const SAVE_ERROR := "Could not read the saved folder location. Check that the folder is available and you have permission to open it. Then try saving again."
const INTERRUPTED := "The latest save was interrupted before the game could finish writing it."
const DAMAGED := "The newest checkpoint is damaged or incomplete."
const RECOVERY := "Load the most recent checkpoint we could verify?\n\n"
const WAYPOINT_AUDIO := [
	"res://game/audio/ashwick/waypoint_hum.ogg",
	"res://game/audio/interaction/waypoint_activate.ogg",
]

var _game: Game
var _profile: String
var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var original := TranslationServer.get_locale()
	var translation := _install_catalog()
	_profile = "user://localized-gameplay-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if _check(DirAccess.make_dir_absolute(_profile) == OK, "Isolate the translated game's preferences and saves"):
		await _mount()
		if _check(_game.phase == Game.Phase.PLAYING, "Start a translated Ashwick session"):
			await _choose_waypoint()
			await _inspect_gear()
			await _check_save_and_recovery()
		if _game:
			await _unmount()
		_clean()
	TranslationServer.set_locale(original)
	TranslationServer.remove_translation(translation)
	_check(await AudioFixture.wait_for_release(self, AudioFixture.ASHWICK_AMBIENCE + WAYPOINT_AUDIO),
		"Release world audio after closing the isolated session")
	print("Localized gameplay tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _install_catalog() -> Translation:
	var translation := Translation.new()
	translation.locale = "qaa" # Private-use language code.
	var messages := {
		"Waypoint": "Roadstone", "Activate": "Kindle", "{action} {target}": "{target} · {action}",
		"Loot bag": "Kit pouch", "Examine": "Inspect", "Bag": "Pack", "Inventory": "Worn gear",
		"Iron sword": "Forged blade", "Weapon": "Armament", "{item} · {category}": "{category} · {item}",
		"Main hand": "Primary hand", "{min}–{max} damage · {rate} attacks/s": "{rate} attacks/s · {min}–{max} damage",
		"Strength": "Might", "Requires {value} {stat}": "{stat} needed: {value}",
		"{stat} required {required}, available {available}": "{available} available, {required} needed for {stat}",
		"Equip": "Wear", "{current} / {maximum}": "{maximum} max · {current} left",
		"Elevation {height}": "Altitude: {height}", "Save failed": "Saving could not finish",
		"Cannot read the saved folder location. Check storage and permissions.": SAVE_ERROR,
		"Retry": "Try saving again", "Save elsewhere…": "Choose another folder…", "Quit without saving": "Exit without saving",
		"Return to game": "Resume the game", "Saving was interrupted.": INTERRUPTED,
		"Incomplete or damaged checkpoint.": DAMAGED,
		"{problem}\nLoad the last verified save?": RECOVERY + "{problem}", "Recover save": "Recover a save",
	}
	for message in messages:
		translation.add_message(message, messages[message])
	TranslationServer.add_translation(translation)
	TranslationServer.set_locale(translation.locale)
	return translation


func _choose_waypoint() -> void:
	var waypoint := _game.yard.targets_by_id.get(&"waypoint") as Waypoint
	var pouch := _game.world.spawn_loot(_game.actor.location, [[&"coins", 3]])
	if not _check(waypoint and pouch, "Place a loot bag beside the authored waypoint in the test session"):
		return
	await _settle()
	var center := _game.player.global_position
	var point := Vector2.INF
	for offset in [Vector3.ZERO, Vector3(0.25, 0, 0), Vector3(-0.25, 0, 0), Vector3(0, 0, 0.25)]:
		var screen := _game.camera.unproject_position(center + offset)
		var pick := _game._pick(screen)
		if pick and waypoint in pick.targets and pouch in pick.targets:
			point = screen
			break
	if not _check(point != Vector2.INF, "The camera picks the overlapping waypoint and loot bag"):
		return
	Inputs.click(root, point, MOUSE_BUTTON_RIGHT)
	await _settle()
	var menu := _game.hud.action_menu
	var kindle: Button
	var captions: Array[String] = []
	for button: Button in menu.find_children("*", "Button", true, false):
		captions.append(button.text)
		if button.text == "Roadstone · Kindle":
			kindle = button
	if not _check(menu.visible and kindle and "Kit pouch · Inspect" in captions,
			"The action menu shows reordered captions for the two targets"):
		return
	var commands: Array = []
	menu.chosen.connect(func(target: Target, action: StringName, location: Location) -> void:
		commands.append([target.placement_id, action, location.key()]))
	_click(kindle)
	await _settle()
	_check(commands == [[&"waypoint", &"Activate", _game.actor.location.key()]]
		and waypoint.active and pouch.contents.quantity_at(0) == 3,
		"Choosing the translated waypoint verb activates only the authored waypoint")


func _inspect_gear() -> void:
	var bag := _game.items.bag
	var id := Samples.IRON_SWORD.id
	if not _check(bag.add_instance(id, Samples.KNOWN) and bag.add_instance(id, Samples.UNIDENTIFIED),
			"Put one known and one unidentified sword in the test bag"):
		return
	var stored := bag.snapshot()
	var items := _game.hud.items
	_click(items.backpack)
	await _settle()
	Inputs.click(root, items.bag.slot_rect(0).get_center(), MOUSE_BUTTON_RIGHT)
	await _settle()
	_check(items.detail.is_visible_in_tree() and items.detail.text.begins_with("Armament · Forged blade")
		and "Primary hand" in items.values.text and "1.0 attacks/s · 12–20 damage" in items.values.text
		and "Might needed: 25" in items.values.text and items.equip_button.text == "Wear",
		"Inspection translates and reorders the gear category, slot, speed and requirement")
	_click(items.equip_button)
	await _settle()
	_check("10 available, 25 needed for Might" in items.detail.text and bag.snapshot() == stored
		and _game.manager.session.stats.equipped(&"main_hand").is_empty(),
		"A translated equip refusal preserves the original item and empty hand")
	_game.manager.session.pools.damage(3.0)
	_check(_game.hud.vitals.health_value.text == "100 max · 97 left",
		"Reordered vitals keep the actual current and maximum values")


func _check_save_and_recovery() -> void:
	if not _check(_game.saves.commit(_game.manager).is_empty(), "Save one verified checkpoint before inducing a failure"):
		return
	var checkpoint := _game.saves.current_path
	var bytes := FileAccess.get_file_as_bytes(checkpoint)
	var records := _game.items.bag.snapshot()
	var pointer := _game.saves.directory + ".location"
	if not _check(DirAccess.make_dir_absolute(pointer) == OK, "Obstruct the isolated save-folder reference"):
		return
	await _resize(PORTRAIT)
	_click(_game.hud.gear)
	await _settle()
	_click(_game.hud.save_exit)
	await _settle()
	_check(_game.phase == Game.Phase.SAVE_FAILED and _game.hud.save_message.text == SAVE_ERROR
		and _game.hud.save_primary.text == "Try saving again" and FileAccess.get_file_as_bytes(checkpoint) == bytes,
		"Save and Exit localizes the folder failure and preserves the verified checkpoint")
	_check(_save_failure_fits(true), "A long translated save title wraps above every action in portrait")
	await _resize(LANDSCAPE)
	_check(_save_failure_fits(false), "A long translated save dialog and its actions fit short landscape")
	_click(_game.hud.save_secondary)
	await _settle()
	_check(_game.phase == Game.Phase.PLAYING and _game.items.bag.snapshot() == records,
		"Resume from the translated error without losing progress")
	DirAccess.remove_absolute(pointer)
	await _unmount()

	var saves := _profile.path_join("checkpoints")
	var pending := saves.path_join("checkpoint-0000000000000002.pending")
	if not _check(_write_invalid_generation(pending), "Stage an interrupted save after the verified checkpoint"):
		return
	await _mount(false)
	await _resize(PORTRAIT)
	_check(_game.phase == Game.Phase.LOAD_FAILED and _game.saves.recovery_path == checkpoint
		and _game.hud.save_message.text == RECOVERY + INTERRUPTED and _game.hud.save_primary.text == "Recover a save"
		and not _game.hud.save_secondary.is_visible_in_tree() and not _game.actor
		and (_game.elevation.text.is_empty() or not _game.elevation.is_visible_in_tree()),
		"Mobile-style startup offers translated recovery without Quit or an elevation placeholder")
	_click(_game.hud.save_primary)
	await _settle()
	_check(_game.phase == Game.Phase.PLAYING and _game.elevation.text == "Altitude: +0.00"
		and _game.items.bag.snapshot() == records and FileAccess.get_file_as_bytes(checkpoint) == bytes,
		"Recover restores exact item IDs and hidden rolls, then shows the translated elevation")
	await _unmount()

	var damaged := saves.path_join("checkpoint-0000000000000003.save")
	if not _check(_write_invalid_generation(damaged), "Stage a damaged published save after the interrupted one"):
		return
	await _mount(false)
	_check(_game.phase == Game.Phase.LOAD_FAILED and _game.saves.recovery_path == checkpoint
		and _game.hud.save_message.text == RECOVERY + DAMAGED and FileAccess.get_file_as_bytes(checkpoint) == bytes,
		"Startup explains damaged and interrupted saves differently and leaves the good copy intact")


func _save_failure_fits(wraps: bool) -> bool:
	var hud := _game.hud
	var title: Label = hud.get_node("Settings/Rows/Header/Drag/Title")
	var bounds := hud.panel.get_global_rect()
	if (not root.get_visible_rect().encloses(bounds) or title.text != "Saving could not finish"
			or (wraps and title.get_line_count() < 2)):
		return false
	var controls: Array[Control] = [
		title, hud.save_message, hud.save_primary, hud.save_secondary, hud.save_elsewhere, hud.quit_without_saving,
	]
	for control in controls:
		if not control.is_visible_in_tree() or not bounds.encloses(control.get_global_rect()):
			return false
	return title.get_global_rect().end.y <= hud.save_message.get_global_rect().position.y


func _mount(can_quit := true) -> void:
	_game = Main.instantiate() as Game
	_game.saves.directory = _profile.path_join("checkpoints")
	_game.get_node("HUD").settings_path = _profile.path_join("settings.cfg")
	_game.autosave_interval = 0.0
	_game.can_quit = can_quit
	root.size = Vector2i(1280, 720)
	root.add_child(_game)
	await _settle()


func _unmount() -> void:
	_game.queue_free()
	await _settle()
	_game = null
	paused = false


func _resize(dimensions: Vector2i) -> void:
	root.min_size = Vector2i.ZERO
	root.size = dimensions
	await _settle()


func _click(control: Control) -> void:
	Inputs.click(root, control.get_global_rect().get_center())


func _settle() -> void:
	for frame in 8:
		await process_frame


func _write_invalid_generation(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_string("incomplete")


func _clean() -> void:
	var saves := _profile.path_join("checkpoints")
	for file in DirAccess.get_files_at(saves):
		DirAccess.remove_absolute(saves.path_join(file))
	DirAccess.remove_absolute(saves)
	DirAccess.remove_absolute(saves + ".location")
	for file in DirAccess.get_files_at(_profile):
		DirAccess.remove_absolute(_profile.path_join(file))
	DirAccess.remove_absolute(_profile)


func _check(passed: bool, label: String) -> bool:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
	return passed
