extends "res://tests/p7_persistent_drawers_test.gd"
## Focused rendered/input regression, run only through the isolated P7 runner.
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "fullscreen paths isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	var state = root.get_node("BuildState")
	game._on_new_game_pressed(445566)
	await settle()
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	var town = game._current_screen
	town.navigate_destination("Tavern")
	await settle()
	town._on_tavern_enter()
	await settle()
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await create_timer(UI_MOTION.CONTENT * 0.5).timeout
	await shot("fullscreen_story_fade")
	await settle()
	var layer = game._drawer_layer
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		fits(combat._tavern_background, "full backdrop")
		check(combat._tavern_background.get_global_rect().size.is_equal_approx(combat.get_global_rect().size), "art fills viewport")
		fits(combat._skill_cluster, "centered compact preparation")
		check(combat._skill_cluster.get_global_rect().size.x < combat.size.x * 0.7, "skill cluster leaves background visible")
		await shot("fullscreen_preparing_" + str(dimensions.x))
		await click(layer.stats_button)
		await click(layer.inventory_button)
		check(layer.character.is_open and layer.inventory.is_open, "pointer opens both drawers")
		await shot("fullscreen_drawers_" + str(dimensions.x))
		await click(layer.stats_button)
		await click(layer.inventory_button)
	var palette = combat._available_skills_panel._skills_box
	check(palette.get_child_count() > 0, "available skills present")
	var before: int = state.rotation.size()
	await click(palette.get_child(0))
	check(state.rotation.size() == before + 1, "actual palette click edits macro")
	await click(combat._skill_build_panel._lock_button)
	check(state.build_locked, "actual lock click locks build")
	await click(combat._skill_build_panel._lock_button)
	check(not state.build_locked, "actual lock click unlocks build")
	# Fill ten slots through real inputs to exercise the compact full row.
	for i in 10 - state.rotation.size(): await click(palette.get_child(0))
	check(state.rotation.size() == 10, "ten slots reachable through palette")
	await shot("fullscreen_ten_slots_960")
	await click(combat._skill_build_panel._lock_button)
	check(state.build_locked and state.can_start_current_fight(), "locked macro is fight-ready")
	combat.instant_playback = false
	await click(combat._enemy_panel.fight_button())
	check(combat._playback_active, "actual Fight click begins playback")
	var during = state.rotation.duplicate()
	var locked_during: bool = state.build_locked
	await click(palette.get_child(0))
	await click(combat._skill_build_panel._lock_button)
	check(state.rotation == during and state.build_locked == locked_during, "playback blocks macro and lock edits")
	await shot("fullscreen_playback_960")
	await click(layer.stats_button)
	await click(layer.inventory_button)
	check(layer.character.is_open and layer.inventory.is_open, "playback retains pointer drawer inspection")
	await shot("fullscreen_playback_drawers_960")
	await click(layer.stats_button)
	await click(layer.inventory_button)
	await click(combat._playback_controls._skip_button)
	# Skip preserves the existing authored defeat pose and outcome reveal beat.
	for frame in 600:
		if not combat._playback_active: break
		await process_frame
	await settle()
	check(not combat._playback_active and combat._victory_overlay.visible, "actual Skip reveals result")
	await shot("fullscreen_result_960")
	await click(combat._view_log_button)
	check(combat._log_overlay.visible, "actual Combat Log click opens log")
	await shot("fullscreen_log_960")
	game.queue_free()
	await process_frame
	print("Phase7 fullscreen combat: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
