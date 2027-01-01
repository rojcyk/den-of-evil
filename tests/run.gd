extends SceneTree
## godot --headless --script res://tests/run.gd [-- terrain inventory]

const SuiteResult := preload("res://tests/suite_result.gd")
const TEST_DIR := "res://tests"
const SUFFIX := "_test.gd"
const TIMEOUT_SECONDS := 120

var _passed := 0
var _failed := 0


func _initialize() -> void:
	var start := Time.get_ticks_msec()
	var suites := PackedStringArray()
	for file in DirAccess.get_files_at(TEST_DIR):
		if file.ends_with(SUFFIX):
			suites.append(file.trim_suffix(SUFFIX))
	if suites.is_empty():
		printerr("No suites found in %s/*%s" % [TEST_DIR, SUFFIX])
		quit(1)
		return

	var requested := OS.get_cmdline_user_args()
	for suite in requested:
		if not suites.has(suite):
			printerr("Unknown suite '%s'. Available suites are %s." % [suite, ", ".join(suites)])
			quit(1)
			return

	# Let Godot refresh stale imports once before loading any project scenes.
	if not _run_child("Import", ["--import"]):
		printerr("Import failed. No suites ran.")
		quit(1)
		return

	var successes := 0
	var failures := PackedStringArray()
	for suite in suites:
		if not requested.is_empty() and not requested.has(suite):
			continue
		var script := TEST_DIR.path_join(suite + SUFFIX)
		# UI assertions use the source language on every machine. Locale tests switch in-process.
		if _run_child(suite, ["--language", "en", "--fixed-fps", "60", "--script", script]):
			successes += 1
		else:
			failures.append(suite)

	print("Suites: %d passed, %d failed in %.2fs" % [
		successes, failures.size(), (Time.get_ticks_msec() - start) / 1000.0])
	print("Checks: %d passed, %d failed" % [_passed, _failed])
	if not failures.is_empty():
		printerr("Failed suites: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)


func _run_child(label: String, options: PackedStringArray) -> bool:
	# Each suite owns a separate SceneTree, including its own quit() and exit code.
	var log_file := FileAccess.create_temp(FileAccess.WRITE, "den-tests", ".log", true)
	if not log_file:
		printerr("FAIL %s could not create a temporary log" % label)
		return false
	var path := log_file.get_path_absolute()
	log_file.close()
	var args := PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", path])
	args.append_array(options)

	print("Running ", label)
	var start := Time.get_ticks_msec()
	var pid := OS.create_process(OS.get_executable_path(), args)
	var timed_out := false
	while pid > 0 and OS.is_process_running(pid):
		if Time.get_ticks_msec() - start >= TIMEOUT_SECONDS * 1000:
			var status := OS.kill(pid)
			if status != OK:
				printerr("Could not stop %s (PID %d): %s" % [label, pid, error_string(status)])
			timed_out = true
			break
		OS.delay_msec(10)

	var exit_code := OS.get_process_exit_code(pid) if pid > 0 and not timed_out else -1
	var output := _collect_log(path, pid if timed_out else -1)
	var is_import := options.has("--import")
	var result := SuiteResult.new(output, exit_code, is_import)
	if pid <= 0:
		result.error = "Could not start Godot"
	elif timed_out:
		result.error = "Timed out after %ds" % TIMEOUT_SECONDS
	elif is_import and result.error.is_empty():
		result.error = _cached_import_error("res://")
	if not is_import:
		_passed += result.passed
		_failed += result.failed

	var elapsed := (Time.get_ticks_msec() - start) / 1000.0
	if not result.error.is_empty():
		printerr("FAIL %s (%.2fs) %s" % [label, elapsed, result.error])
		if not result.diagnostics.is_empty():
			printerr("\n".join(result.diagnostics))
		return false
	for line in result.diagnostics:
		if line.strip_edges().begins_with("WARNING:"):
			printerr(line)
	var checks := "" if is_import else " — %d passed" % result.passed
	print("PASS %s (%.2fs)%s" % [label, elapsed, checks])
	return true


func _collect_log(path: String, stopping_pid: int) -> String:
	# Windows can keep the log locked briefly after a killed PID stops reporting as running.
	var deadline := Time.get_ticks_msec() + 2000
	var output := ""
	while Time.get_ticks_msec() < deadline:
		if stopping_pid <= 0 or not OS.is_process_running(stopping_pid):
			var log_file := FileAccess.open(path, FileAccess.READ)
			if log_file:
				output = log_file.get_as_text()
				log_file.close()
				if DirAccess.remove_absolute(path) == OK:
					return output
		OS.delay_msec(20)
	printerr("Could not collect and remove the temporary log at ", path)
	return output


func _cached_import_error(directory: String) -> String:
	# Godot can skip a previously failed import when its source hasn't changed.
	var dir := DirAccess.open(directory)
	if not dir:
		return "Cannot inspect %s: %s" % [directory, error_string(DirAccess.get_open_error())]
	if FileAccess.file_exists(directory.path_join(".gdignore")):
		return ""
	for file in dir.get_files():
		if not file.ends_with(".import"):
			continue
		var path := directory.path_join(file)
		var config := ConfigFile.new()
		var status := config.load(path)
		if status != OK:
			return "Cannot read %s: %s" % [path, error_string(status)]
		if not config.get_value("remap", "valid", true):
			return "Fix and reimport %s. Godot marked its last import invalid." % path.trim_suffix(".import")
	for child in dir.get_directories():
		var child_path := directory.path_join(child)
		if child.begins_with(".") or dir.is_link(child_path):
			continue
		var problem := _cached_import_error(child_path)
		if not problem.is_empty():
			return problem
	return ""
