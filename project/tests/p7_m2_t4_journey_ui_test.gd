extends "res://tests/p7_persistent_drawers_test.gd"

func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	game._on_new_game_pressed(918273)
	await settle()
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	var town = game._current_screen
	town.navigate_destination("Tavern")
	await settle()
	town._on_tavern_enter()
	await settle()
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await settle()
	var expected_gold := 0
	var base_gold := 0
	for encounter in 4:
		check(state.current_encounter_index == encounter and not state.can_visit_town(), "tutorial encounter remains committed without town detour")
		game._show_town()
		await settle()
		combat = game._current_screen
		check(combat.has_method("_on_fight_pressed") and not state.can_visit_town(), "direct town navigation cannot abandon tutorial")
		state.rotation.assign(state.unlocked_skills().slice(0,1))
		state.set_locked(true)
		var result := CombatResolver.CombatResult.new()
		result.is_win = true
		result.gold_stolen = 7
		result.duration_ms = state.current_target_duration_ms()
		result.total_damage = state.current_target_monster().hp
		check(state.commit_fight_result(result, state.current_target_monster()), "synthetic win through production durable attempt API")
		var settled_gold: int = state.gold
		combat._on_playback_gold_stolen(7)
		combat._playback_active = true
		await combat._on_playback_finished(result, state.current_target_monster(), encounter % 2 == 0)
		check(state.gold == settled_gold, "normal and skipped playback remain cosmetic after theft commit")
		combat._show_victory_banner(result, state.current_target_monster())
		await settle()
		if encounter == 2:
			check("Hood" in combat._reward_text() and state.current_reward().fixed_gear_rewards[0].tier == GearItem.Tier.BASIC, "victory preview identifies fixed subclass tutorial Hood")
			await shot("tutorial_hood_reward_1280")
		expected_gold += state.current_modified_reward_gold() + result.gold_stolen
		base_gold += state.current_reward().gold_amount
		combat._on_continue_pressed()
		for frame in 600:
			await process_frame
			if not is_instance_valid(combat) or not combat._reward_continue_busy: break
		await settle()
		if encounter < 3:
			check(state.current_encounter_index == encounter+1 and state.needs_tavern_map_choice(), "claim returns to next tutorial map encounter")
			combat._on_tavern_proceed_pressed()
			await settle()
	check(state.phase7.tutorial_completed and state.can_visit_town() and state.ghit_introduction_pending, "final Claim returns to town with required Ghit story")
	check(base_gold == 90 and state.gold == expected_gold and state.earned_talent_points == 6 and state.pending_contract_offers.size() == 3, "normal journey grants ninety base gold plus frozen build modifiers and theft, and six points")
	await shot("tutorial_completed_ghit_1280")
	game.queue_free()
	await process_frame
	print("Phase7 M2 T4 UI journey: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

