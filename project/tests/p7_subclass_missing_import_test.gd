extends "res://tests/p7_subclass_pointer_test.gd"
## Reproduce Project Manager launching after new artwork but before import.
func run() -> void:
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not ProjectSettings.globalize_path("res://").contains("grimstroke_p7_"):
		push_error("Missing-import fixture requires a disposable project/profile.")
		quit(1)
		return
	for filename in ["Shop_Background.jpg", "blacksmith_backgroud.jpg", "alchemist_background.jpg", "Catherdral_background.jpg", "weapon_master_background.jpg"]:
		var metadata := ConfigFile.new()
		check(metadata.load("res://assets/backgrounds/" + filename + ".import") == OK, "load disposable import metadata")
		var generated: String = metadata.get_value("remap", "path", "")
		check(generated.begins_with("res://.godot/imported/") and generated.ends_with(".ctex"), "bounded disposable texture path")
		if failed:
			quit(1)
			return
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(generated)) == OK, "remove generated texture to reproduce missing import")
	await super.run()
