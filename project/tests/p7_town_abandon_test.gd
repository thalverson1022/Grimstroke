extends "res://tests/p7_m2_t3b_ui_test.gd"
## Discard lifecycle regression. Only disposable runner profiles are permitted.

func screen_settled(game) -> void:
	while game._transition_input_blocker != null and game._transition_input_blocker.visible: await process_frame
	await settle()

func prepare_town(game, pending: bool, shop: bool):
	game._on_new_game_pressed(991122)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	state.introduction_pending = pending
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await screen_settled(game)
	var town = game._current_screen
	if shop: town.show_destination("Shop")
	await settle()
	return town

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "discard test profiles isolated")
	check(SaveSystem.delete_save(), "fresh synthetic discard profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var town = await prepare_town(game, false, false)
	state.gold = 731
	var saved_run_id: String = state.phase7.run_id
	var saved_weapon_id: String = state.equipped_weapon.instance_id
	game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	var resume: Button = game._current_screen.find_child("ResumeAdventureButton", true, false)
	check(SaveSystem.has_save() and not resume.disabled, "Save and Quit preserves a resumable Adventure")
	var loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "loaded" and loaded.selected_class != null and loaded.gold == 731 and loaded.phase7.run_id == saved_run_id and loaded.equipped_weapon.instance_id == saved_weapon_id, "Save and Quit retains exact run gold and equipped gear")
	loaded.free()
	game._on_continue_pressed()
	await screen_settled(game)
	check(game._current_screen.get_script().resource_path.ends_with("town_screen.gd") and state.gold == 731 and state.phase7.run_id == saved_run_id and state.equipped_weapon.instance_id == saved_weapon_id, "actual Resume restores town with exact saved progress and gear")
	game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	for variant in ["town", "shop", "introduction"]:
		town = await prepare_town(game, variant == "introduction", variant == "shop")
		if variant == "shop":
			var good_path: String = SaveSystem.save_path
			SaveSystem.save_path = PracticeSaveSystem.core_save_path
			town.activate_navigation("abandon", game._settings_menu_layer._navigation_buttons["abandon"])
			town._abandon_dialog.get_ok_button().pressed.emit()
			await settle()
			check(game._current_screen == town and not town._leaving and town._abandon_dialog.visible, "failed discard stays visible and retryable without suppressing autosave")
			check(town._abandon_dialog.dialog_text.contains("Could not abandon"), "failed discard explains retained Adventure")
			SaveSystem.save_path = good_path
			town._abandon_dialog.hide()
			var before: int = state.phase7.revision
			state.build_changed.emit()
			await settle()
			check(state.phase7.revision == before + 1 and not town._save_dirty, "ordinary autosave remains functional after failed discard")
		check(SaveSystem.save_run(state), variant + " creates committed backup fixture")
		check(FileAccess.file_exists(SaveSystem.save_path + ".bak"), variant + " has backup generation to discard")
		var fixture := SaveSystem._serialize(state)
		check(SaveSystem.write_json(SaveSystem.save_path + ".tmp", fixture), variant + " has isolated uncommitted candidate fixture")
		var writes := [0]
		SaveSystem.write_fault = func(stage):
			if stage == "write": writes[0] += 1
			return false
		town.activate_navigation("abandon", game._settings_menu_layer._navigation_buttons["abandon"])
		check(town._abandon_dialog.visible, variant + " opens real discard confirmation")
		town._abandon_dialog.get_ok_button().pressed.emit()
		check(town._leaving and game._current_screen != town, variant + " confirmed discard navigates only after suppression is armed")
		# Exercise callbacks already queued on the outgoing screen explicitly.
		town._save_dirty = true
		town._retry_pending_save()
		town._refresh_shop_after_edit()
		town._abandon_dialog.confirmed.emit()
		await screen_settled(game)
		await settle()
		check(writes[0] == 0 and state.phase7.revision == 0, variant + " discard performs no save generation during reset or deferred callbacks")
		for suffix in ["", ".bak", ".tmp", ".recovery", ".recovery.failed"]:
			check(not FileAccess.file_exists(SaveSystem.save_path + suffix), variant + " discard leaves no Adventure generation " + suffix)
		resume = game._current_screen.find_child("ResumeAdventureButton", true, false)
		check(game._current_screen.get_script().resource_path.ends_with("title.gd") and resume.disabled and not SaveSystem.has_save(), variant + " title Resume stays disabled after deferred work")
		SaveSystem.write_fault = Callable()
		await shot("discard_" + variant + "_title")
	game.queue_free()
	await process_frame
	print("Phase7 Town abandon: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
