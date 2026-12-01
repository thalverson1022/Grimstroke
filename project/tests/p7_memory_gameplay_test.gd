extends "res://tests/p7_explicit_suspend_test.gd"

var checked_pending_snapshot := false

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


func win_current(state) -> void:
	state.rotation.assign(state.unlocked_skills().slice(0,1))
	state.set_locked(true)
	var result := CombatResolver.CombatResult.new()
	result.is_win = true
	result.gold_stolen = 7
	result.duration_ms = state.current_target_duration_ms()
	result.total_damage = state.current_target_monster().hp
	var gold: int = state.gold
	check(state.commit_fight_result(result,state.current_target_monster()), "commit memory result: " + SaveSystem.last_error)
	check(state.gold == gold + 7 and not state.commit_fight_result(result,state.current_target_monster()), "theft credited once and duplicate result rejected")
	gold = state.gold
	var reward_gold: int = state.current_modified_reward_gold()
	check(state.claim_current_reward(), "claim memory reward: " + SaveSystem.last_error)
	check(state.gold == gold + reward_gold and not state.claim_current_reward(), "reward currency credited once")
	if state.has_pending_reward_choice():
		if not checked_pending_snapshot:
			var choices := JSON.stringify(SaveSystem._serialize(state).pending_reward_choices,"",true,true)
			check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "explicit pending gear snapshot resumes before claim")
			check(JSON.stringify(SaveSystem._serialize(state).pending_reward_choices,"",true,true) == choices and no_generations(), "pending concrete gear survives consume without reroll")
			checked_pending_snapshot = true
		if state.can_add_inventory_item(): check(state.choose_pending_reward_gear(state.pending_reward_choices[0]), "claim concrete gear identity: " + SaveSystem.last_error)
		else: check(state.skip_pending_reward_gear(), "explicitly decline gear when backpack full")
	check(no_generations(), "fight/theft/rewards create no Adventure files")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "memory gameplay profiles isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	await fresh_town(game)
	check(state.gold == 1000, "new Adventure receives the purchase playtest allowance")
	var initial_stock := [state.town_shop_slots.duplicate(true), state.town_potion_offers.duplicate(true), state.town_upgrade_offers.duplicate(true)]
	check(state.depart_adventure("tutorial",state.phase7.revision,state.next_adventure_action_id()), "enter tutorial")
	check(state.choose_current_tavern_encounter(), "enter initial defeat fixture")
	state.rotation.assign(state.unlocked_skills().slice(0,1))
	state.set_locked(true)
	var loss := CombatResolver.CombatResult.new()
	loss.is_win = false
	loss.duration_ms = state.current_target_duration_ms()
	check(state.commit_fight_result(loss,state.current_target_monster()) and state.phase7.lives == 2, "surviving defeat charges one global life in memory")
	game._show_adventure_destination()
	await screen_settled(game)
	check(game._current_screen.navigation_capabilities().save, "unfinished defeat permits Save & Quit")
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "unfinished defeat snapshot restores and consumes")
	check(state.phase7.lives == 2 and state.can_retry_current_encounter() and no_generations(), "resumed defeat preserves life cost and retry state")
	check(state.retry_current_encounter(), "retry unfinished defeat in memory")
	var expected_ids: Array[String] = []
	for index in RunFlow.tavern_encounter_count():
		check(state.tavern_map_choice_made or state.choose_current_tavern_encounter(), "enter tutorial encounter " + str(index))
		for item in state.current_reward().fixed_gear_rewards: expected_ids.append(item.id)
		win_current(state)
		if index + 1 == RunFlow.tavern_encounter_count(): check(state.complete_expedition_to_town(), "complete tutorial to exact town offers")
		else: check(state.continue_after_win(), "continue tutorial " + str(index))
	check(state.earned_talent_points == 6 and state.phase7.lives == 2 and state.inventory.size() == 3 and state.equipped_helm == null and state.equipped_armor == null and state.inventory.map(func(item): return item.id) == expected_ids, "tutorial preserves budget, lives and manually equipped backpack rewards")
	for item in state.inventory.duplicate(): check(state.equip_from_inventory(item), "manual tutorial equipment succeeds")
	check(state.equipped_helm != null and state.equipped_armor != null and state.equipped_trinket != null and state.equipped_trinket.id == "gear.lucky_coin" and state.equipped_helm.slot == GearItem.SlotType.HELM and state.equipped_armor.slot == GearItem.SlotType.ARMOR and state.inventory.is_empty(), "manual Coin/Hood/Doublet keep correct equipped slots and identities")
	check(state.pending_contract_offers.size() == 3 and state.town_potion_offers.size() == 3 and no_generations(), "initial offers and stock stay in memory")
	check([state.town_shop_slots, state.town_potion_offers, state.town_upgrade_offers] == initial_stock and state.shop_round_index == 0, "tutorial never refreshes any town stock")
	state.gold += 100
	check(state.town_shop_transaction("reroll"), "seed paid reroll before contract")
	check(state.acknowledge_ghit_introduction(), "acknowledge broker")
	game._show_adventure_destination()
	await screen_settled(game)
	var town = game._current_screen
	game.activate_navigation("talents",game._settings_menu_layer._navigation_buttons["talents"])
	await settle()
	var overlay = town._talents
	var talent: Talent
	for available in state.ranked_build.primary_tree().talents:
		if available.required_tree_points == 0 and available.prerequisite_ids.is_empty() and not available.get_meta("display_only",false): talent = available; break
	check(overlay.edit_draft("buy",talent.id) and state.ranked_build.rank_of(talent.id) == 0 and no_generations(), "Talent edits stay detached and create no disk snapshot")
	overlay.request_close()
	check(overlay._confirm.visible, "closing changed Talents requires Yes/No")
	overlay._confirm.confirmed.emit()
	await settle()
	check(not overlay.visible and state.ranked_build.rank_of(talent.id) == 1 and no_generations(), "Yes commits allocation in memory")
	var offer: ContractDef = state.pending_contract_offers[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer),offer.offer_node.next_nodes[0].id,state.phase7.revision,state.next_adventure_action_id()), "accept exact generated contract")
	var reached_boss := false
	for encounter in 20:
		var terminal: bool = state.current_route_node.next_nodes.is_empty()
		win_current(state)
		if terminal:
			check(state.complete_expedition_to_town(), "complete real generated contract")
			reached_boss = true
			break
		check(state.continue_after_win(), "commit route clearance")
		check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "enter next owned route node")
	check(reached_boss and state.completed_contract_count == 1 and state.earned_talent_points == 9 and state.phase7.lives == 2, "contract completion preserves progression and lives")
	check(state.shop_round_index == 1 and state.shop_reroll_count == 0 and state.shop_reroll_cost == 5 and state.town_upgrade_offers != initial_stock[2] and state.town_potion_offers != initial_stock[1], "contract completion refreshes all stock and resets reroll escalation")
	var completed_stock := [state.town_shop_slots.duplicate(true), state.town_potion_offers.duplicate(true), state.town_upgrade_offers.duplicate(true)]
	check(not state.complete_expedition_to_town() and [state.town_shop_slots, state.town_potion_offers, state.town_upgrade_offers] == completed_stock, "duplicate completion never refreshes stock twice")
	check(state.needs_secondary_subclass_choice() and state.secondary_subclass_offer_ids.size() == 2, "first contract earns exact secondary pair")
	var secondary: SubclassTree = state.secondary_subclass_choices()[0]
	check(state.choose_secondary_tree(secondary) and not state.choose_secondary_tree(secondary), "secondary choice commits once without writing")
	check(state.selected_trees.size() == 2 and state.ranked_build.rank_of(talent.id) == 1 and no_generations(), "secondary preserves primary allocation and memory-only gameplay")
	var expected_gold: int = state.gold
	var expected_offers: Array = SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers)
	check(SaveSystem.suspend_run(state), "explicitly suspend full tutorial/contract build")
	var parked := FileAccess.get_file_as_string(SaveSystem.save_path)
	var practice := TrainingRoomState.new()
	practice.content_registry = BuildContentRegistry.adventure()
	check(PracticeSaveSystem.save_setup(practice,true), "Practice explicit setup still writes its independent profile: " + PracticeSaveSystem.last_error)
	var restored_practice := TrainingRoomState.new()
	restored_practice.content_registry = practice.content_registry
	check(PracticeSaveSystem.load_setup(restored_practice).status == "loaded" and FileAccess.get_file_as_string(SaveSystem.save_path) == parked, "Practice setup reload preserves parked Adventure")
	var practice_bytes := FileAccess.get_file_as_string(PracticeSaveSystem.save_path)
	game._on_contract_test_pressed(909,6,"tree.bladedancer","")
	await screen_settled(game)
	check(state.is_test_mode and SaveSystem.session_only and FileAccess.get_file_as_string(SaveSystem.save_path) == parked, "Test Mode entry preserves parked Adventure")
	game._current_screen._on_save_and_quit_pressed()
	await screen_settled(game)
	check(not SaveSystem.session_only and FileAccess.get_file_as_string(SaveSystem.save_path) == parked and FileAccess.get_file_as_string(PracticeSaveSystem.save_path) == practice_bytes, "Test Mode Save & Quit preserves both independent save namespaces")
	var loaded = state.get_script().new()
	check(SaveSystem.resume_run_result(loaded).status == "loaded", "restore full tutorial/contract build")
	check(loaded.gold == expected_gold and loaded.earned_talent_points == 9 and loaded.ranked_build.rank_of(talent.id) == 1 and loaded.selected_trees[1].id == secondary.id and loaded.phase7.lives == 2, "explicit snapshot retains rewards, ranks, secondary and lives")
	var restored_offers := SaveSystem._pending_contract_offers_to_data(loaded.pending_contract_offers)
	print("RESTORED_OFFERS_RAW_DIFFERENCE=", first_difference(expected_offers,restored_offers))
	print("RESTORED_OFFERS_CANONICAL_DIFFERENCE=", first_difference(canonical_snapshot(expected_offers),canonical_snapshot(restored_offers)))
	check(no_generations(), "consumed snapshot cannot resurrect files")
	check(snapshot_equal(canonical_snapshot(expected_offers),canonical_snapshot(restored_offers)), "consumed snapshot restores every offer field")
	loaded.free()
	game.queue_free()
	await process_frame
	print("Memory gameplay: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
