extends "res://tests/p7_tavern_story_test.gd"
## Real pointer handoff from a synthetic settled final reward; isolated runner only.

func ghit_settled(game) -> void:
	await screen_settled(game)
	if game._current_screen.has_method("_on_ghit_proceed"):
		while game._current_screen._ghit_fading: await process_frame
	await settle()

func offer_ids(state) -> Array:
	return state.pending_contract_offers.map(func(offer): return state.contract_offer_key(offer))

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "broker profiles isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var copy = load("res://scenes/combat/contract_overlay.gd")
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "prepare committed tutorial expedition")
		state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
		state.tavern_map_choice_made = true
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.append(state.current_encounter_index)
		check(SaveSystem.save_run(state), "save synthetic settled final reward")
		await settle()
		game._show_combat_screen()
		await screen_settled(game)
		var combat = game._current_screen
		check(combat._victory_overlay.is_visible_in_tree() and is_equal_approx(combat._victory_overlay.modulate.a, 1.0), "actual settled final reward visible")
		var revision: int = state.phase7.revision
		var gold: int = state.gold
		SaveSystem.write_fault = func(stage): return stage == "write"
		await click(combat._continue_button)
		check(game._current_screen == combat and state.phase7.revision == revision and not state.phase7.tutorial_completed and not state.ghit_introduction_pending, "completion failure keeps settled result without transition or pending story")
		check(combat._continue_button.is_visible_in_tree() and not combat._continue_button.disabled, "completion save remains retryable")
		SaveSystem.write_fault = Callable()
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = combat._continue_button.get_global_rect().get_center()
			event.global_position = event.position
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			root.push_input(event, true)
			await process_frame
		game._screen_tween.pause()
		game._screen_tween.custom_step(0.15)
		check(game._current_screen != combat and game._current_screen._ghit_story.visible and game._current_screen.modulate.a > 0 and game._current_screen.modulate.a < 1, "settled reward crossfades directly into broker story")
		await shot("reward_to_ghit_fade_" + str(dimensions.x))
		game._screen_tween.play()
		await ghit_settled(game)
		town = game._current_screen
		var ids := offer_ids(state)
		var stock := stock_signature(state)
		check(not state.complete_expedition_to_town(), "duplicate completion cannot replay offers or rewards")
		check(state.ghit_introduction_pending and state.phase7.tutorial_completed and state.phase7.expedition.is_empty() and ids.size() == 3 and state.gold == gold, "completion saved once with three offers and no reward replay")
		check(town.destination == "Tavern" and town._ghit_story.is_visible_in_tree() and is_equal_approx(town.modulate.a, 1.0) and is_equal_approx(town._ghit_story.modulate.a, 1.0), "final reward transitions directly to fully visible broker greeting")
		check(not town._main_panel.visible and town.find_child("TavernDestination", true, false) == null and text_button(town, "Reserve") == null, "no town picker flash or available contracts before story")
		check(town._background.texture == town.GHIT_BACKGROUND and town._background.texture.resource_path.ends_with("Ghit_Gud_Background.jpg"), "actual broker background uses supplied landscape")
		check(town._ghit_story._story_label.text == copy.CONTRACT_GREETING_TEXT and town._ghit_story._proceed_button.text == "Hear Him Out" and town._ghit_story._story_label.get_theme_font_size("font_size") == 26, "exact greeting and action in shared narrative style")
		check(town._ghit_story._proceed_button.has_focus(), "pending broker action owns keyboard focus")
		fits(town._ghit_story._story_label, "broker greeting text")
		fits(town._ghit_story._proceed_button, "broker action")
		await shot("ghit_greeting_" + str(dimensions.x))
		await click(game._drawer_layer.stats_button)
		await click(game._drawer_layer.inventory_button)
		check(game._drawer_layer.character.is_open and game._drawer_layer.inventory.is_open, "physical drawer pointers work over required broker story")
		await key("ui_cancel")
		await key("ui_cancel")
		check(not state.reserve_adventure_offer(ids[0], state.phase7.revision, state.next_adventure_action_id()), "required intro blocks stale reservation")
		await key("ui_cancel")
		town.navigate_destination("Road")
		check(town.destination == "Tavern" and state.ghit_introduction_pending, "Escape and stale navigation cannot skip intro")
		await click(town._ghit_story._proceed_button)
		check(town._ghit_story._story_label.text == copy.CONTRACT_PITCH_TEXT and town._ghit_story._proceed_button.text == "Accept Contract Work" and not town._main_panel.visible, "Hear Him Out reveals exact pitch before offers")
		await shot("ghit_pitch_" + str(dimensions.x))
		# Save & Quit may replay unacknowledged narrative, never rewards or offer generation.
		await click(game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
		game._on_continue_pressed()
		await ghit_settled(game)
		town = game._current_screen
		check(state.ghit_introduction_pending and town._ghit_story.is_visible_in_tree() and town._ghit_story._story_label.text == copy.CONTRACT_GREETING_TEXT and offer_ids(state) == ids and stock_signature(state) == stock and state.gold == gold, "Save Quit resume restores pending intro and exact offers without rewards")
		await click(town._ghit_story._proceed_button)
		revision = state.phase7.revision
		SaveSystem.write_fault = func(stage): return stage == "write"
		await click(town._ghit_story._proceed_button)
		check(state.ghit_introduction_pending and state.phase7.revision == revision and town._ghit_story._error_label.visible and not town._main_panel.visible and not town._ghit_fading, "failed acknowledgement retains retryable pitch without fade or offers")
		SaveSystem.write_fault = Callable()
		var writes := [0]
		SaveSystem.write_fault = func(stage):
			if stage == "write": writes[0] += 1
			return false
		town._on_ghit_proceed()
		town._on_ghit_proceed()
		check(writes[0] == 1 and not state.ghit_introduction_pending and state.phase7.revision == revision + 1, "duplicate acknowledgement commits once")
		SaveSystem.write_fault = Callable()
		town._ghit_tween.pause()
		town._ghit_tween.custom_step(0.12)
		check(town._ghit_story.visible and town._ghit_story.modulate.a > 0 and town._ghit_story.modulate.a < 1 and not town._main_panel.visible, "story fades before contracts appear")
		await shot("ghit_to_offers_fade_" + str(dimensions.x))
		town._ghit_tween.play()
		await ghit_settled(game)
		check(not town._ghit_story.visible and town._main_panel.is_visible_in_tree() and is_equal_approx(town._main_panel.modulate.a, 1.0) and town._body.find_children("*", "Button", true, false).size() == 3, "acknowledgement reveals three current Town reservation actions")
		check(offer_ids(state) == ids and stock_signature(state) == stock and state.phase7.reserved_offer_id == "" and state.phase7.expedition.is_empty() and state.active_contract == null, "dialogue never rerolls reserves or departs")
		await shot("ghit_offers_" + str(dimensions.x))
		await click(town._back)
		await press(town, "TavernDestination")
		check(not town._ghit_story.visible and town._background.texture == town.GHIT_BACKGROUND and town._main_panel.visible, "later Tavern uses broker backdrop without replaying intro")
		await click(game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
		game._on_continue_pressed()
		await ghit_settled(game)
		check(not state.ghit_introduction_pending and game._current_screen.destination == "" and offer_ids(state) == ids, "acknowledged intro stays complete after resume")
	game.queue_free()
	await process_frame
	if not failed: print("PASS: broker story ", checks, " checks")
	quit(1 if failed else 0)
