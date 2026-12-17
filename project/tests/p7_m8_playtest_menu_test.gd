extends "res://tests/p7_subclass_pointer_test.gd"

const PRESETS = preload("res://scripts/systems/playtest_build_catalog.gd")
const SEED := 83627


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(),
		"isolated Test Mode profiles")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	game._on_new_game_pressed(SEED)
	await screen_settled(game)
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	check(state.configure_ranked_build(registry.trees["tree.bladedancer"]), "prepare a distinct ordinary Adventure")
	check(state.initialize_town_shop() and SaveSystem.suspend_run(state), "park the ordinary Adventure")
	var practice_files := {
		PracticeSaveSystem.save_path: "Test Mode Practice sentinel",
		PracticeSaveSystem.core_save_path: "Test Mode core sentinel",
	}
	for path: String in practice_files:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(practice_files[path])
		file.close()
	var parked := FileAccess.get_file_as_string(SaveSystem.save_path)
	var parked_id: String = state.phase7.run_id
	game._show_title(false)
	if not failed: check_presets(state, parked)
	if not failed:
		if DisplayServer.get_name() == "headless":
			await check_menu(game, state, parked)
		else:
			for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
				await size_to(dimensions)
				await check_menu(game, state, parked)
				if failed: break
	if not failed:
		await press_button(game._current_screen.find_child("ResumeAdventureButton", true, false))
		await screen_settled(game)
		check(state.phase7.run_id == parked_id and not SaveSystem.session_only and not SaveSystem.has_save(),
			"Resume restores and consumes the original parked Adventure normally")
	check(FileAccess.get_file_as_string(PracticeSaveSystem.save_path) == "Test Mode Practice sentinel"
		and FileAccess.get_file_as_string(PracticeSaveSystem.core_save_path) == "Test Mode core sentinel",
		"both Practice files remain byte-identical")
	game.queue_free()
	await process_frame
	print("M8 Test Mode: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_presets(state, parked: String) -> void:
	for bracket: String in PRESETS.BRACKETS:
		for primary: String in PRESETS.PRIMARIES:
			var reference := TrainingRoomState.new()
			reference.content_registry = BuildContentRegistry.test_mode()
			var text := FileAccess.get_file_as_string(PRESETS.fixture_path(bracket, primary))
			check(PracticeSaveSystem._apply_setup_text(reference, text).status == "loaded", "decode " + bracket + " " + primary)
			var error := PRESETS.start(state, bracket, primary, SEED)
			check(error.is_empty(), "start %s %s: %s" % [bracket, primary, error])
			if failed: return
			var loaded := BuildSaveCodec.encode(state, reference.content_registry)
			var expected := BuildSaveCodec.encode(reference, reference.content_registry)
			check(loaded == expected and state.gold == reference.configured_gold, "exact talent ranks, macro and wallet")
			for field in Phase7AdventureState.EQUIPMENT:
				check_gear(state.get(field), reference.get(field), state.phase7.run_id)
			check(state.inventory.size() == reference.carried_items.size(), "exact backpack size")
			for index in reference.carried_items.size():
				check_gear(state.inventory[index], reference.carried_items[index], state.phase7.run_id)
			check(SaveSystem.session_only and not state.is_test_mode and state.phase7.tutorial_completed
				and state.completed_contract_count == 0 and state.town_services.initialized
				and state.pending_contract_offers.size() == 3 and state.can_visit_town()
				and state.active_contract == null and state.phase7.expedition.is_empty(),
				"live town and first contract board")
			check(FileAccess.get_file_as_string(SaveSystem.save_path) == parked, "preset preserves the Adventure suspension")
			state.reset()
			if failed: return


func check_gear(actual: GearItem, expected: GearItem, run_id: String) -> void:
	if actual == null or expected == null:
		check(actual == expected, "exact empty equipment slot")
		return
	var actual_data := gear_content(actual)
	var expected_data := gear_content(expected)
	check(actual_data == expected_data and actual.instance_id.begins_with(run_id + "/instance/"),
		"exact owned gear " + expected.display_name)
	if expected.forge_locked:
		for index in expected.affixes.size():
			if expected.affixes[index].slot_token == expected.forged_affix_slot:
				check(actual.affixes[index].slot_token == actual.forged_affix_slot, "forge lock follows its original affix")


func gear_content(item: GearItem) -> Dictionary:
	var data: Dictionary = SaveSystem._gear_entry_to_data(item, 1)
	data.erase("instance_id")
	data.item_history.erase("selected_slot")
	data.item_history.erase("forged_slot")
	for affix: Dictionary in data.affixes:
		for field in ["slot_token", "original_roll", "range_id", "range_revision"]:
			affix.erase(field)
	return data


func check_menu(game, state, parked: String) -> void:
	var title = game._current_screen
	check(not title.find_child("ResumeAdventureButton", true, false).disabled, "parked run can still Resume")
	title._random_seed_check_box.button_pressed = false
	title._seed_spin_box.value = SEED
	var playtest_button: Button = title.find_child("PlaytestButton", true, false)
	check(playtest_button != null and not playtest_button.is_visible_in_tree(), "Test Mode button is hidden on Title")
	if playtest_button == null: return
	playtest_button.pressed.emit()
	await screen_settled(game)
	var menu = game._current_screen
	var start: Button = menu.find_child("StartTestButton", true, false)
	check(start != null and start.disabled, "Test Mode asks for a build")
	if failed: return
	if DisplayServer.get_name() != "headless":
		var card: Control = menu.find_child("PlaytestCard", true, false)
		check(card.get_global_rect().get_center().distance_to(menu.get_global_rect().get_center()) < 2.0,
			"Test Mode is centered in the viewport")
	for bracket: String in PRESETS.BRACKETS:
		await press_button(menu.find_child("Bracket_" + bracket, true, false))
		for primary: String in PRESETS.PRIMARIES:
			var build: Button = menu.find_child("Build_" + primary, true, false)
			check(build.is_visible_in_tree() and not build.disabled and build.text == PRESETS.PRIMARIES[primary],
				"%s is labeled in %s" % [PRESETS.PRIMARIES[primary], PRESETS.BRACKETS[bracket]])
	var shadow: Button = menu.find_child("Build_shadow", true, false)
	check(start.disabled, "selecting a bracket waits for a build")
	await press_button(shadow)
	var details: Label = menu.find_child("SelectedBuildDetails", true, false)
	check(details.text == "Shadow / Assassin · 45 points" and not start.disabled,
		"the selected build shows its secondary subclass and talent points")
	if DisplayServer.get_name() != "headless": await shot("test_mode_%d" % root.size.x)
	await press_button(start)
	await screen_settled(game)
	var town = game._current_screen
	var tavern: Button = town.find_child("TavernDestination", true, false)
	check(tavern != null and tavern.is_visible_in_tree() and state.earned_talent_points == 45
		and state.selected_trees[0].id == "tree.shadow" and state.adventure_seed == SEED, "launch in Ponesville")
	if failed: return
	await press_button(tavern)
	while town._navigation_busy: await process_frame
	await settle()
	check(town.find_child("TownContractCards", true, false) != null and not town._tavern_story.visible,
		"Tavern opens the normal contract board")
	if failed: return
	var offer: ContractDef = state.pending_contract_offers[0]
	var route := offer.offer_node.next_nodes[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer), route.id, state.phase7.revision,
		state.next_adventure_action_id()), "normal contract acceptance enters the selected encounter")
	if failed: return
	state.set_locked(true)
	var target: Monster = state.current_target_monster()
	var result := CombatResolver.resolve_with_potions(state.rotation, state.current_player_stats(), target,
		state.current_target_duration_ms(), state.current_combat_rng_seed(), false, [])
	check(result.is_valid and state.commit_fight_result(result, target), "the loaded build resolves and commits a live contract fight")
	check(SaveSystem.suspend_run(state) and FileAccess.get_file_as_string(SaveSystem.save_path) == parked,
		"Test Mode exit leaves the parked Adventure untouched")
	game._on_save_and_quit_pressed()
	await screen_settled(game)
	check(not SaveSystem.session_only and not game._current_screen.find_child("ResumeAdventureButton", true, false).disabled,
		"return to Title restores access to Resume")


func press_button(button: Button) -> void:
	if DisplayServer.get_name() != "headless":
		await pointer(button)
		return
	if button.toggle_mode: button.button_pressed = true
	button.pressed.emit()
	await settle()
