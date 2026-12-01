extends "res://tests/p7_first_contract_talent_timing_test.gd"
## Real WM close, including a failed close and newest queued edits on retry.
## Only the isolated P7 runner may execute this synthetic-profile fixture.
var _exit_observed := false

func point_now(control: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = control.get_global_rect().get_center()
	motion.global_position = motion.position
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = motion.position
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "native-close profile isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	await fresh_town(game)
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "tutorial committed")
	game._show_combat_screen()
	await screen_settled(game)
	game._current_screen._on_tavern_arrival_proceed()
	await settle()
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	state.tavern_map_choice_made = true
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	state.earned_talent_points = 5
	state.ranked_build.set_budget(5)
	check(SaveSystem.save_run(state), "settled tutorial saved")
	check(state.complete_expedition_to_town(), "three offers created through completion")
	game._show_town()
	await ghit_settled(game)
	var town = game._current_screen
	await click(town._ghit_story._proceed_button)
	await click(town._ghit_story._proceed_button)
	await ghit_settled(game)
	await click(game._settings_menu_layer._navigation_buttons["talents"])
	check(town._talents.visible and state.pending_contract_offers.size() == 3, "native-close fixture has Talents and three offers")
	var expected := {
		"allow_exit": false,
		"path": SaveSystem.save_path,
		"main_text": FileAccess.get_file_as_string(SaveSystem.save_path),
		"revision": state.phase7.revision,
		"offers": JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers)),
		"ranks": {},
	}
	game.tree_exiting.connect(_verify_native_exit.bind(expected))
	var temp_path := ProjectSettings.globalize_path(SaveSystem.save_path + ".tmp")
	check(not FileAccess.file_exists(temp_path) and not DirAccess.dir_exists_absolute(temp_path), "isolated temporary path initially absent")
	check(DirAccess.make_dir_absolute(temp_path) == OK, "empty fixture directory blocks candidate creation")
	point_now(buy_button(town))
	check(state.ranked_build.points_spent() == 1 and town._save_queue.status().pending, "real talent click queues eligible save before close")
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	for frame in 600:
		if not game._close_requested and town._save_queue.status().error != "": break
		await process_frame
	check(is_instance_valid(game) and game.is_inside_tree() and not _exit_observed and not game._close_requested, "failed native close keeps the game open")
	check(town._save_queue.status().error != "" and town._save_dirty, "failed native close exposes retryable unsaved state")
	check(FileAccess.get_file_as_string(SaveSystem.save_path) == expected.main_text, "failed candidate creation preserves committed bytes")
	await shot("native_close_failed_retry")
	check(DirAccess.remove_absolute(temp_path) == OK, "remove only the empty isolated fault directory")
	point_now(buy_button(town))
	check(state.ranked_build.points_spent() == 2, "further real talent click retains newest unsaved edit")
	expected.ranks = state.ranked_build.rank_map().duplicate(true)
	expected.allow_exit = true
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(game._close_requested, "second native close drains pending edits")
	# Success exits via the real GameRoot close path, not a test-side quit.
	await create_timer(20.0).timeout
	check(false, "native close completes within bounded time")
	quit(1)

func _verify_native_exit(expected: Dictionary) -> void:
	_exit_observed = true
	check(expected.allow_exit, "only the successful close exits the real game root")
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(expected.path))
	check(parsed.error == "" and typeof(parsed.data) == TYPE_DICTIONARY, "native close leaves a strict readable committed generation")
	if parsed.error == "" and typeof(parsed.data) == TYPE_DICTIONARY:
		check(parsed.data.build.talent_ranks == expected.ranks, "native close saves both latest talent edits")
		check(parsed.data.phase7.revision == expected.revision + 1, "failed close plus retry commits exactly one generation")
		check(JSON.stringify(parsed.data.pending_contract_offers) == expected.offers, "native close preserves all three exact offered routes")
	check(FileAccess.get_file_as_string(str(expected.path) + ".bak") == expected.main_text, "native close retains the preceding committed generation")
	check(not FileAccess.file_exists(str(expected.path) + ".tmp"), "native close leaves no in-flight candidate")
	print("Phase7 staged native close: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	if failed: quit(1)
