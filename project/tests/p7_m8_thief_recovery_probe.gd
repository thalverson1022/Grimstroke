extends "res://tests/p7_m8_journey_probe.gd"
## Focused Tavern rank and macro correction using genuinely earned points.

const RECOVERY_SEEDS := [3001, 3002]
const CALIBRATION_SEEDS := [314159, 161803, 271828]
const MAX_EARLY_BUDGET := 3
const MAX_MACRO_LENGTH := 3


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var reports := ProjectSettings.globalize_path("res://reports/").replace("\\", "/")
	var output := ProjectSettings.globalize_path(report_dir).replace("\\", "/").simplify_path()
	if actual.to_lower() != (appdata + "/Grimstroke").to_lower() \
			or SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid() \
			or not output.begins_with(reports):
		push_error("Run the Thief recovery probe through the isolated Phase 7 runner.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(report_dir.path_join("checkpoints")))
	state = root.get_node("BuildState")
	primary = "thief"
	policy = "optimized"
	for seed_value: int in RECOVERY_SEEDS:
		_recovery_case(seed_value)
	if internal_errors == 0: print("PASS: fixed-seed native Tavern correction evidence recorded")
	quit(1 if internal_errors > 0 else 0)


func _recovery_case(seed_value: int) -> void:
	case_name = "%d_thief_recovery" % seed_value
	state.reset()
	state.set_adventure_seed(seed_value)
	state.phase7.run_id = "run-%032x" % seed_value
	state.introduction_pending = true
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.thief"])
	var trunk := _new_series()
	series = trunk
	var evidence := {"schema": 1, "seed": seed_value, "primary": primary,
		"calibration_seeds": CALIBRATION_SEEDS, "trunk": trunk, "goon_branches": [],
		"scope": "Separate prospective diagnostic seeds. The first three Tavern fights use ordinary earned rank purchases and independent macro calibration. A failed early fight permits a genuine free refund before retry. Hired Goon compares keeping existing ranks against free reallocation on the same prepared state.",
		"search": "For each admissible rank map, enumerate ordered macros of one, two, or three unlocked attacks with repetition. Resolve on a synthetic target using only this encounter's displayed stats and three fixed independent seeds. Prefer more modeled wins, then higher minimum health loss, then higher mean. The live Adventure seed and results do not enter calibration."}
	if _prepare_early_tavern():
		var parent = state
		var before := JSON.stringify(SaveSystem._serialize(parent))
		trunk["goon_preparation"] = _snapshot()
		for strategy: String in ["keep_ranks", "free_reallocation"]:
			state = SaveSystem.detached_candidate(parent)
			series = _new_series()
			series["strategy"] = strategy
			series["initial"] = _snapshot()
			var cleared := _settle_tavern_attempts(true, strategy == "free_reallocation")
			if cleared:
				cleared = _check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(),
					"earn town through native Tavern completion")
			series["outcome"] = "tavern_cleared" if cleared else (
				"adventure_failed" if state.phase7.status == "failed" else "internal_error")
			series["final"] = _snapshot()
			if cleared:
				var path := report_dir.path_join("checkpoints").path_join("%s_%s_c0.json" % [case_name, strategy])
				_write_json(path, SaveSystem._serialize(state))
				series["earned_checkpoint"] = path
			evidence.goon_branches.append(series)
			print("M8_THIEF_RECOVERY ", seed_value, " ", strategy, " ", series.outcome,
				" attempts=", series.fights.size(), " losses=", series.losses)
			state.free()
			state = parent
		series = trunk
		_check(JSON.stringify(SaveSystem._serialize(state)) == before, "matched Goon source unchanged after both branches")
		if evidence.goon_branches.size() == 2:
			var a: Dictionary = evidence.goon_branches[0]
			var b: Dictionary = evidence.goon_branches[1]
			if not a.fights.is_empty() and not b.fights.is_empty():
				evidence["matched_goon_first_rng"] = a.fights[0].combat_seed == b.fights[0].combat_seed
				_check(evidence.matched_goon_first_rng, "first Goon attempt has matched live RNG")
	else:
		print("M8_THIEF_RECOVERY ", seed_value, " early Tavern stopped at encounter ", state.current_encounter_index + 1)
	trunk["final"] = _snapshot()
	evidence["early_outcome"] = "goon_reached" if not evidence.goon_branches.is_empty() else (
		"adventure_failed" if state.phase7.status == "failed" else "internal_error")
	_write_json(report_dir.path_join(case_name + ".json"), evidence)


func _prepare_early_tavern() -> bool:
	if not _check(state.ranked_build != null and state.gold == 0 and state.earned_talent_points == 0,
			"new zero-budget Thief"): return false
	if not _check(state.initialize_town_shop() and state.acknowledge_introduction()
			and state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()),
			"start normal Thief Tavern expedition"): return false
	for index in RunFlow.tavern_encounter_count():
		var entered: bool = state.commit_first_tavern_encounter() if index == 0 else state.choose_current_tavern_encounter()
		if not _check(entered, "enter native Tavern fight %d" % (index + 1)): return false
		_allocate()
		_equip_upgrades()
		if index + 1 == RunFlow.tavern_encounter_count(): return true
		if not _settle_tavern_attempts(false, false): return false
		if not _check(state.continue_after_win(), "continue normal Tavern"): return false
	return false


func _settle_tavern_attempts(goon: bool, allow_reallocation: bool) -> bool:
	var retries := 0
	while state.phase7.status == "alive":
		# Before Goon, keep the ordinary rank decision on attempt one. On an
		# actual loss, allow the same correction available to a Tavern player.
		var respec := allow_reallocation if goon else retries > 0
		var monster: Monster = state.current_target_monster()
		var pick := _choose_tavern_plan(monster, respec)
		if not _check(not pick.is_empty(), "calibrate only legal current Tavern options"): return false
		if not _install_tavern_plan(pick, respec): return false
		var won := _perform_tavern_attempt(monster, pick, retries)
		if won: return _claim_rewards()
		if not series.errors.is_empty() or state.phase7.status != "alive": return false
		if not _check(state.retry_current_encounter(), "retry through normal Tavern loss flow"): return false
		retries += 1
	return false


func _perform_tavern_attempt(monster: Monster, pick: Dictionary, retries: int) -> bool:
	state.set_locked(true)
	if not _check(state.can_start_current_fight(), "normal Tavern fight readiness"): return false
	var combat_seed: int = state.current_combat_rng_seed()
	var window: int = state.current_target_duration_ms()
	var stats: PlayerStats = state.current_player_stats()
	var active := BuildResolver.resolve_rotation(state.rotation, state.unlocked_skills())
	var result := CombatResolver.resolve(active, stats, monster, window, combat_seed)
	var row := {"contract": 0, "node": str(state.current_encounter_index),
		"tavern_fight": state.current_encounter_index + 1, "retry": retries, "monster": monster.display_name,
		"combat_seed": str(combat_seed), "won": result.is_win, "valid": result.is_valid,
		"max_hp": monster.hp, "armor": monster.armor, "damage": result.total_health_loss(),
		"native_seconds": result.duration_ms / 1000.0, "lives_before": state.phase7.lives,
		"wallet_before": state.gold, "earned_points": state.earned_talent_points, "applied_ranks": state.ranked_build.rank_map(),
		"rotation": _skill_ids(state.rotation), "modeled_wins": pick.wins,
		"modeled_min_damage": pick.minimum, "modeled_mean_damage": pick.damage / CALIBRATION_SEEDS.size(),
		"candidate_rank_maps": pick.models, "calibrated_macros": pick.macros}
	series.fights.append(row)
	if not _check(result.is_valid and state.commit_fight_result(result, monster), "commit one resolved Tavern attempt"):
		return false
	row["lives_after"] = state.phase7.lives
	row["wallet_after_fight"] = state.gold
	row["theft"] = result.gold_stolen
	row["overkill_gold"] = state.current_overkill_gold()
	series.income.theft += result.gold_stolen
	series.native_seconds += row.native_seconds
	if not result.is_win: series.losses += 1
	return result.is_win


func _choose_tavern_plan(monster: Monster, allow_reallocation: bool) -> Dictionary:
	var budget: int = state.earned_talent_points
	if monster == null or budget > MAX_EARLY_BUDGET: return {}
	var target := _visible_tavern_dummy(monster)
	var window := int("%.0f" % (state.current_target_duration_ms() / 1000.0)) * 1000
	var build: RankedBuild = state.ranked_build
	var primary_tree: SubclassTree = build.primary_tree()
	var models: Array[Dictionary] = [{"ranks": build.rank_map(), "purchases": []}]
	if allow_reallocation and budget > 0:
		var zero_tier: Array[Talent] = []
		for talent: Talent in primary_tree.talents:
			if talent.required_tree_points == 0: zero_tier.append(talent)
		_rank_candidates(zero_tier, budget, 0, [], {}, models)
	var best: Dictionary = {}
	var considered: Array[Dictionary] = []
	var seen_ranks: Array[Dictionary] = []
	var macro_total := 0
	for model: Dictionary in models:
		if model.ranks in seen_ranks: continue
		var hypothetical := RankedBuild.new()
		if not hypothetical.configure(primary_tree, null, budget, model.ranks): continue
		var outcome := BuildResolver.resolve_ranked_build(state.selected_class, hypothetical,
			state.equipped_gear(), state.gold, state.inventory)
		if outcome.get("error", "") != "": continue
		seen_ranks.append(model.ranks)
		var skills: Array[Skill] = outcome.skills
		var attacks: Array[Skill] = []
		for skill: Skill in skills:
			if skill.category == Skill.Category.ATTACK and skill.id != "skill.hold":
				attacks.append(skill)
		var macros: Array[Array] = []
		_macro_candidates(attacks, [], macros)
		macro_total += macros.size()
		var strongest: Dictionary = {}
		for macro: Array[Skill] in macros:
			var active := BuildResolver.resolve_rotation(macro, skills)
			var score := _score_macro(active, outcome.stats, target, window)
			if score.is_empty() or not _better_score(score, strongest): continue
			strongest = score
			strongest["rotation"] = _skill_ids(active)
			strongest["ranks"] = model.ranks
			strongest["purchases"] = model.purchases
		if strongest.is_empty(): continue
		considered.append(strongest.duplicate(true))
		if _better_score(strongest, best): best = strongest
	if best.is_empty(): return best
	best["models"] = considered
	best["macros"] = macro_total
	return best


func _rank_candidates(talents: Array[Talent], remaining: int, start: int,
		purchases: Array[String], ranks: Dictionary, results: Array[Dictionary]) -> void:
	if remaining == 0:
		results.append({"ranks": ranks.duplicate(), "purchases": purchases.duplicate()})
		return
	for index in range(start, talents.size()):
		var talent: Talent = talents[index]
		var previous: int = ranks.get(talent.id, 0)
		if previous >= talent.max_ranks: continue
		ranks[talent.id] = previous + 1
		purchases.append(talent.id)
		_rank_candidates(talents, remaining - 1, index, purchases, ranks, results)
		purchases.pop_back()
		if previous > 0: ranks[talent.id] = previous
		else: ranks.erase(talent.id)


func _macro_candidates(skills: Array[Skill], active: Array[Skill], results: Array[Array]) -> void:
	if not active.is_empty(): results.append(active.duplicate())
	if active.size() == MAX_MACRO_LENGTH: return
	for skill: Skill in skills:
		active.append(skill)
		_macro_candidates(skills, active, results)
		active.pop_back()


func _score_macro(active: Array[Skill], stats: PlayerStats, target: Monster, window: int) -> Dictionary:
	if active.is_empty(): return {}
	var score := {"wins": 0, "minimum": INF, "damage": 0.0}
	for seed_value: int in CALIBRATION_SEEDS:
		var result := CombatResolver.resolve(active, stats, target, window, seed_value)
		if not result.is_valid: return {}
		var damage := result.total_health_loss()
		score.wins += int(result.is_win)
		score.minimum = minf(score.minimum, damage)
		score.damage += damage
	return score


func _better_score(candidate: Dictionary, incumbent: Dictionary) -> bool:
	if incumbent.is_empty(): return true
	if candidate.wins != incumbent.wins: return candidate.wins > incumbent.wins
	if not is_equal_approx(candidate.minimum, incumbent.minimum): return candidate.minimum > incumbent.minimum
	return candidate.damage > incumbent.damage and not is_equal_approx(candidate.damage, incumbent.damage)


func _install_tavern_plan(pick: Dictionary, allow_reallocation: bool) -> bool:
	var original: Dictionary = state.ranked_build.rank_map()
	if original != pick.ranks:
		var wallet: int = state.gold
		var lives: int = state.phase7.lives
		var budget: int = state.earned_talent_points
		if not _check(allow_reallocation and state.refund_all_talents(), "apply player-accessible Tavern refund"): return false
		var primary_tree: SubclassTree = state.ranked_build.primary_tree()
		for id: String in pick.purchases:
			var talent := RankedBuild._talent(primary_tree, id)
			if not _check(talent != null and state.select_talent(talent), "buy one earned rank " + id): return false
		if not _check(state.ranked_build.rank_map() == pick.ranks and state.earned_talent_points == budget
				and state.gold == wallet and state.phase7.lives == lives, "refund changes ranks without currency, lives or point budget"):
			return false
		series.events.append({"kind": "tavern_free_refund", "tavern_fight": state.current_encounter_index + 1,
			"before": original, "after": pick.ranks, "budget": budget})
	var available := {}
	for skill: Skill in state.unlocked_skills(): available[skill.id] = skill
	var chosen: Array[Skill] = []
	for id: String in pick.rotation:
		if available.has(id): chosen.append(available[id])
	state.set_rotation(chosen)
	return _check(_skill_ids(state.rotation) == pick.rotation, "install only the legal calibrated skill bar")


func _visible_tavern_dummy(monster: Monster) -> Monster:
	var target := Monster.new()
	target.display_name = "Current Tavern encounter model"
	target.hp = monster.hp
	target.armor = monster.armor
	target.poison_resistance = Policy._display_percentage(monster.poison_resistance)
	target.block = float("%.1f" % monster.block)
	target.absorb = float("%.1f" % monster.absorb)
	target.slow = Policy._display_percentage(monster.slow)
	target.suppress = Policy._display_percentage(monster.suppress)
	target.dodge_chance = Policy._display_percentage(monster.dodge_chance)
	target.crit_negation = Policy._display_percentage(monster.crit_negation)
	target.stun_duration_ms = roundi(float("%.1f" % (monster.stun_duration_ms / 1000.0)) * 1000.0)
	target.interrupt_skip_count = monster.interrupt_skip_count
	target.cleanse_threshold = monster.cleanse_threshold
	return target
