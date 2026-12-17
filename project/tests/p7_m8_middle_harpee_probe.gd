extends "res://tests/p7_m8_reference_boar_probe.gd"
## Compare both Harpee profiles with fixed Middle gear and legal macros.

const HARPEE := "banshee_harpee"
const EVALUATION_SEEDS := [91121, 91127, 91129, 91139, 91141]


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use an isolated Phase 7 runner"): return
	var primary := OS.get_environment("M8_HARPEE_PRIMARY")
	if not _require(primary in PRIMARIES, "Select one Middle primary"): return
	var fixture := FIXTURES + "middle_" + primary + ".json"
	var fixture_hash := FileAccess.get_sha256(fixture)
	var model := TrainingRoomState.new()
	model.content_registry = BuildContentRegistry.test_mode()
	model.practice_save_path = PracticeSaveSystem.core_save_path
	if not _require(not fixture_hash.is_empty() and DirAccess.copy_absolute(
			ProjectSettings.globalize_path(fixture), ProjectSettings.globalize_path(model.practice_save_path)) == OK,
			"Copy the exact saved Middle build"): return
	var loaded := PracticeSaveSystem.load_setup(model)
	if not _require(loaded.status == "loaded", "Restore the frozen build"): return
	var snapshot := _snapshot(model)
	var basic := model.rotation.duplicate()
	unlocked = model.unlocked_skills()
	stats = model.current_player_stats()
	var first := Catalog.monster(HARPEE)
	var second := Catalog.monster(HARPEE, 2)
	if not _require(model.selected_trees[0].id == "tree." + primary and model.earned_talent_points == 36
			and model.equipped_gear().size() == 7 and model.configured_gold == 1637
			and not basic.is_empty() and stats.derivation_error.is_empty()
			and Catalog.duration_ms(HARPEE) == 60000, "Use the saved 36-point build and recorded Harpee timer"): return
	# Keep the original fixed-HP controls reproducible after adopting the trial.
	first.hp = 480000
	second.hp = 540000
	first.armor = 200
	second.armor = 200

	var tuned: Array[Skill] = []
	var stack_base_hp := int(first.hp)
	var archive_path := OS.get_environment("M8_HARPEE_HALF_HP_ARCHIVE")
	if archive_path.is_empty():
		tuned = _tune(basic, primary, first)
	else:
		var archive := StrictSaveJson.read(FileAccess.get_file_as_string(archive_path))
		if not _require(archive.error.is_empty() and archive.data.primary == primary
				and archive.data.fixture_sha256 == fixture_hash and archive.data.seeds == EVALUATION_SEEDS
				and archive.data.basic == _skill_names(basic), "Replay the archived Middle inputs"): return
		for saved_name: String in archive.data.tuned:
			var matches := unlocked.filter(func(skill: Skill) -> bool: return skill.display_name == saved_name)
			if not _require(matches.size() == 1, "Restore the archived skill " + saved_name): return
			tuned.append(matches[0])
		if not _require(not tuned.is_empty(), "Replay the archived tuned macro"): return
		first.hp = 240000
		second.hp = 270000
		stack_base_hp = 240000

	var rows: Array[Dictionary] = []
	var macros := {"basic": basic, "tuned": tuned}
	for style: String in macros:
		var bar: Array[Skill] = macros[style]
		for seed_value: int in EVALUATION_SEEDS:
			target = first
			entry = Mountain.round_entry()
			var opening := _measure(bar, seed_value)
			var row := {"style": style, "seed": seed_value, "round_one": opening}
			# Report native round-two results for winners. A timeout only supplies a
			# separate diagnostic to show the HP effect if that build were there.
			entry = Mountain.round_entry(2)
			entry.entry_signature = opening.signature.duplicate(true)
			var stacks := 0
			for count: int in opening.signature.get("harpee_curses", {}).values(): stacks += count
			row["carried_stacks"] = stacks
			row["trial_hp"] = stack_base_hp + 20000 * stacks
			target = second
			var live := _measure(bar, seed_value)
			var trial := second.duplicate() as Monster
			trial.hp = row.trial_hp
			target = trial
			row["live_round_two"] = live
			row["trial_round_two"] = _measure(bar, seed_value)
			rows.append(row)
	if not _require(_snapshot(model) == snapshot and FileAccess.get_sha256(fixture) == fixture_hash
			and FileAccess.get_sha256(model.practice_save_path) == fixture_hash, "Keep the saved setup fixed"): return
	var report := FileAccess.open(output.path_join("middle_harpee.json"), FileAccess.WRITE)
	if not _require(report != null, "Write the Middle Harpee report"): return
	report.store_string(JSON.stringify({"primary": primary, "secondary": model.selected_trees[1].id, "points": model.earned_talent_points,
		"fixture_sha256": fixture_hash, "basic": _skill_names(basic), "tuned": _skill_names(tuned),
		"seeds": EVALUATION_SEEDS, "tuning": TUNING, "trials": rows}, "\t"))
	report.close()
	print("PASS: Middle reference compared at fixed and stack-based Harpee HP")
	quit()


func _tune(basic: Array[Skill], primary: String, first: Monster) -> Array[Skill]:
	target = first
	entry = Mountain.round_entry()
	var finalists := _select_candidates(basic, primary)
	for candidate: Dictionary in finalists:
		candidate.score = 0.0
		for seed_value: int in TUNING:
			var resolved := _resolve(candidate.bar, seed_value, true)
			assert(resolved.is_valid)
			var margin := (1.0 + (60000 - resolved.victory_time_ms) / 60000.0
				if resolved.is_win else resolved.total_health_loss() / first.hp)
			candidate.score += margin
	_sort(finalists)
	return finalists[0].bar


func _measure(bar: Array[Skill], seed_value: int) -> Dictionary:
	var native := _resolve(bar, seed_value, true)
	var full := _resolve(bar, seed_value)
	assert(native.is_valid and full.is_valid and native.is_win == full.is_win)
	return {"hp": target.hp, "win": native.is_win, "clear_ms": native.victory_time_ms if native.is_win else null,
		"damage": full.total_health_loss(), "dps": full.dps, "signature": native.mountain_signature}
