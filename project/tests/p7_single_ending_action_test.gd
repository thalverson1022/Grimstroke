extends "res://tests/p7_tavern_story_test.gd"

func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		await fresh_town(game)
		check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "depart isolated tutorial")
		check(state.choose_current_tavern_encounter(), "commit first encounter")
		state.phase7.lives = 1
		state.rotation.assign(state.unlocked_skills().slice(0,1))
		state.set_locked(true)
		var result := CombatResolver.CombatResult.new()
		result.is_win = false
		result.duration_ms = state.current_target_duration_ms()
		check(state.commit_fight_result(result, state.current_target_monster()), "commit final defeat")
		game._show_adventure_destination()
		await screen_settled(game)
		var combat = game._current_screen
		check(state.phase7.status == "failed" and combat._victory_overlay.visible, "show committed failure summary")
		check(combat._outcome_restart_button.visible and combat._outcome_restart_button.text == "New Adventure" and not combat._outcome_title_button.visible and not combat._continue_button.visible and not combat._outcome_retry_button.visible, "only New Adventure ending action")
		await shot("single_ending_"+str(dimensions.x))
		var ended_id: String = state.phase7.run_id
		var writer_calls := [0]
		SaveSystem.write_fault = func(_where):
			writer_calls[0] += 1
			return true
		check(not SaveSystem.has_save() and not FileAccess.file_exists(SaveSystem.save_path) and not combat.navigation_capabilities().save, "failed Adventure has no resumable save or Save & Quit action")
		combat._outcome_restart_button.pressed.emit()
		game._screen_tween.pause()
		game._screen_tween.custom_step(0.2)
		check(game._current_screen.get_script().resource_path.ends_with("title.gd") and combat.modulate.a > 0 and combat.modulate.a < 1 and game._transition_input_blocker.visible, "New Adventure uses standard shielded title fade")
		await shot("single_ending_fade_"+str(dimensions.x))
		combat._outcome_restart_button.pressed.emit()
		check(state.phase7.run_id == ended_id and state.phase7.status == "failed", "title navigation and stale button cannot start or reset a run")
		check(writer_calls[0] == 0 and not SaveSystem.has_save() and not FileAccess.file_exists(SaveSystem.save_path), "failed ending exit and stale input never invoke writer")
		SaveSystem.write_fault = Callable()
		game._screen_tween.play()
		await screen_settled(game)
		check(game._current_screen.get_script().resource_path.ends_with("title.gd"), "lands on main title")
	game.queue_free()
	await process_frame
	print("Single ending action: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
