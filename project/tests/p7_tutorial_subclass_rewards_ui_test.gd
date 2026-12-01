extends "res://tests/p7_m2_t4_journey_ui_test.gd"
## Production combat victory row and item tooltip, using synthetic tutorial wins.

const LABELS := {
	"assassin": ["30%", "+2"],
	"shadow": ["23%", "35%"],
	"bladedancer": ["+2", "3%"],
	"thief": ["4%", "25%"],
}

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated subclass reward UI paths")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	for primary in LABELS:
		game._on_new_game_pressed(918273)
		await settle()
		state.introduction_pending = false
		state.set_class(registry.classes["class.rogue"])
		state.select_tree(registry.trees["tree." + primary])
		game._on_subclass_select_advanced()
		await settle()
		var town = game._current_screen
		town.navigate_destination("Tavern")
		await settle()
		town._on_tavern_enter()
		await settle()
		var combat = game._current_screen
		combat._on_tavern_arrival_proceed()
		await settle()
		for encounter in [2, 3]:
			state.current_encounter_index = encounter
			state.run_phase = state.RunPhase.PLANNING
			state.tavern_map_choice_made = true
			state.rotation.assign(state.unlocked_skills().slice(0, 1))
			state.set_locked(true)
			var result := CombatResolver.CombatResult.new()
			result.is_win = true
			result.duration_ms = state.current_target_duration_ms()
			result.total_damage = state.current_target_monster().hp
			check(state.commit_fight_result(result, state.current_target_monster()), primary + " synthetic tutorial win committed")
			game._show_combat_screen()
			await settle()
			combat = game._current_screen
			combat._show_victory_banner(result, state.current_target_monster())
			await settle()
			var preview: GearItem = state.current_reward().fixed_gear_rewards[0]
			check(preview.display_name in combat._reward_text(), primary + " victory row matches preview")
			var lines := "\n".join(CardStyle.gear_tooltip_lines(preview))
			check(LABELS[primary][encounter - 2] in lines, primary + " tooltip displays fixed stat value")
			# Mount the same tooltip builder used by inventory/reward cards so every
			# fixed affix and the actual victory row are readable in one capture.
			var tooltip := CardStyle.build_gear_tooltip(combat, preview)
			combat.add_child(tooltip)
			tooltip.z_index = 100
			tooltip.position = Vector2(30, 90)
			await settle()
			fits(tooltip, primary + " reward tooltip")
			await shot("tutorial_%s_%s_1280" % [primary, "hood" if encounter == 2 else "doublet"])
			tooltip.queue_free()
			await process_frame
	game.queue_free()
	await process_frame
	print("Phase7 tutorial subclass reward UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
