extends "res://tests/p7_m8_reference_boar_probe.gd"
## Fixed-build DPS comparison on a full-window, zero-defense dummy.

const WINDOW_MS := 60000
const SCREEN_MS := 20000
const CONFIRMATION := [87103, 87107, 87119, 87121, 87133, 87149, 87151, 87179, 87181, 87187,
	87211, 87221, 87223, 87251, 87253, 87257, 87277, 87281, 87293, 87299]

func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/")
			and OS.get_user_data_dir().replace("\\", "/").to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	target = Monster.new()
	target.id = "training_dummy"
	target.display_name = "Defenseless Dojo Dummy"
	target.hp = 100000000
	var references := {}
	var reference_path := OS.get_environment("GRIMSTROKE_DUMMY_REFERENCES")
	if not reference_path.is_empty():
		if not _require(reference_path.begins_with("res://reports/") and FileAccess.file_exists(reference_path),
				"load isolated challenger macros"): return
		var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(reference_path))
		if not _require(decoded is Dictionary, "read challenger macro dictionary"): return
		references = decoded
	var rows: Array[Dictionary] = []
	for bracket in ["middle", "late"]:
		for primary: String in PRIMARIES:
			var row := _compare(bracket, primary, references.get(bracket + "_" + primary, []))
			if row.is_empty():
				quit(1)
				return
			rows.append(row)
			_write_report(output.path_join("progress.json"), rows)
	if not _require(_write_report(output.path_join("comparison.json"), rows), "write the dummy comparison"): return
	print("PASS: eight live reference builds and 20 paired holdout seeds per macro")
	quit()

func _write_report(path: String, rows: Array[Dictionary]) -> bool:
	var report := FileAccess.open(path, FileAccess.WRITE)
	if report == null: return false
	report.store_string(JSON.stringify({"window_ms": WINDOW_MS, "screen_ms": SCREEN_MS, "dummy_hp": target.hp,
		"screen_seed": SCREEN_SEED, "calibration_seeds": TUNING, "confirmation_seeds": CONFIRMATION,
		"builds": rows}, "\t") + "\n")
	report.close()
	return true

func _compare(bracket: String, primary: String, references: Array) -> Dictionary:
	screened.clear()
	var fixture := FIXTURES + bracket + "_" + primary + ".json"
	var initial_hash := FileAccess.get_sha256(fixture)
	var model := TrainingRoomState.new()
	model.content_registry = BuildContentRegistry.test_mode()
	model.practice_save_path = PracticeSaveSystem.core_save_path
	if not _require(not initial_hash.is_empty() and DirAccess.copy_absolute(ProjectSettings.globalize_path(fixture),
			ProjectSettings.globalize_path(model.practice_save_path)) == OK, "copy frozen fixture"): return {}
	var loaded := PracticeSaveSystem.load_setup(model)
	if not _require(loaded.status == "loaded" and model.selected_trees[0].id == "tree." + primary
			and model.earned_talent_points == (36 if bracket == "middle" else 45)
			and model.equipped_gear().size() == 7 and model.configured_gold == 1637
			and model.legendary_missing_attempts == 0, "load exact " + bracket + " " + primary): return {}
	var original := _snapshot(model)
	var basic: Array[Skill] = model.rotation.duplicate()
	unlocked = model.unlocked_skills()
	stats = model.current_player_stats()
	if not _require(stats.derivation_error.is_empty() and not basic.is_empty(), "resolve valid reference build"): return {}
	var finalists := _select_candidates(basic, primary)
	var retained := {}
	var by_id := {}
	for skill in unlocked:
		by_id[skill.id] = skill
	for ids: Array in references:
		var candidate: Array[Skill] = []
		for id: String in ids:
			if by_id.has(id): candidate.append(by_id[id])
		if candidate.size() == ids.size() and not candidate.is_empty():
			var row := _screen(candidate)
			retained[row.key] = row
	var basic_row := _screen(basic)
	retained[basic_row.key] = basic_row
	# Try every adjacent swap and every single-skill replacement around the
	# strongest screened sequences, including the stored macro.
	_sort(finalists)
	var pool := {}
	for row in finalists:
		pool[row.key] = row
	var parents: Array[Dictionary] = finalists.slice(0, 5)
	parents.append(_screen(basic))
	for parent in parents:
		var bar: Array[Skill] = parent.bar
		for index in bar.size():
			for skill in unlocked:
				var neighbor := bar.duplicate()
				neighbor[index] = skill
				var row := _screen(neighbor)
				pool[row.key] = row
			if index + 1 < bar.size():
				var swapped := bar.duplicate()
				swapped[index] = bar[index + 1]
				swapped[index + 1] = bar[index]
				var row := _screen(swapped)
				pool[row.key] = row
	finalists.assign(pool.values())
	_sort(finalists)
	finalists = finalists.slice(0, 24)
	for row in finalists:
		retained.erase(row.key)
	finalists.append_array(retained.values())
	for row in finalists:
		var total := 0.0
		for combat_seed: int in TUNING:
			total += _resolve(row.bar, combat_seed).dps
		row.score = total / TUNING.size()
	_sort(finalists)
	var winner: Array[Skill] = finalists[0].bar
	var basic_trials := _evaluate(basic)
	var optimized_trials := _evaluate(winner)
	if not _require(basic_trials.size() == CONFIRMATION.size() and optimized_trials.size() == CONFIRMATION.size()
			and _snapshot(model) == original and FileAccess.get_sha256(fixture) == initial_hash
			and FileAccess.get_sha256(model.practice_save_path) == initial_hash, "verify paired trials and unchanged fixture"): return {}
	print("Completed ", bracket, " ", primary, " with ", screened.size(), " candidate macros")
	return {"bracket": bracket, "primary": primary, "secondary": model.selected_trees[1].id,
		"points": model.earned_talent_points, "gold": model.configured_gold, "fixture_sha256": initial_hash,
		"screened": screened.size(), "finalists": finalists.size(), "calibration_dps": finalists[0].score,
		"saved": {"macro": _skill_names(basic), "ids": _skill_ids(basic), "trials": basic_trials},
		"optimized": {"macro": _skill_names(winner), "ids": _skill_ids(winner), "trials": optimized_trials}}

func _resolve(bar: Array[Skill], combat_seed: int, _stop_on_kill: bool = false) -> CombatResolver.CombatResult:
	return CombatResolver.resolve_with_potions(bar, stats, target, WINDOW_MS, combat_seed, false, [])

func _screen(bar: Array[Skill]) -> Dictionary:
	var key := ",".join(_skill_ids(bar))
	if not screened.has(key):
		var result := CombatResolver.resolve_with_potions(bar, stats, target, SCREEN_MS, SCREEN_SEED, false, [])
		assert(result.is_valid, "Invalid screening resolve for " + key)
		screened[key] = {"key": key, "bar": bar, "score": result.dps}
	return screened[key]

func _evaluate(bar: Array[Skill]) -> Array[Dictionary]:
	var trials: Array[Dictionary] = []
	for combat_seed: int in CONFIRMATION:
		var result := _resolve(bar, combat_seed)
		if not result.is_valid or result.duration_ms != WINDOW_MS or result.total_health_loss() >= target.hp:
			return []
		trials.append({"seed": combat_seed, "dps": result.dps, "damage": result.total_health_loss(),
			"gold_stolen": result.gold_stolen})
	return trials
