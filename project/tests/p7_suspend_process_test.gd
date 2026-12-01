extends "res://tests/p7_explicit_suspend_test.gd"

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "fresh process profiles isolated")
	var phase := OS.get_environment("GRIMSTROKE_SUSPEND_PHASE")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	match phase:
		"unsaved_close":
			var town = await fresh_town(game)
			state.earned_talent_points = 6
			state.ranked_build.set_budget(6)
			state.build_changed.emit()
			game.activate_navigation("talents", game._settings_menu_layer._navigation_buttons["talents"])
			await settle()
			var talent: Talent
			for available in state.ranked_build.primary_tree().talents:
				if available.required_tree_points == 0 and available.prerequisite_ids.is_empty() and not available.get_meta("display_only",false): talent = available; break
			check(town._talents.edit_draft("buy",talent.id) and state.ranked_build.rank_of(talent.id) == 0, "native close fixture has unconfirmed Talent additions")
			check(no_generations() and town._talents.visible, "ordinary edits and open Talents create no suspension")
		"save_title_close":
			check(not SaveSystem.has_save(), "fresh process after native close has no Resume")
			var town = await fresh_town(game)
			game.activate_navigation("save",game._settings_menu_layer._navigation_buttons["save"])
			var bytes := FileAccess.get_file_as_string(SaveSystem.save_path)
			town._save_and_title()
			check(FileAccess.get_file_as_string(SaveSystem.save_path) == bytes, "outgoing Town Save & Quit callback is inert")
			await screen_settled(game)
			check(game._current_screen.get_script().resource_path.ends_with("title.gd") and SaveSystem.has_save(), "explicit Town Save & Quit parks suspension at Title")
		"consume_failure_close":
			check(SaveSystem.has_save(), "fresh process retains suspension before consume failure")
			var id: String = state.phase7.run_id
			SaveSystem.write_fault = func(stage): return stage == "consume"
			game._on_continue_pressed()
			await screen_settled(game)
			check(game._current_screen.get_script().resource_path.ends_with("title.gd") and state.phase7.run_id == id and SaveSystem.has_save(), "failed consumption stays at Title with retryable suspension")
			check(is_instance_valid(game._save_failure_notice) and game.navigation_capabilities().is_empty(), "in-tree save notice blocks navigation")
			game._current_screen.continue_pressed.emit()
			game._current_screen.adventure_pressed.emit()
			check(state.phase7.run_id == id and SaveSystem.has_save(), "stale Title signals cannot bypass save notice")
			for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
				await size_to(dimensions)
				await shot("consume_failure_notice_"+str(dimensions.x))
		"resume_close":
			check(SaveSystem.has_save(), "fresh process offers explicitly suspended Adventure")
			SaveSystem.write_fault = func(stage): return stage == "consume"
			game._on_continue_pressed()
			await screen_settled(game)
			check(is_instance_valid(game._save_failure_notice), "retry fixture opens save notice")
			await key("ui_cancel")
			check(not is_instance_valid(game._save_failure_notice), "Escape dismisses notice and releases modal shield")
			SaveSystem.write_fault = Callable()
			var title = game._current_screen
			title.continue_pressed.emit()
			check(no_generations(), "Resume consumes suspension before screen transition")
			title.continue_pressed.emit()
			await screen_settled(game)
			check(game._current_screen.get_script().resource_path.ends_with("town_screen.gd"), "stale Resume signal cannot exit restored gameplay")
			state.build_changed.emit()
			check(no_generations(), "resumed edits stay memory-only before close")
		"reopen_consumed":
			check(not SaveSystem.has_save() and no_generations(), "fresh process after resumed native close cannot Resume")
		"failed_ending_close":
			await fresh_town(game)
			check(state.depart_adventure("tutorial",state.phase7.revision,state.next_adventure_action_id()) and state.choose_current_tavern_encounter(), "enter isolated final-life fixture")
			state.phase7.lives = 1
			state.rotation.assign(state.unlocked_skills().slice(0,1))
			state.set_locked(true)
			var result := CombatResolver.CombatResult.new()
			result.is_win = false
			result.duration_ms = state.current_target_duration_ms()
			check(state.commit_fight_result(result,state.current_target_monster()), "commit failed Adventure")
			game._show_adventure_destination()
			await screen_settled(game)
			game._current_screen._outcome_restart_button.pressed.emit()
			await screen_settled(game)
			check(game._current_screen.get_script().resource_path.ends_with("title.gd") and game._current_screen.find_child("ResumeAdventureButton",true,false).disabled and no_generations(), "failure New Adventure exits to Title with Resume disabled and no save")
		"reopen_failed":
			check(not SaveSystem.has_save() and no_generations(), "fresh process cannot resume failed Adventure after ending exit")
		_:
			check(false, "runner must select a serial process phase")
	print("Suspend fresh process ",phase,": ","FAIL" if failed else "PASS"," (",checks," checks)")
	# Release the test SceneTree bound by fault injection before teardown.
	SaveSystem.write_fault = Callable()
	if failed: quit(1)
	else: game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
