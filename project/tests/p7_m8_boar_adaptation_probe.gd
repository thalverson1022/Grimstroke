extends "res://tests/p7_m8_reference_boar_probe.gd"
## Compare the live-profile macro and a defense-specific macro on paired seeds.

const PROFILES := {
	"live": [60, 60], "block_120": [120, 60], "block_250": [250, 60], "block_500": [500, 60],
	"absorb_120": [60, 120], "absorb_250": [60, 250], "absorb_500": [60, 500],
}


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var primary := OS.get_environment("M8_BOAR_PRIMARY")
	var bracket := OS.get_environment("M8_BOAR_BRACKET")
	if not _require(primary in PRIMARIES and bracket in ["middle", "late"], "Choose a Middle or Late primary"): return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(FIXTURES + "boarceratops_macros.json"))
	if not _require(parsed.error.is_empty() and parsed.data is Dictionary, "Load the previous calibration study"): return
	var earlier: Dictionary = parsed.data
	var profile: Dictionary = earlier.profiles[primary]
	var path := FIXTURES + bracket + "_" + primary + ".json"
	var fixture_hash := FileAccess.get_sha256(path)
	var model := TrainingRoomState.new()
	model.content_registry = BuildContentRegistry.test_mode()
	model.practice_save_path = PracticeSaveSystem.core_save_path
	if not _require(not fixture_hash.is_empty() and DirAccess.copy_absolute(ProjectSettings.globalize_path(path),
			ProjectSettings.globalize_path(model.practice_save_path)) == OK
			and fixture_hash == FileAccess.get_sha256(model.practice_save_path), "Restore the exact fixture"): return
	if not _require(PracticeSaveSystem.load_setup(model).status == "loaded", "Load " + path): return
	var snapshot := _snapshot(model)
	stats = model.current_player_stats()
	unlocked = model.unlocked_skills()
	target = _reference_boarceratops()
	entry = Mountain.round_entry()
	var expected_points := 36 if bracket == "middle" else 45
	if not _require(model.earned_talent_points == expected_points and model.configured_gold == 1637
			and model.equipped_gear().size() == 7 and model.legendary_missing_attempts == 0
			and model.selected_trees[0].id == "tree." + primary and stats.derivation_error.is_empty()
			and (bracket != "middle" or fixture_hash == profile.fixture_sha256)
			and target.hp == 100000 and target.armor == 600 and is_equal_approx(target.poison_resistance, 9.0 / 14.0)
			and target.block == 60 and target.absorb == 60 and Catalog.BASE_DURATION_MS == 60000
			and earlier.holdout_seeds == HOLDOUT and earlier.tuning_seeds == TUNING and earlier.screen_seed == SCREEN_SEED,
			"Verify fixture, boss and seed parity"): return

	var prior: Array[Skill] = []
	for id: String in profile.tailored_macro:
		for skill: Skill in unlocked:
			if skill.id == id:
				prior.append(skill)
				break
	var library := _library(model.rotation, prior)
	var fixed := _select(library, model.rotation)
	var cases := {}
	for key: String in PROFILES:
		var defenses: Array = PROFILES[key]
		target.block = defenses[0]
		target.absorb = defenses[1]
		var defense := preload("res://scripts/systems/combat_defense_debuffs.gd").new(stats, target.block, target.absorb)
		var ignores_block := defense.starting_block == 0.0 and key.begins_with("block_")
		var adapted := fixed
		if key != "live" and not ignores_block:
			adapted = _select(library, fixed)
		var fixed_trials: Array[Dictionary] = _holdout_trials(fixed) if not ignores_block else cases.live.fixed
		var adapted_trials := fixed_trials if _skill_ids(fixed) == _skill_ids(adapted) else _holdout_trials(adapted)
		if not _require(fixed_trials.size() == HOLDOUT.size() and adapted_trials.size() == HOLDOUT.size(),
				"Validate the paired holdout " + key): return
		cases[key] = {"block": target.block, "absorb": target.absorb, "block_ignored": ignores_block,
			"fixed": fixed_trials, "adapted": adapted_trials, "adapted_ids": _skill_ids(adapted),
			"adapted_names": _skill_names(adapted)}
		print(bracket, " ", primary, " finished ", key)
	if not _require(_snapshot(model) == snapshot and FileAccess.get_sha256(path) == fixture_hash,
			"Frozen setup is unchanged"): return
	var report := FileAccess.open(output.path_join("boar_adaptation.json"), FileAccess.WRITE)
	if not _require(report != null, "Write study evidence"): return
	report.store_string(JSON.stringify({"bracket": bracket, "primary": primary, "points": model.earned_talent_points,
		"fixture_sha256": fixture_hash, "candidate_count": library.size(), "screen_seed": SCREEN_SEED,
		"tuning_seeds": TUNING, "holdout_seeds": HOLDOUT, "finders_keepers_rank": stats.finders_keepers_rank,
		"fixed_ids": _skill_ids(fixed), "fixed_names": _skill_names(fixed), "cases": cases}, "\t") + "\n")
	report.close()
	print("PASS: seven defense profiles with frozen inputs and paired holdouts")
	quit()


func _remember(bars: Dictionary, bar: Array[Skill]) -> void:
	if not bar.is_empty(): bars[",".join(_skill_ids(bar))] = bar


func _library(basic: Array[Skill], prior: Array[Skill]) -> Dictionary:
	# Use an identical bounded library at every defense so retuning has an equal search budget.
	var bars := {}
	for skill: Skill in unlocked:
		_remember(bars, [skill] as Array[Skill])
	for base: Array[Skill] in [basic, prior]:
		_remember(bars, base)
		for index in base.size():
			var without := base.duplicate()
			without.remove_at(index)
			_remember(bars, without)
			var rotated := base.duplicate()
			rotated.append_array(rotated.slice(0, index))
			rotated = rotated.slice(index)
			_remember(bars, rotated)
			if index > 0:
				var swapped := base.duplicate()
				swapped[index - 1] = base[index]
				swapped[index] = base[index - 1]
				_remember(bars, swapped)
		if base.is_empty(): continue
		for skill: Skill in unlocked:
			var first := base.duplicate()
			first[0] = skill
			_remember(bars, first)
			var last := base.duplicate()
			last[-1] = skill
			_remember(bars, last)
			if base.size() < BuildResolver.MAX_ROTATION_SIZE:
				var appended := base.duplicate()
				appended.append(skill)
				_remember(bars, appended)
	return bars


func _select(library: Dictionary, incumbent: Array[Skill]) -> Array[Skill]:
	var rows: Array[Dictionary] = []
	for key: String in library:
		var bar: Array[Skill] = library[key]
		var result := _resolve(bar, SCREEN_SEED)
		assert(result.is_valid, "Invalid screening resolve for " + key)
		rows.append({"key": key, "bar": bar, "score": result.dps})
	_sort(rows)
	var finalists: Dictionary = {}
	_remember(finalists, incumbent)
	for row: Dictionary in rows.slice(0, 5):
		_remember(finalists, row.bar)
	rows.clear()
	for key: String in finalists:
		var bar: Array[Skill] = finalists[key]
		var total := 0.0
		for combat_seed: int in TUNING:
			var result := _resolve(bar, combat_seed)
			assert(result.is_valid, "Invalid calibration resolve for " + key)
			total += result.dps
		rows.append({"key": key, "bar": bar, "score": total / TUNING.size()})
	_sort(rows)
	return rows[0].bar
