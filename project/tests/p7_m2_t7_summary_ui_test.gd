extends "res://tests/p7_m2_t5_contracts_ui_test.gd"

func finish_one(state, combat) -> void:
	state.rotation.assign(state.unlocked_skills().slice(0,1))
	state.set_locked(true)
	var result := CombatResolver.CombatResult.new()
	result.is_win = true
	result.duration_ms = state.current_target_duration_ms()
	check(state.commit_fight_result(result, state.current_target_monster()) and state.claim_current_reward(), "settle pre-abandonment win")
	if state.has_pending_reward_choice(): check(state.skip_pending_reward_gear(), "settle optional gear before map exit")
	combat._advance_after_reward_or_shop()
	await settle()

func summary_ok(combat, state, cause: String) -> void:
	check(combat._victory_overlay.is_visible_in_tree() and combat._victory_title_label.text == "ADVENTURE ENDED", "single ended result surface: " + cause)
	check(not combat._outcome_title_label.visible and not combat._status_label.visible and not combat._restart_adventure_button.visible and not combat._retry_button.visible and not combat._outcome_retry_button.visible and not combat._outcome_flee_button.visible and not combat._continue_button.visible, "no duplicate summary or revival actions")
	var recap: String = combat._victory_recap_label.text
	check(cause in recap and "Lives: 0/3" in recap and "Contracts Completed:" in recap and "Highest DPS This Run:" in recap and "Seed:" in recap, "saved cause and core run statistics visible")
	check(combat._outcome_title_button.text == "Return to Title" and combat._outcome_restart_button.text == "New Adventure", "explicit final actions")
	check(root.gui_get_focus_owner() == combat._outcome_title_button, "summary defaults keyboard focus to Return to Title")
	check(not combat.navigation_capabilities().map and not combat.navigation_capabilities().talents and not state.can_visit_town() and not state.retry_current_encounter(), "ended cannot map town talents or retry")
	check(not combat._enemy_panel.fight_button().visible, "summary hides the disabled Fight action")
	fits(combat._victory_stack, "summary stack")
	fits(combat._outcome_title_button, "Return to Title")
	fits(combat._outcome_restart_button, "New Adventure")
	check(not combat._outcome_title_button.get_global_rect().intersects(combat._outcome_restart_button.get_global_rect()), "summary actions do not overlap")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "summary profiles isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for cause in ["Defeat", "Encounter withdrawal", "Map abandonment"]:
		await contracts(game)
		var combat = await depart_pointer(game)
		combat._on_contract_route_node_pressed(state.current_route_node.next_nodes[0])
		await settle()
		state.phase7.lives = 1
		check(SaveSystem.save_run(state), "save final-life primary with prior alive backup")
		if cause == "Defeat":
			state.rotation.assign(state.unlocked_skills().slice(0,1))
			state.set_locked(true)
			var result := CombatResolver.CombatResult.new()
			result.is_win = false
			result.duration_ms = state.current_target_duration_ms()
			check(state.commit_fight_result(result, state.current_target_monster()), "final defeat committed")
			combat._show_defeat_banner(result, state.current_target_monster())
		elif cause == "Encounter withdrawal":
			await point_click(combat._flee_button)
			combat.get_node("FleeConfirmation").confirmed.emit()
		else:
			await finish_one(state, combat)
			await point_click(combat._map_overlay._map_abandon_button)
			combat.get_node("AbandonContractConfirmation").confirmed.emit()
		await settle()
		for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
			await size_to(dimensions)
			summary_ok(combat, state, cause)
			await key("ui_cancel")
			check(state.phase7.status == "failed" and combat._victory_overlay.visible, "Escape cannot dismiss ending into gameplay")
			await shot("t7_summary_" + cause.to_snake_case().replace(" ", "_") + "_" + str(dimensions.x))
		SaveSystem.write_fault = func(stage): return stage == "write"
		await point_click(combat._outcome_title_button)
		check(game._current_screen == combat and combat._outcome_message_label.visible and "retry" in combat._outcome_message_label.text, "failed Title save stays at summary with visible retry")
		await shot("t7_summary_title_failed_" + cause.to_snake_case().replace(" ", "_"))
		SaveSystem.write_fault = Callable()
		combat._outcome_title_button.grab_focus()
		await key("ui_accept")
		await screen_settled(game)
		check(game._current_screen.get_script().resource_path.ends_with("title.gd"), "focused Return to Title saves and returns")
		game._on_continue_pressed()
		await screen_settled(game)
		combat = game._current_screen
		summary_ok(combat, state, cause)
		var ended_id: String = state.phase7.run_id
		var ended_bytes := FileAccess.get_file_as_string(SaveSystem.save_path)
		# A real marker-retirement failure happens after companion removal. The
		# committed ended primary must still exist and load, unlike main-first reset.
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(Phase7AdventureBoundary.marker_path)) == OK, "remove disposable epoch marker for failure fixture")
		Phase7AdventureBoundary.marker_write_override = func(_path): return false
		await point_click(combat._outcome_restart_button)
		check(game._current_screen == combat and state.phase7.run_id == ended_id and FileAccess.get_file_as_string(SaveSystem.save_path) == ended_bytes, "failed New Adventure preserves exact ended primary and mounted state")
		Phase7AdventureBoundary.marker_write_override = Callable()
		check(Phase7AdventureBoundary.initialize() and SaveSystem.load_run_result(state).status == "loaded" and state.phase7.status == "failed", "failed retirement remains safely resumable as ended")
		for dialog in game.find_children("*", "AcceptDialog", true, false):
			if dialog.visible:
				dialog.hide()
				dialog.queue_free()
		await settle()
		# Exercise queued stale signals before the fading summary is freed.
		combat._outcome_restart_button.pressed.emit()
		var fresh_id: String = state.phase7.run_id
		combat.adventure_restart_pressed.emit()
		combat.save_and_quit_pressed.emit()
		combat._outcome_title_button.pressed.emit()
		check(state.phase7.run_id == fresh_id and fresh_id != ended_id and state.phase7.lives == 3 and state.selected_class == null and not FileAccess.file_exists(SaveSystem.save_path), "New Adventure resets once; stale summary signals cannot save or reset fresh selection")
		await screen_settled(game)
		check(game._current_screen.get_script().resource_path.ends_with("class_select.gd"), "successful New Adventure follows existing fresh class flow")
	game.queue_free()
	await process_frame
	print("Phase7 M2 T7 rendered summary: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
