extends "res://tests/p7_m8_live_dummy_comparison.gd"
## Compare two Gold Find rulesets on the same equipped Thief references.

func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/")
			and OS.get_user_data_dir().replace("\\", "/").to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var references: Variant = JSON.parse_string(FileAccess.get_file_as_string(output.path_join("challengers.json")))
	if not _require(references is Dictionary, "load previously tuned macros"): return
	target = Monster.new()
	target.id = "training_dummy"
	target.display_name = "Defenseless Dojo Dummy"
	target.hp = 100000000
	var rows: Array[Dictionary] = []
	for bracket in ["middle", "late"]:
		var row := _compare_rules(bracket, references[bracket])
		if row.is_empty():
			quit(1)
			return
		rows.append(row)
		_write_report(output.path_join("progress.json"), rows)
	if not _require(_write_report(output.path_join("comparison.json"), rows), "write comparison"): return
	print("PASS: two Thief builds, matched Gold Find arms and crossover rotations")
	quit()


func _compare_rules(bracket: String, references: Array) -> Dictionary:
	var fixture := FIXTURES + bracket + "_thief.json"
	var fixture_hash := FileAccess.get_sha256(fixture)
	var model := TrainingRoomState.new()
	model.content_registry = BuildContentRegistry.test_mode()
	model.practice_save_path = PracticeSaveSystem.core_save_path
	if not _require(not fixture_hash.is_empty() and DirAccess.copy_absolute(ProjectSettings.globalize_path(fixture),
			ProjectSettings.globalize_path(model.practice_save_path)) == OK, "copy Thief fixture"): return {}
	var loaded := PracticeSaveSystem.load_setup(model)
	if not _require(loaded.status == "loaded" and model.earned_talent_points == (36 if bracket == "middle" else 45)
			and model.selected_trees[0].id == "tree.thief" and model.selected_trees[1].id == "tree.bladedancer"
			and model.equipped_gear().size() == 7 and model.configured_gold == 1637
			and model.legendary_missing_attempts == 0, "verify exact Thief fixture"): return {}
	var original := _snapshot(model)
	var tree: SubclassTree = model.selected_trees[0]
	var sticky: Talent = model.content_registry.talents["talent.sticky_fingers"]
	var points := model.ranked_build.tree_points(tree)
	var rank := model.ranked_build.rank_of(sticky.id)
	if not _require(tree.innate_modifiers[0].value == 0.10 and tree.primary_point_modifiers[0].value == 0.02,
			"current innate and primary point values"): return {}
	for index in sticky.ranks.size():
		if not _require(is_equal_approx(sticky.ranks[index].stat_modifiers[0].value, 0.10 * (index + 1)),
				"current Sticky Fingers rank value"): return {}
	var live := model.current_player_stats()
	tree.primary_point_modifiers[0].value = 0.01
	for index in sticky.ranks.size():
		sticky.ranks[index].stat_modifiers[0].value = 0.05 * (index + 1)
	var proposal := model.current_player_stats()
	tree.primary_point_modifiers[0].value = 0.02
	for index in sticky.ranks.size():
		sticky.ranks[index].stat_modifiers[0].value = 0.10 * (index + 1)
	var expected_ratio := (1.1 + 0.01 * points) * (1.0 + 0.05 * rank) / ((1.1 + 0.02 * points) * (1.0 + 0.10 * rank))
	if not _require(live.derivation_error.is_empty() and proposal.derivation_error.is_empty()
			and is_equal_approx(proposal.gold_reward_multiplier, live.gold_reward_multiplier * expected_ratio)
			and _snapshot(model) == original and FileAccess.get_sha256(fixture) == fixture_hash,
			"Gold Find follows the proposal with identical gear and ranks"): return {}
	unlocked = model.unlocked_skills()
	var library := _library(model.rotation, references)
	var winners := {}
	for arm in ["live", "proposal"]:
		stats = live if arm == "live" else proposal
		winners[arm] = _tune(library)
		print(bracket, " ", arm, " calibrated ", _skill_ids(winners[arm]))
	var results := {}
	for arm in ["live", "proposal"]:
		stats = live if arm == "live" else proposal
		results[arm] = {"optimized": _measure(winners[arm]), "with_live_macro": _measure(winners.live)}
		if not _require(results[arm].optimized.trials.size() == CONFIRMATION.size()
				and results[arm].with_live_macro.trials.size() == CONFIRMATION.size(), "valid full-window holdouts"): return {}
	return {"bracket": bracket, "thief_points": points, "sticky_fingers_rank": rank, "wallet": model.configured_gold,
		"fixture_sha256": fixture_hash, "current_multiplier": live.gold_reward_multiplier,
		"proposed_multiplier": proposal.gold_reward_multiplier, "screened_per_arm": library.size(), "results": results}


func _library(saved: Array[Skill], references: Array) -> Dictionary:
	var library := {}
	var by_id := {}
	for skill in unlocked: by_id[skill.id] = skill
	_add_bar(library, saved, true)
	for index in references.size():
		var ids: Array = references[index]
		var bar: Array[Skill] = []
		for id: String in ids:
			if by_id.has(id): bar.append(by_id[id])
		if bar.size() != ids.size() or bar.is_empty(): continue
		_add_bar(library, bar, true)
		if index > 2: continue
		for slot in bar.size():
			for id: String in ["skill.big_score", "skill.pick_pocket", "skill.steal", "skill.quick_cut",
					"skill.dance_of_death", "skill.rending_thrust"]:
				if not by_id.has(id): continue
				var neighbor := bar.duplicate()
				neighbor[slot] = by_id[id]
				_add_bar(library, neighbor)
			if slot + 1 < bar.size():
				var swapped := bar.duplicate()
				swapped[slot] = bar[slot + 1]
				swapped[slot + 1] = bar[slot]
				_add_bar(library, swapped)
	for length in range(2, 11):
		for id: String in ["skill.pick_pocket", "skill.steal", "skill.dance_of_death", "skill.quick_cut"]:
			if not by_id.has(id): continue
			for slot in length:
				var bar: Array[Skill] = []
				bar.resize(length)
				bar.fill(by_id["skill.big_score"])
				bar[slot] = by_id[id]
				_add_bar(library, bar)
	return library


func _add_bar(library: Dictionary, bar: Array[Skill], retained: bool = false) -> void:
	var key := ",".join(_skill_ids(bar))
	if not library.has(key) or retained:
		library[key] = {"key": key, "bar": bar, "retained": retained}


func _tune(library: Dictionary) -> Array[Skill]:
	var ranked: Array[Dictionary] = []
	for candidate in library.values():
		var result := CombatResolver.resolve(candidate.bar, stats, target, SCREEN_MS, SCREEN_SEED)
		assert(result.is_valid)
		ranked.append({"key": candidate.key, "bar": candidate.bar, "score": result.dps, "retained": candidate.retained})
	_sort(ranked)
	var finalists := ranked.slice(0, 16)
	for index in range(16, ranked.size()):
		if ranked[index].retained: finalists.append(ranked[index])
	for row in finalists:
		var total := 0.0
		for combat_seed: int in TUNING:
			total += _resolve(row.bar, combat_seed).dps
		row.score = total / TUNING.size()
	_sort(finalists)
	return finalists[0].bar


func _measure(bar: Array[Skill]) -> Dictionary:
	return {"macro": _skill_names(bar), "ids": _skill_ids(bar), "trials": _evaluate(bar)}
