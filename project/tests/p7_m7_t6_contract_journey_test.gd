extends "res://tests/p7_m7_t5_active_route_test.gd"

const OFFER_CARD = preload("res://scripts/ui/contract_offer_card.gd")
const STAB = preload("res://data/skills/stab.tres")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "disposable Adventure paths")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	await size_to(Vector2i(1280, 720))
	await _complete_contract(game)
	if not failed:
		await size_to(Vector2i(960, 540))
		await _final_offer_and_life(game)
	game.queue_free()
	await process_frame
	print("M7 T6 connected journey: %s (%d checks)" % ["FAIL" if failed else "PASS", checks])
	quit(1 if failed else 0)


func _post_tutorial(game):
	await fresh_town(game)
	var state = root.get_node("BuildState")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "enter tutorial fixture")
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "reach live post-tutorial board")
	game._show_adventure_destination()
	await screen_settled(game)
	return state


func _complete_contract(game) -> void:
	var state = await _post_tutorial(game)
	var town = game._current_screen
	await press(town, "TavernDestination")
	var board := offer_ids(state)
	var stock_round: int = state.shop_round_index
	var first: ContractRouteNode
	var offer: ContractDef
	var index := 0
	for candidate: ContractDef in state.pending_contract_offers:
		for node in candidate.offer_node.next_nodes:
			if node.next_nodes.size() > 1:
				first = node
				offer = candidate
				break
		if first != null: break
		index += 1
	check(first != null, "select a board offer with a genuine fork after its first fight")
	if first == null: return
	var boss := boss_node(offer)
	var expected := OFFER_CARD.gear_reward_badge(boss.reward)
	var first_id := first.id
	var offer_id: String = state.contract_offer_key(offer)
	await _click_now(cards(town)[index])
	await _preview_settled(town)
	var preview = town._contract_map
	await _move_to(preview.route_view.node_anchor(boss.id))
	var icon := preview.route_view._tip.find_child("ContractGearReward", true, false).get_node("Icon") as TextureRect
	check(icon.texture == expected["icon"] and preview.accept_button.disabled, "locked boss preview shows the exact gear icon with Accept disabled")
	await _click_now(preview.route_view.node_anchor(first_id))
	await _click_now(preview.accept_button)
	var dialog = town.get_node("ContractDepartureConfirmation")
	await dialog_click(dialog, dialog.get_ok_button())
	await screen_settled(game)
	var combat = game._current_screen
	check(state.phase7.expedition.offer_id == offer_id and state.current_route_node.id == first_id,
		"Tavern confirmation enters the exact first encounter")
	var combat_background: Texture2D = combat._tavern_background.texture
	check(combat_background != null and combat_background.resource_path == combat.BIOME_BACKGROUND_TEXTURE_PATHS.get(first.biome, ""),
		"first contract encounter displays the imported backdrop for its biome")
	var map_button: Button = game._settings_menu_layer._navigation_buttons["map"]
	await _click_now(map_button)
	await settle()
	var map = combat._map_overlay
	var drawer = game._drawer_layer.inventory
	await _click_now(game._drawer_layer.inventory_button)
	await settle()
	check(map.visible and drawer.is_visible_in_tree() and drawer.is_open
		and map._map_proceed_button.disabled and map._map_abandon_button.disabled,
		"inventory drawer opens above read-only inspection without enabling map actions")
	await shot("connected_inspection_drawer_1280")
	await _click_now(game._drawer_layer.inventory_button)
	await settle()
	await _click_now(map_button)
	await settle()
	check(not map.visible, "the map toggle restores fight preparation")
	combat.instant_playback = true
	var fights := 0
	var saw_fork := false
	var saw_boss := false
	var claimed_boss_gear := ""
	while game._current_screen == combat and fights < 7 and not failed:
		fights += 1
		var encounter: ContractRouteNode = state.current_route_node
		var rotation: Array[Skill] = [STAB]
		state.set_rotation(rotation)
		state.set_locked(true)
		var base: PlayerStats = state.selected_class.base_stats
		var previous_multiplier := base.physical_damage_multiplier
		# Control combat damage while preserving production UI, resolver, accounting and transitions.
		base.physical_damage_multiplier *= 1000000.0
		await click(combat._enemy_panel.fight_button())
		base.physical_damage_multiplier = previous_multiplier
		check(state.last_fight_won and combat._victory_reward_row.is_visible_in_tree(), "mounted Fight resolves " + encounter.display_name)
		if encounter.node_type == ContractRouteNode.NodeType.BOSS:
			saw_boss = true
			var victory_badge := combat._victory_reward_row.get_node_or_null("ContractGearRewardIcon") as TextureRect
			var amount := combat._victory_reward_row.get_node_or_null("ContractGearRewardCount") as Label
			check(victory_badge != null and victory_badge.texture == expected["icon"]
				and amount != null and amount.text == expected["text"], "boss Victory matches the original map gear icon and count")
			await shot("connected_boss_victory_1280")
		await click(combat._continue_button)
		while combat._reward_continue_busy: await process_frame
		for group in range(4):
			if not state.has_pending_reward_choice(): break
			await settle()
			combat._finish_reward_choice_reveal()
			await settle()
			if fights == 1 and group == 0:
				await _claim_after_making_room(state, combat)
			elif saw_boss and claimed_boss_gear.is_empty():
				claimed_boss_gear = state.visible_pending_reward_choices()[0].instance_id
				await click(combat._reward_choice_reveal_buttons[0])
			else:
				await click(combat._reward_choice_overlay._skip_button)
			while is_instance_valid(combat) and combat._reward_continue_busy: await process_frame
			if not state.has_pending_reward_choice() or not is_instance_valid(combat): break
		check(not state.has_pending_reward_choice(), "reward decisions settled")
		await screen_settled(game)
		if game._current_screen != combat: break
		check(map.visible and state.current_route_node.id == encounter.id
			and map._scenic_route._cleared.has(encounter.id), "settled rewards return to the exact crossed-out node")
		var next: ContractRouteNode = state.current_route_node.next_nodes[0]
		if state.current_route_node.next_nodes.size() > 1:
			saw_fork = true
			next = state.current_route_node.next_nodes[1]
		var revision: int = state.phase7.revision
		await _click_now(map._scenic_route.node_anchor(next.id))
		check(state.phase7.revision == revision and not map._map_proceed_button.disabled, "next-node preview changes no gameplay state")
		await click(map._map_proceed_button)
		check(state.current_route_node.id == next.id and state.phase7.revision == revision + 1, "route Fight commits the exact branch once")
	check(saw_fork and saw_boss and state.can_visit_town() and state.completed_contract_count == 1
		and state.phase7.expedition.is_empty(), "whole branching contract settles and returns to town")
	check(not claimed_boss_gear.is_empty() and state.inventory.any(func(gear: GearItem) -> bool:
		return gear.instance_id == claimed_boss_gear), "the exact chosen boss gear arrives in the backpack")
	if failed: return
	town = game._current_screen
	if town.destination != "Tavern":
		await press(town, "TavernDestination")
	check(cards(town).size() == 3 and offer_ids(state) != board and state.shop_round_index == stock_round + 1,
		"return shows a refreshed board and advances stock once")
	await shot("connected_refreshed_board_1280")


func _claim_after_making_room(state, combat) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 570
	var legs := GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.LEGS, rng)
	check(state.equipped_item_for_slot(GearItem.SlotType.LEGS) == null and state.add_inventory_item(legs), "put gear for an empty equipment slot in the backpack")
	for i in state.inventory_space_available():
		check(state.add_inventory_item(GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.CHARM, rng)), "fill the remaining backpack space")
	if failed: return
	var card: Button = combat._reward_choice_reveal_buttons[0]
	var original: GearItem = state.visible_pending_reward_choices()[0]
	var id := original.instance_id
	await click(card)
	while combat._reward_continue_busy: await process_frame
	check(combat._reward_choice_overlay._status_label.text.contains("Inventory full"), "a blocked claim explains the full backpack")
	var candidate = SaveSystem.detached_candidate(state)
	var committed: bool = state._commit_town_candidate(candidate)
	check(committed and state.visible_pending_reward_choices()[0] != original, "a separate Adventure commit refreshes the exact pending reward resources")
	var carried_legs: GearItem = state.inventory[0]
	check(carried_legs.slot == GearItem.SlotType.LEGS and state.equip_from_inventory(carried_legs), "equip the carried gear to make room")
	check(state.inventory_space_available() == 1 and combat._reward_choice_overlay._status_label.text.is_empty()
		and not card.tooltip_text.contains("Inventory full"), "freeing one slot clears the stale warning on the same card")
	await click(card)
	while combat._reward_continue_busy: await process_frame
	check(not state.has_pending_reward_choice() and state.inventory.any(func(gear: GearItem) -> bool:
		return gear.instance_id == id), "the same card grants the exact chosen reward after space is freed")
	for carried: GearItem in state.inventory.duplicate():
		state.destroy_inventory_item(carried)


func _final_offer_and_life(game) -> void:
	var state = await _post_tutorial(game)
	for index in 2:
		var drop: ContractDef = state.pending_contract_offers[0]
		check(state.reserve_adventure_offer(state.contract_offer_key(drop), state.phase7.revision, state.next_adventure_action_id())
			and state.depart_adventure("contract", state.phase7.revision, state.next_adventure_action_id())
			and state.contract_abandonment_cost() == 0 and state.abandon_contract_to_town(), "prepare final offer through legal pre-entry exits")
	if failed: return
	var last: ContractDef = state.pending_contract_offers[0]
	var first: ContractRouteNode = last.offer_node.next_nodes[0]
	check(state.accept_adventure_offer(state.contract_offer_key(last), first.id, state.phase7.revision, state.next_adventure_action_id()),
		"enter the final offer")
	game._show_adventure_destination()
	await screen_settled(game)
	var combat = game._current_screen
	await _flee(combat)
	var map = combat._map_overlay
	check(state.phase7.lives == 2 and state.phase7.expedition.withdrawal_covered and map.visible
		and map._map_abandon_button.disabled and "final remaining contract" in map._scenic_feedback.text,
		"last contract disables Abandon even after a covered Flee")
	await shot("final_offer_block_960")
	var first_id := first.id
	for expected_lives in [1, 0]:
		await _click_now(map._scenic_route.node_anchor(first_id))
		await click(map._map_proceed_button)
		await _flee(combat)
		check(state.phase7.lives == expected_lives, "confirmed Flee spends exactly one life")
	check(state.phase7.status == "failed" and not map.visible and combat._outcome_restart_button.is_visible_in_tree()
		and not combat.navigation_capabilities().map, "final life ends Adventure and removes map actions")
	await shot("final_life_ending_960")


func _flee(combat) -> void:
	await _click_now(combat._flee_button)
	var dialog = combat.get_node_or_null("FleeConfirmation")
	check(dialog != null, "actual Flee button opens confirmation")
	if dialog != null:
		await dialog_click(dialog, dialog.get_ok_button())
	await settle()
