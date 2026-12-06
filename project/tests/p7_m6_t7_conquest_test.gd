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
	var first: Dictionary = {}
	var first_ascent := ""
	for repeat in [false, true]:
		check(state.begin_mountain_ascent(-1, "", true), "Road starts at Boarceratops")
		var ascent: String = state.phase7.mountain.ascent_id
		check(ascent != first_ascent and checkpoint(state).round == 1 and checkpoint(state).entry_signature.is_empty()
			and state.phase7.mountain.cleared_nodes.is_empty() and state.current_target_monster().hp == 100000,
			"new ascent has fresh identity, route and counters at authored difficulty")
		if not repeat: first_ascent = ascent
		check(settle_mountain(state, mountain_result()) and state.advance_mountain_round(), "clear first node")
		clear_mountain_encounter(state, "ezmerelda" if repeat else "gormac")
		clear_mountain_encounter(state, "yeti_chieftain")
		if repeat:
			clear_mountain_encounter(state, "pumacorn", 2)
			clear_mountain_encounter(state, "banshee_harpee", 2)
		else:
			clear_mountain_encounter(state, "mysterious_hermit", 2)
		check(state.enter_mountain_encounter("finale", -1, "", true), "enter finale on either upper route")
		if failed: return
		check(checkpoint(state).selected_offerings.is_empty() and checkpoint(state).locked_offers.size() == 2,
			"new finale starts with its own locked pair")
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
		var after_fight := town_ledger(state)
		var fight_difference := first_difference(ledger, after_fight, "ledger")
		check(fight_difference.is_empty(), "ascent accounts for normal theft with no conquest payout: " + fight_difference)
		var latest: Dictionary = state.phase7.latest_conquest.duplicate(true)
		if not repeat: first = latest.duplicate(true)
		check(latest.ascent_id == ascent and state.phase7.first_conquest == first
			and latest.offerings.size() == 3 and latest.route.has("pumacorn" if repeat else "mysterious_hermit"),
			"conquest recorded before presentation, with correct route and immutable first record")
		check(state.mountain_conquest_pending() and state.finale_effect_context().is_empty() and not state.can_visit_town()
			and not state.abandon_mountain_ascent() and not state.flee_mountain_encounter(),
			"pending victory clears effects and permits only acknowledgement")
		check(SaveSystem.suspend_run(state), "explicitly suspend pending conquest")
		check(SaveSystem.resume_run_result(state).status == "loaded", "consume pending conquest on Resume")
		check(state.phase7.latest_conquest == latest and state.phase7.first_conquest == first and no_generations(),
			"Resume restores committed records and consumes save")
		if not repeat:
			var old_result = SaveSystem.detached_candidate(state)
			old_result.phase7.first_conquest.clear()
			old_result.phase7.latest_conquest.clear()
			check(SaveSystem.suspend_run(old_result), "suspend pre-T7 shape without conquest metadata")
			old_result.free()
			check(SaveSystem.resume_run_result(state).status == "loaded", "consume pre-T7 pending Dragon result")
		game._show_adventure_destination()
		await screen_settled(game)
		var combat = game._current_screen
		var expected := "Peak Deeps Conquered Again" if repeat else "Peak Deeps Conquered"
		check(state.phase7.latest_conquest == latest, "presentation reconstructs old pending conquest once")
		check(combat._victory_title_label.text == expected and combat._continue_button.text == "Return to town",
			"Resume shows correct conquest presentation")
		check(combat._victory_recap_label.text.contains("repeat ascents") == not repeat, "repeat presentation is shorter")
		fits(combat._victory_stack, "conquest content")
		await shot("conquest_%s_%d" % ["repeat" if repeat else "first", width])
		var before_acknowledgement := town_ledger(state)
		var old_revision: int = state.phase7.revision
		var old_action: String = state.next_adventure_action_id()
		await click(combat._continue_button)
		await screen_settled(game)
		check(state.can_visit_town() and not state.is_mountain_ascent() and state.phase7.reserved_offer_id == reservation
			and not state.advance_mountain_round(old_revision, old_action), "Return to town acknowledges exactly once")
		var difference := first_difference(before_acknowledgement, town_ledger(state), "ledger")
		check(difference.is_empty() and state.phase7.latest_conquest == latest, "victory acknowledgement preserves resources: " + difference)
		ledger = town_ledger(state)
		if failed: return

	var continuing = SaveSystem.detached_candidate(state)
	var offer: ContractDef = continuing.pending_contract_offer_by_id(reservation)
	check(offer != null and continuing.accept_adventure_offer(reservation, offer.offer_node.next_nodes[0].id,
		continuing.phase7.revision, continuing.next_adventure_action_id()), "preserved reservation can depart after conquest")
	continuing.free()

	check(state.begin_mountain_ascent(-1, "", true), "begin a later ascent")
	for loss in 3:
		check(settle_mountain(state, mountain_result(false)), "lose a later attempt")
		if loss < 2: check(state.retry_mountain_round(), "retry later attempt")
	check(state.phase7.first_conquest == first and state.phase7.status == "failed", "later death preserves conquest")
	game._show_adventure_destination()
	await screen_settled(game)
	check(game._current_screen._victory_recap_label.text.contains("White Dragon conquered at Contract"), "death summary includes first conquest")


func town_ledger(state) -> Dictionary:
	var payload := SaveSystem._serialize(state)
	var fields := ["gold", "inventory", "equipped_weapon", "earned_talent_points", "town_potion_offers", "town_upgrade_offers",
		"cathedral_blessings", "carried_potions", "town_services", "completed_contract_count", "town_shop_slots", "pending_contract_offers"]
	var values := {}
	for field in fields: values[field] = payload.get(field)
	values["lives"] = state.phase7.lives
	return canonical_snapshot(values)
