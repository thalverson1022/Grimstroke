extends "res://tests/p7_nov23_ui_followup_test.gd"

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	await fresh_town(game)
	var state = root.get_node("BuildState")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "enter tutorial")
	check(state.choose_current_tavern_encounter(), "select first opponent")
	check(state.commit_fight_result(win(state), state.current_target_monster()) and state.claim_current_reward(), "settle first tutorial encounter")
	# A full pack leaves the fixed tutorial drop pending instead of auto-depositing it.
	while state.can_add_inventory_item():
		check(state.add_inventory_item(load("res://data/gear/crude_dagger.tres").duplicate(true)), "fill disposable backpack")
	check(state.continue_after_win() and state.choose_current_tavern_encounter(), "select second opponent")
	check(state.commit_fight_result(win(state), state.current_target_monster()) and state.claim_current_reward(), "settle second tutorial reward")
	check(state.has_pending_reward_choice(), "gear reward waits for a choice")
	game._show_adventure_destination()
	await screen_settled(game)
	var combat = game._current_screen
	combat._show_reward_choice_overlay()
	combat._finish_reward_choice_reveal()
	await settle()
	var reward_overlay: Control = combat._reward_choice_overlay
	var backdrop := reward_overlay.find_children("*","ColorRect",false,false)[0] as ColorRect
	var settings: Button = game._settings_menu_layer.find_child("SettingsButton",true,false)
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		check(backdrop.is_visible_in_tree() and backdrop.get_global_rect().is_equal_approx(combat.get_global_rect()) and backdrop.color == UIColors.OVERLAY_BACKDROP, "gear reward shade reaches every screen edge")
		check(reward_overlay.z_index < game._settings_menu_layer.z_index, "reward shade is below the persistent menu")
		await point_click(settings)
		check(game._settings_menu_layer._overlay.visible, "Settings is clickable over the full reward shade")
		game._settings_menu_layer._hide_overlay()
		await settle()
		check(reward_overlay.visible and state.has_pending_reward_choice(), "closing Settings returns to pending reward")
		await shot("reward_full_shade_" + str(dimensions.x))
	print("Reward shade top: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
