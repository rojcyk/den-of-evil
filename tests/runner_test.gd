extends SceneTree
## Run with Godot --headless --path . --script res://tests/runner_test.gd.

const SuiteResult := preload("res://tests/suite_result.gd")
const COMPLETE := "PASS One check ran\nFixture tests: 1 passed, 0 failed\n"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	var clean := SuiteResult.new(
		"Godot Engine v4.8\r\n\u001b[92mPASS Can examine a failed action\u001b[0m\r\n"
		+ "PASS: Reports errors in inventory\r\nFixture tests: 2 passed, 0 failed\r\n", 0)
	_check(clean.error.is_empty() and clean.passed == 2 and clean.failed == 0,
		"Both success formats work with Windows line endings, ANSI colors and descriptive text")

	var partial := SuiteResult.new("PASS First check\nFAIL: Second check\nFixture tests: 1 passed, 1 failed\n", 0)
	_check(not partial.error.is_empty() and partial.passed == 1 and partial.failed == 1,
		"A failed check counts as a failure even if its process exits successfully")

	_expect_failure(COMPLETE, 7, "A nonzero process exit fails the suite after a clean summary")
	_expect_failure(COMPLETE + "ERROR: Failed to release a resource\n", 0,
		"A late Godot error fails the suite")
	_expect_failure("PASS One check ran\nERROR: Example tests: 1 passed, 0 failed\n", 0,
		"A Godot error cannot serve as the test summary")
	_expect_failure("\u001b[91mSCRIPT ERROR: Invalid call\u001b[0m\n" + COMPLETE, 0,
		"A colorized script error fails the suite")
	_expect_failure("PASS One check ran\n", 0, "A partial run without a summary fails")
	_expect_failure("Fixture tests: 0 passed, 0 failed\n", 0, "A suite that ran zero checks fails")
	_expect_failure("Fixture tests: 1 passed, 0 failed\n", 0, "A summary alone does not count as a run")
	_expect_failure(COMPLETE + "Fixture tests: 1 passed, 0 failed\n", 0, "A duplicate summary fails")
	_expect_failure("PASS First check\nFixture tests: 2 passed, 0 failed\n", 0,
		"A summary cannot report more successes than the output")
	_expect_failure(COMPLETE + "FAIL A hidden failure\n", 0,
		"A passing summary cannot hide a failed check")
	_expect_failure(COMPLETE + "SKIP An unchecked case\n", 0,
		"A passing summary cannot hide a skipped check")
	_expect_failure(COMPLETE + "SKIPPED: An unchecked case\n", 0,
		"A passing summary cannot hide a SKIPPED record")

	var imported := SuiteResult.new("Godot Engine v4.8\n[ DONE ] import\n", 0, true)
	_check(imported.error.is_empty(), "A successful import needs no test summary")
	_expect_failure("ERROR: Failed to import a resource\n", 0,
		"An import error fails even if Godot exits successfully", true)
	_expect_failure("", 0, "A successful exit without import output fails", true)
	_expect_failure("", 1, "An import with a nonzero process exit fails", true)

	print("Runner tests: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _expect_failure(output: String, exit_code: int, description: String, is_import := false) -> void:
	var result := SuiteResult.new(output, exit_code, is_import)
	_check(not result.error.is_empty(), description)


func _check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("PASS ", description)
	else:
		_failed += 1
		printerr("FAIL ", description)
