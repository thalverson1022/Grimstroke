extends "res://tests/p7_m6_t2_fixture.gd"

const ROSTER = preload("res://scripts/systems/contract_roster_state.gd")
const SOURCE = preload("res://scripts/systems/contract_offer_source.gd")
const STAB = preload("res://data/skills/stab.tres")


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	check_cycle()
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(size)
		await check_ending(game, size.x)
		if failed: break
	check_sentinels()
	game.queue_free()
	await process_frame
	print("M6 T8: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_cycle() -> void:
	var initial := ROSTER.from_m5(7, [], [])
	var deck := initial
	var offered := {}
	for index in 10:
		deck = ROSTER.next_board(deck, 7)
		for id in deck.previous_board: offered[id] = true
	check(initial.cursor == 0 and deck.cursor == 30 and offered.size() == 30, "roster uses all 30 identities once across ten boards")
	var last: Array = deck.previous_board.duplicate()
	deck.last_completed_boss = deck.order[0]
	var next := ROSTER.next_board(deck, 7)
	var banned: Array = last + [deck.last_completed_boss]
	check(next.cycle == 2 and next.previous_board.size() == 3 and next.previous_board.all(func(id): return id not in banned),
		"cycle rollover defers the prior board and last boss")
	deck.cursor = 29
	deck.previous_board = deck.order.slice(26, 29)
	var partial := ROSTER.next_board(deck, 7)
	check(partial.cycle == 2 and partial.previous_board[0] == deck.order.back()
		and partial.previous_board.slice(1).all(func(id): return id not in deck.previous_board + [deck.order.back(), deck.last_completed_boss]),
		"partial final deck fills the board without cross-boundary repeats")


func check_ending(game, width: int) -> void:
	var state = fresh_mountain_fixture(true)
	state.phase7.reserved_offer_id = ""
	state.completed_contract_count = 28
	state.defeated_generated_boss_ids.assign(SOURCE.generated_boss_catalog().map(func(boss): return boss.id))
	check(state.start_generated_contract_loop_offer(), "generate C29 despite an exhausted defeated roster")
	state.active_contract = null
	state.current_route_node = null
	check(state.pending_contract_offers.size() == 3 and board_ids(state) == state.phase7.roster_cycle.previous_board,
		"live board matches the persisted draw")
	check(depart(state), "start C29")
	reach_boss(state)
	if failed: return
	check(win_boss(state), "defeat C29 boss")
	check(state.claim_current_reward() and decline_all(state) and state.complete_expedition_to_town(), "settle C29 and generate C30")
	check(state.completed_contract_count == 29 and state.pending_contract_offers.size() == 3
		and state.pending_contract_offers[0].route_settings.completed_contract_count == 29
		and state.pending_contract_offers[0].route_settings.roster_boss_name == state.pending_contract_offers[0].target_display_name,
		"C30 uses its own progression settings and selected target")
	var exact: Variant = canonical_snapshot(SaveSystem._serialize(state).pending_contract_offers)
	var cycle: Dictionary = state.phase7.roster_cycle.duplicate(true)
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "suspend and consume exact C30 board")
	check(snapshot_equal(exact, canonical_snapshot(SaveSystem._serialize(state).pending_contract_offers))
		and cycle == state.phase7.roster_cycle, "Resume restores exact board and cycle")
	check(depart(state), "depart Contract 30")
	reach_boss(state)
	if failed: return

	if width == 960:
		var ascent_id := "%s/ascent/1" % state.phase7.run_id
		var route := ["boarceratops", "gormac", "yeti_chieftain", "mysterious_hermit", "finale"]
		var conquest: Dictionary = state.MOUNTAIN.conquest_record(ascent_id, 21, route, ["frozen_vial", "haunting_song", "frozen_crown"], 3)
		state.phase7.next_ascent = 2
		state.phase7.first_conquest = conquest.duplicate(true)
		state.phase7.latest_conquest = conquest
	prepare_boss(state)
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "consume legal pre-fight C30 suspension")
	prepare_boss(state)
	var fatal = SaveSystem.detached_candidate(state)
	fatal.phase7.lives = 1
	var fatal_loss := CombatResolver.CombatResult.new()
	check(fatal.commit_fight_result(fatal_loss, fatal.current_target_monster()) and fatal.phase7.status == "failed"
		and fatal.completed_contract_count == 29 and not fatal.has_c30_completion() and not fatal.retry_current_encounter(),
		"C30 defeat on the last life ends in failure")
	fatal.free()
	var loss := CombatResolver.CombatResult.new()
	check(state.commit_fight_result(loss, state.current_target_monster()) and state.phase7.lives == 2
		and state.retry_current_encounter(), "C30 loss costs one life and permits retry")
	var rng := RandomNumberGenerator.new()
	rng.seed = 482
	for index in state.inventory_space_available():
		var own := GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.WEAPON, rng, "test.t8.storage.%d" % index)
		check(state.add_inventory_item(own), "fill reward inventory with valid generated gear")
	var town_round: int = state.shop_round_index
	var gold: int = state.gold
	game._show_adventure_destination()
	await screen_settled(game)
	var screen = game._current_screen
	screen.instant_playback = true
	var base: PlayerStats = state.selected_class.base_stats
	var multiplier := base.physical_damage_multiplier
	base.physical_damage_multiplier = 10000000.0
	prepare_boss(state)
	check(state.can_start_current_fight() and not screen._fight_map_is_visible(), "C30 boss is ready")
	await click(screen._enemy_panel.fight_button())
	base.physical_damage_multiplier = multiplier
	check(state.has_c30_completion() and state.phase7.c30_completion.stage == "rewards", "live boss victory opens final reward stage (phase %s, won %s, status %s, save %s)" % [state.run_phase, state.last_fight_won, screen._status_label.text, SaveSystem.last_error])
	if failed: return
	check(state.completed_contract_count == 30 and state.phase7.status == "completed" and state.pending_contract_offers.is_empty()
		and not state.can_visit_town() and not state.can_start_current_fight() and not state.start_generated_contract_loop_offer()
		and not state.complete_expedition_to_town() and not SaveSystem.suspend_run(state) and no_generations(), "immediate completed boundary blocks C31, combat, town and Save & Quit")
	check(not screen.navigation_capabilities().save and not screen.navigation_capabilities().map, "navigation locks at final victory")
	check(not state.finish_c30_rewards() and not state.skip_pending_reward_gear(), "final reward cannot settle before claim")
	var reward_gold: int = state.committed_reward_gold
	await click(screen._continue_button)
	while screen._reward_continue_busy: await process_frame
	check(state.has_claimed_current_reward() and state.gold >= gold + reward_gold and not state.claim_current_reward(), "final reward currency pays once")
	check(state.has_pending_reward_choice() and not state.finish_c30_rewards(), "pending gear gates the summary")
	if failed: return
	if width == 1280:
		var wearable: GearItem = null
		for gear: GearItem in state.visible_pending_reward_choices():
			if gear.tier != GearItem.Tier.LEGENDARY: wearable = gear
		if wearable != null:
			check(not state.can_choose_pending_reward_gear(wearable), "full storage blocks ordinary gear choice")
			check(state.destroy_inventory_item(state.inventory.back()), "make room for final gear")
			check(state.choose_pending_reward_gear(wearable), "claim exact earned final gear")
	else:
		check(state.skip_pending_reward_gear(), "decline the final gear group")
	check(decline_all(state), "resolve any remaining reward groups")
	screen._advance_after_reward_or_shop()
	await settle()
	check(state.phase7.c30_completion.stage == "summary" and not state.phase7.c30_completion.final_build.is_empty()
		and not state.finish_c30_rewards() and state.shop_round_index == town_round, "final build freezes once with no stock refresh")
	screen._advance_after_reward_or_shop()
	check(not screen._continue_button.visible, "duplicate continuation leaves the settled summary intact")
	check(screen._victory_recap_label.text.contains("remains undefeated" if width == 1280 else "conquered at Contract 21"),
		"successful ending reports the correct optional conquest")
	check(not SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status != "loaded",
		"completed ending cannot become a resumable Adventure")
	fits(screen._victory_stack, "C30 ending")
	await shot("contract_30_%d" % width)
	if width == 1280:
		await click(screen._outcome_title_button)
		check(game._current_screen != screen, "Return to title closes the completed Adventure")
	else:
		await click(screen._outcome_restart_button)
		var dialog := screen.get_node_or_null("C30RestartConfirmation") as ConfirmationDialog
		check(dialog != null and dialog.visible, "new Adventure asks for a deliberate confirmation")
		if dialog != null:
			dialog.confirmed.emit()
			await screen_settled(game)
			check(state.completed_contract_count == 0 and not state.has_c30_completion(), "confirmed new Adventure starts fresh")


func board_ids(state) -> Array:
	return state.pending_contract_offers.map(SOURCE.boss_id_for_contract)


func depart(state) -> bool:
	var offer: ContractDef = state.pending_contract_offers[0]
	return state.accept_adventure_offer(state.contract_offer_key(offer), offer.offer_node.next_nodes[0].id,
		state.phase7.revision, state.next_adventure_action_id())


func prepare_boss(state) -> void:
	var rotation: Array[Skill] = [STAB]
	state.set_rotation(rotation)
	state.set_locked(true)


func win_boss(state) -> bool:
	prepare_boss(state)
	var result := CombatResolver.CombatResult.new()
	result.is_win = true
	result.duration_ms = 1000
	result.total_damage = state.current_target_monster().hp
	return state.commit_fight_result(result, state.current_target_monster())


func decline_all(state) -> bool:
	while state.has_pending_reward_choice():
		if not state.skip_pending_reward_gear(): return false
	return true


func reach_boss(state) -> void:
	if state.run_phase == state.RunPhase.CONTRACT_ROUTE:
		check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "enter first encounter")
	while not failed and not state.current_route_node.next_nodes.is_empty():
		check(win_boss(state) and state.claim_current_reward() and decline_all(state) and state.continue_after_win(),
			"settle route encounter")
		check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "enter next encounter")
