extends "res://tests/p7_m8_t7_late_probe.gd"
## Targeted acquisition coverage using visible route forecasts and legal transactions.


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(report_dir.path_join("checkpoints"))
	state = root.get_node("BuildState")
	max_contracts = 18
	probe_road = false
	policy = "optimized"
	for seed_text: String in _args("M8_SEEDS", "1006,1021"):
		for primary_id: String in _args("M8_PRIMARIES", "assassin,bladedancer,shadow,thief"):
			primary = primary_id
			_journey(int(seed_text))
	if internal_errors == 0: print("PASS: prospectively planned earned Road cohorts")
	quit(1 if internal_errors else 0)


func _policy_description() -> String:
	return "Optimized. Use available gear and potions. Compare the weakest room on each visible complete contract path using a small set of unlocked sequences on an independent seed."


func _contract(_pressure: String = "", _fixed_offer_id: String = "", _prepare: bool = true) -> bool:
	return _planned_contract(false)


func _attempt_rotation(retries: int) -> Array[Skill]:
	if state.is_tavern_planning():
		if primary == "thief" and state.current_encounter_index >= 1:
			var pick := _choose_tavern_plan(state.current_target_monster(), true)
			if not pick.is_empty() and _install_tavern_plan(pick, true): return state.rotation.duplicate()
		return super._attempt_rotation(retries)
	var target: Monster = state.current_target_monster()
	var gear: PlayerStats = state.current_player_stats()
	var skills: Array[Skill] = state.unlocked_skills()
	var result: Array[Skill] = []
	var best := -INF
	for plan: Array[Skill] in _plans(skills):
		var active := BuildResolver.resolve_rotation(plan, skills)
		var score := CombatResolver.resolve_with_potions(active, gear, target, state.current_target_duration_ms(),
			271828, false, state.applied_fight_potions).total_health_loss()
		if score > best:
			best = score
			result = active
	return result


func _route_damage(built: Dictionary, target: Monster, window: int, potions: Array) -> float:
	var best := 0.0
	var skills: Array[Skill] = built.skills
	for plan: Array[Skill] in _plans(skills):
		var active := BuildResolver.resolve_rotation(plan, skills)
		var result := CombatResolver.resolve_with_potions(active, built.stats, target, window, 271828, false, potions)
		best = maxf(best, result.total_health_loss())
	return best


func _plans(skills: Array[Skill]) -> Array:
	var available := {}
	for skill: Skill in skills: available[skill.id] = skill
	var patterns: Array = [["stab"], ["heavy_slash"], ["quick_cut"], ["steal"],
		["rending_thrust", "quick_cut"], ["rending_slash", "quick_cut"],
		["venom_jab", "poison_strike"], ["beguiling_strike", "death_strike"],
		["venom_jab", "death_strike"], ["big_score", "quick_cut", "quick_cut"]]
	var result: Array = []
	var seen := {}
	for pattern: Array in patterns:
		var bar := Policy._skills(available, pattern)
		var key := ",".join(_skill_ids(bar))
		if key.is_empty() or seen.has(key): continue
		seen[key] = true
		result.append(bar)
	return result
