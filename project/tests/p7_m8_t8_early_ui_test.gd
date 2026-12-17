extends "res://tests/p7_m3_t5_journey_test.gd"
## Render the early flow with native fights and legally earned purchases.

const EARLY_POLICY = preload("res://tests/p7_m8_journey_policy.gd")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await _early_journey(game, dimensions.x)
		if failed: break
	game.queue_free()
	await process_frame
	print("T8 early UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func _early_journey(game, width: int) -> void:
	game._on_new_game_pressed(1006)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.assassin"])
	game._on_subclass_select_advanced()
	await screen_settled(game)
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "enter the native Tavern")
	game._show_adventure_destination()
	await screen_settled(game)
	var combat = game._current_screen
	combat.instant_playback = true
	for index in RunFlow.tavern_encounter_count():
		var entered: bool = state.commit_first_tavern_encounter() if index == 0 else state.choose_current_tavern_encounter()
		check(entered, "enter Tavern encounter " + str(index + 1))
		combat._map_overlay.close()
		if is_instance_valid(combat._tavern_arrival): combat._tavern_arrival.hide()
		combat._reset_enemy_hud()
		await settle()
		if index == 1:
			await _expect_hint(combat, "Talents", "early_talents", width)
		EARLY_POLICY.allocate(state, "ordinary")
		if index == 2:
			await _expect_hint(combat, "Inventory", "early_equip", width)
		_equip_owned(state)
		if index == 2:
			# Venom Jab alone is the ordinary Assassin baseline on this fight.
			var old_lives: int = state.phase7.lives
			await _fight(combat, state, "ordinary", 0)
			check(not state.last_fight_won and state.phase7.lives == old_lives - 1, "ordinary sequence loses one life")
			if state.last_fight_won: return
			combat._on_retry_pressed()
			await settle()
			check(combat.find_child("EarlyPreparationHint", true, false) == null, "retry preparation omits the sequence hint")
			await shot("early_retry_%d" % width)
		await _fight(combat, state, "optimized", 0)
		check(state.last_fight_won, "prepared Assassin defeats Tavern fight " + str(index + 1))
		if not state.last_fight_won: return
		await _claim(combat, state)
	check(state.phase7.tutorial_completed and state.can_visit_town(), "earned Tavern finish returns to Town")
	if state.ghit_introduction_pending:
		check(state.acknowledge_ghit_introduction(), "acknowledge the earned contract board")
	await screen_settled(game)
	for number in range(1, 4):
		var town = game._current_screen
		if number == 1:
			state.shop_intro_beat = 2
			town.show_destination("Shop")
			await settle()
			await shot("early_shop_%d" % width)
			_buy_basic(state)
		EARLY_POLICY.allocate(state, "ordinary")
		_equip_owned(state)
		var offer: ContractDef = EARLY_POLICY.choose_offer(state, "optimized")
		var opening: ContractRouteNode = EARLY_POLICY.choose_route(offer.offer_node.next_nodes, "optimized", "low")
		check(state.accept_adventure_offer(state.contract_offer_key(offer), opening.id, state.phase7.revision,
			state.next_adventure_action_id()), "accept a visible C%d route" % number)
		game._show_adventure_destination()
		await screen_settled(game)
		combat = game._current_screen
		combat.instant_playback = true
		while state.phase7.status == "alive" and state.completed_contract_count < number:
			_equip_owned(state)
			await _fight(combat, state, "optimized", 0)
			if not state.last_fight_won and state.can_retry_current_encounter():
				combat._on_retry_pressed()
				await settle()
				await _fight(combat, state, "optimized", 1)
			check(state.last_fight_won, "prepared Assassin clears native C%d room" % number)
			if not state.last_fight_won: return
			await _claim(combat, state)
			if state.completed_contract_count >= number: break
			var next: ContractRouteNode = EARLY_POLICY.choose_route(state.current_route_node.next_nodes, "optimized", "low")
			if number == 1:
				await shot("early_route_%d" % width)
			check(state.choose_contract_route_node(next), "commit the next visible route")
			combat._map_overlay.close()
			combat._reset_enemy_hud()
			await settle()
		if number == 1:
			check(state.needs_secondary_subclass_choice(), "native C1 earned the secondary options")
			var overlay := await open_talents(game)
			check(overlay.visible, "secondary choice is reachable through Talents")
			await shot("early_secondary_%d" % width)
			game._current_screen._talents.hide()
			var tree := EARLY_POLICY.choose_secondary(state, "assassin")
			check(state.choose_secondary_tree(tree), "claim earned secondary for later early contracts")
	check(state.completed_contract_count == 3 and state.phase7.lives > 0, "native journey clears C3 using ordinary purchased gear")


func _expect_hint(combat, term: String, label: String, width: int) -> void:
	await settle()
	var hint := combat.find_child("EarlyPreparationHint", true, false) as Label
	check(hint != null and hint.is_visible_in_tree() and hint.text.contains(term), "shows " + term + " advice at the right moment")
	if hint != null and hint.is_visible_in_tree():
		fits(hint, "early preparation hint")
	await shot("%s_%d" % [label, width])


func _fight(combat, state, policy: String, retry: int) -> void:
	state.set_rotation(EARLY_POLICY.rotation(state, "assassin", policy, retry))
	state.set_locked(true)
	combat._on_fight_pressed()
	await settle()


func _claim(combat, state) -> void:
	combat._on_continue_pressed()
	while is_instance_valid(combat) and combat._reward_continue_busy: await process_frame
	await settle()
	for index in 3:
		if not state.has_pending_reward_choice() or not is_instance_valid(combat): break
		combat._finish_reward_choice_reveal()
		await settle()
		combat._on_reward_choice_skip_pressed()
		await settle()


func _equip_owned(state) -> void:
	for item: GearItem in state.inventory.duplicate():
		if item.is_unidentified or state.equipped_item_for_slot(item.slot) != null: continue
		state.equip_from_inventory(item)


func _buy_basic(state) -> void:
	for item: GearItem in state.shop_offers:
		if item.tier not in [GearItem.Tier.BASIC, GearItem.Tier.MASTER] or not state.can_store_shop_offer(item): continue
		if state.shop_purchase_price_for(item) > state.gold or state.equipped_item_for_slot(item.slot) != null: continue
		check(state.town_shop_transaction("buy", item.instance_id, state.phase7.revision), "purchase one stocked ordinary item")
		return
