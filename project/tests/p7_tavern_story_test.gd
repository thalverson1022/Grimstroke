extends "res://tests/p7_m2_t3b_ui_test.gd"
## Isolated first-Tavern story/commit regression. No real profiles or fight simulation.
var tavern_text

func screen_settled(game) -> void:
	while game._transition_input_blocker != null and game._transition_input_blocker.visible: await process_frame
	await settle()

func click(control: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await settle()
	var game = root.get_node("GameRoot")
	if game._current_screen.has_method("navigate_destination"):
		while game._current_screen._navigation_busy: await process_frame
	await settle()

func fresh_town(game):
	game._on_new_game_pressed(778899)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	state.introduction_pending = false
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await screen_settled(game)
	return game._current_screen

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "Tavern profiles isolated")
	check(SaveSystem.delete_save(), "fresh Tavern test profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	tavern_text = load("res://scenes/combat/map_overlay.gd")
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		var stock := stock_signature(state)
		var revision: int = state.phase7.revision
		await press(town, "TavernDestination")
		check(town._tavern_story.visible and not town._main_panel.visible and town._background.texture == tavern_text.TAVERN_MAP_ART_TEXTURE, "Tavern destination is full-screen exterior art without generic panel")
		check(town._tavern_story._story_label.text == tavern_text.TAVERN_INTRO_TEXT and town._tavern_story._story_label.get_theme_font_size("font_size") == 26, "exterior reuses exact story text and readable narrative style")
		check(town._tavern_story._proceed_button.text == "Enter" and text_button(town, "Begin Tavern") == null, "Enter replaces old Begin tutorial action")
		fits(town._back, "exterior Back to Town")
		fits(town._stats_button, "exterior character handle")
		fits(town._inventory_button, "exterior inventory handle")
		await shot("tavern_exterior_" + str(dimensions.x))
		await click(town._back)
		check(town.destination == "" and state.phase7.expedition.is_empty() and state.phase7.revision == revision and stock_signature(state) == stock, "physical Back click leaves exterior without committing tutorial")
		await press(town, "TavernDestination")
		game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
		game._on_continue_pressed()
		await screen_settled(game)
		town = game._current_screen
		check(state.can_visit_town() and state.phase7.expedition.is_empty() and town.destination == "", "resume before Enter remains town under existing service-resume policy")
		await press(town, "TavernDestination")
		revision = state.phase7.revision
		SaveSystem.write_fault = func(stage): return stage == "write"
		town._tavern_story._proceed_button.pressed.emit()
		check(game._current_screen == town and town._tavern_story.visible and state.phase7.expedition.is_empty() and state.phase7.revision == revision, "failed Enter save stays on exterior without live expedition mutation")
		check(town._tavern_story._error_label.visible and not town._tavern_story._proceed_button.disabled and town._tavern_story._proceed_button.text == "Retry Enter", "failed Enter is explained and retryable")
		await shot("tavern_exterior_save_failure_" + str(dimensions.x))
		SaveSystem.write_fault = Callable()
		var writes := [0]
		SaveSystem.write_fault = func(stage):
			if stage == "write": writes[0] += 1
			return false
		town._tavern_story._proceed_button.pressed.emit()
		town._on_tavern_enter()
		await screen_settled(game)
		var combat = game._current_screen
		check(writes[0] == 1 and state.phase7.revision == revision + 1 and state.phase7.expedition.get("kind", "") == "tutorial" and not state.can_visit_town(), "Enter commits tutorial once despite duplicate input")
		SaveSystem.write_fault = Callable()
		check(combat._tavern_arrival.visible and not combat._story_overlay.visible and not combat._map_overlay.visible and not combat._tavern_arrival_header.visible, "room story covers prep with no automatic old overlay")
		check(combat._tavern_arrival.get_global_rect().is_equal_approx(combat.get_global_rect()), "room activity fills screen")
		check(combat._tavern_arrival.find_child("TavernRoomBackground", true, false).texture == combat.TAVERN_BACKGROUND_TEXTURE, "room reuses existing interior asset")
		check(combat._tavern_arrival_story._story_label.text == tavern_text.TAVERN_ENCOUNTER_FLAVOR_TEXT["Mouthy Drunk"], "first opponent story reuses exact existing flavor text")
		fits(combat._stats_button, "room character handle")
		fits(combat._inventory_button, "room inventory handle")
		await shot("tavern_room_story_" + str(dimensions.x))
		await key("ui_cancel")
		combat._on_fight_pressed()
		check(combat._tavern_arrival.visible and not state.tavern_map_choice_made and not combat._playback_active and state.run_phase == state.RunPhase.PLANNING, "Escape and stale Fight cannot bypass room story")
		await press(game, "MapButton")
		check(combat._map_overlay.visible and combat._map_overlay._map_manual_open, "Map remains an explicit inspection action from room story")
		await key("ui_cancel")
		check(not combat._map_overlay.visible and combat._tavern_arrival.visible and not state.tavern_map_choice_made, "closing inspected map returns to room without encounter commit")
		await press(combat, "CharacterDrawerButton")
		await press(combat, "EquipmentDrawerButton")
		check(combat._character_drawer.is_open and combat._equipment_drawer.is_open, "both existing drawers inspect over room story")
		await shot("tavern_room_drawers_" + str(dimensions.x))
		await key("ui_cancel")
		await key("ui_cancel")
		var expedition_id: String = state.phase7.expedition.id
		game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
		game._on_continue_pressed()
		await screen_settled(game)
		combat = game._current_screen
		check(combat._tavern_arrival.visible and state.phase7.expedition.id == expedition_id and not state.tavern_map_choice_made, "resume after Enter reconstructs room story without replaying exterior")
		revision = state.phase7.revision
		SaveSystem.write_fault = func(stage): return stage == "write"
		combat._tavern_arrival_story._proceed_button.pressed.emit()
		check(not state.tavern_map_choice_made and state.phase7.revision == revision and combat._tavern_arrival.visible and not combat._map_overlay.visible, "failed room Proceed commit retains story and untouched encounter choice")
		check(combat._tavern_arrival_story._error_label.visible and not combat._tavern_arrival_story._proceed_button.disabled, "failed room Proceed exposes retry")
		await shot("tavern_room_save_failure_" + str(dimensions.x))
		SaveSystem.write_fault = Callable()
		var pending = state.get_script().new()
		check(SaveSystem.load_run_result(pending).status == "loaded" and not pending.tavern_map_choice_made, "failed Proceed also leaves committed profile awaiting first story")
		pending.free()
		writes = [0]
		SaveSystem.write_fault = func(stage):
			if stage == "write": writes[0] += 1
			return false
		combat._tavern_arrival_story._proceed_button.pressed.emit()
		combat._on_tavern_arrival_proceed()
		combat._on_tavern_proceed_pressed()
		check(state.tavern_map_choice_made and state.phase7.revision == revision + 1 and writes[0] == 1, "room Proceed commits exactly once including stale Map callback")
		SaveSystem.write_fault = Callable()
		combat._tavern_arrival_tween.pause()
		combat._tavern_arrival_tween.custom_step(0.125)
		check(combat._tavern_arrival.visible and combat._tavern_arrival.modulate.a > 0 and combat._tavern_arrival.modulate.a < 1, "room story fades into combat preparation")
		combat._on_fight_pressed()
		check(not combat._playback_active and state.run_phase == state.RunPhase.PLANNING and state.last_combat_result == null, "Proceed never starts combat automatically or during fade")
		await shot("tavern_room_to_preparation_" + str(dimensions.x))
		combat._tavern_arrival_tween.play()
		await settle()
		check(not combat._tavern_arrival.visible and combat._tavern_arrival_header.visible and combat._combat_stage.is_visible_in_tree(), "room Proceed ends at existing combat preparation")
		await shot("tavern_preparation_" + str(dimensions.x))
		game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
		game._on_continue_pressed()
		await screen_settled(game)
		combat = game._current_screen
		check(state.tavern_map_choice_made and not combat._tavern_arrival.visible and not combat._map_overlay.visible, "resume after Proceed returns directly to preparation")
		# Existing completion bridge produces the real saved Ghit offer set.
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
		state.claimed_reward_encounter_indices.append(state.current_encounter_index)
		check(state.complete_expedition_to_town(), "synthetic settled tutorial completes through existing bridge")
		game._show_adventure_destination()
		await screen_settled(game)
		town = game._current_screen
		var offer_ids: Array = state.pending_contract_offers.map(func(offer): return state.contract_offer_key(offer))
		revision = state.phase7.revision
		check(state.acknowledge_ghit_introduction(), "acknowledge broker before legacy completed-activity assertions")
		town.show_destination("Tavern")
		check(not town._tavern_story.visible and town._main_panel.visible and state.pending_contract_offers.size() == 3, "completed Tavern retains Ghit contract activity instead of tutorial entry")
		check(town._body.find_children("*", "Label", true, false).any(func(label): return label.text.contains("Ghit Gudd")), "completed Tavern retains original Ghit explanation")
		town._on_tavern_enter()
		check(state.phase7.expedition.is_empty() and state.phase7.revision == revision and state.pending_contract_offers.map(func(offer): return state.contract_offer_key(offer)) == offer_ids, "stale Enter cannot restart tutorial or regenerate offers")
		await shot("tavern_completed_offers_" + str(dimensions.x))
		game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
	var saved_adventure := FileAccess.get_file_as_bytes(SaveSystem.save_path)
	state.reset()
	state.is_test_mode = true
	SaveSystem.session_only = true
	var registry := BuildContentRegistry.test_mode()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._show_combat_screen()
	await screen_settled(game)
	check(game._current_screen._story_overlay.visible and not game._current_screen._tavern_arrival.visible, "Test Mode retains legacy initial story presentation")
	game._show_training_room()
	await screen_settled(game)
	check(game._current_screen._state != null and FileAccess.get_file_as_bytes(SaveSystem.save_path) == saved_adventure, "Practice entry remains separate and preserves Adventure profile")
	SaveSystem.session_only = false
	game.queue_free()
	await process_frame
	print("Phase7 Tavern story: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
