extends "res://tests/p7_m6_t3_ui_test.gd"

const Mountain = preload("res://scripts/systems/mountain_adventure_state.gd")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated T5 UI profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await prepare_town(game, false, false)
		# Reach the summit through valid lifecycle transactions; lower combat is
		# covered by T3/T4. All three finale rounds below use production Fight.
		var first := Mountain.round_entry()
		first.mirror_eligible_at_reveal = true
		var ascent: String = state.phase7.run_id + "/ascent/" + str(state.phase7.next_ascent)
		for seed_value in 4096:
			if "frosted_mirror" in Mountain.offers(seed_value, ascent, first):
				state.set_adventure_seed(seed_value)
				break
		check(state.begin_mountain_ascent(), "start summit fixture")
		for id in ["boarceratops", "gormac", "yeti_chieftain", "mysterious_hermit"]:
			check(state.enter_mountain_encounter(id), "fixture enters " + id)
			for round_index in Mountain.ROUNDS[id]:
				var result := CombatResolver.CombatResult.new()
				result.is_win = true
				result.duration_ms = 1000
				var context: Dictionary = state.mountain_round_context()
				check(state.commit_mountain_round_result(result, {}, context.revision, context.action_id), "fixture clears " + id)
				check(state.advance_mountain_round(), "fixture advances " + id)
		game._show_combat_screen()
		await screen_settled(game)
		var combat = game._current_screen
		await pointer(combat._mountain_map.node_buttons["finale"])
		check(not combat._mountain_map.entry_button.disabled, "summit is enterable")
		await pointer(combat._mountain_map.entry_button)
		await settle()
		for round_number in range(1, 4):
			var panel = combat._finale_panel
			var entry: Dictionary = state.phase7.mountain.checkpoints.finale
			check(combat._finale_overlay.visible and panel.offer_buttons.size() == 2, "round reveals only its locked pair")
			check(not state.can_start_current_fight(), "choice required before Fight")
			check(combat._hud_name_label.text == ("Ice Queen" if round_number == 1 else "White Dragon"), "correct finale form")
			check(combat._mountain_round_panel.heading.text.contains("Round %d of 3" % round_number), "current round is displayed")
			var locked_pair: Array = entry.locked_offers.duplicate()
			await shot("finale_choices_r%d_%d" % [round_number, dimensions.x])
			if round_number == 1:
				panel.offer_buttons["frosted_mirror"].grab_focus()
				await process_frame
				check(panel.confirm_button.disabled, "keyboard focus alone does not commit or select")
				await pointer(game._drawer_layer.inventory_button)
				check(game._drawer_layer.inventory.is_visible_in_tree(), "inventory remains inspectable before offering commitment")
				await shot("finale_inventory_%d" % dimensions.x)
				await pointer(game._drawer_layer.inventory_button)
				await pointer(panel.close_button)
				await pointer(combat._finale_button)
				check(state.phase7.mountain.checkpoints.finale.locked_offers == locked_pair, "closing and reopening keeps locked offers")
				check(SaveSystem.suspend_run(state), "suspend before choice")
				game._on_continue_pressed()
				await screen_settled(game)
				combat = game._current_screen
				panel = combat._finale_panel
				check(state.phase7.mountain.checkpoints.finale.locked_offers == locked_pair and combat._finale_overlay.visible, "Resume restores same unchosen pair")
			var choice: String = "frosted_mirror" if round_number == 1 else locked_pair[0]
			await pointer(panel.offer_buttons[choice])
			var item_id := ""
			if choice == "frosted_mirror":
				check(panel.confirm_button.disabled, "Mirror requires exact item selection")
				check(panel.mirror_selector.item_count > 1, "owned Legendary items available")
				panel.mirror_selector.select(1)
				panel.mirror_selector.item_selected.emit(1)
				item_id = panel.mirror_selector.get_item_metadata(1)
			await pointer(panel.confirm_button)
			await settle()
			check(not combat._finale_overlay.visible and state.phase7.mountain.checkpoints.finale.selected_offerings.size() == round_number, "confirmation commits once and allows final preparation")
			if round_number == 1: check(state.phase7.mountain.checkpoints.finale.mirror_instance_id == item_id, "Mirror records selected item identity")
			check(not state.choose_mountain_offering(choice, item_id), "duplicate confirmation rejected")
			await shot("finale_prepared_r%d_%d" % [round_number, dimensions.x])
			await fight(combat, state, true)
			check(state.last_fight_won and state.phase7.mountain.checkpoints.finale.round == round_number, "production Fight wins current round")
			await shot("finale_result_r%d_%d" % [round_number, dimensions.x])
			await pointer(combat._continue_button)
			await settle()
		check(not state.is_mountain_ascent() and state.can_visit_town(), "final Continue returns to town")
		await screen_settled(game)
	game.queue_free()
	await process_frame
	print("M6 T5 UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
