extends SceneTree
## Ship the notices from the same Godot version that exported the game.


func _initialize() -> void:
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if not output:
		push_error("Cannot write the Godot license file.")
		quit(1)
		return
	output.store_line("Godot Engine " + Engine.get_version_info().string)
	output.store_line(Engine.get_license_text())
	for component in Engine.get_copyright_info():
		output.store_line("\n" + component.name)
		for part in component.parts:
			output.store_line("Files: " + ", ".join(part.files))
			for holder in part.copyright:
				output.store_line("Copyright " + holder)
			output.store_line("License: " + part.license)
	var licenses := Engine.get_license_info()
	for name in licenses:
		output.store_line("\n" + name + "\n" + licenses[name])
	output.flush()
	quit(0 if output.get_error() == OK else 1)
