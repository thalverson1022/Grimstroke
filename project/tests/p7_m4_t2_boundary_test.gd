extends "res://tests/p7_explicit_suspend_test.gd"

func erase_fixture(path: String) -> void:
	if FileAccess.file_exists(path): check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "remove synthetic fixture")

func restore_schema_one_items(data: Dictionary) -> void:
	var entries: Array = []
	for field in Phase7AdventureState.EQUIPMENT:
		if data.get(field) != null: entries.append(data[field])
	for field in ["inventory", "shop_offers", "pending_reward_choices"]:
		entries.append_array(data[field])
	for entry in entries:
		entry.item_schema = 1
		entry.item_history.erase("next_slot")
		entry.item_history.erase("retired_slots")
		for affix in entry.affixes:
			affix.range_revision = 1
			affix.range_id = "baseline"
			affix.forge_range_id = ""

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated release paths")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "fresh synthetic stock")
	var old := SaveSystem._serialize(state)
	old.save_version = 6
	old.ruleset = "grimstroke.phase7.1"
	restore_schema_one_items(old)
	old.erase("town_services")
	old.erase("town_upgrade_offers")
	for slot in old.town_shop_slots: slot.erase("offer_id")
	for potion in old.town_potion_offers: potion.erase("sold")
	var marker := Phase7AdventureBoundary.marker_path
	put(marker, JSON.stringify({"phase7_adventure_epoch": 1}))
	var sentinels := [PracticeSaveSystem.save_path, PracticeSaveSystem.core_save_path, SevenSlotSaveBoundary.marker_path, SaveSystem.save_path.get_base_dir().path_join("settings.cfg")]
	for path in sentinels: put(path, "preserve-" + path.get_file())
	for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]: put(SaveSystem.save_path + suffix, JSON.stringify(old))
	var primary := FileAccess.get_file_as_string(SaveSystem.save_path)
	check(not SaveSystem.has_save() and FileAccess.get_file_as_string(SaveSystem.save_path) == primary, "read-only probe never loads or retires pre-M4")
	put(SaveSystem.save_path + ".recovery", '{"save_version":999}')
	check(not Phase7AdventureBoundary.initialize() and FileAccess.get_file_as_string(SaveSystem.save_path) == primary and FileAccess.file_exists(SaveSystem.save_path + ".tmp"), "future companion blocks entire preflight")
	put(SaveSystem.save_path + ".recovery", JSON.stringify(old))
	Phase7AdventureBoundary.remove_override = func(path): return ERR_FILE_CANT_WRITE if path.ends_with(".bak") else DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(not Phase7AdventureBoundary.initialize() and FileAccess.file_exists(SaveSystem.save_path) and not Phase7AdventureBoundary.is_ready(), "partial cleanup cannot mark release complete")
	Phase7AdventureBoundary.remove_override = Callable()
	Phase7AdventureBoundary.marker_write_override = func(_path): return false
	check(not Phase7AdventureBoundary.initialize() and no_generations() and not Phase7AdventureBoundary.is_ready(), "marker failure remains retryable after cleanup")
	check(not SaveSystem.suspend_run(state), "unfinished boundary blocks new suspension")
	Phase7AdventureBoundary.marker_write_override = Callable()
	check(Phase7AdventureBoundary.initialize() and Phase7AdventureBoundary.is_ready(), "retry completes release boundary")
	check(SaveSystem.suspend_run(state), "new current suspension")
	var current := FileAccess.get_file_as_string(SaveSystem.save_path)
	for suffix in [".tmp", ".bak", ".recovery", ".recovery.failed"]: put(SaveSystem.save_path + suffix, current)
	for marker_text in ["broken", JSON.stringify({"phase7_adventure_epoch": 1})]:
		put(marker, marker_text)
		check(Phase7AdventureBoundary.initialize(), "repair release marker")
		for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]: check(FileAccess.get_file_as_string(SaveSystem.save_path + suffix) == current, "current generation protected during marker repair")
	erase_fixture(marker)
	check(Phase7AdventureBoundary.initialize() and FileAccess.get_file_as_string(SaveSystem.save_path) == current, "missing marker preserves current suspension")
	check(SaveSystem.resume_run_result(state).status == "loaded" and no_generations(), "current suspension resumes and consumes all copies")
	# Retire old ended and unclaimed-result shapes as well as active saves.
	for status in ["failed", "alive"]:
		erase_fixture(marker)
		var fixture := old.duplicate(true)
		if status == "failed":
			fixture.phase7.status = "failed"
			fixture.phase7.location = "ended"
			fixture.phase7.lives = 0
		else:
			fixture.phase7.location = "result"
			fixture.phase7.result = {"schema": 1, "attempt_id": fixture.phase7.run_id + "/attempt/1", "outcome": "win", "summary": "pending"}
		put(SaveSystem.save_path, JSON.stringify(fixture))
		check(Phase7AdventureBoundary.initialize() and no_generations(), "retire recognizable pre-M4 " + status)
	for text in ["broken", '{"save_version":6,"ruleset":"grimstroke.phase7.1"}', '{"save_version":6,"save_version":7}']:
		erase_fixture(marker)
		put(SaveSystem.save_path, text)
		check(not Phase7AdventureBoundary.initialize() and FileAccess.get_file_as_string(SaveSystem.save_path) == text, "preserve unidentified or duplicate-key data")
		erase_fixture(SaveSystem.save_path)
	check(Phase7AdventureBoundary.initialize(), "restore clean boundary")
	erase_fixture(marker)
	put(SaveSystem.save_path, "unidentified explicitly replaced Adventure")
	Phase7AdventureBoundary.marker_write_override = func(_path): return false
	check(not SaveSystem.delete_save() and FileAccess.get_file_as_string(SaveSystem.save_path) == "unidentified explicitly replaced Adventure", "confirmed replacement retains primary on marker failure")
	Phase7AdventureBoundary.marker_write_override = Callable()
	check(SaveSystem.delete_save() and no_generations() and Phase7AdventureBoundary.is_ready(), "confirmed replacement can retire unidentified primary")
	for path in sentinels: check(FileAccess.get_file_as_string(path) == "preserve-" + path.get_file(), "Practice settings and shared marker unchanged")
	print("M4 T2 boundary: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
