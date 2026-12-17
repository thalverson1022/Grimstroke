extends "res://tests/p7_m8_t3_power_probe.gd"
## Connected late progression with matchup selection from an earned C18 save.

const EARNED := "res://tests/fixtures/m8_observation_checkpoint.json"
var parked := false


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	state = root.get_node("BuildState")
	case_name = "t7_late_planning"
	series = _new_series()
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(EARNED))
	if not _check(parsed.error == "" and parsed.data is Dictionary, "earned C18 fixture"):
		quit(1)
		return
	parsed.data.suspension = SaveSystem.SUSPENSION
	_write_json(SaveSystem.save_path, parsed.data)
	if not _check(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(),
			"load earned C18 fixture"):
		quit(1)
		return
	primary = state.selected_trees[0].id.get_slice(".", 1)
	policy = "optimized"
	var old_path := SaveSystem.save_path
	SaveSystem.save_path = report_dir.path_join("late_retry_resume.json")
	_check(Phase7AdventureBoundary.initialize(), "initialize isolated suspension marker")
	var parent = state
	var road_rows := {}
	var road_routes := [] if OS.get_environment("M8_T7_SKIP_ROAD") == "1" else ["hermit", "ridge"]
	for route: String in road_routes:
		state = SaveSystem.detached_candidate(parent)
		series = _new_series()
		series.initial = _snapshot()
		_prepare_town(true)
		_road_services()
		series.outcome = "conquered" if _road(route) else "stalled"
		series.final = _snapshot()
		road_rows[route] = series
		state.free()
	state = parent
	series = _new_series()
	series.initial = _snapshot()
	var board_is_earned := true
	while state.completed_contract_count < 30 and state.phase7.status == "alive":
		if not _planned_contract(not board_is_earned): break
		board_is_earned = false
		print("T7 planned route has cleared C", state.completed_contract_count, ", lives=", state.phase7.lives)
	series.final = _snapshot()
	series.outcome = "c30_complete" if state.has_c30_completion() and state.completed_contract_count >= 30 else "stalled"
	SaveSystem.save_path = old_path
	_write_json(report_dir.path_join("late_planning.json"), {"road": road_rows, "contracts": series,
		"source_sha256": FileAccess.get_sha256(EARNED), "resumed_generated_room": parked})
	if internal_errors == 0: print("PASS: earned late contract planning and exact Resume checks")
	quit(1 if internal_errors else 0)


func _planned_contract(verify_resume: bool) -> bool:
	_prepare_town(true)
	var number: int = state.completed_contract_count + 1
	var built := _current_build()
	var best_score := -INF
	var best_offer: ContractDef
	var first: ContractRouteNode
	var chosen_scores := {}
	for offer: ContractDef in state.pending_contract_offers:
		var scores := {}
		var plan := _route_plan(offer.offer_node.next_nodes, built, scores)
		if float(plan.get("score", -INF)) <= best_score: continue
		best_score = plan.score
		best_offer = offer
		first = plan.node
		chosen_scores = scores
	if not _check(best_offer != null and first != null, "select a prepared contract route"): return false
	_record_route(best_offer.offer_node.next_nodes, first, number)
	if not _check(state.accept_adventure_offer(state.contract_offer_key(best_offer), first.id, state.phase7.revision,
			state.next_adventure_action_id()), "depart with the selected contract"): return false
	if verify_resume and not parked:
		var expected := _monster_witness()
		if not _check(SaveSystem.suspend_run(state), "suspend a generated late encounter"): return false
		var outcome := SaveSystem.resume_run_result(state)
		if not _check(outcome.status == "loaded", "resume a generated late encounter: " + outcome.get("message", "")): return false
		var restored := _monster_witness()
		if not _check(restored == expected, "late combat stats and seed survive Resume: %s / %s" % [expected, restored]): return false
		parked = true
	while state.phase7.status == "alive":
		if not _fight_with_retries(false, number): return false
		var node: ContractRouteNode = state.current_route_node
		if node.next_nodes.is_empty():
			if number == 30: return _check(state.finish_c30_rewards(), "settle native C30 rewards")
			return _check(state.complete_expedition_to_town(), "complete planned contract")
		if not _check(state.continue_after_win(), "continue to next route decision"): return false
		var current_choices: Array[ContractRouteNode] = state.current_route_node.next_nodes
		var selected: ContractRouteNode = _route_plan(current_choices, built, chosen_scores).node
		_record_route(current_choices, selected, number)
		if not _check(state.choose_contract_route_node(selected), "enter selected matchup"): return false
	return false


func _current_build() -> Dictionary:
	return _resolve(state.ranked_build, state.equipped_gear(), state.cathedral_blessings)


func _route_plan(nodes: Array[ContractRouteNode], built: Dictionary, cached: Dictionary) -> Dictionary:
	var result := {"node": nodes[0], "score": -INF}
	for node: ContractRouteNode in nodes:
		if not cached.has(node.id):
			var draft := GeneratedMonsterDraft.from_dictionary(node.generated_encounter_payload)
			var target := draft.to_monster()
			var window := draft.duration_ms
			var potions: Array = state.carried_potions if node.next_nodes.is_empty() else []
			var score := _route_damage(built, target, window, potions) / (2.0 * target.hp)
			if not node.next_nodes.is_empty():
				score = minf(score, _route_plan(node.next_nodes, built, cached).score)
			cached[node.id] = score
		if float(cached[node.id]) > float(result.score):
			result = {"node": node, "score": cached[node.id]}
	return result


func _route_damage(built: Dictionary, target: Monster, window: int, potions: Array) -> float:
	var current := _skill_ids(state.rotation)
	var bars: Array = [current, ["skill.quick_cut"], ["skill.heavy_slash"],
		["skill.quick_cut", "skill.heavy_slash"]]
	var best := 0.0
	for bar: Array in bars:
		best = maxf(best, _calibrate(built, bar, target, window, potions))
	return best


func _monster_witness() -> Array:
	var node: ContractRouteNode = state.current_route_node
	var target: Monster = state.current_target_monster()
	var defenses := []
	for field: String in GeneratedMonsterDraft.MONSTER_DEFENSE_FIELDS:
		defenses.append(target.get(field))
	return [node.id, target.id, target.hp, state.current_target_duration_ms(), defenses, state.current_combat_rng_seed()]
