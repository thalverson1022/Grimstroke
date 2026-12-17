extends "res://tests/p7_m4_t2_boundary_test.gd"
## The isolated runner supplies distinct throwaway paths for every save mode.

const COMPANIONS := [".tmp", ".bak", ".recovery", ".recovery.failed"]

func run() -> void:
	var isolated := SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
	check(isolated, "isolated M5 release paths")
	if not isolated:
		quit(1)
		return
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "populate stock with synthetic schema-1 items")
	var old := SaveSystem._serialize(state)
	old.save_version = 7
	old.ruleset = "grimstroke.phase7.m4"
	# Preserve the historical M4 shape when this release-boundary regression
	# constructs its synthetic fixture under the newer M6 writer.
	old.phase7.schema = 2
	for field in Phase7AdventureState.M6_FIELDS: old.phase7.erase(field)
	old.suspension = SaveSystem.SUSPENSION
	old.gold = 97531
	restore_schema_one_items(old)
	var old_text := JSON.stringify(old)
	var save := SaveSystem.save_path
	var marker := Phase7AdventureBoundary.marker_path
	var old_marker := JSON.stringify({"phase7_adventure_epoch": 2})
	var sentinels := [PracticeSaveSystem.save_path, PracticeSaveSystem.core_save_path, SevenSlotSaveBoundary.marker_path,
		save.get_base_dir().path_join("audio_settings.cfg"), save + ".unrecognized"]
	for path in sentinels: put(path, "preserve-" + path.get_file())
	var early := {"save_version": 1, "gold": 123, "run_phase": 1, "selected_trees": [], "selected_talents": [], "inventory": []}
	for field in Phase7AdventureState.EQUIPMENT: early[field] = null
	var early_paths := [Phase7AdventureBoundary.old_adventure_path + ".recovery.failed", Phase7AdventureBoundary.legacy_path]
	for path in early_paths: put(path, JSON.stringify(early))
	put(marker, old_marker)
	for suffix in [""] + COMPANIONS: put(save + suffix, old_text)
	check(not SaveSystem.has_save() and SaveSystem.has_saved_file(), "M4 suspension cannot resume and still counts as a saved file")
	check(FileAccess.get_file_as_string(save) == old_text and FileAccess.get_file_as_string(marker) == old_marker, "title probe leaves legacy generation and marker intact")
	var malformed := old.duplicate(true)
	malformed.shop_offers[0].affixes[0].slot_token = "foreign/affix/0"
	var future := old.duplicate(true)
	future.save_version = 99
	var nested_future := old.duplicate(true)
	nested_future.generated_active_contract = {"schema_version": 99}
	for evidence in ["broken", JSON.stringify(malformed), JSON.stringify(future), JSON.stringify(nested_future)]:
		put(save + ".recovery", evidence)
		check(not Phase7AdventureBoundary.initialize() and FileAccess.get_file_as_string(save + ".recovery") == evidence, "preserve damaged or future Adventure evidence")
		check(FileAccess.get_file_as_string(save) == old_text and FileAccess.get_file_as_string(save + ".tmp") == old_text, "failed preflight retires no generation")
	put(save + ".recovery", old_text)
	var future_marker := JSON.stringify({"phase7_adventure_epoch": 99})
	put(marker + ".tmp", future_marker)
	check(not Phase7AdventureBoundary.initialize() and FileAccess.get_file_as_string(marker + ".tmp") == future_marker, "preserve interrupted future bookkeeping")
	erase_fixture(marker + ".tmp")
	Phase7AdventureBoundary.remove_override = func(path): return ERR_FILE_CANT_WRITE if path == save + ".bak" else DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(not Phase7AdventureBoundary.initialize() and not FileAccess.file_exists(save + ".tmp") and FileAccess.get_file_as_string(save) == old_text, "partial cleanup leaves primary for retry")
	check(FileAccess.get_file_as_string(marker) == old_marker and not Phase7AdventureBoundary.is_ready(), "partial cleanup leaves old epoch in place")
	for path in early_paths: check(not FileAccess.file_exists(path), "retire recognizable original Adventure path or companion")
	Phase7AdventureBoundary.remove_override = Callable()
	Phase7AdventureBoundary.marker_write_override = func(_path): return false
	check(not Phase7AdventureBoundary.initialize() and no_generations() and not Phase7AdventureBoundary.is_ready(), "marker write failure remains retryable after M4 retirement")
	check(not SaveSystem.suspend_run(state), "incomplete release bookkeeping blocks Save & Quit")
	Phase7AdventureBoundary.marker_write_override = Callable()
	check(Phase7AdventureBoundary.initialize() and Phase7AdventureBoundary.is_ready(), "retry marks M5 ready")
	check(StrictSaveJson.read(FileAccess.get_file_as_string(marker)).data == {"phase7_adventure_epoch": Phase7AdventureBoundary.RELEASE_EPOCH}, "write the current release epoch")
	check(not SaveSystem.has_saved_file() and state.gold != old.gold, "retirement imports no M4 run progress")
	check(SaveSystem.suspend_run(state), "write a current M6 suspension")
	var current := FileAccess.get_file_as_string(save)
	var envelope: Dictionary = StrictSaveJson.read(current).data
	check(envelope.save_version == SaveSystem.SAVE_VERSION and envelope.ruleset == SaveSystem.RULESET, "current writer uses the release envelope")
	for suffix in COMPANIONS: put(save + suffix, current)
	put(marker, "corrupt epoch")
	Phase7AdventureBoundary.marker_write_override = func(_path): return false
	check(not Phase7AdventureBoundary.initialize(), "marker repair reports failure")
	_check_current_generations(save, current)
	Phase7AdventureBoundary.marker_write_override = Callable()
	check(Phase7AdventureBoundary.initialize(), "repair corrupt marker around current M6 generations")
	_check_current_generations(save, current)
	erase_fixture(marker)
	put(save + ".tmp", old_text)
	check(Phase7AdventureBoundary.initialize() and not FileAccess.file_exists(save + ".tmp"), "missing marker allows retirement of old companion beside a valid M6 save")
	put(save + ".tmp", current)
	_check_current_generations(save, current)
	check(SaveSystem.resume_run_result(state).status == "loaded" and no_generations(), "Resume consumes the current snapshot and its owned generations")
	check(not SaveSystem.has_save() and state.gold == envelope.gold, "Resume restores current wallet exactly once")
	put(marker, old_marker)
	put(save, old_text)
	Phase7AdventureBoundary.remove_override = func(_path): return ERR_FILE_CANT_WRITE
	check(not SaveSystem.delete_save() and not Phase7AdventureBoundary.is_ready(), "confirmed New Adventure cannot mark release ready before retiring a recognized M4 primary")
	check(FileAccess.get_file_as_string(save) == old_text, "failed confirmed retirement keeps the old primary for retry")
	Phase7AdventureBoundary.remove_override = Callable()
	check(SaveSystem.delete_save() and no_generations() and Phase7AdventureBoundary.is_ready(), "confirmed New Adventure retries old primary retirement")
	for path in sentinels: check(FileAccess.get_file_as_string(path) == "preserve-" + path.get_file(), "preserve " + path.get_file())
	print("M5 T2 release boundary: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func _check_current_generations(save: String, expected: String) -> void:
	for suffix in [""] + COMPANIONS:
		check(FileAccess.get_file_as_string(save + suffix) == expected, "preserve current generation " + (suffix if suffix != "" else "primary"))
