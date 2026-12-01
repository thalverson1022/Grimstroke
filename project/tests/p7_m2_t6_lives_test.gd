extends "res://tests/p7_m2_t5_contracts_test.gd"

func loss(state) -> CombatResolver.CombatResult:
	var result := win(state, 5)
	result.is_win = false
	return result

func enter(state) -> void:
	check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "enter reachable exact enemy")

func tutorial(state) -> void:
	check(SaveSystem.delete_save(), "clear tutorial fixture")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	state.introduction_pending = false
	check(SaveSystem.save_run(state) and state.initialize_town_shop(), "tutorial starting 3/3 saved")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "tutorial departure")

func ended(state, cause: String) -> void:
	check(state.phase7.lives == 0 and state.phase7.cause == cause and state.phase7.status == "failed" and state.adventure_resume_destination() == "ended", "zero commits ended before navigation: " + cause)
	check(not state.retry_current_encounter() and not state.flee_encounter() and not state.can_visit_town(), "ended has no revival path")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.lives == 0 and state.adventure_resume_destination() == "ended", "ordinary resume retains zero and summary")

func run() -> void:
	var state = root.get_node("BuildState")
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "T6 isolated paths")
	# First tutorial opener now has exactly the same global costs.
	tutorial(state)
	check(state.phase7.lives == 3 and state.phase7.max_lives == 3 and not state.is_unlimited_retry_encounter(), "fresh Adventure has 3/3, no opener exemption")
	check(state.commit_first_tavern_encounter() and not state.choose_current_tavern_encounter(), "first entry durable and duplicate rejected")
	for remaining in [2,1,0]:
		var enemy: Monster = state.current_target_monster()
		var result := loss(state)
		var before: int = state.phase7.lives
		SaveSystem.write_fault = func(stage): return stage == "write"
		check(not state.commit_fight_result(result, enemy) and state.phase7.lives == before, "failed loss save publishes no life debit")
		SaveSystem.write_fault = Callable()
		check(state.commit_fight_result(result, enemy) and state.phase7.lives == remaining, "valid tutorial defeat costs exactly one")
		check(not state.commit_fight_result(result, enemy) and state.phase7.lives == remaining, "duplicate resolved loss rejected")
		check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.lives == remaining, "loss reload retains life")
		if remaining > 0:
			check(state.retry_current_encounter() and state.phase7.lives == remaining and state.current_target_monster().id == enemy.id, "free retry prepares same exact enemy")
	ended(state, "Defeat")
	# Loss followed by flee is two separate costs; coverage survives reload.
	fixture(state)
	reserve_depart(state)
	enter(state)
	var target: String = state.current_route_node.id
	check(state.commit_fight_result(loss(state), state.current_target_monster()) and state.phase7.lives == 2, "contract defeat consumes one global life")
	var rev: int = state.phase7.revision
	var expedition: String = state.phase7.expedition.id
	SaveSystem.write_fault = func(stage): return stage == "replacement"
	check(not state.flee_encounter(rev, expedition) and state.phase7.lives == 2 and state.current_route_node.id == target, "failed flee retains life encounter result")
	SaveSystem.write_fault = Callable()
	check(state.flee_encounter(rev, expedition) and state.phase7.lives == 1 and state.current_route_node == state.active_contract.offer_node, "loss then flee restores start with one life")
	check(not state.flee_encounter(rev, expedition) and state.phase7.lives == 1, "stale flee cannot debit again")
	check(state.phase7.expedition.branches.is_empty() and state.phase7.expedition.withdrawal_covered, "flee reopens only initial commitment and covers exit")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.contract_abandonment_cost() == 0 and state.phase7.expedition.withdrawal_covered, "coverage survives reload")
	check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]) and state.phase7.expedition.withdrawal_covered, "reentry preparation preserves paid coverage")
	var invalid := win(state)
	invalid.is_valid = false
	check(not state.commit_fight_result(invalid, state.current_target_monster()) and state.phase7.lives == 1 and state.phase7.expedition.withdrawal_covered, "invalid simulation spends no life and preserves withdrawal coverage")
	check(state.commit_fight_result(win(state), state.current_target_monster()) and not state.phase7.expedition.withdrawal_covered, "new attempt clears coverage")
	check(state.claim_current_reward(), "claim win before map")
	if state.has_pending_reward_choice(): check(state.skip_pending_reward_gear(), "settle gear")
	check(state.continue_after_win() and state.contract_abandonment_cost() == 1, "post victory map exit costs one life")
	SaveSystem.write_fault = func(stage): return stage == "replacement"
	check(not state.abandon_contract_to_town() and state.phase7.lives == 1 and state.phase7.status == "alive" and state.run_phase == state.RunPhase.CONTRACT_ROUTE, "failed zero-life map exit retains live final-life map")
	SaveSystem.write_fault = Callable()
	check(state.abandon_contract_to_town(), "final life paid exit retry commits")
	ended(state, "Map abandonment")
	# Pre-fight flee can itself spend the last life.
	tutorial(state)
	check(state.choose_current_tavern_encounter(), "tutorial explicit entry")
	state.phase7.lives = 1
	check(SaveSystem.save_run(state), "last life tutorial fixture saved")
	SaveSystem.write_fault = func(stage): return stage == "replacement"
	check(not state.flee_encounter() and state.phase7.lives == 1 and state.phase7.status == "alive" and state.tavern_map_choice_made, "failed zero-life flee retains alive entered encounter")
	SaveSystem.write_fault = Callable()
	check(state.flee_encounter(), "last life tutorial flee retry")
	ended(state, "Encounter withdrawal")
	# Paid withdrawal permits a free contract exit, never the final offer.
	fixture(state)
	reserve_depart(state)
	enter(state)
	check(state.flee_encounter() and state.phase7.lives == 2 and state.abandon_contract_to_town() and state.phase7.lives == 2, "paid flee then permitted abandonment has no second debit")
	reserve_depart(state)
	check(state.abandon_contract_to_town(), "free preentry exit leaves final offer")
	reserve_depart(state)
	enter(state)
	check(state.flee_encounter() and state.phase7.expedition.withdrawal_covered and not state.abandon_contract_to_town(), "final offer cannot abandon even with coverage")
	# Tutorial map remains linear and cannot leave the expedition.
	tutorial(state)
	check(state.choose_current_tavern_encounter() and state.flee_encounter(), "first tutorial flee before attempt")
	check(state.needs_tavern_map_choice() and state.current_encounter_index == 0 and not state.can_visit_town() and not state.abandon_contract_to_town(), "tutorial flee offers same encounter, no skip or town")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.expedition.withdrawal_covered and state.needs_tavern_map_choice(), "tutorial map coverage and position resume")
	# Route checkpoints and legacy empty checkpoint fields preserve prior branches.
	fixture(state)
	reserve_depart(state)
	for step in 2:
		enter(state)
		check(state.commit_fight_result(win(state), state.current_target_monster()) and state.claim_current_reward(), "clear route prefix")
		if state.has_pending_reward_choice(): check(state.skip_pending_reward_gear(), "settle route prefix gear")
		check(state.continue_after_win(), "prefix checkpoint")
	var cleared: String = state.current_route_node.id
	var earlier: Dictionary = state.phase7.expedition.branches.duplicate(true)
	enter(state)
	check(state.flee_encounter() and state.current_route_node.id == cleared, "flee restores latest cleared position without descendants")
	earlier.erase(cleared)
	check(state.phase7.expedition.branches == earlier and not state.choose_contract_route_node(state.active_contract.offer_node.next_nodes[0]), "earlier branch commitments remain closed")
	enter(state)
	state.phase7.expedition.last_cleared_node = ""
	state.phase7.expedition.cleared_nodes.clear()
	state.phase7.lives = 3
	check(SaveSystem.save_run(state) and state.flee_encounter() and state.current_route_node.id == cleared, "supported old empty checkpoints use latest reward receipt")
	# Exact shortcut graph: the most recently cleared elite, not its earlier
	# alternate parent, owns the merge checkpoint (including old empty fields).
	fixture(state)
	var orbit := -1
	for seed in range(1,40):
		state.adventure_seed = seed
		check(state.start_generated_contract_loop_offer(), "generate deterministic shortcut fixture")
		state.active_contract = null
		state.current_route_node = null
		for index in state.pending_contract_offers.size():
			if state.pending_contract_offers[index].template_id == "elite_orbit": orbit = index
		if orbit >= 0: break
	check(orbit >= 0 and SaveSystem.save_run(state), "exact elite-orbit offer fixture saved")
	if orbit >= 0:
		reserve_depart(state, orbit)
		for node_id in ["alternate", "elite_orbit"]:
			var selected: ContractRouteNode
			for node in state.current_route_node.next_nodes:
				if node.generated_node_id == node_id: selected = node
			check(state.choose_contract_route_node(selected), "enter shortcut prefix " + node_id)
			check(state.commit_fight_result(win(state), state.current_target_monster()) and state.claim_current_reward(), "win shortcut prefix")
			if state.has_pending_reward_choice(): check(state.skip_pending_reward_gear(), "settle shortcut loot")
			check(state.continue_after_win(), "clear shortcut prefix")
		for legacy in [false,true]:
			var elite_id: String = state.current_route_node.id
			var prior: Dictionary = state.phase7.expedition.branches.duplicate(true)
			enter(state)
			if legacy:
				state.phase7.expedition.last_cleared_node = ""
				state.phase7.expedition.cleared_nodes.clear()
				check(SaveSystem.save_run(state), "persist supported empty shortcut checkpoint")
			check(state.flee_encounter() and state.current_route_node.id == elite_id, "shortcut flee restores elite predecessor (legacy=" + str(legacy) + ")")
			prior.erase(elite_id)
			check(state.phase7.expedition.branches == prior and state.current_route_node.next_nodes.size() == 1 and state.current_route_node.next_nodes[0].generated_node_id == "merge_b", "shortcut cannot reopen alternate branch or bypass mandatory gate")
	# Max-life increases change missing-life calculation without any healing.
	state.phase7.max_lives = 5
	var door: GearItem = load("res://data/gear/deaths_door.tres")
	state.grant_gear(door, true)
	for current in [5,4,3,2,1]:
		state.phase7.lives = current
		var stats: PlayerStats = state.current_player_stats()
		var flags: Dictionary = stats.special_effects.get("legendary", {})
		check(int(flags.get("missing_attempts", -1)) == 5-current and CombatResolver._legendary_death_door(stats) == maxf(1,2*(5-current)), "Death Door max5 derives missing global lives: " + str(current))
		var inherited: PlayerStats = BuildResolver.resolve_stats(state.selected_class, [], [], [], 0, [], {"death_door":true})
		state._with_legendary_encounter_context(inherited)
		check(CombatResolver._legendary_death_door(inherited) == CombatResolver._legendary_death_door(stats) and CardStyle.legendary_stat_lines(inherited).has("Death's Door: x%.0f damage; Exsanguinate excluded" % maxf(1,2*(5-current))), "inherited Death Door and stat wording share global life context")
	var practice := TrainingRoomState.new()
	check(practice.set_legendary_missing_attempts(3), "Practice simulated missing lives input")
	var simulated := PlayerStats.new()
	simulated.special_effects["legendary"] = {"death_door":true}
	practice._with_legendary_practice_context(simulated)
	check(CombatResolver._legendary_death_door(simulated) == 6 and state.phase7.lives == 1, "Practice Death Door simulation independent of Adventure lives")
	print("Phase7 M2 T6 lives: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
