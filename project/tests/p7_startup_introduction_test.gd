extends "res://tests/p7_m2_t3b_ui_test.gd"
## Synthetic profiles only, launched by the isolated Phase 7 runner.

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "startup paths isolated")
	check(SaveSystem.delete_save(), "fresh synthetic startup profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	game._screen_tween.pause()
	game._screen_tween.custom_step(0.10)
	check(game._current_screen.modulate.a > 0 and game._current_screen.modulate.a < 1, "title fades in at startup")
	await shot("startup_title_fade_1280")
	game._screen_tween.play()
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		game._on_new_game_pressed(881122)
		game._screen_tween.pause()
		game._screen_tween.custom_step(0.10)
		check(state.introduction_pending and game._current_screen.modulate.a > 0 and game._current_screen.modulate.a < 1, "fresh Adventure class screen fades with pending introduction")
		check(game._current_screen.position == Vector2.ZERO and game._settings_menu_layer.modulate.a == 1, "startup fade keeps screen position and persistent bar steady")
		await shot("startup_class_fade_" + str(dimensions.x))
		game._screen_tween.play()
		await screen_settled(game)
		game._current_screen._on_class_selected(registry.classes["class.rogue"])
		game._screen_tween.pause()
		game._screen_tween.custom_step(0.10)
		check(game._current_screen.get_script().resource_path.ends_with("subclass_select.gd") and game._current_screen.modulate.a > 0 and game._current_screen.modulate.a < 1, "primary subclass screen crossfades smoothly")
		await shot("startup_subclass_fade_" + str(dimensions.x))
		game._screen_tween.play()
		await screen_settled(game)
		SaveSystem.write_fault = func(stage): return stage == "write"
		game._current_screen._on_tree_selected(registry.trees["tree.bladedancer"])
		check(game._current_screen.get_script().resource_path.ends_with("subclass_select.gd") and state.introduction_pending, "failed primary selection save retains retryable selection")
		for dialog in game.find_children("*", "AcceptDialog", true, false):
			dialog.hide()
			dialog.queue_free()
		SaveSystem.write_fault = Callable()
		game._on_subclass_select_advanced()
		await screen_settled(game)
		var town = game._current_screen
		check(town.get_script().resource_path.ends_with("town_screen.gd") and town._introduction.visible and not town._content_margin.visible, "primary selection opens Ponesville narrative before destination menu")
		check(town._introduction._story_label.text == load("res://scenes/combat/story_overlay.gd").INTRO_STORY_TEXT, "original narrative is reused exactly")
		check(town._background.texture.resource_path == "res://assets/backgrounds/Ponesville.jpg"
			and town._background.scale.x > 2.0, "introduction frames the sign in the original town art")
		fits(town._introduction._proceed_button, "introduction Proceed")
		await shot("startup_introduction_" + str(dimensions.x))
		var revision: int = state.phase7.revision
		game._on_subclass_select_advanced()
		check(state.phase7.revision == revision and game._current_screen == town, "duplicate primary selection cannot recreate town or save twice")
		town.navigate_destination("Shop")
		town.show_destination("Shop")
		town._show_talents()
		town._depart("tutorial")
		check(town.destination == "" and town._introduction.visible and not town._talents.visible and state.phase7.expedition.is_empty(), "pending narrative cannot be skipped through town actions")
		var pending = state.get_script().new()
		check(SaveSystem.load_run_result(pending).status == "loaded" and pending.introduction_pending, "pending narrative survives reload")
		pending.free()
		var data := SaveSystem._serialize(state)
		var malformed := data.duplicate(true)
		malformed.introduction_pending = "true"
		check(SaveSystem._full_data_error(malformed) != "", "malformed acknowledgement flag is rejected")
		var old := data.duplicate(true)
		old.erase("introduction_pending")
		check(SaveSystem._full_data_error(old) == "" and SaveSystem.write_json(SaveSystem.save_path, old), "existing supported envelope may omit optional introduction field")
		var compatible = state.get_script().new()
		check(SaveSystem.load_run_result(compatible).status == "loaded" and not compatible.introduction_pending, "existing saves do not receive a forced introduction")
		compatible.free()
		check(SaveSystem.write_json(SaveSystem.save_path, data), "restore synthetic pending introduction fixture")
		game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
		check(game._current_screen.get_script().resource_path.ends_with("title.gd"), "Save and Quit remains available during pending narrative")
		game._on_continue_pressed()
		await screen_settled(game)
		town = game._current_screen
		check(state.introduction_pending and town._introduction.visible and town._background.scale.x > 2.0,
			"Resume restores the pending narrative and sign close-up")
		revision = state.phase7.revision
		var stock := stock_signature(state)
		var background = town._background.texture
		SaveSystem.write_fault = func(stage): return stage == "write"
		town._on_introduction_proceed()
		check(state.introduction_pending and state.phase7.revision == revision and town._introduction.visible and not town._content_margin.visible, "failed Proceed commit preserves pending narrative and revision")
		check(not town._introduction._error_label.text.is_empty() and not town._introduction._proceed_button.disabled, "failed Proceed explains retry without hiding its control")
		await shot("startup_introduction_save_failure_" + str(dimensions.x))
		SaveSystem.write_fault = Callable()
		town._on_introduction_proceed()
		var acknowledged: int = state.phase7.revision
		town._on_introduction_proceed()
		check(not state.introduction_pending and acknowledged == revision + 1 and state.phase7.revision == acknowledged and stock_signature(state) == stock, "Proceed acknowledges exactly once without regenerating stock")
		town._introduction_tween.pause()
		town._introduction_tween.custom_step(0.10)
		check(town._introduction.modulate.a > 0 and town._introduction.modulate.a < 1 and not town._content_margin.visible and town._background.texture == background, "narrative fades first over steady town background")
		await shot("startup_narrative_fade_" + str(dimensions.x))
		town._introduction_tween.custom_step(0.65)
		check(not town._introduction.visible and not town._town_map.visible
			and town._background.scale.x > 1.0, "the background pulls back after the narrative disappears")
		town._introduction_tween.custom_step(0.52)
		check(town._background.scale == Vector2.ONE and town._content_margin.visible
			and town._town_map.modulate.a > 0 and town._town_map.modulate.a < 1, "destination signs fade into the full town")
		await shot("startup_destination_reveal_" + str(dimensions.x))
		town._introduction_tween.play()
		if dimensions.x == 960:
			game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
			await screen_settled(game)
			game._on_continue_pressed()
			await screen_settled(game)
			town = game._current_screen
			check(not state.introduction_pending and not town._introduction.visible and town._content_margin.visible, "savequit during intro fade safely resumes acknowledged town")
		else:
			await create_timer(0.40).timeout
		check(not town._introduction.visible and town._content_margin.visible and town._town_map.modulate.a == 1, "Proceed finishes at the Ponesville map")
		await shot("startup_town_revealed_" + str(dimensions.x))
		var loaded = state.get_script().new()
		check(SaveSystem.load_run_result(loaded).status == "loaded" and not loaded.introduction_pending, "acknowledged narrative remains complete after reload")
		loaded.free()
		town.navigate_destination("Tavern")
		await create_timer(0.70).timeout
		var begin := town._tavern_story._proceed_button as Button
		check(begin != null, "Tavern exposes explicit Enter action")
		begin.pressed.emit()
		await screen_settled(game)
		var combat = game._current_screen
		check(combat.get_script().resource_path.ends_with("combat_screen.gd") and not combat._story_overlay.visible and not combat._map_overlay.visible and combat._tavern_arrival.visible and not state.tavern_map_choice_made, "Adventure Tavern opens room story without replaying arrival narrative")
		await shot("startup_tavern_room_" + str(dimensions.x))
	game._on_adventure_restart_pressed()
	await screen_settled(game)
	check(state.introduction_pending and game._current_screen.get_script().resource_path.ends_with("class_select.gd"), "fresh Adventure restart schedules the same introduction")
	game.queue_free()
	await process_frame
	print("Phase7 startup introduction: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func screen_settled(game) -> void:
	while game._transition_input_blocker != null and game._transition_input_blocker.visible: await process_frame
	await process_frame
	await process_frame
