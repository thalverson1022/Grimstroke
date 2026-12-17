extends "res://tests/p7_m8_gormac_fork_probe.gd"
## Calibrate a Yeti-specific macro and compare it with the exact saved basic sequence.


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(output.begins_with("res://reports/") and SaveSystem.save_path != SaveSystem.SAVE_PATH
			and Phase7AdventureBoundary.paths_valid() and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var source := OS.get_environment("M8_BOAR_GATE_SOURCE")
	if not _require(source.begins_with("res://reports/"), "Use a staged earned checkpoint"): return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var fork := StrictSaveJson.read(FileAccess.get_file_as_string(output.path_join("prior_fork.json")))
	var source_hash := FileAccess.get_sha256(source)
	if not _require(parsed.error.is_empty() and fork.error.is_empty() and fork.data.source_sha256 == source_hash
			and fork.data.seeds == FORK_SEEDS, "Match the prior fork input and paired seeds"): return
	parsed.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage archived Adventure"): return
	save.store_string(JSON.stringify(parsed.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(), "Restore earned checkpoint"): return
	JourneyPolicy.allocate(state, "optimized")
	var snapshot := SaveSystem._serialize(state)
	var primary: String = state.selected_trees[0].id.get_slice(".", 1)
	if not _require(primary == fork.data.primary and state.selected_trees[1].id == fork.data.secondary
			and state.completed_contract_count == fork.data.completed and state.earned_talent_points == fork.data.points
			and state.gold == fork.data.wallet and state.ranked_build.points_spent() == fork.data.points,
			"Verify the same departure used for the fork study"): return
	stats = state.current_player_stats()
	unlocked = state.unlocked_skills()
	target = _archived_yeti_target()
	entry = Mountain.round_entry()
	if not _require(target.hp == 150000 and target.armor == 400 and target.poison_resistance == 0.6
			and target.block == 30.0 and target.absorb == 30.0 and target.slow == 1.0 and target.suppress == 1.0
			and Catalog.BASE_DURATION_MS == 60000, "Use the archived Yeti aura and profile"): return
	var fixture := StrictSaveJson.read(FileAccess.get_file_as_string(FIXTURES + "middle_" + primary + ".json"))
	if not _require(fixture.error.is_empty(), "Read the saved basic macro"): return
	var basic := _from_ids(fixture.data.build.rotation_skill_ids, unlocked)
	if not _require(_skill_ids(basic) == fixture.data.build.rotation_skill_ids, "Every saved basic slot is available"): return
	var anchors: Array[Array] = [basic, state.rotation.duplicate()]
	for previous: Array in [fork.data.gormac_macro, fork.data.ezmerelda_macro]:
		var bar: Array[Skill] = []
		for name: String in previous:
			var matches := unlocked.filter(func(skill: Skill) -> bool: return skill.display_name == name)
			if not _require(matches.size() == 1, "Resolve a legal prior smart slot"): return
			bar.append(matches[0])
		anchors.append(bar)
	var finalists := _build_shortlist(anchors)
	for row: Dictionary in finalists:
		var score := 0.0
		for combat_seed: int in ROAD_CALIBRATION:
			var result := _resolve(row.bar, combat_seed)
			assert(result.is_valid, "Valid Yeti calibration")
			score += result.dps
		row.score = score / ROAD_CALIBRATION.size()
	_sort(finalists)
	var chosen: Array[Skill] = finalists[0].bar
	var base_trials := _measure_yeti(basic)
	var smart_trials := base_trials if basic == chosen else _measure_yeti(chosen)
	if not _require(base_trials.size() == FORK_SEEDS.size() and smart_trials.size() == FORK_SEEDS.size()
			and SaveSystem._serialize(state) == snapshot and FileAccess.get_sha256(source) == source_hash,
			"Complete paired Yeti fights with the departure preserved"): return
	var report := FileAccess.open(output.path_join("yeti.json"), FileAccess.WRITE)
	if not _require(report != null, "Write the paired Yeti comparison"): return
	report.store_string(JSON.stringify({"source_sha256": source_hash, "primary": primary,
		"secondary": fork.data.secondary, "completed": fork.data.completed, "points": fork.data.points,
		"seeds": FORK_SEEDS, "screen_seed": SCREEN_SEED, "calibration": ROAD_CALIBRATION,
		"candidates": screened.size(), "finalists": finalists.size(),
		"basic": {"ids": _skill_ids(basic), "names": _skill_names(basic), "trials": base_trials},
		"smart": {"ids": _skill_ids(chosen), "names": _skill_names(chosen), "trials": smart_trials}}, "\t") + "\n")
	report.close()
	print("PASS: Yeti basic and calibrated smart macros measured on paired holdouts")
	quit()


func _archived_yeti_target() -> Monster:
	var foe := Catalog.monster("yeti_chieftain")
	foe.hp = 150000
	foe.armor = 400
	foe.slow = 1.0
	foe.suppress = 1.0
	return foe


func _build_shortlist(anchors: Array[Array]) -> Array[Dictionary]:
	var pool := {}
	for bar: Array[Skill] in anchors:
		if bar.is_empty(): continue
		var saved := _screen(bar)
		pool[saved.key] = saved
	var parents: Array[Array] = [[] as Array[Skill]]
	for length in range(1, BuildResolver.MAX_ROTATION_SIZE + 1):
		var generation := {}
		for parent: Array[Skill] in parents:
			var positions := [parent.size()] if length <= 2 else [0, parent.size()]
			for skill: Skill in unlocked:
				for position: int in positions:
					var candidate := parent.duplicate()
					candidate.insert(position, skill)
					var result := _screen(candidate)
					generation[result.key] = result
		var rows: Array[Dictionary] = []
		rows.assign(generation.values())
		_sort(rows)
		parents.clear()
		for row: Dictionary in rows.slice(0, unlocked.size() if length == 1 else 2):
			parents.append(row.bar)
		for row: Dictionary in rows.slice(0, 2):
			pool[row.key] = row
	var shortlist: Array[Dictionary] = []
	for row: Dictionary in pool.values(): shortlist.append(row.duplicate())
	return shortlist


func _measure_yeti(bar: Array[Skill]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for combat_seed: int in FORK_SEEDS:
		var window := _resolve(bar, combat_seed)
		var native := _resolve(bar, combat_seed, true)
		if not window.is_valid or not native.is_valid or native.is_win != (window.total_health_loss() >= target.hp): return []
		var poison := 0.0
		for tick: CombatResolver.TickEvent in window.tick_events: poison += tick.damage
		rows.append({"seed": combat_seed, "dps": window.dps, "full_damage": window.total_health_loss(),
			"poison_tick_damage": poison, "clear_ms": native.victory_time_ms if native.is_win else null})
	return rows
