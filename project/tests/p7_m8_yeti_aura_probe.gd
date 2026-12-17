extends "res://tests/p7_m8_yeti_macro_probe.gd"
## Replay the archived Yeti macros while varying one aura at a time.

const AURAS := {
	"live": [1.0, 1.0],
	"slow_75": [0.75, 1.0],
	"slow_50": [0.5, 1.0],
	"suppress_75": [1.0, 0.75],
	"suppress_50": [1.0, 0.5],
	"slow_75_suppress_50": [0.75, 0.5],
}


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use an isolated Phase 7 runner"): return
	var source := output.path_join("earned.json")
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var prior := StrictSaveJson.read(FileAccess.get_file_as_string(output.path_join("prior_yeti.json")))
	var source_hash := FileAccess.get_sha256(source)
	if not _require(parsed.error.is_empty() and prior.error.is_empty()
			and prior.data.source_sha256 == source_hash and prior.data.seeds == FORK_SEEDS,
			"Match the archived input and heldout seeds"): return
	parsed.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage the archived save"): return
	save.store_string(JSON.stringify(parsed.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(),
			"Restore earned town checkpoint"): return
	JourneyPolicy.allocate(state, "optimized")
	var snapshot := SaveSystem._serialize(state)
	if not _require(state.selected_trees[0].id == "tree." + prior.data.primary
			and state.selected_trees[1].id == prior.data.secondary
			and state.completed_contract_count == prior.data.completed and state.ranked_build.points_spent() == prior.data.points,
			"Restore the same earned build"): return
	stats = state.current_player_stats()
	unlocked = state.unlocked_skills()
	entry = Mountain.round_entry()
	var live := _archived_yeti_target()
	if not _require(live.hp == 150000 and live.armor == 400 and live.block == 30 and live.absorb == 30
			and live.poison_resistance == 0.6 and live.slow == 1.0 and live.suppress == 1.0
			and Catalog.BASE_DURATION_MS == 60000, "Use the archived baseline profile"): return
	var basic := _from_ids(prior.data.basic.ids, unlocked)
	var smart := _from_ids(prior.data.smart.ids, unlocked)
	if not _require(_skill_ids(basic) == prior.data.basic.ids and _skill_ids(smart) == prior.data.smart.ids,
			"Use the exact previously measured macros"): return
	var potion_profile := OS.get_environment("M8_YETI_POTION_PROFILE")
	var aura_profile := OS.get_environment("M8_YETI_AURA_PROFILE")
	if not _require(aura_profile.is_empty() or AURAS.has(aura_profile), "Select a known aura profile"): return
	var outcomes := {}
	var report_name := "auras.json"
	if potion_profile.is_empty():
		for profile: String in AURAS:
			if not aura_profile.is_empty() and profile not in ["live", aura_profile]: continue
			target = _aura_target(live, profile)
			var base_rows := _measure_yeti(basic)
			var smart_rows := _measure_yeti(smart)
			if not _require(base_rows.size() == FORK_SEEDS.size() and smart_rows.size() == FORK_SEEDS.size(),
					"Complete both macro arms for " + profile): return
			outcomes[profile] = {"slow": target.slow, "suppress": target.suppress, "basic": base_rows, "smart": smart_rows}
	else:
		if not _require(AURAS.has(potion_profile) and potion_profile != "live", "Select a measured aura variant"): return
		var all_stock := OS.get_environment("M8_YETI_ALL_STOCK") == "1"
		var options := _available_preparations(state, false).filter(func(option: Dictionary) -> bool:
			return (option.proof.id != "chrono_potion"
				and (all_stock or option.proof.id not in ["liquid_luck", "smoke_bomb"])))
		for profile: String in ["live", potion_profile]:
			target = _aura_target(live, profile)
			outcomes[profile] = _measure_potions(options, smart, all_stock)
		report_name = "potions.json"
	if not _require(SaveSystem._serialize(state) == snapshot and FileAccess.get_sha256(source) == source_hash,
			"Preserve the earned save and equipment"): return
	var report := FileAccess.open(output.path_join(report_name), FileAccess.WRITE)
	if not _require(report != null, "Write Yeti replay results"): return
	report.store_string(JSON.stringify({"source_sha256": source_hash, "completed": prior.data.completed,
		"points": prior.data.points, "primary": prior.data.primary, "secondary": prior.data.secondary,
		"seeds": FORK_SEEDS, "calibration": ROAD_CALIBRATION, "outcomes": outcomes}, "\t") + "\n")
	report.close()
	print("PASS: paired Yeti aura or stocked-potion replay")
	quit()


func _aura_target(live: Monster, profile: String) -> Monster:
	var foe := live.duplicate() as Monster
	foe.slow = AURAS[profile][0]
	foe.suppress = AURAS[profile][1]
	return foe


func _measure_potions(options: Array, smart: Array[Skill], all_stock: bool) -> Dictionary:
	var chosen := {}
	for option: Dictionary in options:
		if all_stock:
			var key: String = option.proof.get("offer_id", option.proof.get("instance_id", ""))
			assert(not key.is_empty() and not chosen.has(key))
			chosen[key] = {"option": option}
			continue
		var tier := "epic" if option.proof.rarity == "Epic" else "common"
		var score := _road_calibration(smart, option.stats, target, option.potions)
		if not chosen.has(tier) or score > chosen[tier].score:
			chosen[tier] = {"score": score, "option": option}
	var results := {}
	for tier: String in chosen:
		var option: Dictionary = chosen[tier].option
		var rows: Array[Dictionary] = []
		for combat_seed: int in FORK_SEEDS:
			var window := CombatResolver.resolve_with_potions(smart, option.stats, target, Catalog.BASE_DURATION_MS,
				combat_seed, false, option.potions, false, entry)
			var native := CombatResolver.resolve_with_potions(smart, option.stats, target, Catalog.BASE_DURATION_MS,
				combat_seed, false, option.potions, true, entry)
			assert(window.is_valid and native.is_valid and native.is_win == (window.total_health_loss() >= target.hp))
			rows.append({"seed": combat_seed, "dps": window.dps, "full_damage": window.total_health_loss(),
				"clear_ms": native.victory_time_ms if native.is_win else null})
		results[tier] = {"proof": option.proof, "trials": rows}
	return results
