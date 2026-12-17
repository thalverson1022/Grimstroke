extends "res://tests/p7_m8_t9_earned_probe.gd"
## Advance a genuine earned checkpoint to the tier before the selected fights.


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid() \
			or not report_dir.begins_with("res://reports/") or userdata.to_lower() != (appdata + "/Grimstroke").to_lower():
		quit(2)
		return
	state = root.get_node("BuildState")
	series = _new_series()
	policy = "optimized"
	case_name = "flat_gate_earned"
	var source := OS.get_environment("M8_FLAT_SOURCE")
	if not _check(source.begins_with("res://reports/"), "isolated earned source"): quit(1); return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	if not _check(parsed.error.is_empty() and parsed.data is Dictionary, "read earned save"): quit(1); return
	parsed.data.suspension = SaveSystem.SUSPENSION
	_write_json(SaveSystem.save_path, parsed.data)
	if not _check(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(), "load earned save"): quit(1); return
	primary = state.selected_trees[0].id.get_slice(".", 1)
	var target := int(OS.get_environment("M8_FLAT_EARNED_TARGET"))
	if target == 0: target = 9
	var start: int = state.completed_contract_count
	var thief_control := OS.get_environment("M8_FLAT_THIEF_CONTROL") == "1" and target == 9 and primary == "thief"
	if not _check((thief_control or (primary != "thief" and state.selected_trees[1].id != "tree.thief"))
			and start < target and target in [9, 14, 24]
			and state.earned_talent_points == mini(45, 6 + 3 * start), "non-Thief earned source"): quit(1); return
	series.initial = _snapshot()
	while state.completed_contract_count < target and state.phase7.status == "alive":
		if not _planned_contract(false): break
		print("Earned through C", state.completed_contract_count)
	var earned: bool = state.completed_contract_count == target
	if earned:
		_allocate()
		if not _check(state.earned_talent_points == mini(45, 6 + 3 * target)
				and state.can_visit_town(), "earn exact pre-encounter budget"): quit(1); return
		_write_json(report_dir.path_join("earned_c%d.json" % target), SaveSystem._serialize(state))
	series.final = _snapshot()
	series["earned_c%d" % target] = earned
	series.source_sha256 = FileAccess.get_sha256(source)
	_write_json(report_dir.path_join("journey.json"), series)
	if internal_errors == 0: print("PASS: native progression recorded, checkpoint earned=", earned)
	quit(1 if internal_errors else 0)
