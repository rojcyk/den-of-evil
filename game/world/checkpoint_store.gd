extends RefCounted
## An immutable file per generation keeps the last good save usable even
## across a crash during publication. Pending files never resume silently.

const WorldManager := preload("res://game/world/world_manager.gd")
const PREFIX := "checkpoint-"
const FORMAT := PREFIX + "%016d"
const LAST_GENERATION := 9999999999999999
const FOLDER_ERROR := "Cannot access the save folder. Check storage and permissions."

var directory := ""
var current_path := ""
var recovery_path := ""
var can_start_new := false
var start_failed := false
var _files: Array[String] = []
var _skipped: Array[String] = []
var _ready := false
var _saving := false
var _verified_arrival: Array = []


func resume(manager: WorldManager) -> String:
	if _saving or _ready:
		return "A game is already active."
	recovery_path = ""
	can_start_new = false
	start_failed = false
	_skipped.clear()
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
			current_path = newest
			_verified_arrival = manager.verified_arrival()
			_ready = true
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
		current_path = recovery_path
		_verified_arrival = manager.verified_arrival()
	else:
		return _start(manager)
	recovery_path = ""
	_ready = true
	return ""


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


func _commit(manager: WorldManager) -> String:
	var found: Array[String] = []
	var problem := _scan(found)
	if not problem.is_empty():
		return problem
	if found != _files:
		return "The save folder changed outside this game. Restore it before retrying."
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return FOLDER_ERROR
	var generation := 0 if found.is_empty() else _number(found.front())
	if generation >= LAST_GENERATION:
		return "No more save numbers are available."
	# A rejected arrival can still have valid metadata. Remember that it
	# failed before publishing a newer save, even across future launches.
	for path in _skipped:
		var marker := path + ".keep"
		if not FileAccess.file_exists(marker):
			var file := FileAccess.open(marker, FileAccess.WRITE)
			if not file:
				return FOLDER_ERROR
			file.close()
			if not FileAccess.file_exists(marker):
				return FOLDER_ERROR
	var base := FORMAT % (generation + 1)
	var pending := directory.path_join(base + ".pending")
	var destination := directory.path_join(base + ".save")
	problem = _write(manager, pending)
	if problem.is_empty():
		problem = manager.verify_checkpoint(pending, [], true)
	if problem.is_empty() and _publish(pending, destination) != OK:
		problem = "Cannot finish saving. Check storage and permissions."
	if not problem.is_empty():
		# A live retry must never confuse its own failed attempt with a
		# concurrent write. Never reuse that path if cleanup failed.
		if FileAccess.file_exists(pending) and DirAccess.remove_absolute(pending) != OK:
			_files.push_front(pending.get_file())
		return problem

	# Only prune generations older than a still-verified backup. A newer
	# file skipped during recovery might now be readable or fully written.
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
	current_path = destination
	_skipped.clear()
	_verified_arrival = manager.verified_arrival()
	return ""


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
		if FileAccess.file_exists(directory) or not _files.is_empty():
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
	if found.is_empty() and not _files.is_empty():
		return "The existing save files are missing. Check the save folder."
	return ""


static func _number(name: String) -> int:
	return name.get_basename().trim_prefix(PREFIX).to_int()
