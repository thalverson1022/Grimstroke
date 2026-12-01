extends "res://tests/p7_persistent_drawers_test.gd"
## Actual Claim Rewards inputs; disposable P7 runner and synthetic profiles only.

func click_now(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func run() -> void:
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		for opened in [false, true]:
			var game = load("res://scenes/game_root.tscn").instantiate()
			root.add_child(game)
			await settle()
			game._on_new_game_pressed(918273)
			await settle()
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
			await size_to(dimensions)
			state.run_phase = state.RunPhase.RESULT
			state.run_outcome = state.RunOutcome.FIGHT_WIN
			state.last_fight_won = true
			var result := CombatResolver.CombatResult.new()
			result.is_win = true
			result.duration_ms = 12000
			result.total_damage = 145
			combat._show_victory_banner(result, state.current_encounter().monster)
			var layer = game._drawer_layer
			if opened: layer.inventory.open_drawer()
			await settle()
			var gold_before: int = state.gold
			var points_before: int = state.earned_talent_points
			var amount: int = state.current_modified_reward_gold()
			var points: int = state.current_reward().talent_points
			var source_gold: Rect2 = combat._reward_gold_icon.get_global_rect()
			var source_talent: Rect2 = combat._reward_talent_icon.get_global_rect()
			click_now(combat._continue_button)
			check(state.has_claimed_current_reward() and state.gold == gold_before+amount and state.earned_talent_points == points_before+points and combat._reward_continue_busy, "actual claim commits points once before reward flights")
			combat._on_continue_pressed()
			var gold: Control
			var talent: Control
			for frame in 10:
				await process_frame
				gold = combat.get_node_or_null("GoldRewardFlight")
				talent = combat.get_node_or_null("TalentRewardFlight")
				if gold != null and talent != null: break
			check(gold != null and talent != null, "successful real claim starts both visible flights")
			if gold == null or talent == null:
				quit(1)
				return
			var gold_tween: Tween = gold.get_meta("reward_flight_tween")
			var talent_tween: Tween = talent.get_meta("reward_flight_tween")
			gold_tween.pause()
			talent_tween.pause()
			gold_tween.custom_step(0.14)
			talent_tween.custom_step(0.14)
			var expected_gold: Rect2 = layer.gear_panel._gold_icon.get_global_rect() if opened else layer.inventory_button.get_global_rect()
			var expected_star: Rect2 = game._settings_menu_layer._navigation_buttons["talents"].get_global_rect()
			check(gold.get_meta("reward_target_rect").is_equal_approx(expected_gold), "gold flight targets visible gold when open and arrow when closed")
			check(talent.get_meta("reward_target_rect").is_equal_approx(expected_star), "talent flight targets the persistent top-menu star")
			check(gold.get_meta("reward_source_rect").is_equal_approx(source_gold) and talent.get_meta("reward_source_rect").is_equal_approx(source_talent), "both flights originate at their claimed reward icons")
			check(gold.is_visible_in_tree() and talent.is_visible_in_tree() and gold.z_index > game._settings_menu_layer.z_index and gold.z_index > layer.z_index, "reward flights render above persistent navigation and drawers")
			await shot("reward_flight_"+str(dimensions.x)+("_open" if opened else "_closed"))
			if dimensions.x == 1280:
				if opened: layer.inventory.close_drawer()
				else: layer.inventory.open_drawer()
				await settle()
				gold_tween.custom_step(0.02)
				expected_gold = layer.gold_reward_target_rect()
				check(gold.get_meta("reward_target_rect").is_equal_approx(expected_gold), "in-flight gold follows a drawer toggle without changing the reward")
			gold_tween.custom_step(maxf(0.0,0.2799-gold_tween.get_total_elapsed_time()))
			talent_tween.custom_step(maxf(0.0,0.2799-talent_tween.get_total_elapsed_time()))
			var gold_icon: Control = gold.get_node("Icon")
			var talent_icon: Control = talent.get_node("Icon")
			print("REWARD_ENDPOINT size=", dimensions, " initial_open=", opened, " gold=",gold_icon.get_global_rect().get_center(), " expected_gold=",expected_gold.get_center(), " talent=",talent_icon.get_global_rect().get_center(), " expected_star=",expected_star.get_center())
			check(gold_icon.get_global_rect().get_center().distance_to(expected_gold.get_center()) < 1.0 and talent_icon.get_global_rect().get_center().distance_to(expected_star.get_center()) < 1.0, "rendered flying icons land on their actual target centers")
			gold.modulate.a = 0.88
			talent.modulate.a = 0.88
			await shot("reward_endpoint_"+str(dimensions.x)+("_open" if opened else "_closed"))
			gold_tween.play()
			talent_tween.play()
			for frame in 360:
				if not combat._reward_continue_busy: break
				await process_frame
			check(not combat._reward_continue_busy and state.gold == gold_before+amount and state.earned_talent_points == points_before+points and state.claimed_reward_encounter_indices.count(0) == 1, "flight settlement and repeated input grant each reward exactly once")
			# Actual failed-save claim rejection must not create either flight.
			state.current_encounter_index = 1
			state.run_phase = state.RunPhase.RESULT
			state.last_fight_won = true
			for i in state.INVENTORY_CAPACITY:
				state.inventory.append(load("res://data/gear/crude_dagger.tres").duplicate(true))
			combat._map_overlay.close()
			combat._show_victory_banner(result, state.current_encounter().monster)
			await settle()
			SaveSystem.write_fault = func(stage): return stage == "write"
			combat._on_continue_pressed()
			await process_frame
			check(combat.get_node_or_null("GoldRewardFlight") == null and combat.get_node_or_null("TalentRewardFlight") == null and state.gold == gold_before+amount and state.earned_talent_points == points_before+points, "failed claim creates no flight and grants no currency or points")
			check(combat._status_label.visible and combat._status_label.text != "", "save failure leaves visible retry feedback")
			await shot("reward_save_failure_"+str(dimensions.x)+("_open" if opened else "_closed"))
			SaveSystem.write_fault = Callable()
			state.equipped_trinket = load("res://data/gear/lucky_coin.tres").duplicate(true)
			check(SaveSystem.save_run(state) and state.claim_current_reward(), "full occupied tutorial reward commits exact pending item")
			combat._show_reward_choice_overlay()
			combat._finish_reward_choice_reveal()
			await settle()
			check(state.has_pending_reward_choice() and combat._reward_choice_overlay.visible, "overflow reward remains accessible with inventory")
			await shot("tutorial_overflow_"+str(dimensions.x)+("_open" if opened else "_closed"))
			game.queue_free()
			await process_frame
	print("Phase7 reward flight targets: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
