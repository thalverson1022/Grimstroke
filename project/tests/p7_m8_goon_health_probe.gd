extends "res://tests/p7_m8_t3_power_probe.gd"
## Matched Hired Goon health trials using fresh native Tavern preparations.

const HEALTH_VALUES := [360, 345, 340]
const LIVE_HEALTH := 345
const FIRST_SEED := 61001
const SEED_COUNT := 16
const REVIEW_RANKS := {
	"assassin": {"talent.assassin.quick_hands": 3},
	"bladedancer": {"talent.bladedancer.rending_slash": 1, "talent.bladedancer.weakness": 2},
	"shadow": {"talent.shadow.coated_weapons": 1, "talent.shadow.snake_oil": 2},
	"thief": {"talent.keen_eye": 3},
}


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	state = root.get_node("BuildState")
	var smoke := OS.get_environment("M8_GOON_VERIFY_LIVE") == "1"
	var seed_count := 1 if smoke else SEED_COUNT
	var rows: Array[Dictionary] = []
	for seed_value: int in range(FIRST_SEED, FIRST_SEED + seed_count):
		for tree: String in PRIMARIES:
			rows.append(_sample(tree, seed_value))
			if internal_errors > 0: break
		if internal_errors > 0: break
		print("Goon health trial seed ", seed_value, " complete")
	_write_json(report_dir.path_join("goon_health_trials.json"), {
		"schema": 1, "first_seed": FIRST_SEED, "seed_count": seed_count, "health_values": HEALTH_VALUES,
		"authored_health": LIVE_HEALTH,
		"calibration_seeds": [314159, 161803], "rows": rows, "errors": internal_errors,
		"method": "Each fresh Adventure uses native earlier fights, rewards, and lives. Each Goon variant forks the same earned state and clones only enemy HP. Initial uses the fixed ordinary policy bar and holds the earned ranks. Prepared ranks and rotation select between the earned map and the T3 correction using independent calibration on the 360 HP target. Adaptive starts on the initial setup and applies preparation after its first loss. Prepared uses that plan from attempt one.",
	})
	if internal_errors == 0:
		print("PASS Goon health comparison: ", rows.size(), " fresh class/seed starts")
	quit(1 if internal_errors else 0)


func _sample(tree: String, seed_value: int) -> Dictionary:
	_setup(tree, seed_value)
	case_name = "goon_%s_%d" % [tree, seed_value]
	var row := {"primary": tree, "seed": seed_value, "earlier_fights": series.fights, "branches": []}
	if not _prepare_early_tavern():
		row["status"] = "stalled_before_goon"
		return row
	var goon: Monster = state.current_target_monster()
	if not _check(goon != null and goon.hp == LIVE_HEALTH and state.earned_talent_points == 3,
			"matched current Hired Goon and native budget"): return row
	var parent = state
	var approach := series
	var snapshot := JSON.stringify(SaveSystem._serialize(parent))
	row["status"] = "reached_goon"
	row["starting_lives"] = state.phase7.lives
	row["equipment"] = _equipped()
	var initial := {"ranks": state.ranked_build.rank_map(), "purchases": [],
		"rotation": _skill_ids(Policy.rotation(state, tree, "ordinary", 0))}
	var calibration_target := goon.duplicate(false) as Monster
	calibration_target.hp = HEALTH_VALUES[0]
	var prepared := _prepared_plan(calibration_target, initial)
	row["initial"] = initial
	row["prepared"] = prepared
	for mode: String in ["adaptive", "prepared"]:
		var first_seeds: Array[String] = []
		var first_damage: Array[float] = []
		for hp: int in HEALTH_VALUES:
			state = SaveSystem.detached_candidate(parent)
			series = _new_series()
			var target := goon.duplicate(false) as Monster
			target.hp = hp
			var branch := _play_branch(target, initial, prepared, mode)
			row.branches.append(branch)
			if not branch.attempts.is_empty():
				first_seeds.append(branch.attempts[0].combat_seed)
				first_damage.append(branch.attempts[0].damage)
			state.free()
			state = parent
			series = approach
		_check(first_seeds.size() == 3 and first_seeds[0] == first_seeds[1]
			and first_seeds[0] == first_seeds[2], "same native first attempt seed across health variants")
		_check(first_damage.size() == 3 and is_equal_approx(first_damage[0], first_damage[1])
			and is_equal_approx(first_damage[0], first_damage[2]), "HP variant keeps first attempt damage identical")
	_check(goon.hp == LIVE_HEALTH and JSON.stringify(SaveSystem._serialize(parent)) == snapshot,
		"authored Hired Goon and earned source state unchanged")
	return row


func _prepared_plan(target: Monster, initial: Dictionary) -> Dictionary:
	var original: RankedBuild = state.ranked_build
	var alternate := RankedBuild.new()
	var ranks: Dictionary = REVIEW_RANKS[primary]
	if not _check(alternate.configure(original.primary_tree(), null, 3, ranks), "legal three-point correction"):
		return initial
	var gear: Array[GearItem] = state.equipped_gear()
	var window: int = state.current_target_duration_ms()
	var best := {}
	var best_score := -INF
	for model: RankedBuild in [original, alternate]:
		var build := _resolve(model, gear, [])
		var rotation := _adapt(build, initial.rotation, target, window)
		var score := _calibrate(build, rotation, target, window, [])
		if score <= best_score: continue
		best_score = score
		var purchases: Array[String] = []
		for id: String in model.rank_map():
			for rank in model.rank_of(id): purchases.append(id)
		best = {"ranks": model.rank_map(), "purchases": purchases, "rotation": rotation}
	return best


func _play_branch(target: Monster, initial: Dictionary, prepared: Dictionary, mode: String) -> Dictionary:
	var attempts: Array[Dictionary] = []
	var completed := false
	while state.phase7.status == "alive":
		var plan := prepared if mode == "prepared" or not attempts.is_empty() else initial
		if not _install_tavern_plan(plan, true): break
		state.set_locked(true)
		var seed_value: int = state.current_combat_rng_seed()
		var stats: PlayerStats = state.current_player_stats()
		var bar := BuildResolver.resolve_rotation(state.rotation, state.unlocked_skills())
		var fight := CombatResolver.resolve(bar, stats, target, state.current_target_duration_ms(), seed_value)
		var before: int = state.phase7.lives
		if not _check(fight.is_valid and state.commit_fight_result(fight, target), "valid native Goon attempt"): break
		_check(state.phase7.lives == before - int(not fight.is_win), "only a defeat spends one life")
		attempts.append({"combat_seed": str(seed_value), "damage": fight.total_health_loss(), "won": fight.is_win,
			"rotation": _skill_ids(bar), "lives_before": before, "lives_after": state.phase7.lives,
			"ranks": plan.ranks, "gold_stolen": fight.gold_stolen, "contract": 0, "node": "3"})
		series.fights.append(attempts.back())
		if fight.is_win:
			completed = _claim_rewards() and state.complete_expedition_to_town() and state.acknowledge_ghit_introduction()
			_check(completed, "Goon win completes the native Tavern")
			break
		if state.phase7.status != "alive" or not _check(state.retry_current_encounter(), "native Goon retry"): break
	return {"hp": target.hp, "mode": mode, "completed": completed, "attempts": attempts,
		"remaining_lives": state.phase7.lives}
