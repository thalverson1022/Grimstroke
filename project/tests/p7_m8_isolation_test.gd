extends SceneTree
## Environment smoke check only; no Adventure is created or resolved.

var checks := 0
var failed := false

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failed = true
		push_error("FAILED: " + label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var localdata := OS.get_environment("LOCALAPPDATA").replace("\\", "/").simplify_path()
	check(actual.to_lower() == (appdata + "/Grimstroke").to_lower(), "actual redirected user root")
	check(appdata != localdata and appdata.get_base_dir() == localdata.get_base_dir(), "separate redirected appdata directories")
	check(appdata.get_base_dir().get_base_dir() == ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/").get_base_dir(), "profile and project share disposable root")
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "Adventure override installed")
	check(PracticeSaveSystem.save_path != PracticeSaveSystem.DEFAULT_PATH, "Practice override installed")
	check(PracticeSaveSystem.core_save_path != PracticeSaveSystem.CORE_PATH, "Practice core override installed")
	check(Phase7AdventureBoundary.paths_valid(), "Phase 7 paths are distinct and colocated")
	check(not SevenSlotSaveBoundary.paths().is_empty(), "legacy boundary accepts isolated namespace")
	var paths := [SaveSystem.save_path, PracticeSaveSystem.save_path, PracticeSaveSystem.core_save_path,
		SevenSlotSaveBoundary.legacy_path, SevenSlotSaveBoundary.marker_path,
		Phase7AdventureBoundary.old_adventure_path, Phase7AdventureBoundary.marker_path]
	var seen := {}
	for path in paths:
		var absolute := ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path()
		check(absolute.begins_with(ProjectSettings.globalize_path("res://reports/").replace("\\", "/")), "synthetic path confined to copied reports")
		check(not seen.has(absolute.to_lower()), "unique synthetic path")
		check(not FileAccess.file_exists(path), "fresh synthetic path")
		seen[absolute.to_lower()] = true
		print("ISOLATED_SYNTHETIC_PATH=", absolute)
	# Never write anything until every root and path check has succeeded.
	if failed:
		quit(1)
		return
	for index in paths.size():
		var file := FileAccess.open(paths[index], FileAccess.WRITE)
		check(file != null, "synthetic write opens")
		if file == null:
			quit(1)
			return
		file.store_string("isolation-probe-" + str(index))
		file.close()
	for index in paths.size():
		check(FileAccess.get_file_as_string(paths[index]) == "isolation-probe-" + str(index), "synthetic readback remains distinct")
	print("ENGINE_VERSION=", Engine.get_version_info().string)
	print("ISOLATION_CHECKS=", checks)
	if not failed:
		print("PASS: isolated roots and seven distinct synthetic paths; no gameplay executed")
	quit(1 if failed else 0)
