extends "res://tests/p7_m2_t3_town_test.gd"

func snapshot_equal(left: Variant, right: Variant) -> bool:
	if typeof(left) != typeof(right): return false
	if left is Dictionary:
		if left.size() != right.size(): return false
		for key in left:
			if not right.has(key) or not snapshot_equal(left[key], right[key]): return false
		return true
	if left is Array:
		if left.size() != right.size(): return false
		for i in left.size():
			if not snapshot_equal(left[i], right[i]): return false
		return true
	if typeof(left) == TYPE_FLOAT:
		return is_finite(left) and is_finite(right) and absf(left - right) <= 1e-14 * maxf(1.0, absf(left))
	return left == right

func canonical_snapshot(value: Variant) -> Variant:
	# Match T2's persisted JSON comparison: normalize JSON numeric spelling first.
	return StrictSaveJson.read(JSON.stringify(value, "", true, true)).data

func first_difference(left: Variant, right: Variant, path: String = "offers") -> String:
	if typeof(left) != typeof(right): return "%s: %s(%s) vs %s(%s)" % [path, type_string(typeof(left)), str(left).left(80), type_string(typeof(right)), str(right).left(80)]
	if left is Dictionary:
		if left.size() != right.size(): return path + ": dictionary size"
		for key in left:
			if not right.has(key): return path + ": missing " + str(key)
			var difference := first_difference(left[key], right[key], path + "." + str(key))
			if difference != "": return difference
		return ""
	if left is Array:
		if left.size() != right.size(): return path + ": array size"
		for index in left.size():
			var difference := first_difference(left[index], right[index], path + "[" + str(index) + "]")
			if difference != "": return difference
		return ""
	return "" if snapshot_equal(left, right) else "%s: %s vs %s" % [path, str(left), str(right)]

func unused_offers(state) -> Array:
	return SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers.filter(func(offer): return state.contract_offer_key(offer) != state.phase7.reserved_offer_id))

func active_graph_identity(state) -> bool:
	return state.active_contract == state.pending_contract_offer_by_id(state.phase7.reserved_offer_id) and SaveSystem._collect_route_nodes(state.active_contract.offer_node).has(state.current_route_node)

func offers(state) -> String:
	return JSON.stringify(state.pending_contract_offers.map(func(offer): return offer.generated_route_state()))

func fixture(state) -> void:
	check(SaveSystem.delete_save(), "clear isolated fixture")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	state.introduction_pending = false
	state.earned_talent_points = 6
	state.ranked_build.set_budget(6)
	state.phase7.tutorial_completed = true
	check(state.start_generated_contract_loop_offer(), "materialize initial three exact offers")
	state.active_contract = null
	state.current_route_node = null
	check(SaveSystem.save_run(state) and state.initialize_town_shop(), "save town fixture with gear and potions")

func reserve_depart(state, index: int = 0) -> void:
	check(state.reserve_adventure_offer(state.contract_offer_key(state.pending_contract_offers[index]), state.phase7.revision, state.next_adventure_action_id()), "reserve exact offer")
	check(state.depart_adventure("contract", state.phase7.revision, state.next_adventure_action_id()), "depart reserved exact offer")

func prepare(state) -> void:
	state.rotation.assign(state.unlocked_skills().slice(0,1))
	state.set_locked(true)

func win(state, stolen: int = 7) -> CombatResolver.CombatResult:
	prepare(state)
	var result := CombatResolver.CombatResult.new()
	result.is_win = true
	result.gold_stolen = stolen
	result.duration_ms = state.current_target_duration_ms()
	result.total_damage = state.current_target_monster().hp
	return result

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated T5 profile paths")
	if failed:
		quit(1)
		return
	var state = root.get_node("BuildState")
	fixture(state)
	var original := offers(state)
	var stock: Array = state.town_shop_slots.duplicate(true)
	var potions: Array = state.town_potion_offers.duplicate(true)
	var set_id: String = state.phase7.offer_set_id
	for index in [0,2,1,0]:
		var revision: int = state.phase7.revision
		var action: String = state.next_adventure_action_id()
		var id: String = state.contract_offer_key(state.pending_contract_offers[index])
		check(state.reserve_adventure_offer(id, revision, action), "free reservation switch")
		check(not state.reserve_adventure_offer(id, revision, action), "stale reservation rejected")
		check(offers(state) == original and state.gold == 0 and state.phase7.offer_set_id == set_id, "reservation preserves exact routes and set without payment")
	check(SaveSystem.load_run_result(state).status == "loaded" and offers(state) == original, "reservation exact reload")
	state.gold = 1357
	state.inventory.append(load("res://data/gear/bandit_blade.tres").duplicate(true))
	check(SaveSystem.save_run(state), "persist synthetic prior earned rewards")
	var earned_item: String = state.inventory[0].instance_id
	SaveSystem.write_fault = func(stage): return stage == "replacement"
	check(not state.depart_adventure("contract", state.phase7.revision, state.next_adventure_action_id()) and state.can_visit_town(), "failed departure leaves town and reservation unchanged")
	var expected_departure := FileAccess.get_file_as_string(SaveSystem.save_path + ".tmp")
	SaveSystem.write_fault = Callable()
	check(state.depart_adventure("contract", state.phase7.revision, state.next_adventure_action_id()), "departure retries retained candidate")
	check(FileAccess.get_file_as_string(SaveSystem.save_path) == expected_departure, "departure retry commits byte-exact candidate")
	check(SaveSystem.load_run_result(state).status == "loaded" and offers(state) == original and state.contract_abandonment_reason() == "", "pre-entry expedition reload preserves all offers")
	var expedition_id: String = state.phase7.expedition.id
	var revision: int = state.phase7.revision
	SaveSystem.write_fault = func(stage): return stage == "replacement"
	check(not state.abandon_contract_to_town(revision, expedition_id) and offers(state) == original, "failed abandonment retains offer and expedition")
	SaveSystem.write_fault = Callable()
	check(state.abandon_contract_to_town(revision, expedition_id), "free pre-entry abandonment")
	check(state.gold == 1357 and state.earned_talent_points == 6 and state.inventory[0].instance_id == earned_item, "abandonment retains earned gold points and exact item")
	check(state.pending_contract_offers.size() == 2 and state.phase7.offer_set_id == set_id and state.completed_contract_count == 0 and state.town_shop_slots == stock and state.town_potion_offers == potions, "three to two preserves set progression stock")
	reserve_depart(state)
	check(not state.abandon_contract_to_town(revision, expedition_id), "stale confirmation cannot abandon later expedition")
	check(state.abandon_contract_to_town(), "two to one pre-entry abandonment")
	reserve_depart(state)
	check(not state.abandon_contract_to_town() and "final" in state.contract_abandonment_reason(), "final offer cannot be abandoned before entry")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.pending_contract_offers.size() == 1 and not state.abandon_contract_to_town(), "final offer commitment reload")

	fixture(state)
	state.gold = 10000
	state.phase7.lives = 2
	check(SaveSystem.save_run(state) and state.town_shop_transaction("reroll"), "completion fixture begins with a used paid reroll")
	reserve_depart(state)
	original = offers(state)
	stock = state.town_shop_slots.duplicate(true)
	potions = state.town_potion_offers.duplicate(true)
	var unused: Array = unused_offers(state)
	var stale_node: ContractRouteNode = state.current_route_node.next_nodes[0]
	var entered_id: String = state.current_route_node.next_nodes[0].id
	SaveSystem.write_fault = func(stage): return stage == "replacement"
	check(not state.choose_contract_route_node(state.current_route_node.next_nodes[0]) and state.phase7.expedition.entered_encounter == "" and state.run_phase == state.RunPhase.CONTRACT_ROUTE, "failed route entry leaves position and encounter uncommitted")
	var expected_entry := FileAccess.get_file_as_string(SaveSystem.save_path + ".tmp")
	SaveSystem.write_fault = Callable()
	check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "entry retries retained candidate")
	check(FileAccess.get_file_as_string(SaveSystem.save_path) == expected_entry, "entry retry stable concrete encounter")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.expedition.entered_encounter == entered_id and state.current_route_node.id == entered_id and offers(state) == original, "entered encounter and exact unused offers reload")
	check(active_graph_identity(state) and not state.can_commit_contract_route_node(stale_node), "loaded current node belongs to owned active graph and stale node cannot enter")
	print("UNUSED_RAW_VARIANT_DIFFERENCE=", first_difference(unused_offers(state), unused))
	check(snapshot_equal(canonical_snapshot(unused_offers(state)), canonical_snapshot(unused)), "entry and reload preserve complete unused offer snapshots")
	check(not state.abandon_contract_to_town(), "entry cannot take free abandonment")
	var reached_boss := false
	for encounter in 20:
		var node_id: String = state.current_route_node.id
		var terminal: bool = state.current_route_node.next_nodes.is_empty()
		var result := win(state)
		var gold: int = state.gold
		SaveSystem.write_fault = func(stage): return stage == "replacement"
		check(not state.commit_fight_result(result, state.current_target_monster()) and state.gold == gold and state.phase7.result.is_empty(), "failed contract attempt preserves preparation and theft")
		var expected_result := FileAccess.get_file_as_string(SaveSystem.save_path + ".tmp")
		SaveSystem.write_fault = Callable()
		check(state.commit_fight_result(result, state.current_target_monster()), "commit valid contract result")
		check(FileAccess.get_file_as_string(SaveSystem.save_path) == expected_result, "attempt retry byte-exact")
		check(state.pending_contract_offers.size() == 3 and offers(state) == original and state.gold == gold + 7 and not state.commit_fight_result(result, state.current_target_monster()), "combat retains three exact offers and theft once")
		check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.result.outcome == "win" and state.current_route_node.id == node_id, "pending result resumes before any claim")
		check(snapshot_equal(canonical_snapshot(unused_offers(state)), canonical_snapshot(unused)) and active_graph_identity(state), "combat and pending-result reload preserve all unused encounters rewards edges and owned graph")
		check(not state.continue_after_win() and not state.complete_expedition_to_town(), "cannot skip unpaid reward")
		var points: int = state.earned_talent_points
		var claimed_gold: int = state.gold
		SaveSystem.write_fault = func(stage): return stage == "replacement"
		check(not state.claim_current_reward() and not state.has_claimed_current_reward() and state.gold == claimed_gold and state.earned_talent_points == points, "failed contract reward claim preserves currency points and receipt")
		var expected_claim := FileAccess.get_file_as_string(SaveSystem.save_path + ".tmp")
		SaveSystem.write_fault = Callable()
		check(state.claim_current_reward(), "claim contract reward atomically")
		check(FileAccess.get_file_as_string(SaveSystem.save_path) == expected_claim, "contract claim retry retains exact rolled gear and reward receipt")
		check(state.earned_talent_points == points + (3 if terminal else 0), "contract awards three points only at boss claim")
		check(not state.claim_current_reward(), "duplicate contract claim rejected")
		if state.has_pending_reward_choice():
			var pending := JSON.stringify(SaveSystem._serialize(state).pending_reward_choices)
			check(not state.continue_after_win() and not state.complete_expedition_to_town(), "pending gear blocks route and completion")
			check(SaveSystem.load_run_result(state).status == "loaded" and JSON.stringify(SaveSystem._serialize(state).pending_reward_choices) == pending, "pending concrete reward choices reload without reroll")
			check(state.skip_pending_reward_gear(), "explicitly decline pending contract gear")
		if terminal:
			reached_boss = true
			SaveSystem.write_fault = func(stage): return stage == "replacement"
			check(not state.complete_expedition_to_town() and state.completed_contract_count == 0 and state.earned_talent_points == 9 and state.town_shop_slots == stock and state.town_potion_offers == potions, "failed completion keeps claimed points and old stock with no progression")
			var expected_completion := FileAccess.get_file_as_string(SaveSystem.save_path + ".tmp")
			SaveSystem.write_fault = Callable()
			check(state.complete_expedition_to_town(), "completion retries retained candidate")
			check(state.phase7.lives == 2 and state.phase7.max_lives == 3, "contract completion does not heal lives")
			check(FileAccess.get_file_as_string(SaveSystem.save_path) == expected_completion, "completion retry exact offers gear potions secondary choices")
			check(state.can_visit_town() and state.completed_contract_count == 1 and state.earned_talent_points == 9 and state.pending_contract_offers.size() == 3 and offers(state) != original, "completion returns town with new three offers and progression once")
			check(state.shop_round_index == 1 and state.shop_reroll_count == 0 and not state.shop_reroll_used and state.shop_reroll_cost == state.SHOP_REROLL_INITIAL_COST and state.town_potion_offers != potions and state.town_shop_slots != stock, "boss completion refreshes gear potions and reroll once")
			var secondary: Array = state.secondary_subclass_offer_ids.duplicate()
			check(secondary.size() == 2 and state.needs_secondary_subclass_choice() and state.secondary_subclass_choices().size() == 2, "fixed secondary pair earned and available without forcing a claim")
			check(not state.complete_expedition_to_town() and SaveSystem.load_run_result(state).status == "loaded" and state.secondary_subclass_offer_ids == secondary and state.completed_contract_count == 1, "duplicate completion and reload cannot regenerate options or progression")
			reserve_depart(state)
			check(state.selected_trees.size() == 1 and state.secondary_subclass_offer_ids == secondary, "pending secondary allows next departure")
			break
		SaveSystem.write_fault = func(stage): return stage == "replacement"
		check(not state.continue_after_win() and state.run_phase == state.RunPhase.RESULT and state.phase7.expedition.last_cleared_node != node_id, "failed Continue retains result and checkpoint")
		SaveSystem.write_fault = Callable()
		check(state.continue_after_win(), "Continue commits last-cleared checkpoint")
		check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.expedition.last_cleared_node == node_id and state.phase7.expedition.entered_encounter == "" and state.phase7.result.is_empty(), "last-cleared route position reload")
		check(not state.choose_contract_route_node(state.current_route_node), "cleared encounter cannot be entered again for duplicate rewards")
		check(state.contract_abandonment_reason() == "" and state.contract_abandonment_cost() == 1, "post-victory abandonment requires one global life")
		check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "next route choice enters")
	check(reached_boss, "real generated route reaches mandatory terminal boss")

	# Existing retry rules are T6's next task; new result metadata must not break them.
	fixture(state)
	reserve_depart(state)
	check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "loss fixture entry")
	var loss := win(state, 0)
	loss.is_win = false
	check(state.commit_fight_result(loss, state.current_target_monster()) and state.phase7.result.outcome == "loss", "contract loss result durable")
	check(state.retry_current_encounter() and state.phase7.result.is_empty() and state.adventure_resume_destination() == "expedition", "retry clears pending recap and restores preparation")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.run_phase == state.RunPhase.PLANNING and state.phase7.expedition.entered_encounter == state.current_route_node.id, "retry reload preserves committed encounter")
	prepare(state)
	check(state.commit_fight_result(loss, state.current_target_monster()) and state.phase7.lives == 1, "second loss leaves final global life")
	check(state.retry_current_encounter(), "final life permits free retry preparation")
	prepare(state)
	check(state.commit_fight_result(loss, state.current_target_monster()) and state.adventure_resume_destination() == "ended" and state.phase7.status == "failed", "existing terminal loss retains ended routing")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.adventure_resume_destination() == "ended", "terminal contract loss resumes ended")
	print("Phase7 M2 T5 contracts: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
