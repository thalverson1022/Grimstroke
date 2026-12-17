extends "res://tests/p7_contract_cards_test.gd"
## Isolated rendered contract fades, staged Fight and session-speed regression.

func fade_sample(control: Control, label: String) -> void:
	check(UI_MOTION.active(control), label + " starts shared fade")
	var animation: Tween = control.get_meta("ui_motion_tween")
	animation.pause()
	animation.custom_step(UI_MOTION.CONTENT / 2)
	check(control.modulate.a > 0 and control.modulate.a < 1, label + " has intermediate opacity")
	await shot(label)
	animation.play()
	await settle()

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "combat flow uses isolated profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		await fresh_town(game)
		var menu = game._settings_menu_layer
		var manual_button: Button = menu._navigation_buttons["manual"]
		check(manual_button.disabled and not menu._manual_attention.visible, "a fresh Adventure starts with the Manual locked")
		check(state.depart_adventure("tutorial",state.phase7.revision,state.next_adventure_action_id()), "tutorial fixture")
		state.current_encounter_index = RunFlow.tavern_encounter_count()-1
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.append(state.current_encounter_index)
		check(state.complete_expedition_to_town(), "complete tutorial to real generated offers: " + SaveSystem.last_error)
		await settle()
		check(manual_button.disabled and not menu._manual_attention.visible, "the Manual stays locked while Ghit's introduction is pending")
		check(state.acknowledge_ghit_introduction(), "acknowledge broker: " + SaveSystem.last_error)
		await settle()
		check(state.pending_contract_offers.size() == 3 and not manual_button.disabled and menu._manual_attention.visible,
			"receiving the first three contracts unlocks and highlights the Manual")
		await shot("manual_discovery_" + str(dimensions.x))
		var offer: ContractDef = state.pending_contract_offers[0]
		check(state.accept_adventure_offer(state.contract_offer_key(offer),offer.offer_node.next_nodes[0].id,state.phase7.revision,state.next_adventure_action_id()), "commit exact contract entry")
		game._show_adventure_destination()
		await screen_settled(game)
		var combat = game._current_screen
		combat._set_playback_speed(4.0)
		game._show_combat_screen()
		await screen_settled(game)
		combat = game._current_screen
		check(combat._last_playback_speed == 4.0, "session speed survives replacement combat scene")
		var stage = combat._combat_stage
		stage.configure("Rogue","Swamp Hydra","","boss")
		await shot("mounted_hydra_combat_"+str(dimensions.x))
		combat._update_combat_stage_target(state.current_target_monster())
		for frame in 180:
			if combat._preparation_warmup_finished: break
			await process_frame
		check(combat._preparation_warmup_finished and stage._stage_texture_cache.size() > 10, "preparation warms retained sprite frames before Fight")
		var map_button: Button = game._settings_menu_layer._navigation_buttons["map"]
		map_button.pressed.emit()
		await fade_sample(combat._map_overlay,"combat_map_open_"+str(dimensions.x))
		var map = combat._map_overlay
		var footer := map._map_proceed_button.get_parent() as Control
		var actions := footer.get_children().filter(func(button): return button.visible)
		check(actions == [map._map_proceed_button, map._map_abandon_button] and actions.all(func(button): return button.disabled) and actions[0].text == "Fight", "inspection map shows disabled Fight followed by Abandon")
		map_button.pressed.emit()
		await fade_sample(combat._map_overlay,"combat_map_close_"+str(dimensions.x))
		check(not map.visible, "second Map press completes close fade")
		await point_click(map_button)
		check(map.visible and map_button.button_pressed, "top Map pointer opens inspection and stays inset")
		check(map._scenic_feedback.text.is_empty() and not map._scenic_feedback.is_visible_in_tree(), "contract inspection has no footer status text")
		await point_click(map_button)
		check(not map.visible and not map_button.button_pressed, "top Map pointer closes inspection and releases its inset")
		state.defeated_generated_boss_ids.append("Swamp::Swamp Hydra")
		await point_click(manual_button)
		var manual: Control = menu._manual
		check(manual_button.button_pressed and not menu._manual_attention.visible, "opening the Manual clears its highlight")
		var backdrop := manual.get_child(0) as Button
		var log_backdrop := menu._adventure_log.get_child(0) as Button
		check(manual.visible and not backdrop.flat and backdrop.get_global_rect() == manual.get_global_rect()
			and backdrop.get_global_rect() == log_backdrop.get_global_rect()
			and backdrop.get_theme_stylebox("normal").bg_color == log_backdrop.get_theme_stylebox("normal").bg_color,
			"Manual and Combat Log use the same full-screen translucent backdrop")
		check(manual.find_child("MonsterManualCloseButton", true, false) == null, "Manual has no separate Close button")
		var scroll := manual.find_child("MonsterManualScroll", true, false) as ScrollContainer
		var grid := manual.find_child("MonsterManualBossGrid", true, false) as GridContainer
		check(is_equal_approx(scroll.size.y, grid.get_combined_minimum_size().y) and scroll.size.x <= 660,
			"Manual fits its checklist without empty border space")
		var defeated_boss := grid.find_child("BossRow_swamp_swamp_hydra", true, false)
		check(defeated_boss != null and defeated_boss.get_child_count() == 2 and defeated_boss.get_child(0).text == "[x]",
			"the completed boss row has only its checked box and name")
		await shot("combat_manual_dim_" + str(dimensions.x))
		await point_click(manual_button)
		state.defeated_generated_boss_ids.pop_back()
		check(not manual.visible and not menu._manual_attention.visible, "closing the Manual leaves its highlight cleared")
		combat._on_flee_pressed()
		var flee = combat.get_node("FleeConfirmation")
		check(flee.dialog_text == "The coward's way out. This will cost you 1 life. Are you sure you want to runaway?", "Flee uses the possessive wording")
		flee.canceled.emit()
		await settle()
		var skills: Array[Skill] = state.unlocked_skills()
		var attack: Skill
		for skill in skills:
			if skill.id == "skill.stab": attack = skill
		check(attack != null, "attack fixture available")
		state.rotation.clear()
		for i in 10: state.rotation.append(attack)
		state.set_locked(true)
		await settle()
		var action_buttons: Array = [combat._enemy_panel.fight_button(), combat._flee_button]
		var action_rects: Array = action_buttons.map(func(button): return button.get_global_rect())
		var revision: int = state.phase7.revision
		var writer_calls := [0]
		SaveSystem.write_fault = func(_where):
			writer_calls[0] += 1
			return true
		var started := Time.get_ticks_usec()
		combat._enemy_panel.fight_pressed.emit()
		print("FIGHT_CLICK callback_usec=",Time.get_ticks_usec()-started)
		check(combat._fight_start_pending and combat._enemy_panel.fight_button().text == "FIGHT!" and combat.drawer_editing_locked(), "Fight click locks editing without changing its label")
		check(not combat.navigation_capabilities().values().any(func(value): return value), "pending Fight blocks all top navigation")
		combat._enemy_panel.fight_pressed.emit()
		check(state.phase7.revision == revision and not combat._playback_active, "duplicate click cannot start or publish a fight before rendered boundary")
		await RenderingServer.frame_post_draw
		for i in action_buttons.size():
			check(action_buttons[i].get_global_rect().is_equal_approx(action_rects[i]) and action_buttons[i].disabled, "startup button %d stable/disabled: before=%s after=%s disabled=%s" % [i, action_rects[i], action_buttons[i].get_global_rect(), action_buttons[i].disabled])
		var image := root.get_texture().get_image()
		check(image.save_png(SaveSystem.save_path.get_base_dir().path_join("fight_preparing_"+str(dimensions.x)+".png")) == OK, "saved rendered Fight acknowledgement")
		while combat._fight_start_pending: await process_frame
		check(combat._playback_active and state.phase7.revision == revision+1 and not state.phase7.result.is_empty(), "in-memory result precedes playback exactly once")
		check(writer_calls[0] == 0 and not FileAccess.file_exists(SaveSystem.save_path) and not FileAccess.file_exists(SaveSystem.save_path+".tmp"), "Fight succeeds without invoking any Adventure writer")
		SaveSystem.write_fault = Callable()
		var presenter = combat._playback_presenter
		var live_started := Time.get_ticks_usec()
		var live_elapsed: float = presenter.elapsed_ms()
		for frame in 2:
			await RenderingServer.frame_post_draw
			print("LIVE_OPENING frame=",frame," engine_delta=",combat.get_process_delta_time()," elapsed=",presenter.elapsed_ms()," intro=",presenter._intro_remaining_sec," actor_frame=",stage._player_animation_frame_index)
			check(presenter._playback.events_fired() == 0 and presenter.elapsed_ms()-live_elapsed <= float(Time.get_ticks_usec()-live_started)/1000.0*4.0+32.0, "live opening frame " + str(frame) + " uses elapsed presentation time without save debt")
		for i in action_buttons.size():
			check(action_buttons[i].get_global_rect().is_equal_approx(action_rects[i]) and action_buttons[i].disabled, "playback keeps action button %d stationary and disabled" % i)
		combat.set_process(false)
		check(presenter._playback.speed == 4.0, "new contract starts playback at chosen speed")
		presenter.begin_visual_frames()
		var initial_frame: int = stage._player_animation_frame_index
		var initial_elapsed: float = stage._player_animation_elapsed
		stage._process(0.6)
		check(stage._player_animation_frame_index == initial_frame and stage._player_animation_elapsed == initial_elapsed, "save-frame delta cannot consume the opening actor pose")
		if stage._player_tween != null and stage._player_tween.is_valid():
			check(not stage._player_tween.is_running(), "intro actor tween waits until first pose is rendered")
		var intro: float = presenter._intro_remaining_sec
		var elapsed: float = presenter.elapsed_ms()
		presenter.advance(0.6)
		check(presenter.elapsed_ms() == elapsed and presenter._intro_remaining_sec == intro, "save-frame delta cannot consume the opening timeline")
		await shot("fight_opening_"+str(dimensions.x))
		var combat_background = combat._tavern_background.texture
		check(combat_background != null, "encounter has actual biome backdrop before map transition")
		combat._skip_playback()
		while combat._playback_active: await process_frame
		await settle()
		# Flee after a committed attempt, then leave the contract through its map.
		if not state.can_flee_encounter():
			check(state.claim_current_reward(), "claim victory")
			if state.has_pending_reward_choice(): check(state.choose_pending_reward_gear(state.pending_reward_choices[0]), "choose exact saved reward")
			check(state.continue_after_win(), "settle victory to route map")
		else:
			check(state.flee_encounter(state.phase7.revision,state.phase7.expedition.id), "withdraw to route map")
		combat._show_map_overlay(false)
		await settle()
		await point_click(map_button)
		check(not map.visible and state.run_phase == state.RunPhase.CONTRACT_ROUTE, "toggling off a required map preserves the route choice")
		await point_click(map_button)
		check(map.visible and not map._map_manual_open and map._map_proceed_button.visible, "reopened route map keeps its route selection controls")
		var background = combat._tavern_background.texture
		check(background != null and background == combat_background and combat._tavern_background.visible, "return to route map preserves exact biome art through the fade")
		combat._on_contract_abandon_requested()
		var dialog = combat.get_node("AbandonContractConfirmation")
		var copy: String = dialog.dialog_text
		var life_warning := "This will cost you 1 life." if state.contract_abandonment_cost() > 0 else "No additional life cost."
		check(copy.contains("Git will not be happy that you failed. " + life_warning + " Are you sure?"), "Abandon dialog matches the actual life cost")
		check(dialog.get_ok_button().text == "Abandon" and dialog.get_cancel_button().text == "Cancel", "Abandon uses the requested buttons")
		if dimensions.x == 1280:
			var biome_lines := {
				"Haunted Forest": "The woods can be scary by yourself.",
				"Cave": "Who knew you were claustrophobic.",
				"Ruined Keep": "The dust triggering your allergies?",
				"Ancient Ruins": "Money is overrated.",
				"Swamp": "The swamp was getting under your skin.",
				"Graveyard": "The dead can keep their secrets.",
			}
			for biome in biome_lines:
				check(combat._contract_abandon_text(biome, 1, 2) == biome_lines[biome] + " Git will not be happy that you failed. This will cost you 1 life. Are you sure?", biome + " uses its own confirmation line")
			check(combat._contract_abandon_text("Cave", 1, 1).contains("This is your final life"), "Abandon still warns before ending the run")
		await shot("abandon_biome_confirmation_" + str(dimensions.x))
		dialog.confirmed.emit()
		game._screen_tween.pause()
		game._screen_tween.custom_step(0.2)
		check(game._current_screen != combat and combat._map_overlay.visible and combat._tavern_background.texture == background and combat.modulate.a > 0 and combat.modulate.a < 1, "contract departure keeps outgoing map and artwork for real crossfade")
		check(game._transition_input_blocker.visible, "contract departure shields pointer and keyboard input")
		await shot("contract_departure_fade_"+str(dimensions.x))
		game._screen_tween.play()
		await screen_settled(game)
		check(state.can_visit_town(), "contract departure returns to Town")
		var next_offer: ContractDef = state.pending_contract_offers[0]
		check(state.accept_adventure_offer(state.contract_offer_key(next_offer),next_offer.offer_node.next_nodes[0].id,state.phase7.revision,state.next_adventure_action_id()), "depart into another actual contract")
		game._show_adventure_destination()
		await screen_settled(game)
		check(game._current_screen._last_playback_speed == 4.0, "chosen speed survives Town and another contract departure")
	print("Combat flow polish: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
