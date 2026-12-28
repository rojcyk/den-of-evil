extends RefCounted
## Godot can report script errors and still exit successfully. Check the log too.

var passed := 0
var failed := 0
var error := ""
var diagnostics := PackedStringArray()


func _init(output: String, exit_code: int, is_import := false) -> void:
	var colors := RegEx.create_from_string("\\x1b\\[[0-9;]*m")
	var summary := RegEx.create_from_string("^.+ tests: ([0-9]+) passed, ([0-9]+) failed$")
	var reports: Array[RegExMatch] = []
	for raw in colors.sub(output, "", true).split("\n", false):
		var line := raw.strip_edges()
		if line.begins_with("PASS ") or line.begins_with("PASS: "):
			passed += 1
			continue
		var marker := line.get_slice(" ", 0).trim_suffix(":")
		if marker == "FAIL" or line.begins_with("ERROR: FAIL: "):
			failed += 1
		elif line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR:") or line.begins_with("SHADER ERROR:"):
			error = "Godot reported an error"
		elif marker == "SKIP" or marker == "SKIPPED":
			error = "A check was skipped"
		else:
			var report := summary.search(line)
			if report:
				reports.append(report)
				continue
		if not line.is_empty() and not line.begins_with("Godot Engine v"):
			diagnostics.append(raw)

	if exit_code != 0:
		error = "Godot exited with code %d" % exit_code
	elif output.strip_edges().is_empty():
		error = "Godot produced no output"
	elif failed > 0:
		error = "Failed checks: %d" % failed
	elif is_import or not error.is_empty():
		return
	elif reports.size() != 1:
		error = "Expected one test summary, found %d" % reports.size()
	elif passed == 0:
		error = "No checks passed"
	elif reports[0].get_string(1).to_int() != passed or reports[0].get_string(2).to_int() != failed:
		error = "Check records disagree with '%s'" % reports[0].get_string()
