extends "res://tests/p7_contract_cards_test.gd"

func contracts(game) -> void:
	await fresh_town(game)
	var state = root.get_node("BuildState")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "UI fixture tutorial departure")
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	check(state.complete_expedition_to_town(), "UI fixture complete tutorial")
	await settle()
	check(state.acknowledge_ghit_introduction(), "UI fixture acknowledge broker: " + SaveSystem.last_error)
	game._show_adventure_destination()
	await ghit_settled(game)
	game._current_screen.show_destination("Tavern")
	await settle()

func depart_pointer(game):
	var town = game._current_screen
	if town.destination != "Tavern":
		town.show_destination("Tavern")
		await settle()
	await point_click(cards(town)[0])
	await point_click(town._preview_reserve)
	await point_click(town._preview_leave)
	await screen_settled(game)
	return game._current_screen

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "T5 UI paths isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		await contracts(game)
		var combat = await depart_pointer(game)
		check(state.run_phase == state.RunPhase.CONTRACT_ROUTE and state.pending_contract_offers.size() == 3, "pointer preview reserve departure reaches actual map with all offers")
		var map = combat._map_overlay
		check(map._map_abandon_button.visible and not map._map_abandon_button.disabled and "Fleeing after entry costs 1 life" in map._map_story_label.text, "pre-entry map explains interim commitment and allows abandonment")
		fits(map._map_abandon_button, "map abandon")
		await shot("contract_pre_entry_" + str(dimensions.x))
		await point_click(map._map_abandon_button)
		var dialog = combat.get_node_or_null("AbandonContractConfirmation")
		check(dialog != null and dialog.visible and "Other offers and earned rewards" in dialog.dialog_text, "actual abandonment confirmation explains retained rewards")
		await shot("contract_abandon_confirm_" + str(dimensions.x))
		SaveSystem.write_fault = func(stage): return stage == "replacement"
		dialog.confirmed.emit()
		await settle()
		SaveSystem.write_fault = Callable()
		check(state.pending_contract_offers.size() == 3 and state.run_phase == state.RunPhase.CONTRACT_ROUTE and "Could not save abandonment" in map._map_story_label.text, "confirmation failure preserves map and displays retry")
		await shot("contract_abandon_failed_" + str(dimensions.x))
		await point_click(map._map_abandon_button)
		dialog = combat.get_node("AbandonContractConfirmation")
		dialog.confirmed.emit()
		await screen_settled(game)
		check(state.can_visit_town() and state.pending_contract_offers.size() == 2, "confirmation retry returns town removing exactly one offer")
		# A second legitimate pre-entry departure/abandon leaves the final exact offer.
		combat = await depart_pointer(game)
		check(state.abandon_contract_to_town(), "second free pre-entry exit")
		game._show_town()
		await screen_settled(game)
		var town = game._current_screen
		town.show_destination("Tavern")
		await settle()
		await point_click(cards(town)[0])
		check("Final remaining contract" in town._contract_map._map_story_label.text, "final commitment shown before reservation")
		await point_click(town._preview_reserve)
		check("Final remaining contract" in town._contract_map._map_story_label.text and not town._preview_leave.disabled, "reservation refresh preserves visible final commitment before enabled departure")
		await shot("contract_final_departure_" + str(dimensions.x))
		await point_click(town._preview_leave)
		await screen_settled(game)
		combat = game._current_screen
		map = combat._map_overlay
		check(map._map_abandon_button.visible and map._map_abandon_button.disabled and "final remaining" in map._map_abandon_button.tooltip_text and "Final contract" in map._map_story_label.text, "final active map communicates and enforces no abandonment")
		await shot("contract_final_map_" + str(dimensions.x))
		var node: ContractRouteNode = state.current_route_node.next_nodes[0]
		map._on_contract_route_node_previewed(node)
		await settle()
		check(state.phase7.expedition.entered_encounter == "" and map._map_proceed_button.text == "Enter encounter", "map preview stays free with explicit encounter entry")
		SaveSystem.write_fault = func(stage): return stage == "replacement"
		await point_click(map._map_proceed_button)
		SaveSystem.write_fault = Callable()
		check(state.run_phase == state.RunPhase.CONTRACT_ROUTE and map.visible and "entry was not saved" in map._map_story_label.text, "failed actual Enter click retains map with visible retry")
		await shot("contract_entry_failed_" + str(dimensions.x))
		map._on_contract_route_node_previewed(state.current_route_node.next_nodes[0])
		await settle()
		await point_click(map._map_proceed_button)
		check(state.run_phase == state.RunPhase.PLANNING and not map.visible and state.phase7.expedition.entered_encounter == node.id, "actual entry retry commits preparation once")
		state.rotation.assign(state.unlocked_skills().slice(0,1))
		state.set_locked(true)
		var result := CombatResolver.CombatResult.new()
		result.is_win = true
		result.duration_ms = state.current_target_duration_ms()
		result.total_damage = state.current_target_monster().hp
		check(state.commit_fight_result(result, state.current_target_monster()), "actual contract preparation commits synthetic resolved win")
		combat._show_victory_banner(result, state.current_target_monster())
		await settle()
		await shot("contract_result_" + str(dimensions.x))
		check(state.claim_current_reward(), "claim actual contract reward")
		if state.has_pending_reward_choice(): check(state.skip_pending_reward_gear(), "settle actual pending contract gear")
		combat._advance_after_reward_or_shop()
		await settle()
		check(state.run_phase == state.RunPhase.CONTRACT_ROUTE and map.visible and map._map_abandon_button.disabled and state.contract_abandonment_cost() == 1 and "final remaining" in map._map_abandon_button.tooltip_text, "final contract still blocks post-victory abandonment despite life availability")
		await shot("contract_post_victory_" + str(dimensions.x))
		# Finish the same actual route through its boss, then inspect the earned pair.
		for remaining in 20:
			check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "UI journey follows generated route")
			state.rotation.assign(state.unlocked_skills().slice(0,1))
			state.set_locked(true)
			result = CombatResolver.CombatResult.new()
			result.is_win = true
			result.duration_ms = state.current_target_duration_ms()
			result.total_damage = state.current_target_monster().hp
			check(state.commit_fight_result(result, state.current_target_monster()) and state.claim_current_reward(), "UI journey settles next contract win")
			if state.has_pending_reward_choice(): check(state.skip_pending_reward_gear(), "UI journey settles next gear decision")
			var terminal: bool = state.current_route_node.next_nodes.is_empty()
			combat._advance_after_reward_or_shop()
			await screen_settled(game)
			if terminal: break
		check(state.can_visit_town() and state.completed_contract_count == 1 and state.secondary_subclass_offer_ids.size() == 2, "first contract completes with pending fixed secondary pair")
		town = game._current_screen
		var earned = town.find_child("EarnedSecondaryNotice", true, false)
		check(earned != null and earned.is_visible_in_tree() and earned.get_global_rect().end.y <= town._main_panel.get_global_rect().position.y, "town landing visibly awards secondary specialization above the scrolling destination menu")
		await shot("contract_completed_town_" + str(dimensions.x))
		town._show_talents()
		await settle()
		var locked_choices: Array = town._talents.find_children("*", "Button", true, false).filter(func(button): return button.text == "Weapon Master unavailable")
		check(locked_choices.size() == 2 and locked_choices.all(func(button): return button.disabled), "actual Talent layout shows saved options with claiming locked")
		await shot("contract_earned_secondary_" + str(dimensions.x))
		town._talents.close_overlay()
		await settle()
		town.show_destination("Tavern")
		await settle()
		combat = await depart_pointer(game)
		check(state.phase7.expedition.get("kind", "") == "contract" and state.selected_trees.size() == 1, "actual next departure allowed before Weapon Master claim")

	game.queue_free()
	await process_frame
	print("Phase7 M2 T5 contract UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
