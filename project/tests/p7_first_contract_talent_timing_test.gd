extends "res://tests/p7_ghit_story_test.gd"
## Exact post-Tavern/Ghit three-generated-offer fixture, isolated runner only.
var measured: Array[Dictionary] = []

func measure(label: String, action: Callable) -> Variant:
	var start := Time.get_ticks_usec()
	var result: Variant = action.call()
	var row := {"action": label, "sync_ms": (Time.get_ticks_usec() - start) / 1000.0}
	measured.append(row)
	print("FIRST_OFFERS_TIMING ", JSON.stringify(row))
	return result

func buy_button(town) -> Button:
	return buy_in_view(town._talents._talent_panel._ranked_view)

func buy_in_view(view) -> Button:
	for key in view.actions:
		if str(key).begins_with("buy:"):
			var talent := RankedBuild._talent(view.state.ranked_build.primary_tree(), str(key).trim_prefix("buy:"))
			if talent != null and view.reason(talent, "buy") == "": return view.actions[key]
	return null

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "first-offer profile isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	await fresh_town(game)
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "tutorial committed")
	state.earned_talent_points = 5
	state.ranked_build.set_budget(5)
	check(SaveSystem.save_run(state), "early Tavern point budget committed")
	game._show_combat_screen()
	await screen_settled(game)
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await settle()
	var control_star = game._settings_menu_layer._navigation_buttons["talents"]
	game.activate_navigation("talents", control_star)
	await settle()
	var control_button := buy_in_view(combat._talent_overlay._talent_panel._ranked_view)
	check(control_button != null, "early Tavern has a legal talent action")
	var early_committed := FileAccess.get_file_as_string(SaveSystem.save_path)
	measure("early_tavern_allocate", func():
		control_button.pressed.emit()
		return true)
	await settle()
	check(state.ranked_build.points_spent() == 1 and FileAccess.get_file_as_string(SaveSystem.save_path) == early_committed, "early Tavern click updates build without invoking a save")
	game.activate_navigation("talents", control_star)
	await settle()
	check(state.refund_all_talents(), "restore unspent control budget")
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	state.tavern_map_choice_made = true
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	state.earned_talent_points = 5
	state.ranked_build.set_budget(5)
	check(SaveSystem.save_run(state), "settled tutorial and unspent points saved")
	check(measure("complete_tutorial_generate_three_offers", func(): return state.complete_expedition_to_town()), "first three offers committed through completion API")
	game._show_town()
	await ghit_settled(game)
	var town = game._current_screen
	check(state.pending_contract_offers.size() == 3 and state.ghit_introduction_pending, "post-Tavern Ghit state has three offers")
	await click(town._ghit_story._proceed_button)
	await click(town._ghit_story._proceed_button)
	await ghit_settled(game)
	check(not state.ghit_introduction_pending and town.destination == "Tavern", "Ghit acknowledged at first reservation menu")
	check(town._back.text == "Leave", "location Leave label has no extra text")
	var exact := JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers))
	var identities: Array = state.pending_contract_offers.map(func(offer): return offer.get_instance_id())
	print("FIRST_OFFERS_BYTES ", exact.length())
	var data := SaveSystem._serialize(state)
	var payload := JSON.stringify(data, "\t", true, true)
	print("FIRST_OFFERS_SAVE_BYTES pretty=", payload.length(), " compact=", JSON.stringify(data, "", true, true).length())
	measure("strict_json", func(): return StrictSaveJson.read(payload))
	measure("decode_three_offers", func(): return SaveSystem._pending_contract_offers_from_data(data.pending_contract_offers, PackedStringArray()))
	measure("full_validation", func(): return SaveSystem._full_data_error(data))
	# Existing player saves may still be pretty-printed. Exercise the first
	# allocation from that format as well as subsequent compact generations.
	for path in [SaveSystem.save_path, SaveSystem.save_path + ".bak"]:
		if not FileAccess.file_exists(path): continue
		var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(path))
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(parsed.data, "\t", true, true))
		file.close()
	var star = game._settings_menu_layer._navigation_buttons["talents"]
	measure("open_talents_handler", func():
		game.activate_navigation("talents", star)
		return true)
	await settle()
	check(town._talents.visible, "Talents opens above generated first offers")
	await shot("first_offers_talents_open")
	for index in 2:
		var button := buy_button(town)
		check(button != null, "legal talent allocation available")
		var spent: int = state.ranked_build.points_spent()
		seed(123456)
		var expected_random := randi()
		seed(123456)
		measure("allocate_" + str(index), func():
			button.pressed.emit()
			return true)
		check(randi() == expected_random, "allocation preserves global RNG sequence")
		await settle()
		check(state.ranked_build.points_spent() == spent + 1 and not town._save_dirty, "allocation spends one point and saves")
		check(JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers)) == exact and state.pending_contract_offers.map(func(offer): return offer.get_instance_id()) == identities, "allocation preserves exact routes and live offer identities")
	await shot("first_offers_talents_allocated")
	var committed := FileAccess.get_file_as_string(SaveSystem.save_path)
	SaveSystem.write_fault = func(stage): return stage == "write"
	var failure_button := buy_button(town)
	measure("allocation_failed_save", func():
		failure_button.pressed.emit()
		return true)
	await settle()
	check(town._save_dirty and town._retry_save.visible and FileAccess.get_file_as_string(SaveSystem.save_path) == committed, "failed point save retains committed generation and visible retry")
	SaveSystem.write_fault = Callable()
	measure("retry_save", func():
		town._retry_pending_save()
		return true)
	await settle()
	check(not town._save_dirty, "failed allocation save retries successfully")
	var loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "loaded" and loaded.ranked_build.points_spent() == state.ranked_build.points_spent(), "allocated ranks survive load")
	check(JSON.stringify(SaveSystem._pending_contract_offers_to_data(loaded.pending_contract_offers)) == exact, "reload restores exact first offers without regeneration")
	loaded.free()
	var actual_button := buy_button(town)
	var spent_before_pointer: int = state.ranked_build.points_spent()
	await click(actual_button)
	check(state.ranked_build.points_spent() == spent_before_pointer + 1 and not town._save_dirty and JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers)) == exact, "actual mouse talent allocation saves while preserving first offers")
	await click(star)
	check(not town._talents.visible and town.destination == "Tavern", "Talents returns to original first offers")
	await shot("first_offers_return")
	var output := FileAccess.open(SaveSystem.save_path.get_base_dir().path_join("first_offers_timings.json"), FileAccess.WRITE)
	output.store_string(JSON.stringify(measured, "\t"))
	output.close()
	game.queue_free()
	await process_frame
	print("Phase7 first contract talents: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
