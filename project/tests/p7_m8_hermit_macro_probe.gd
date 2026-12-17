extends "res://tests/p7_m8_yeti_macro_probe.gd"
## Compare a planned round-two sequence with keeping the calibrated opener.

const HERMIT := "mysterious_hermit"
const ARCHIVED_HERMIT_HP := [400000, 600000]
const ARCHIVED_HERMIT_DURATION_MS := 60000


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use an isolated Phase 7 runner"): return
	var source := output.path_join("earned.json")
	var saved := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var prior := StrictSaveJson.read(FileAccess.get_file_as_string(output.path_join("prior_yeti.json")))
	var source_hash := FileAccess.get_sha256(source)
	if not _require(saved.error.is_empty() and prior.error.is_empty()
			and prior.data.source_sha256 == source_hash and prior.data.seeds == FORK_SEEDS,
			"Use the original earned checkpoints and heldout seeds"): return
	saved.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage the earned save"): return
	save.store_string(JSON.stringify(saved.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(),
			"Restore the earned checkpoint"): return
	JourneyPolicy.allocate(state, "optimized")
	var snapshot := SaveSystem._serialize(state)
	if not _require(state.selected_trees[0].id == "tree." + prior.data.primary
			and state.selected_trees[1].id == prior.data.secondary and state.completed_contract_count == prior.data.completed
			and state.ranked_build.points_spent() == prior.data.points, "Verify the same earned build"): return
	stats = state.current_player_stats()
	unlocked = state.unlocked_skills()
	var basic := _from_ids(prior.data.basic.ids, unlocked)
	var yeti_smart := _from_ids(prior.data.smart.ids, unlocked)
	if not _require(_skill_ids(basic) == prior.data.basic.ids and _skill_ids(yeti_smart) == prior.data.smart.ids,
			"Read both legal macro anchors"): return

	var first := Catalog.monster(HERMIT, 1)
	var second := Catalog.monster(HERMIT, 2)
	first.hp = ARCHIVED_HERMIT_HP[0]
	second.hp = ARCHIVED_HERMIT_HP[1]
	var anchors: Array[Array] = [basic, yeti_smart, state.rotation.duplicate()]
	var first_contexts: Array[Dictionary] = []
	for seed_value: int in ROAD_CALIBRATION:
		first_contexts.append({"seed": seed_value, "entry": Mountain.round_entry(1)})
	var opening := _choose_hermit_macro(first, Mountain.round_entry(1), anchors, first_contexts)
	var opening_bar: Array[Skill] = opening.bar

	var rows: Array[Dictionary] = []
	var entrants: Array[Dictionary] = []
	for seed_value: int in FORK_SEEDS:
		var result := _round(opening_bar, first, Mountain.round_entry(1), seed_value, true)
		var row := {"seed": seed_value, "round_one": _result_row(result)}
		if result.is_win:
			row["learning"] = result.mountain_signature.get("hermit_learning", {})
			entrants.append(row)
		rows.append(row)
	var swapped_bar: Array[Skill] = []
	var calibration_entrants := 0
	var swap_candidates := 0
	if not entrants.is_empty():
		# Eligibility determines whether a second-round plan is needed. Its selection
		# uses only calibration seeds and their own opening learning records.
		var second_contexts: Array[Dictionary] = []
		var fallback_contexts: Array[Dictionary] = []
		for ctx: Dictionary in first_contexts:
			var result := _round(opening_bar, first, ctx.entry, ctx.seed, true)
			var follow := {"seed": ctx.seed, "entry": _learned_entry(result.mountain_signature)}
			fallback_contexts.append(follow)
			if result.is_win: second_contexts.append(follow)
		calibration_entrants = second_contexts.size()
		if second_contexts.is_empty(): second_contexts = fallback_contexts
		anchors.append(opening_bar)
		var swapped := _choose_hermit_macro(second, second_contexts[0].entry, anchors, second_contexts, opening.key)
		swapped_bar = swapped.bar
		swap_candidates = swapped.candidates
		for row: Dictionary in entrants:
			row["keep"] = _compare_learning(opening_bar, second, row.learning, row.seed)
			row["swap"] = _compare_learning(swapped_bar, second, row.learning, row.seed)
	if not _require(SaveSystem._serialize(state) == snapshot and FileAccess.get_sha256(source) == source_hash,
			"Keep gear, talents and archived save fixed"): return
	var report := FileAccess.open(output.path_join("hermit.json"), FileAccess.WRITE)
	if not _require(report != null, "Write paired Hermit results"): return
	report.store_string(JSON.stringify({"source_sha256": source_hash, "primary": prior.data.primary,
		"secondary": prior.data.secondary, "points": prior.data.points, "completed": prior.data.completed,
		"seeds": FORK_SEEDS, "calibration": ROAD_CALIBRATION, "round_two_calibration_entrants": calibration_entrants,
		"round_one_macro": _skill_names(opening_bar), "round_two_macro": _skill_names(swapped_bar),
		"calibration_candidates": [opening.candidates, swap_candidates], "trials": rows}, "\t") + "\n")
	report.close()
	print("PASS: Hermit opening, paired swaps and learning controls")
	quit()


func _choose_hermit_macro(foe: Monster, screen_context: Dictionary, anchors: Array[Array],
		contexts: Array[Dictionary], excluded_key: String = "") -> Dictionary:
	target = foe
	entry = screen_context
	screened.clear()
	var shortlist := _build_shortlist(anchors).filter(func(candidate: Dictionary) -> bool:
		return candidate.key != excluded_key)
	for candidate: Dictionary in shortlist:
		candidate.wins = 0
		candidate.score = 0.0
		for sample: Dictionary in contexts:
			var result := _round(candidate.bar, foe, sample.entry, sample.seed, false)
			candidate.wins += int(result.total_health_loss() >= foe.hp)
			candidate.score += result.total_health_loss()
	shortlist.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.wins != b.wins: return a.wins > b.wins
		return a.key < b.key if a.score == b.score else a.score > b.score)
	var best: Dictionary = shortlist[0]
	best.candidates = screened.size()
	return best


func _learned_entry(signature: Dictionary) -> Dictionary:
	var context := Mountain.round_entry(2)
	context.entry_signature = signature.duplicate(true)
	return context


func _round(bar: Array[Skill], foe: Monster, context: Dictionary, seed_value: int,
		stop_on_kill: bool) -> CombatResolver.CombatResult:
	var result := CombatResolver.resolve_with_potions(bar, stats, foe, ARCHIVED_HERMIT_DURATION_MS,
		seed_value, false, [], stop_on_kill, context)
	assert(result.is_valid, "Valid Hermit resolve")
	return result


func _result_row(result: CombatResolver.CombatResult) -> Dictionary:
	return {"clear_ms": result.victory_time_ms if result.is_win else null, "damage": result.total_health_loss()}


func _compare_learning(bar: Array[Skill], foe: Monster, learning: Dictionary, seed_value: int) -> Dictionary:
	var context := _learned_entry({"hermit_learning": learning})
	var native := _round(bar, foe, context, seed_value, true)
	var learned := _round(bar, foe, context, seed_value, false)
	var unlearned := _round(bar, foe, Mountain.round_entry(2), seed_value, false)
	assert(native.is_win == (learned.total_health_loss() >= foe.hp) and learned.mountain_signature.hermit_learning == learning)
	return {"clear_ms": native.victory_time_ms if native.is_win else null,
		"damage_with_learning": learned.total_health_loss(), "damage_without_learning": unlearned.total_health_loss(),
		"clear_without_learning": unlearned.total_health_loss() >= foe.hp}
