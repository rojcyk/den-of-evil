extends RefCounted
## An immutable file per generation keeps the last good save usable even
## across a crash during publication. Pending files never resume silently.

const WorldManager := preload("res://game/world/world_manager.gd")
const Items := preload("res://game/items/catalog.gd")
const PREFIX := "checkpoint-"
const FORMAT := PREFIX + "%016d"
const LAST_GENERATION := 9999999999999999
const FOLDER_ERROR := "Cannot access the save folder. Check storage and permissions."
const ALTERNATE_PREFIX := "Den of Evil "

var directory := ""
var require_existing := false
var current_path := ""
var recovery_path := ""
var can_start_new := false
var start_failed := false
var _files: Array[String] = []
var _skipped: Array[String] = []
var _ready := false
var _saving := false
var _verified_arrival: Array = []
var _writer := Thread.new()
var _published := ""


func resume(manager: WorldManager) -> String:
	if _saving or _ready:
		return "A game is already active."
	recovery_path = ""
	can_start_new = false
	start_failed = false
	_skipped.clear()
	# An incomplete item index would make valid inventories fail recovery.
	if not Items.load_error.is_empty():
		push_warning(Items.load_error)
		return "The item catalog is invalid. No save files were opened."
	var found: Array[String] = []
	var problem := _scan(found)
	if not problem.is_empty():
		return problem
	_files = found
	if _files.is_empty():
		return _start(manager)
	var newest := directory.path_join(_files.front())
	if newest.ends_with(".save"):
		problem = manager.load_snapshot(newest)
		if problem.is_empty():
			_loaded(manager, newest)
			return ""
	else:
		problem = "Saving was interrupted."
	_skipped.append(newest)

	# Prefer a published checkpoint over any interrupted attempt. A first
	# ever save may have finished writing but missed its final rename.
	for extension in ["save", "pending"]:
		for name in _files:
			if name.get_extension() != extension:
				continue
			var path := directory.path_join(name)
			if path == newest and extension == "save":
				continue
			if manager.load_snapshot(path, true).is_empty():
				_skipped.erase(path)
				recovery_path = path
				return problem
			if path != newest:
				_skipped.append(path)
	# A temporarily unreadable file might still be a complete game. Offer
	# Retry until all candidates could be checked, even if none was usable.
	for name in _files:
		if not FileAccess.open(directory.path_join(name), FileAccess.READ):
			return "Cannot read the save files. Check storage and permissions."
	can_start_new = true
	return problem


func recover(manager: WorldManager) -> String:
	if _ready or _saving or (recovery_path.is_empty() and not can_start_new):
		return "No recovery is available."
	if not recovery_path.is_empty():
		var problem := manager.load_snapshot(recovery_path)
		if not problem.is_empty():
			# The candidate changed after the player saw the prompt.
			# A retry must scan again before offering another recovery.
			recovery_path = ""
			return problem
		_loaded(manager, recovery_path)
	else:
		return _start(manager)
	recovery_path = ""
	return ""


func _loaded(manager: WorldManager, path: String) -> void:
	current_path = path
	_verified_arrival = manager.verified_arrival()
	_ready = true
	# Save the marker on the next commit, never while checking or loading.
	if manager.relocated_on_load or manager.changes.migrated_on_load:
		_skipped.append(path)


func _start(manager: WorldManager) -> String:
	var problem := "" if manager.world else manager.start()
	start_failed = not problem.is_empty()
	if not start_failed:
		can_start_new = false
		_ready = true
	return problem


func commit(manager: WorldManager) -> String:
	if not _ready or _saving:
		return "The game is not ready to save."
	_saving = true
	var problem := _commit(manager)
	_saving = false
	return problem


## One writer owns the file list and backup information until joined.
## Only the main thread exposes the new path to the rest of the game.
func start_autosave(checkpoint: WorldManager.Checkpoint) -> String:
	if not _ready or _saving:
		return "The game is not ready to save."
	_saving = true
	_published = ""
	if _writer.start(_commit.bind(checkpoint), Thread.PRIORITY_LOW) != OK:
		_saving = false
		return "Could not start saving."
	return ""


func autosave_pending() -> bool:
	return _writer.is_alive()


func finish_autosave() -> String:
	if not _writer.is_started():
		return ""
	var result: Variant = _writer.wait_to_finish()
	_saving = false
	if not result is String:
		return "Could not finish saving."
	if result.is_empty():
		current_path = _published
	return result


func commit_elsewhere(manager: WorldManager, parent_folder: String) -> String:
	if not _ready or _saving:
		return "The game is not ready to save."
	if not parent_folder.is_absolute_path() or not DirAccess.dir_exists_absolute(parent_folder):
		return FOLDER_ERROR
	# Never adopt or clean up checkpoints already in the selected folder.
	var timestamp := Time.get_datetime_string_from_system(false, true).replace(":", "-")
	var suffix := Crypto.new().generate_random_bytes(4).hex_encode()
	var target := parent_folder.path_join(ALTERNATE_PREFIX + timestamp + " " + suffix)
	if DirAccess.make_dir_absolute(target) != OK:
		return "Cannot create a save folder here. Choose another location."
	_saving = true
	var base := target.path_join(FORMAT % 1)
	var problem := _write_verified(manager, base)
	_saving = false
	if not problem.is_empty():
		DirAccess.remove_absolute(target) # Only removes the folder if empty.
		return problem
	directory = target
	require_existing = true
	current_path = base + ".save"
	_files.assign([current_path.get_file()])
	_skipped.clear()
	_verified_arrival = manager.verified_arrival()
	return ""


# Manual saves use the paused manager. Autosaves supply its detached Checkpoint.
func _commit(manager: Object) -> String:
	var found: Array[String] = []
	var problem := _scan(found)
	if not problem.is_empty():
		return problem
	if found != _files:
		return "The save folder changed. Restore the original files before retrying."
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return FOLDER_ERROR
	var generation := 0 if found.is_empty() else _number(found.front())
	if generation >= LAST_GENERATION:
		return "No more save numbers are available."
	# Rejected arrivals and migration sources may still pass verification.
	# Protect them across future launches before publishing a newer save.
	for path in _skipped:
		var marker := path + ".keep"
		if not FileAccess.file_exists(marker):
			var file := FileAccess.open(marker, FileAccess.WRITE)
			if not file:
				return FOLDER_ERROR
			file.close()
			if not FileAccess.file_exists(marker):
				return FOLDER_ERROR
	var base := directory.path_join(FORMAT % (generation + 1))
	problem = _write_verified(manager, base)
	if not problem.is_empty():
		return problem

	# Only prune generations older than a still-verified backup. A newer
	# file skipped during recovery might now be readable or fully written.
	var destination := base + ".save"
	_files.push_front(destination.get_file())
	if not _verified_arrival.is_empty() and manager.verify_checkpoint(current_path, _verified_arrival).is_empty():
		var backup := _number(current_path.get_file())
		for name in found:
			if _number(name) >= backup:
				continue
			var path := directory.path_join(name)
			if FileAccess.file_exists(path + ".keep"):
				continue
			if manager.verify_checkpoint(path).is_empty() and DirAccess.remove_absolute(path) == OK:
				_files.erase(name)
	if manager is WorldManager.Checkpoint:
		_published = destination
	else:
		current_path = destination
	_skipped.clear()
	_verified_arrival = manager.verified_arrival()
	return ""


func _write_verified(manager: Object, base: String) -> String:
	var pending := base + ".pending"
	var destination := base + ".save"
	if FileAccess.file_exists(pending) or FileAccess.file_exists(destination):
		return "Another game is saving here. Try a different folder."
	var problem: String = manager.write_snapshot(pending) if manager is WorldManager.Checkpoint else _write(manager, pending)
	if problem.is_empty():
		problem = manager.verify_checkpoint(pending, [], true)
	if problem.is_empty() and _publish(pending, destination) != OK:
		problem = "Cannot finish saving. Check storage and permissions."
	if not problem.is_empty() and FileAccess.file_exists(pending):
		# A live retry must never confuse its own failed attempt with a
		# concurrent write. Never reuse that path if cleanup failed.
		if DirAccess.remove_absolute(pending) != OK and pending.get_base_dir() == directory:
			_files.push_front(pending.get_file())
	return problem


func _write(manager: WorldManager, path: String) -> String:
	return manager.write_snapshot(path)


func _publish(pending: String, destination: String) -> Error:
	if FileAccess.file_exists(destination):
		return ERR_ALREADY_EXISTS
	return DirAccess.rename_absolute(pending, destination)


func _scan(found: Array[String]) -> String:
	if directory.is_empty():
		return FOLDER_ERROR
	if not DirAccess.dir_exists_absolute(directory):
		if FileAccess.file_exists(directory) or require_existing or not _files.is_empty():
			return FOLDER_ERROR
		return ""
	var folder := DirAccess.open(directory)
	if not folder or folder.list_dir_begin() != OK:
		return FOLDER_ERROR
	var name := folder.get_next()
	while not name.is_empty():
		if name.begins_with(PREFIX) and name.get_extension() in ["save", "pending"]:
			var generation := _number(name)
			if folder.current_is_dir() or generation <= 0 or generation > LAST_GENERATION \
					or name.get_basename() != FORMAT % generation:
				return "The save folder contains an unrecognized checkpoint."
			found.append(name)
		name = folder.get_next()
	found.sort()
	found.reverse()
	if found.is_empty() and (require_existing or not _files.is_empty()):
		return "The existing save files are missing. Check the save folder."
	return ""


static func _number(name: String) -> int:
	return name.get_basename().trim_prefix(PREFIX).to_int()
