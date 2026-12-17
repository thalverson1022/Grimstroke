extends "res://tests/p7_m7_t4_tavern_preview_test.gd"

const DISPLAY_PROGRESS = preload("res://scripts/ui/active_contract_route_progress.gd")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "active map profiles are isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await fresh_town(game)
		check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "prepare tutorial expedition")
		state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.append(state.current_encounter_index)
		check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "reach genuine contract board")
		game._show_adventure_destination()
		await screen_settled(game)
		var town = game._current_screen
		await press(town, "TavernDestination")
		var offer: ContractDef
		var first: ContractRouteNode
		var card: Control
		for index in state.pending_contract_offers.size():
			var candidate: ContractDef = state.pending_contract_offers[index]
			for node in candidate.offer_node.next_nodes:
				if node.next_nodes.size() > 1:
					offer = candidate
					first = node
					card = cards(town)[index]
					break
			if first != null: break
		check(first != null, "offer has a fight leading to multiple choices")
		if first == null: break
		var offer_id: String = state.contract_offer_key(offer)
		var start_id := offer.offer_node.id
		var first_id := first.id
		await _click_now(card)
		await _preview_settled(town)
		await _click_now(town._contract_map.route_view.node_anchor(first_id))
		await _click_now(town._contract_map.accept_button)
		var dialog = town.get_node("ContractDepartureConfirmation")
		await dialog_click(dialog, dialog.get_ok_button())
		await screen_settled(game)
		var combat = game._current_screen
		var map = combat._map_overlay
		check(state.phase7.expedition.offer_id == offer_id and state.current_route_node.id == first_id
			and state.run_phase == state.RunPhase.PLANNING, "normal Tavern departure enters the exact contract fight")
		var map_button: Button = game._settings_menu_layer._navigation_buttons["map"]
		await _click_now(map_button)
		await settle()
		var route = map._scenic_route
		check(map.visible and route.visible and map._map_manual_open and route._current == first_id
			and route._travelled == PackedStringArray([start_id, first_id]), "combat Map opens read-only with current encounter and travelled edge")
		check(map._map_proceed_button.visible and map._map_proceed_button.disabled and map._map_abandon_button.visible
			and map._map_abandon_button.disabled, "read-only map displays both actions disabled")
		await _physical_key(KEY_ESCAPE)
		await settle()
		check(not map.visible and state.run_phase == state.RunPhase.PLANNING, "Escape closes combat inspection")

		# Resolve a controlled victory, then use the real reward and continuation transactions.
		combat.instant_playback = true
		var result := win(state)
		check(state.commit_fight_result(result, state.current_target_monster()) and state.claim_current_reward(), "controlled first fight resolves through production receipts")
		if state.has_pending_reward_choice():
			check(state.skip_pending_reward_gear(), "settle optional gear selection")
		combat._advance_after_reward_or_shop()
		await settle()
		check(map.visible and not map._map_manual_open and route._current.is_empty()
			and route._cleared == PackedStringArray([first_id]) and route._travelled == PackedStringArray([start_id, first_id]),
			"route decision marks the cleared node and exact travelled edge")
		check(route._eligible.size() > 1 and map._map_proceed_button.disabled and not map._map_abandon_button.disabled
			and state.contract_abandonment_cost() == 1, "next branches require selection and post-clear Abandon still costs a life")
		var legacy := DISPLAY_PROGRESS.describe(state.active_contract.offer_node, state.current_route_node, {},
			state.claimed_route_reward_ids, false)
		check(legacy.travelled == route._travelled and legacy.cleared == route._cleared,
			"checkpoint without progress fields reconstructs the same route from ordered rewards")
		await _click_now(map._map_abandon_button)
		dialog = combat.get_node("AbandonContractConfirmation")
		check("This will cost you 1 life" in dialog.dialog_text, "paid Abandon confirmation uses the existing cost")
		await dialog_click(dialog, dialog.get_cancel_button())
		var before_choice: int = state.phase7.revision
		var next: ContractRouteNode = state.current_route_node.next_nodes[0]
		var next_id := next.id
		await _click_now(route.node_anchor(next_id))
		check(route._selected == next_id and route._current.is_empty() and not map._map_proceed_button.disabled
			and state.phase7.revision == before_choice, "selecting an eligible branch is local and enables Fight")
		fits(map._map_abandon_button, "active Abandon")
		fits(map._map_proceed_button, "active Fight")
		check(map._map_proceed_button.get_global_rect().position.x < map._map_abandon_button.get_global_rect().position.x,
			"Fight is left of Abandon on the active contract map")
		_move_away()
		await shot("active_partly_cleared_%d" % dimensions.x)
		await _click_now(map._map_proceed_button)
		await settle()
		check(not map.visible and state.phase7.revision == before_choice + 1 and state.phase7.expedition.entered_encounter == next_id,
			"Fight commits exactly the selected encounter once")
		await _click_now(map_button)
		await settle()
		var frozen: int = state.phase7.revision
		check(map.visible and map._map_manual_open and route._current == next_id and route._selected.is_empty()
			and route._cleared == PackedStringArray([first_id])
			and route._travelled == PackedStringArray([start_id, first_id, next_id]), "inspection shows clear history and distinguishes the entered fight")
		var focused: Control = route.node_anchor(next_id)
		await _move_to(focused)
		check(route._tip != null and map._map_abandon_button.disabled and map._map_proceed_button.disabled
			and state.phase7.revision == frozen, "read-only hover shows the encounter tip without mutating progress")
		await shot("active_inspection_tip_%d" % dimensions.x)
		_move_away()
		await process_frame
		await shot("active_read_only_%d" % dimensions.x)
		await _click_now(map_button)
		await settle()
		check(not map.visible, "top Map button toggles inspection closed")

		var before_flee: int = state.phase7.lives
		await _click_now(combat._flee_button)
		dialog = combat.get_node("FleeConfirmation")
		await dialog_click(dialog, dialog.get_ok_button())
		await settle()
		check(map.visible and state.phase7.lives == before_flee - 1 and state.phase7.expedition.withdrawal_covered
			and state.phase7.expedition.entered_encounter.is_empty() and route._current.is_empty()
			and route._eligible.has(next_id) and route._travelled == PackedStringArray([start_id, first_id]),
			"Flee spends one life and reopens the route from the last clear")
		var expected_progress := JSON.stringify(state.phase7.expedition, "", true)
		await _click_now(game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
		check(SaveSystem.has_save(), "actual Save & Quit suspends the route")
		game._on_continue_pressed()
		await screen_settled(game)
		combat = game._current_screen
		map = combat._map_overlay
		route = map._scenic_route
		check(not SaveSystem.has_save() and map.visible and route._cleared == PackedStringArray([first_id])
			and route._travelled == PackedStringArray([start_id, first_id]) and route._eligible.has(next_id)
			and JSON.stringify(state.phase7.expedition, "", true) == expected_progress, "Resume restores the exact checkpoint and consumes its suspension")
		await _click_now(map._map_abandon_button)
		dialog = combat.get_node("AbandonContractConfirmation")
		check("No additional life cost" in dialog.dialog_text, "covered exit stays free after Resume")
		await dialog_click(dialog, dialog.get_ok_button())
		await screen_settled(game)
		check(state.can_visit_town() and state.phase7.lives == before_flee - 1 and state.pending_contract_offers.size() == 2,
			"covered Abandon returns to town, removes one offer and spends no second life")
	game.queue_free()
	await process_frame
	if not failed: print("PASS: active scenic expedition ", checks, " checks")
	quit(1 if failed else 0)


func _move_away() -> void:
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(40, root.get_visible_rect().size.y - 40)
	mouse.global_position = mouse.position
	root.push_input(mouse, true)
