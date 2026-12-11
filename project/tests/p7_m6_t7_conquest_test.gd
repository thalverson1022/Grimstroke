extends "res://tests/p7_m6_t2_fixture.gd"

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await check_conquests(game, dimensions.x)
		if failed: break
	check_sentinels()
	game.queue_free()
	await process_frame
	print("M6 T7 conquest: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_conquests(game, width: int) -> void:
	var state = fresh_mountain_fixture(true)
	var reservation: String = state.phase7.reserved_offer_id
	var ledger := town_ledger(state)
	var retire := width == 960
	check(state.begin_mountain_ascent(-1, "", true), "Road starts at Boarceratops")
	check(settle_mountain(state, mountain_result()) and state.advance_mountain_round(), "clear first node")
	clear_mountain_encounter(state, "ezmerelda" if retire else "gormac")
	clear_mountain_encounter(state, "yeti_chieftain")
	if retire:
		clear_mountain_encounter(state, "pumacorn", 2)
		clear_mountain_encounter(state, "banshee_harpee", 2)
	else:
		clear_mountain_encounter(state, "mysterious_hermit", 2)
	check(state.enter_mountain_encounter("finale", -1, "", true), "enter finale on either upper route")
	if failed: return
	for round_number in range(1, 4):
		check(state.choose_mountain_offering(checkpoint(state).locked_offers[0]), "choose offering %d" % round_number)
		if round_number < 3:
			check(settle_mountain(state, mountain_result()) and state.advance_mountain_round(), "advance finale round")
	if failed: return
	var base: PlayerStats = state.selected_class.base_stats
	var original_damage := base.physical_damage_multiplier
	base.physical_damage_multiplier = 1000000.0
	var sequence: Array[Skill] = [preload("res://data/skills/stab.tres")]
	state.set_rotation(sequence)
	state.set_locked(true)
	var context: Dictionary = state.mountain_round_context()
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
	base.physical_damage_multiplier = original_damage
	check(result.is_valid and result.is_win and state.commit_mountain_round_result(result, result.mountain_signature,
		context.revision, context.action_id), "actual final Dragon win records conquest")
	if failed: return
	ledger.gold += result.gold_stolen
	var fight_difference := first_difference(ledger, town_ledger(state), "ledger")
	check(fight_difference.is_empty(), "combat settles theft before the Legendary choice: " + fight_difference)
	var victory: Dictionary = state.phase7.first_conquest.duplicate(true)
	var reward: Dictionary = state.phase7.mountain.peak_reward.duplicate(true)
	check(state.peak_reward_pending() and reward.paths.size() == 3 and not state.advance_mountain_round(),
		"conquest locks three rewards and requires a choice before leaving")
	check(state.finale_effect_context().is_empty() and not state.can_visit_town() and not state.can_flee_mountain_encounter(),
		"conquest clears offering effects and keeps the player at the result")
	check(SaveSystem.suspend_run(state), "explicitly suspend pending conquest reward")
	check(SaveSystem.resume_run_result(state).status == "loaded", "consume pending conquest on Resume")
	check(state.phase7.first_conquest == victory and state.phase7.mountain.peak_reward == reward and no_generations(),
		"Resume keeps conquest and the exact original reward options")
	game._show_adventure_destination()
	await screen_settled(game)
	var combat = game._current_screen
	var options: HBoxContainer = combat._reward_choice_overlay.options_container()
	check(combat._reward_choice_overlay.visible and options.get_child_count() == 3, "Resume opens the three Legendary choices")
	if failed: return
	var chosen: GearItem = state.peak_reward_choices()[0]
	var before_count: int = state.inventory.size()
	await click(options.get_child(0))
	var flight_deadline := create_timer(3.0)
	while not combat._retire_peak_button.is_visible_in_tree() and flight_deadline.time_left > 0.0:
		await process_frame
	await screen_settled(game)
	check(state.inventory.size() == before_count + 1 and state.inventory.back().id == chosen.id
		and not state.claim_peak_reward(chosen), "exactly one Legendary is delivered to the backpack")
	check(combat._victory_title_label.text == "Peak Deeps Conquered" and combat._continue_button.text == "Continue"
		and combat._retire_peak_button.visible, "the recap exposes Continue and Retire after claiming")
	check(state.run_recap_totals.slain == (6 if retire else 5) and state.run_recap_totals.biggest_hit > 0.0
		and state.run_recap_totals.legendaries == 1, "run totals retain slain monsters and biggest hit through Resume and count the prize")
	var recap: String = combat._victory_recap_label.text
	check(recap.contains("Monsters Slain: %d" % state.run_recap_totals.slain) and recap.contains("Legendaries Collected: 1")
		and recap.contains("Items Sacrificed: 0"), "the conquest screen presents the cumulative run totals")
	fits(combat._victory_stack, "conquest content")
	await shot("conquest_%d" % width)
	if retire:
		await click(combat._retire_peak_button)
		await screen_settled(game)
		check(game._current_screen.find_child("AdventureButton", true, false) != null, "Retire returns to the main menu")
		return
	var before_acknowledgement := town_ledger(state)
	await click(combat._continue_button)
	await screen_settled(game)
	var road := game._current_screen.find_child("RoadDestination", true, false) as Button
	check(state.can_visit_town() and not state.is_mountain_ascent() and state.phase7.reserved_offer_id == reservation
		and not state.can_begin_mountain_ascent() and road != null and road.disabled, "Continue returns to town with a disabled Road")
	var difference := first_difference(before_acknowledgement, town_ledger(state), "ledger")
	check(difference.is_empty() and state.phase7.first_conquest == victory, "victory acknowledgement preserves resources: " + difference)
	var continuing = SaveSystem.detached_candidate(state)
	var offer: ContractDef = continuing.pending_contract_offer_by_id(reservation)
	check(offer != null and continuing.accept_adventure_offer(reservation, offer.offer_node.next_nodes[0].id,
		continuing.phase7.revision, continuing.next_adventure_action_id()), "preserved reservation can depart after conquest")
	continuing.free()


func town_ledger(state) -> Dictionary:
	var payload := SaveSystem._serialize(state)
	var fields := ["gold", "inventory", "equipped_weapon", "earned_talent_points", "town_potion_offers", "town_upgrade_offers",
		"cathedral_blessings", "carried_potions", "town_services", "completed_contract_count", "town_shop_slots", "pending_contract_offers"]
	var values := {}
	for field in fields: values[field] = payload.get(field)
	values["lives"] = state.phase7.lives
	return canonical_snapshot(values)
