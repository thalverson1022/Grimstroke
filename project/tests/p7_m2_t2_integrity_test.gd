extends SceneTree
var failed := false
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed = true
		push_error("FAILED: " + label)
func put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "explicit isolated namespace")
	if failed:
		quit(1)
		return
	var state = root.get_node("BuildState")
	check(SaveSystem.delete_save(), "initialize synthetic release")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(SaveSystem.save_run(state), "initial committed generation")
	var stale = SaveSystem.detached_candidate(state)
	state.gold = 41
	check(SaveSystem.save_run(state), "newer committed generation")
	var committed := FileAccess.get_file_as_string(SaveSystem.save_path)
	stale.gold = 999
	check(not SaveSystem.save_run(stale) and FileAccess.get_file_as_string(SaveSystem.save_path) == committed, "stale snapshot cannot overwrite newer wallet/revision")
	stale.free()
	var future := '{"save_version":999,"sentinel":"preserve"}'
	put(SaveSystem.save_path + ".tmp", future)
	check(not SaveSystem.recover_previous_generation() and FileAccess.get_file_as_string(SaveSystem.save_path + ".tmp") == future, "recovery protects unknown future candidate")
	check(not SaveSystem.save_run(state) and FileAccess.get_file_as_string(SaveSystem.save_path) == committed, "future candidate blocks ordinary writes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path + ".tmp"))
	var backup := FileAccess.get_file_as_string(SaveSystem.save_path + ".bak")
	put(SaveSystem.save_path + ".bak", future)
	check(not SaveSystem.save_run(state) and FileAccess.get_file_as_string(SaveSystem.save_path + ".bak") == future, "future backup preserved")
	put(SaveSystem.save_path + ".bak", backup)
	var malformed_route: Dictionary = StrictSaveJson.read(committed).data
	malformed_route.generated_active_contract = {"schema_version": {}}
	var malformed_bytes := JSON.stringify(malformed_route)
	put(SaveSystem.save_path + ".bak", malformed_bytes)
	check(not SaveSystem.save_run(state) and FileAccess.get_file_as_string(SaveSystem.save_path + ".bak") == malformed_bytes, "malformed nested backup rejected without decoder crash or deletion")
	put(SaveSystem.save_path + ".bak", backup)
	var data: Dictionary = StrictSaveJson.read(committed).data
	data.equipped_weapon.instance_id = []
	put(SaveSystem.save_path, JSON.stringify(data))
	var before_gold: int = state.gold
	check(not SaveSystem.has_save(), "malformed item rejected by read-only probe")
	check(SaveSystem.load_run_result(state).status != "loaded" and state.gold == before_gold, "malformed item load leaves live wallet unchanged")
	put(SaveSystem.save_path, committed)
	var practice := TrainingRoomState.new()
	practice.practice_save_path = SaveSystem.save_path
	check(not PracticeSaveSystem.save_setup(practice, true) and PracticeSaveSystem.load_setup(practice).status == "failed" and FileAccess.get_file_as_string(SaveSystem.save_path) == committed, "Practice cannot override Adventure path")
	practice.practice_save_path = SaveSystem.save_path.get_base_dir().path_join("outside.json")
	check(not PracticeSaveSystem.save_setup(practice, true) and not FileAccess.file_exists(practice.practice_save_path), "Practice cannot write an unconfigured path")
	var practice_path := PracticeSaveSystem.save_path
	PracticeSaveSystem.save_path = SaveSystem.save_path + ".recovery"
	check(not Phase7AdventureBoundary.paths_valid() and not SaveSystem.delete_save() and FileAccess.get_file_as_string(SaveSystem.save_path) == committed, "recovery suffix cannot alias a protected mode")
	PracticeSaveSystem.save_path = practice_path
	print("Phase7 M2 T2 integrity: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
