extends "res://tests/p7_m8_t9_road_probe.gd"
## Compare legal skill sequences on the exact failed C10 Boarceratops preparation.

const SCREEN_SEED := 48271
const TUNING_SEEDS := [48281, 48299, 48311, 48313]
const HOLDOUT := [48611, 48619, 48623, 48647, 48649, 48661, 48673, 48677,
	48679, 48731, 48733, 48751, 48757, 48761, 48767, 48779, 48781, 48787, 48799, 48809]
const BEAM_WIDTH := 5
var sample_count := 0


func _attempt_rotation(retries: int) -> Array[Skill]:
	var original := super._attempt_rotation(retries)
	if retries == 1 and state.mountain_round_context().get("encounter", "") == "boarceratops":
		_compare(original)
	return original


func _compare(original: Array[Skill]) -> void:
	var context: Dictionary = state.mountain_round_context()
	var target := state.current_target_monster().duplicate() as Monster
	# The comparison anchor was recorded with the original flat defenses.
	target.block = 60.0
	target.absorb = 60.0
	var stats: PlayerStats = state.current_player_stats()
	var skills: Array[Skill] = state.unlocked_skills()
	var active := BuildResolver.resolve_rotation(original, skills)
	var anchor := _resolve(active, stats, target, context.entry, context.seed)
	if not _check(anchor.is_valid and anchor.total_health_loss() == 69384.0
			and context.seed == 4158003920 and state.applied_fight_potions.is_empty(),
			"reproduce the original 69,384-damage retry"): return

	var pool: Array = []
	var seen := {}
	var generation: Array = [[] as Array[Skill]]
	for length in range(1, BuildResolver.MAX_ROTATION_SIZE + 1):
		var next: Array[Dictionary] = []
		for parent: Array[Skill] in generation:
			for skill: Skill in skills:
				var positions := [parent.size()] if length <= 2 else [0, parent.size() / 2, parent.size()]
				for position: int in positions:
					var candidate := parent.duplicate()
					candidate.insert(position, skill)
					var key := ",".join(_skill_ids(candidate))
					if seen.has(key): continue
					seen[key] = true
					var result := _resolve(candidate, stats, target, context.entry, SCREEN_SEED)
					sample_count += 1
					if result.is_valid: next.append({"bar": candidate, "key": key, "score": result.dps})
		_sort_plans(next)
		pool.append_array(next.slice(0, 8))
		generation.clear()
		for row: Dictionary in next.slice(0, skills.size() if length == 1 else BEAM_WIDTH):
			generation.append(row.bar)
		print("Macro comparison: length ", length, ", ", sample_count, " screened")

	var ranked: Array[Dictionary] = []
	for row: Dictionary in pool:
		row["score"] = _mean(_sample(row.bar, stats, target, context.entry, TUNING_SEEDS))
		ranked.append(row)
	_sort_plans(ranked)
	var checked := {}
	var cases := []
	_add_case("original", original, checked, cases, stats, target, context.entry)
	for skill: Skill in skills:
		if skill.id not in ["skill.poison_strike", "skill.venom_jab", "skill.stab"]: continue
		var single: Array[Skill] = [skill]
		_add_case("single skill", single, checked, cases, stats, target, context.entry)
	for row: Dictionary in ranked.slice(0, 6):
		_add_case("optimized", row.bar, checked, cases, stats, target, context.entry)
	_write_json(report_dir.path_join("macro_study.json"), {
		"source": case_name, "encounter": context.encounter, "original_seed": str(context.seed),
		"original_damage": anchor.total_health_loss(), "hp": target.hp, "window_ms": Catalog.BASE_DURATION_MS,
		"skills": _skill_ids(skills), "candidates_screened": sample_count, "screen_seed": SCREEN_SEED,
		"tuning_seeds": TUNING_SEEDS, "holdout_seeds": HOLDOUT, "cases": cases,
	})


func _resolve(bar: Array[Skill], stats: PlayerStats, target: Monster, entry: Dictionary,
		seed_value: int, stop_on_kill: bool = false) -> CombatResolver.CombatResult:
	var legal := BuildResolver.resolve_rotation(bar, state.unlocked_skills())
	return CombatResolver.resolve_with_potions(legal, stats, target, Catalog.BASE_DURATION_MS,
		seed_value, false, [], stop_on_kill, entry)


func _sample(bar: Array[Skill], stats: PlayerStats, target: Monster, entry: Dictionary, seeds: Array) -> Array:
	var amounts := []
	for seed_value: int in seeds:
		var result := _resolve(bar, stats, target, entry, seed_value)
		amounts.append(result.dps if result.is_valid else -INF)
	return amounts


func _mean(amounts: Array) -> float:
	var total := 0.0
	for amount: float in amounts: total += amount
	return total / amounts.size()


func _sort_plans(plans: Array[Dictionary]) -> void:
	plans.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.key < b.key if a.score == b.score else a.score > b.score)


func _add_case(label: String, bar: Array[Skill], checked: Dictionary, cases: Array, stats: PlayerStats,
		target: Monster, entry: Dictionary) -> void:
	var key := ",".join(_skill_ids(bar))
	if checked.has(key): return
	checked[key] = true
	var samples := _sample(bar, stats, target, entry, HOLDOUT)
	var clear_times := []
	for seed_value: int in HOLDOUT:
		var result := _resolve(bar, stats, target, entry, seed_value, true)
		clear_times.append(result.victory_time_ms if result.is_win else null)
	cases.append({"group": label, "macro": _skill_ids(bar), "dps": samples, "clear_times_ms": clear_times})
