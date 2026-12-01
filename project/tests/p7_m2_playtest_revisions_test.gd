extends "res://tests/p7_contract_cards_test.gd"
## Isolated current M2 playtest flow. Pointer actions open/select/cancel; native
## confirmation signals exercise persistence without synthetic dialog clicks.

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated playtest profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "tutorial departure")
		game._show_adventure_destination()
		await screen_settled(game)
		var combat = game._current_screen
		check(combat._tavern_arrival.visible and not combat._map_overlay.visible, "first tutorial shows frameless story")
		check(not combat._tavern_arrival_story._story_label.text.contains("Entering commits"), "story has flavor only")
		await shot("playtest_tavern_story_" + str(dimensions.x))
		await point_click(combat._tavern_arrival_story._proceed_button)
		check(state.tavern_map_choice_made, "story Proceed commits encounter")
		check(not combat.navigation_capabilities().map, "tutorial has no inactive map navigation")
		check(combat._flee_button.get_parent() == combat._fight_button_row and combat._flee_button.get_index() == combat._enemy_panel.fight_button().get_index() + 1 and combat._view_log_button.get_index() == combat._flee_button.get_index() + 1 and combat._flee_button.text == "Flee", "Fight Flee Combat Log ordering")
		await shot("playtest_preparation_" + str(dimensions.x))
		await point_click(combat._flee_button)
		var flee = combat.get_node_or_null("FleeConfirmation")
		check(flee != null and flee.dialog_text.contains("This will cost you 1 life"), "Flee opens life warning")
		if flee != null: flee.canceled.emit()
		await settle()
		state.current_encounter_index = 2
		state.tavern_map_choice_made = false
		combat._show_map_overlay(false)
		check(combat._tavern_arrival.visible and combat._tavern_arrival_story._story_label.text == load("res://scenes/combat/map_overlay.gd").TAVERN_ENCOUNTER_FLAVOR_TEXT[state.current_encounter().monster.display_name], "later tutorial planning uses current flavor story")
		await shot("playtest_later_story_" + str(dimensions.x))
		await point_click(combat._tavern_arrival_story._proceed_button)
		state.rotation.assign(state.unlocked_skills().slice(0, 1))
		state.set_locked(true)
		var victory := CombatResolver.CombatResult.new()
		victory.is_win = true
		victory.duration_ms = state.current_target_duration_ms()
		victory.total_damage = state.current_target_monster().hp
		check(state.commit_fight_result(victory, state.current_target_monster()), "commit matching tutorial reward result")
		combat._show_enemy_hud_post_fight(victory, state.current_target_monster())
		combat._show_victory_banner(victory, state.current_target_monster())
		combat._update_header_status()
		await settle()
		check(is_zero_approx(combat._hud_health_bar.value) and combat._flee_button.visible and combat._flee_button.disabled, "reward HUD keeps disabled Flee")
		await shot("playtest_tutorial_gear_reward_" + str(dimensions.x))
		check(combat._victory_reward_row.find_child("TutorialGearRewardIcon",true,false) != null, "tutorial reward uses gear symbol")
		check(state.claim_current_reward() and state.continue_after_win(), "settle tutorial Hood and advance")
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.append(3)
		check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "prepare exact contract offers")
		game._show_adventure_destination()
		await screen_settled(game)
		town = game._current_screen
		town.show_destination("Tavern")
		await settle()
		var revision: int = state.phase7.revision
		var ids := offer_ids(state)
		var payload := routes(state)
		check(not state.accept_adventure_offer(ids[0], "missing.route", revision, state.next_adventure_action_id()) and state.phase7.revision == revision and state.phase7.reserved_offer_id == "" and state.phase7.expedition.is_empty() and routes(state) == payload, "invalid starting route rejects exact live state")
		check(cards(town).size() == 3 and town._body.find_children("*", "Button", true, false).size() == 3, "offer window contains cards only")

		for index in cards(town).size():
			var card: Button = cards(town)[index]
			check(card.tooltip_text.is_empty(), "offer cards have no mouse tooltip")
			if index == 0: card.grab_focus()
			var motion := InputEventMouseMotion.new()
			motion.position = card.get_global_rect().get_center()
			motion.global_position = motion.position
			root.push_input(motion, true)
			await process_frame
			check(card.is_hovered(), "actual pointer hovers offer " + str(index))
			check(cards(town)[0].has_focus(), "initial card retains keyboard focus during pointer-only hover")
			check(card.get_theme_stylebox("hover").bg_color != card.get_theme_stylebox("normal").bg_color, "hover fill changes for focused and nonfocused offers")
			var focus_style := card.get_theme_stylebox("focus") as StyleBoxFlat
			check(focus_style.bg_color.a == 0 and focus_style.border_width_left > 0, "transparent accessible focus leaves hover fill visible")
			await shot("offer_hover_" + str(index) + "_" + str(dimensions.x))
		await shot("playtest_contract_offers_" + str(dimensions.x))
		await point_click(cards(town)[0])
		var preview = town._contract_map
		check(preview._map_proceed_button.visible and preview._map_proceed_button.disabled and preview._map_proceed_button.text == "Accept" and preview._map_preview_back_button.text == "Back" and preview._map_preview_back_button.get_index() < preview._map_proceed_button.get_index(), "Accept disabled before starting route")
		await point_click(preview._map_preview_back_button)
		check(not preview.visible and state.phase7.revision == revision and state.phase7.reserved_offer_id == "" and routes(state) == payload, "Leave returns unchanged offers")
		await point_click(cards(town)[1])
		var node: ContractRouteNode = preview.preview_contract.offer_node.next_nodes[0]
		var button: Button
		for candidate in preview._map_node_buttons:
			if candidate.get_meta("route_node_id", "") == node.id: button = candidate
		check(button != null and not button.disabled, "first route selectable")
		if button == null:
			quit(1)
			return
		await point_click(button)
		check(not preview._map_proceed_button.disabled and state.phase7.revision == revision and preview._map_preview_back_button.get_index() < preview._map_proceed_button.get_index(), "route selection remains local and Back remains left of Accept")
		await shot("playtest_selected_route_" + str(dimensions.x))
		await point_click(preview._map_proceed_button)
		var confirmation = town.get_node("ContractDepartureConfirmation")
		check(confirmation.dialog_text == "Are you ready? Once you leave you can only return to town at the cost of 1 life.", "explicit prepared departure warning")
		await shot("playtest_departure_confirmation_" + str(dimensions.x))
		confirmation.canceled.emit()
		await settle()
		check(state.phase7.revision == revision and state.active_contract == null, "confirmation cancel keeps town")
		await point_click(preview._map_proceed_button)
		SaveSystem.write_fault = func(stage): return stage == "write"
		town.get_node("ContractDepartureConfirmation").confirmed.emit()
		await settle()
		check(not town._leaving and state.phase7.revision == revision and state.phase7.reserved_offer_id == "" and state.phase7.expedition.is_empty() and state.active_contract == null and preview._map_story_label.text.contains("Departure was not saved"), "failed accept has no partial reservation or departure")
		SaveSystem.write_fault = Callable()
		await point_click(preview._map_proceed_button)
		confirmation = town.get_node("ContractDepartureConfirmation")
		confirmation.confirmed.emit()
		confirmation.confirmed.emit()
		await screen_settled(game)
		check(state.phase7.revision == revision + 1 and state.phase7.expedition.offer_id == ids[1] and state.current_route_node.id == node.id and state.run_phase == state.RunPhase.PLANNING and state.phase7.expedition.entered_encounter == node.id, "Accept commits selected contract and encounter once")
		check(offer_ids(state) == ids and routes(state) == payload, "accept retains exact unused offers and route payloads")
		check(SaveSystem.load_run_result(state).status == "loaded" and state.current_route_node.id == node.id and state.phase7.expedition.entered_encounter == node.id, "reload keeps selected committed encounter")
		check(not state.accept_adventure_offer(ids[1], node.id, revision, state.next_adventure_action_id()), "stale Accept rejected")
		await shot("playtest_departed_preparation_" + str(dimensions.x))
		var defeated := CombatResolver.CombatResult.new()
		defeated.is_win = false
		defeated.duration_ms = state.current_target_duration_ms()
		state.rotation.assign(state.unlocked_skills().slice(0, 1))
		state.set_locked(true)
		check(state.commit_fight_result(defeated, state.current_target_monster()), "persist loss for Flee placement")
		combat = game._current_screen
		combat._show_enemy_hud_post_fight(defeated, state.current_target_monster())
		combat._show_defeat_banner(defeated, state.current_target_monster())
		combat._update_header_status()
		await settle()
		check(combat._flee_button.is_visible_in_tree() and not combat._flee_button.disabled and combat._flee_button.get_parent() == combat._fight_button_row, "defeat retains single Flee in Fight Log row")
		await shot("playtest_defeat_flee_" + str(dimensions.x))
		await point_click(combat._flee_button)
		var withdrawal = combat.get_node_or_null("FleeConfirmation")
		check(withdrawal != null and withdrawal.dialog_text.contains("This will cost you 1 life"), "defeat Flee pointer opens confirmation")
		if withdrawal != null: withdrawal.confirmed.emit()
		await settle()
		check(state.run_phase == state.RunPhase.CONTRACT_ROUTE and state.current_route_node == state.active_contract.offer_node and state.phase7.expedition.withdrawal_covered and state.phase7.lives == 1, "new Accept flow Flee restores starting checkpoint and paid coverage")
		check(combat._map_overlay._map_abandon_button.text == "Abandon" and combat._map_overlay._map_proceed_button.text == "Fight" and combat._map_overlay._map_abandon_button.get_index() < combat._map_overlay._map_proceed_button.get_index(), "embarked map uses Abandon then Fight")
		check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.expedition.withdrawal_covered and state.current_route_node == state.active_contract.offer_node, "starting withdrawal coverage survives reload")
		check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]) and state.phase7.expedition.withdrawal_covered, "reentry preparation preserves paid exit coverage")
	# Last-offer warning belongs to the final confirmation; stale confirmations
	# cannot overwrite a newer Town save.
	await fresh_town(game)
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "last-offer tutorial fixture")
	game._show_adventure_destination()
	await screen_settled(game)
	state.current_encounter_index = 3
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.claimed_reward_encounter_indices.append(3)
	check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "last-offer town fixture: " + SaveSystem.last_error)
	state.pending_contract_offers.resize(1)
	check(SaveSystem.save_run(state), "save final remaining offer")
	game._show_adventure_destination()
	await screen_settled(game)
	var town = game._current_screen
	town.show_destination("Tavern")
	await settle()
	await point_click(cards(town)[0])
	var preview = town._contract_map
	preview._on_contract_route_node_previewed(preview.preview_contract.offer_node.next_nodes[0])
	await settle()
	await point_click(preview._map_proceed_button)
	var dialog = town.get_node("ContractDepartureConfirmation")
	check(dialog.dialog_text == "Are you ready? Once you leave you can only return to town at the cost of 1 life.", "final contract retains requested concise confirmation")
	await shot("playtest_final_contract_confirmation_960")
	check(SaveSystem.save_run(state), "newer revision while confirmation is open")
	var revision: int = state.phase7.revision
	dialog.confirmed.emit()
	await settle()
	check(state.phase7.revision == revision and state.phase7.expedition.is_empty() and state.phase7.reserved_offer_id == "", "stale confirmation keeps exact town state")
	game.queue_free()
	await process_frame
	print("Phase7 M2 playtest revisions: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
