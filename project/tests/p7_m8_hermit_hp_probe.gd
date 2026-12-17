extends "res://tests/p7_m8_hermit_macro_probe.gd"
## Keep the opening sequence fixed while shorter fights generate their own learning.

const HERMIT_HP_PROFILES := {
	"live": ARCHIVED_HERMIT_HP,
	"moderate": [298750, 398750],
	"lower": [199750, 299750],
}


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use an isolated Phase 7 runner"): return
	var source := output.path_join("earned.json")
	var saved := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var input := StrictSaveJson.read(FileAccess.get_file_as_string(output.path_join("input.json")))
	var source_hash := FileAccess.get_sha256(source)
	if not _require(saved.error.is_empty() and input.error.is_empty()
			and input.data.source_sha256 == source_hash and input.data.seeds == FORK_SEEDS,
			"Use the specified checkpoint and heldout seeds"): return
	saved.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage the earned save"): return
	save.store_string(JSON.stringify(saved.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(),
			"Restore the earned checkpoint"): return
	if input.data.completed < 18: JourneyPolicy.allocate(state, "optimized")
	var snapshot := SaveSystem._serialize(state)
	if not _require(state.selected_trees[0].id == "tree." + input.data.primary
			and state.selected_trees[1].id == input.data.secondary and state.completed_contract_count == input.data.completed
			and state.ranked_build.points_spent() == input.data.points, "Verify the exact earned build"): return
	stats = state.current_player_stats()
	unlocked = state.unlocked_skills()
	var opening := _skills_named(input.data.opener)
	var anchors: Array[Array] = [opening, state.rotation.duplicate()]
	for names: Array in input.data.anchors:
		if not names.is_empty(): anchors.append(_skills_named(names))
	# Screen once per checkpoint. Each HP profile then calibrates against its own
	# independent opening results and frozen learning counts.
	var hard_contexts := _calibration_entries(opening, HERMIT_HP_PROFILES.moderate[0])
	var easy_contexts := _calibration_entries(opening, HERMIT_HP_PROFILES.lower[0])
	var screen_contexts: Array[Dictionary] = hard_contexts if not hard_contexts.is_empty() else easy_contexts
	var shortlist: Array[Dictionary] = []
	if not screen_contexts.is_empty():
		target = Catalog.monster(HERMIT, 2)
		target.hp = HERMIT_HP_PROFILES.moderate[1]
		entry = screen_contexts[0].entry
		shortlist = _build_shortlist(anchors)
	var profiles := {}
	for key: String in HERMIT_HP_PROFILES:
		var hp: Array = HERMIT_HP_PROFILES[key]
		var contexts := hard_contexts if key == "moderate" else easy_contexts
		if key == "live": contexts = _calibration_entries(opening, hp[0])
		var recorded: Array = input.data.live_swap if key == "live" else []
		profiles[key] = _hp_profile(opening, hp, shortlist, contexts, recorded, key == "live" and input.data.completed < 18)
	if not _require(SaveSystem._serialize(state) == snapshot and FileAccess.get_sha256(source) == source_hash,
			"Keep gear, talents and archived save fixed"): return
	var report := FileAccess.open(output.path_join("hermit_hp.json"), FileAccess.WRITE)
	if not _require(report != null, "Write Hermit HP results"): return
	report.store_string(JSON.stringify({"source_sha256": source_hash, "primary": input.data.primary,
		"secondary": input.data.secondary, "completed": input.data.completed, "points": input.data.points,
		"opener": _skill_names(opening), "seeds": FORK_SEEDS, "calibration": ROAD_CALIBRATION,
		"profiles": profiles}, "\t") + "\n")
	report.close()
	print("PASS: Hermit HP profiles completed with paired learning and swaps")
	quit()


func _skills_named(names: Array) -> Array[Skill]:
	var bar: Array[Skill] = []
	for skill_name: String in names:
		var matches := unlocked.filter(func(skill: Skill) -> bool: return skill.display_name == skill_name)
		assert(matches.size() == 1, "Archived skill is available and unambiguous")
		bar.append(matches[0])
	return bar


func _calibration_entries(opening: Array[Skill], hp: int) -> Array[Dictionary]:
	var foe := Catalog.monster(HERMIT)
	foe.hp = hp
	var entries: Array[Dictionary] = []
	var fallback: Array[Dictionary] = []
	for seed_value: int in ROAD_CALIBRATION:
		var result := _round(opening, foe, Mountain.round_entry(1), seed_value, true)
		var context := {"seed": seed_value, "entry": _learned_entry(result.mountain_signature)}
		fallback.append(context)
		if result.is_win: entries.append(context)
	return entries if not entries.is_empty() else fallback


func _hp_profile(opening: Array[Skill], hp: Array, shortlist: Array[Dictionary],
		contexts: Array[Dictionary], recorded: Array, use_archive: bool) -> Dictionary:
	var first := Catalog.monster(HERMIT)
	var second := Catalog.monster(HERMIT, 2)
	first.hp = hp[0]
	second.hp = hp[1]
	var rows: Array[Dictionary] = []
	var entrants: Array[Dictionary] = []
	for seed_value: int in FORK_SEEDS:
		var result := _round(opening, first, Mountain.round_entry(1), seed_value, true)
		var row := {"seed": seed_value, "round_one": _result_row(result)}
		if result.is_win:
			row["learning"] = result.mountain_signature.get("hermit_learning", {})
			entrants.append(row)
		rows.append(row)
	var swap: Array[Skill] = []
	if not entrants.is_empty():
		swap = _skills_named(recorded) if use_archive else _pick_swap(opening, second, shortlist, contexts)
		assert(not swap.is_empty() and _skill_ids(opening) != _skill_ids(swap))
		for row: Dictionary in entrants:
			row["keep"] = _compare_learning(opening, second, row.learning, row.seed)
			row["swap"] = _compare_learning(swap, second, row.learning, row.seed)
	return {"hp": hp, "swap": _skill_names(swap), "trials": rows}


func _pick_swap(opening: Array[Skill], foe: Monster, shortlist: Array[Dictionary],
		contexts: Array[Dictionary]) -> Array[Skill]:
	var best: Array[Skill] = []
	var best_wins := -1
	var best_damage := -1.0
	var best_key := ""
	var opening_ids := _skill_ids(opening)
	for option: Dictionary in shortlist:
		if _skill_ids(option.bar) == opening_ids: continue
		var wins := 0
		var damage := 0.0
		for sample: Dictionary in contexts:
			var result := _round(option.bar, foe, sample.entry, sample.seed, false)
			wins += int(result.total_health_loss() >= foe.hp)
			damage += result.total_health_loss()
		if wins > best_wins or (wins == best_wins and (damage > best_damage
				or (damage == best_damage and option.key < best_key))):
			best = option.bar
			best_wins = wins
			best_damage = damage
			best_key = option.key
	return best
