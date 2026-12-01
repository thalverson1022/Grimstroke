extends "res://tests/p7_m2_t5_contracts_ui_test.gd"
## One connected Adventure; genuine resolver/playback in the tutorial and
## synthetic contract wins through production transactions to bound balance.

func capture_pair(label: String, control: Control = null) -> void:
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		if control != null: fits(control, label)
		await shot("t7_" + label + "_" + str(dimensions.x))
	await size_to(Vector2i(1280,720))

func claim_and_wait(combat) -> void:
	await settle()
	await point_click(combat._continue_button)
	for frame in 900:
		await process_frame
		if not is_instance_valid(combat) or not combat._reward_continue_busy: break
	await settle()
	check(not is_instance_valid(combat) or not combat._continue_button.is_visible_in_tree() or root.get_node("BuildState").has_claimed_current_reward(), "pointer claim commits after result reveal settles")
	if failed:
		await shot("t7_claim_failure")
		quit(1)

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "T7 all profiles isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	game._on_new_game_pressed(918273)
	await screen_settled(game)
	var registry := BuildContentRegistry.adventure()
	game._current_screen._on_class_selected(registry.classes["class.rogue"])
	await screen_settled(game)
	game._current_screen._on_tree_selected(registry.trees["tree.bladedancer"])
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var run_id: String = state.phase7.run_id
	var town = game._current_screen
	await point_click(town._introduction._proceed_button)
	check(state.phase7.lives == 3 and state.can_visit_town(), "fresh selected class and primary reach 3/3 town")
	var gear_stock: Array = state.town_shop_slots.duplicate(true)
	var potion_stock: Array = state.town_potion_offers.duplicate(true)
	await capture_pair("town")
	town.navigate_destination("Tavern")
	await settle()
	await point_click(town._tavern_story._proceed_button)
	await screen_settled(game)
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await settle()
	var actual_results := 0
	for encounter in 4:
		check(state.current_encounter_index == encounter and not state.can_visit_town(), "connected tutorial encounter " + str(encounter))
		if encounter > 0 and state.ranked_build.unspent_points() > 0:
			var talent: Talent = registry.talents["talent.bladedancer.rending_slash" if encounter == 1 else "talent.bladedancer.wet_stone"]
			check(state.select_talent(talent), "allocate earned tutorial point through production build API")
		# Pick a legal simple rotation with the real current build and RNG. This
		# bounds the fixture without changing monster stats or granting resources.
		var best_damage := -1.0
		var best: Array[Skill] = []
		for first in state.unlocked_skills():
			for second in state.unlocked_skills():
				var candidate: Array[Skill] = []
				for slot in 10: candidate.append(first if slot % 2 == 0 else second)
				var preview := CombatResolver.resolve(BuildResolver.resolve_rotation(candidate, state.unlocked_skills()), state.current_player_stats(), state.current_target_monster(), state.current_target_duration_ms(), state.current_combat_rng_seed())
				if preview.is_valid and preview.total_damage > best_damage:
					best_damage = preview.total_damage
					best = candidate
		state.rotation.assign(best)
		state.build_changed.emit()
		state.set_locked(true)
		combat._set_playback_speed(4.0)
		if encounter == 0: await capture_pair("preparation", combat._enemy_panel.fight_button())
		combat._on_fight_pressed()
		var result = state.last_combat_result
		check(result != null and result.is_valid and result.cast_events.size() > 0, "actual CombatResolver produces attacking tutorial result")
		print("T7_ACTUAL_RESULT encounter=", encounter, " win=", result.is_win, " damage=", result.total_damage, " duration=", result.duration_ms)
		check(result.is_win, "legal current-budget build wins tutorial fixture")
		if not result.is_win:
			quit(1)
			return
		actual_results += 1
		var committed_gold: int = state.gold
		if encounter % 2 == 1: combat._on_playback_skip_pressed()
		for frame in 2400:
			await process_frame
			if not combat._playback_active and combat._victory_overlay.visible: break
		check(not combat._playback_active and combat._victory_overlay.visible and state.gold == committed_gold, "normal/Skip playback ends without duplicate theft")
		if encounter == 2: await capture_pair("result", combat._continue_button)
		await claim_and_wait(combat)
		if failed: return
		if encounter < 3:
			check(state.current_encounter_index == encounter + 1, "durable Claim advances tutorial map")
			combat._on_tavern_proceed_pressed()
			await settle()
	check(actual_results == 4 and state.phase7.tutorial_completed and state.earned_talent_points == 6 and state.can_visit_town(), "four actual tutorial wins grant six points and return town")
	check(state.equipped_trinket != null and state.equipped_trinket.id == "gear.lucky_coin" and state.equipped_helm != null and state.equipped_armor != null, "fixed tutorial Coin Hood and Doublet delivered to empty slots")
	check(state.town_shop_slots == gear_stock and state.town_potion_offers == potion_stock and state.shop_round_index == 0, "tutorial preserves initial gear and potion stock")
	town = game._current_screen
	await point_click(town._ghit_story._proceed_button)
	await point_click(town._ghit_story._proceed_button)
	await ghit_settled(game)
	check(not state.ghit_introduction_pending and cards(town).size() == 3, "Ghit acknowledgement reaches three exact contracts")
	combat = await depart_pointer(game)
	await capture_pair("map", combat._map_overlay._map_abandon_button)
	var route_encounters := 0
	for encounter in 20:
		var next = state.current_route_node.next_nodes[0]
		combat._on_contract_route_node_pressed(next)
		await settle()
		var terminal: bool = state.current_route_node.next_nodes.is_empty()
		state.rotation.assign(state.unlocked_skills().slice(0,1))
		state.set_locked(true)
		var result := CombatResolver.CombatResult.new()
		result.is_win = true
		result.duration_ms = state.current_target_duration_ms()
		result.total_damage = state.current_target_monster().hp
		check(state.commit_fight_result(result, state.current_target_monster()), "generated contract result uses durable production transaction")
		combat._show_victory_banner(result, state.current_target_monster())
		await settle()
		await claim_and_wait(combat)
		if failed: return
		if state.has_pending_reward_choice():
			check(state.skip_pending_reward_gear(), "explicit contract gear decline")
			combat._reward_choice_overlay.hide()
			combat._advance_after_reward_or_shop()
			await settle()
		route_encounters += 1
		if terminal: break
	check(route_encounters > 1 and state.completed_contract_count == 1 and state.can_visit_town() and state.earned_talent_points == 9, "connected real generated route reaches mandatory boss and town")
	check(state.shop_round_index == 1 and state.town_shop_slots != gear_stock and state.town_potion_offers != potion_stock, "boss completion refreshes gear and potion stock once")
	var secondary: Array = state.secondary_subclass_offer_ids.duplicate()
	check(secondary.size() == 2 and state.selected_trees.size() == 1, "first contract earns pending locked secondary pair")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.run_id == run_id and state.secondary_subclass_offer_ids == secondary, "connected completed journey reload retains run and pair")
	game._show_adventure_destination()
	await screen_settled(game)
	combat = await depart_pointer(game)
	check(state.phase7.run_id == run_id and state.phase7.lives == 3 and state.secondary_subclass_offer_ids == secondary and state.run_phase == state.RunPhase.CONTRACT_ROUTE, "next departure permits pending secondary without healing or new run")
	combat._on_contract_route_node_pressed(state.current_route_node.next_nodes[0])
	state.phase7.lives = 1
	check(SaveSystem.save_run(state), "save progressed final-life ending fixture")
	await settle()
	await point_click(combat._flee_button)
	combat.get_node("FleeConfirmation").confirmed.emit()
	await settle()
	check("Contracts Completed: 1" in combat._victory_recap_label.text and ("Highest DPS This Run: %.1f" % state.highest_run_dps) in combat._victory_recap_label.text and state.highest_run_dps > 0, "summary retains connected completed contract and actual tutorial DPS")
	await capture_pair("progressed_summary", combat._victory_stack)
	game.queue_free()
	await process_frame
	print("Phase7 M2 T7 connected journey: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
