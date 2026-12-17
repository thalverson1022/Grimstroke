extends "res://tests/p7_m8_gormac_fork_probe.gd"
## Compare frozen basic and smart sequences across Ezmerelda's two defense and HP settings.

const EZMERELDA_MATRIX := {"live": [150000, 100], "lower_hp": [139750, 100],
	"higher_absorb": [150000, 250], "higher_absorb_lower_hp": [139750, 250]}


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(output.begins_with("res://reports/") and SaveSystem.save_path != SaveSystem.SAVE_PATH
			and Phase7AdventureBoundary.paths_valid() and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var source := OS.get_environment("M8_BOAR_GATE_SOURCE")
	var recorded_path := output.path_join("prior_fork.json")
	if not _require(source.begins_with("res://reports/"), "Use a staged earned checkpoint"): return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var recorded := StrictSaveJson.read(FileAccess.get_file_as_string(recorded_path))
	var source_hash := FileAccess.get_sha256(source)
	if not _require(parsed.error.is_empty() and recorded.error.is_empty() and recorded.data.seeds == FORK_SEEDS
			and recorded.data.source_sha256 == source_hash, "Use the exact previous build and seeds"): return
	parsed.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage archived Adventure"): return
	save.store_string(JSON.stringify(parsed.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(), "Load exact earned build"): return
	JourneyPolicy.allocate(state, "optimized")
	var snapshot := SaveSystem._serialize(state)
	var data: Dictionary = recorded.data
	var primary: String = state.selected_trees[0].id.get_slice(".", 1)
	if not _require(primary == data.primary and state.selected_trees[1].id == data.secondary
			and state.earned_talent_points == data.points and state.completed_contract_count == data.completed
			and state.gold == data.wallet and state.ranked_build.points_spent() == data.points,
			"Match the earlier run's earned budget, ranks, wallet and trees"): return
	var stats: PlayerStats = state.current_player_stats()
	var skills: Array[Skill] = state.unlocked_skills()
	var saved := StrictSaveJson.read(FileAccess.get_file_as_string(FIXTURES + "middle_" + primary + ".json"))
	if not _require(saved.error.is_empty(), "Read the saved basic sequence"): return
	var basic_ids: Array = saved.data.build.rotation_skill_ids
	var basic := _from_ids(basic_ids, skills)
	var smart: Array[Skill] = []
	for name: String in data.ezmerelda_macro:
		var matches := skills.filter(func(skill: Skill) -> bool: return skill.display_name == name)
		if not _require(matches.size() == 1, "Resolve the exact historical smart slot " + name): return
		smart.append(matches[0])
	if not _require(not basic.is_empty() and not smart.is_empty(), "Use two playable native macros"): return
	var live := Catalog.monster("ezmerelda")
	live.armor = 100
	if not _require(live.armor == 100 and live.block == 20.0
			and live.poison_resistance == 0.8 and live.cleanse_threshold == 10 and live.suppress == 1.0
			and Catalog.BASE_DURATION_MS == 60000, "Verify the encounter outside the HP and Absorb trial axes"): return
	var profiles := {}
	for key: String in EZMERELDA_MATRIX:
		var pair: Array = EZMERELDA_MATRIX[key]
		var foe := live.duplicate() as Monster
		foe.hp = pair[0]
		foe.absorb = pair[1]
		var basic_trials := _fork_trials(basic, stats, foe, [])
		var smart_trials := _fork_trials(smart, stats, foe, [])
		if not _require(basic_trials.size() == FORK_SEEDS.size() and smart_trials.size() == FORK_SEEDS.size(),
				"Complete paired no-potion trials"): return
		if key in ["live", "lower_hp"]:
			var previous_key := "live" if key == "live" else "hp_139750"
			if not _require(smart_trials == data.results[previous_key].none, "Reproduce the previous smart results at 100 Absorb"): return
		profiles[key] = {"hp": foe.hp, "absorb": foe.absorb, "basic": basic_trials, "smart": smart_trials}
	if not _require(SaveSystem._serialize(state) == snapshot and FileAccess.get_sha256(source) == source_hash,
			"Keep earned gear and talent ranks frozen"): return
	var report := FileAccess.open(output.path_join("absorb_comparison.json"), FileAccess.WRITE)
	if not _require(report != null, "Write the paired Ezmerelda matrix"): return
	report.store_string(JSON.stringify({"source_sha256": source_hash, "primary": primary, "secondary": data.secondary,
		"completed": data.completed, "points": data.points, "seeds": FORK_SEEDS, "prior_reproduced": true,
		"basic_requested_ids": basic_ids, "basic_active_ids": _skill_ids(basic), "basic_names": _skill_names(basic),
		"smart_ids": _skill_ids(smart), "smart_names": _skill_names(smart), "profiles": profiles}, "\t") + "\n")
	report.close()
	print("PASS: locked basic and reproduced smart macros at both HP and Absorb settings")
	quit()
