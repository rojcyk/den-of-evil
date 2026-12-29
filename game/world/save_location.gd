extends RefCounted
## A game and each map preview remember their own last chosen save folder.
## Keep this beside the original folder so moving that folder cannot move
## the reference, and saving display preferences cannot overwrite it.

const CheckpointStore := preload("res://game/world/checkpoint_store.gd")
const READ_ERROR := "Cannot read the saved folder location. Check storage and permissions."
const WRITE_ERROR := "Game saved, but the new folder could not be remembered for next time."

var default_directory := ""
var _selected := ""
var _returning_to_original := false


func resolve(store: CheckpointStore) -> String:
	if _returning_to_original:
		use_original(store)
		return ""
	_selected = _read_directory()
	if _selected.is_empty():
		return READ_ERROR
	store.directory = _selected
	# An alternate folder always had a published save when we chose it.
	# An empty or disconnected drive must not start a new game.
	store.require_existing = using_alternate()
	return ""


func using_alternate() -> bool:
	return not _returning_to_original and _selected != default_directory


func use_original(store: CheckpointStore) -> void:
	# Keep the reference until the player has a working original session,
	# including any recovery prompt needed by the original save.
	_returning_to_original = true
	store.directory = default_directory
	store.require_existing = false


func finish_resume() -> String:
	if not _returning_to_original:
		return ""
	var current := _read_directory()
	if current != default_directory:
		var path := default_directory + ".location"
		var previous := path + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".previous"
		# A previously unreadable reference may be readable again on Retry.
		# Only a known, different selection proves a conflicting change.
		if (not _selected.is_empty() and current != _selected) or not FileAccess.file_exists(path) \
				or DirAccess.rename_absolute(path, previous) != OK:
			return "Original folder loaded. Could not update the save location."
	_selected = default_directory
	_returning_to_original = false
	return ""


func check_current() -> String:
	if _returning_to_original and not finish_resume().is_empty():
		return "Cannot switch back to the original folder. Check permissions."
	var directory := _read_directory()
	if directory.is_empty():
		return READ_ERROR
	if directory != _selected:
		return "Another game changed the save location. Check the folder or save elsewhere."
	return ""


func _read_directory() -> String:
	var path := default_directory + ".location"
	if not FileAccess.file_exists(path):
		return "" if DirAccess.dir_exists_absolute(path) else default_directory
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 65536:
		return ""
	var directory := file.get_as_text()
	if not directory.is_absolute_path() or directory.contains("://") \
			or not directory.get_file().begins_with(CheckpointStore.ALTERNATE_PREFIX):
		return ""
	return directory


func remember(directory: String) -> String:
	# Publish only after the new checkpoint has been verified. A full drive
	# must not truncate an existing reference or report a normal exit.
	var path := default_directory + ".location"
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return WRITE_ERROR
	var pending := path + ".%d.pending" % OS.get_process_id()
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if not file:
		return WRITE_ERROR
	var written := file.store_string(directory)
	file.close()
	if not written or FileAccess.get_file_as_string(pending) != directory \
			or DirAccess.rename_absolute(pending, path) != OK:
		DirAccess.remove_absolute(pending)
		return WRITE_ERROR
	if _read_directory() != directory:
		return WRITE_ERROR
	_selected = directory
	_returning_to_original = false
	return ""
