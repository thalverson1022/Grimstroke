extends "res://tests/p7_subclass_pointer_test.gd"
## Exercise the Road and normal combat controls in an isolated profile.

var auto_finish_road_intro := true

func screen_settled(game) -> void:
	await super.screen_settled(game)
	if not auto_finish_road_intro: return
	var screen = game._current_screen
	if screen == null or not screen.has_signal("encounter_interface_revealed") or screen._road_intro == null: return
	var deadline := create_timer(15.0)
	while screen._road_intro != null and deadline.time_left > 0.0:
		var story: Control = screen._road_intro._story
		if story.visible and not story._proceed_button.disabled:
			story._proceed_button.pressed.emit()
		await process_frame
	check(screen._road_intro == null, "finish the two Boarceratops story beats before inspecting preparation")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Mountain Road profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await check_journey(game, state, dimensions.x, "gormac" if dimensions.x == 1280 else "ezmerelda")
		if failed: break
	game.queue_free()
	await process_frame
	print("M6 T3 UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_journey(game, state, width: int, branch: String) -> void:
	var town = await prepare_town(game, false, false)
	if width == 960:
		state.ranked_build = null
		var registry := BuildContentRegistry.adventure()
		state.add_talent_points(1)
		var unlocked: bool = state.configure_ranked_build(registry.trees["tree.thief"]) and state.select_talent(registry.talents["talent.keen_eye"])
		check(unlocked and state.unlocked_skills().any(func(skill: Skill) -> bool: return skill.id == "skill.steal"), "small-window playback fixture uses unlocked Steal")
		await settle()
	var stock := JSON.stringify(state.town_shop_slots, "", true, true)
	var revision: int = state.phase7.revision
	await pointer(town.find_child("RoadDestination", true, false))
	var preview = town.find_child("MountainRoadMap", true, false)
	check(preview != null and town.destination == "Road", "Road opens the authored route before tutorial")
	if preview == null: return
	check(preview.node_buttons.size() == 8 and not preview.entry_button.visible, "all eight map nodes can be inspected before departure")
	for button in preview.node_buttons.values():
		fits(button, "Road node %s at %d" % [button.name, width])
	fits(preview.depart_button, "departure action at %d" % width)
	await pointer(preview.node_buttons["finale"])
	check(preview.selection_label.text == "Ice Queen / White Dragon", "pointer inspects the summit")
	preview.node_buttons["banshee_harpee"].grab_focus()
	await process_frame
	check(preview.selection_label.text == "Banshee Harpee" and preview.detail_label.text.contains("verses"), "keyboard focus shows cryptic flavor")
	check(state.phase7.revision == revision and state.phase7.mountain.is_empty(), "preview makes no expedition change")
	await shot("mountain_road_%d" % width)
	await pointer(preview.depart_button)
	await confirmation(town, "MountainDepartureConfirmation", false)
	check(game._current_screen == town and state.phase7.revision == revision and state.can_visit_town(), "cancel departure leaves the exact town state")
	await pointer(preview.depart_button)
	await confirmation(town, "MountainDepartureConfirmation", true)
	await screen_settled(game)
	var combat = game._current_screen
	check(state.is_mountain_ascent() and not state.can_visit_town(), "confirm enters the mountain expedition")
	if not state.is_mountain_ascent(): return
	combat.instant_playback = true
	var map = combat._mountain_map
	check(map.is_visible_in_tree() and map.selected_id == "boarceratops" and not map.entry_button.disabled, "first map opens at the only available encounter")
	if width == 1280:
		SaveSystem.write_fault = func(stage): return stage == "write"
		game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
		await settle()
		SaveSystem.write_fault = Callable()
		check(map.feedback_label.is_visible_in_tree() and map.feedback_label.text.contains("Could not save") and not SaveSystem.has_save(), "failed suspension shows visible map feedback and keeps the ascent")
	await pointer(map.node_buttons["yeti_chieftain"])
	check(map.entry_button.disabled and state.phase7.mountain.checkpoints.is_empty(), "inspect a future boss without skipping the road")
	await enter_boss(combat, "boarceratops", "Boarceratops", width)

	revision = state.phase7.revision
	game.activate_navigation("map", game._settings_menu_layer._navigation_buttons["map"])
	await settle()
	await pointer(map.node_buttons["ezmerelda"])
	check(not map.entry_button.visible and not map.town_button.visible and state.phase7.mountain.active_encounter == "boarceratops", "preparation map is inspection only")
	await key("ui_cancel")
	check(not map.is_visible_in_tree() and state.phase7.revision == revision, "Escape closes inspection without affecting the active round")

	if width == 1280:
		await fight(combat, state, false)
		check(state.phase7.lives == 2 and combat._outcome_retry_button.is_visible_in_tree(), "real attempt shows defeat and costs one life")
		await shot("mountain_defeat_%d" % width)
		combat = await suspend_and_resume(game, combat)
		map = combat._mountain_map
		check(combat._victory_title_label.text == "DEFEATED" and combat._outcome_retry_button.is_visible_in_tree(), "Resume exposes retry for a failed mountain result")
		await pointer(combat._outcome_retry_button)
		check(state.phase7.lives == 2 and state.run_phase == state.RunPhase.PLANNING, "Retry returns to preparation at no cost")

	await fight(combat, state, true, width == 960)
	check(not combat._victory_reward_row.visible and combat._continue_button.text == "Continue", "mountain victory exposes route continuation without rewards")
	await shot("mountain_victory_%d" % width)
	if width == 1280:
		combat = await suspend_and_resume(game, combat)
		map = combat._mountain_map
		check(combat._victory_title_label.text == "VICTORY!" and combat._continue_button.is_visible_in_tree(), "Resume exposes map continuation for a cleared encounter")
	await pointer(combat._continue_button)
	check(map.is_visible_in_tree() and map.node_buttons["boarceratops"].text.contains("Cleared"), "victory returns to map and marks Boarceratops cleared")
	await shot("mountain_fork_%d" % width)
	var other := "ezmerelda" if branch == "gormac" else "gormac"
	if width == 960:
		await enter_boss(combat, other, "Gormac", width)
		await pointer(combat._flee_button)
		await confirmation(combat, "FleeConfirmation", true)
		check(state.phase7.lives == 2 and state.phase7.expedition.withdrawal_covered and map.node_buttons[other].text.contains("Re-enter"), "flee returns to both legal branches and keeps the paid checkpoint")
		await shot("mountain_withdrawal_%d" % width)
	await enter_boss(combat, branch, "Gormac" if branch == "gormac" else "Ezmerelda", width)
	await fight(combat, state, true)
	await pointer(combat._continue_button)
	check(map.node_buttons[other].text.contains("Closed") and not state.phase7.expedition.withdrawal_covered, "branch victory closes its sibling and clears paid exit coverage")
	await enter_boss(combat, "yeti_chieftain", "Yeti Chieftain", width)
	await fight(combat, state, true)
	await pointer(combat._continue_button)
	await pointer(map.node_buttons["finale"])
	check(map.entry_button.disabled and map.status_label.text == "Ahead", "the summit remains inspectable before the upper branch clears")
	await shot("mountain_upper_fork_%d" % width)
	await pointer(map.town_button)
	await confirmation(combat, "AbandonMountainConfirmation", false)
	check(state.is_mountain_ascent() and state.phase7.lives == 2, "cancel return keeps the ascent and lives")
	await pointer(map.town_button)
	await confirmation(combat, "AbandonMountainConfirmation", true)
	await screen_settled(game)
	check(not state.is_mountain_ascent() and state.can_visit_town(), "return resets the ascent and reopens town")
	check(state.phase7.lives == 1, "return after a victory spends exactly one life")
	check(stock == JSON.stringify(state.town_shop_slots, "", true, true), "return preserves the exact town stock")
	if width == 960:
		await check_final_life(game, state, width)


func suspend_and_resume(game, combat):
	var health_text: String = combat._hud_hp_text_label.text
	game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	await pointer(game._current_screen.find_child("ResumeAdventureButton", true, false))
	await screen_settled(game)
	var restored = game._current_screen
	restored.instant_playback = true
	check(not SaveSystem.has_save() and restored._hud_hp_text_label.text == health_text, "Resume consumes suspension and restores the exact remaining HP")
	check(restored._victory_recap_label.text.contains("DPS") and not restored._view_log_button.visible, "restored result shows committed metrics only")
	return restored


func check_final_life(game, state, width: int) -> void:
	var town = game._current_screen
	await pointer(town.find_child("RoadDestination", true, false))
	await pointer(town.find_child("DepartForMountain", true, false))
	await confirmation(town, "MountainDepartureConfirmation", true)
	await screen_settled(game)
	var combat = game._current_screen
	await enter_boss(combat, "boarceratops", "Boarceratops", width)
	await pointer(combat._flee_button)
	var dialog := combat.get_node_or_null("FleeConfirmation") as ConfirmationDialog
	check(dialog != null and dialog.dialog_text.contains("Your Adventure will end"), "flee confirmation warns when spending the final life")
	await shot("mountain_final_life_confirmation_%d" % width)
	await confirmation(combat, "FleeConfirmation", true)
	check(state.phase7.lives == 0 and state.phase7.status == "failed" and not state.can_visit_town(), "last-life flee ends Adventure without returning to town")
	check(combat._victory_title_label.text == "ADVENTURE ENDED" and combat._outcome_restart_button.is_visible_in_tree() and not combat.navigation_capabilities().save, "zero lives presents shared ended summary and sole action")
	await shot("mountain_ended_%d" % width)


func enter_boss(combat, id: String, display_name: String, width: int) -> void:
	var map = combat._mountain_map
	await pointer(map.node_buttons[id])
	check(not map.entry_button.disabled, display_name + " is enterable")
	await pointer(map.entry_button)
	check(not map.is_visible_in_tree() and combat._hud_name_label.text == display_name, display_name + " prepares the correct target")
	await shot("mountain_%s_%d" % [id, width])


func fight(combat, state, win: bool, use_playback: bool = false) -> void:
	# Controlled player damage uses the authored encounter and production Fight
	# button, resolver, and result commit. Restore the shared class resource.
	var stats: PlayerStats = state.selected_class.base_stats
	var old_multiplier := stats.physical_damage_multiplier
	var old_crit := stats.crit_chance
	var gold_before: int = state.gold
	stats.physical_damage_multiplier = 50000.0 if win else 1.0
	stats.crit_chance = 1.0
	var skill_path := "res://data/skills/steal.tres" if state.selected_trees[0].id == "tree.thief" else "res://data/skills/stab.tres"
	var skills: Array[Skill] = [load(skill_path) as Skill]
	state.set_rotation(skills)
	state.set_locked(true)
	combat.instant_playback = not use_playback
	await pointer(combat._enemy_panel.fight_button())
	stats.physical_damage_multiplier = old_multiplier
	stats.crit_chance = old_crit
	check(state.run_phase == state.RunPhase.RESULT and state.last_fight_won == win, "Fight resolves actual mountain %s" % ("victory" if win else "defeat"))
	if not use_playback: return
	var receipt_count: int = state.phase7.mountain.receipts.size()
	var committed_gold: int = state.gold
	check(combat._playback_active and combat._flee_button.disabled and not combat._continue_button.is_visible_in_tree(), "playback keeps withdrawal and result navigation locked")
	check(committed_gold > gold_before and committed_gold - gold_before == state.phase7.result.stolen_gold, "real fight commits theft before playback")
	await pointer(combat._flee_button)
	check(combat.get_node_or_null("FleeConfirmation") == null, "playback rejects pointer flee")
	await shot("mountain_playback_960")
	await pointer(combat.find_child("SkipButton", true, false))
	for frame in 360:
		if not combat._playback_active: break
		await process_frame
	await settle()
	check(not combat._playback_active and combat._continue_button.is_visible_in_tree(), "Skip reaches the committed mountain result")
	check(state.gold == committed_gold and state.phase7.mountain.receipts.size() == receipt_count, "Skip does not duplicate theft or attempt receipt")


func confirmation(screen: Control, dialog_name: String, accept: bool) -> void:
	var dialog := screen.get_node_or_null(dialog_name) as ConfirmationDialog
	check(dialog != null and dialog.visible, dialog_name + " opens")
	if dialog == null: return
	var button: Button = dialog.get_ok_button() if accept else dialog.get_cancel_button()
	button.pressed.emit()
	await settle()


func drag_offering_gear(source: Control, target: Control) -> void:
	var start := source.get_global_rect().get_center()
	var finish := target.get_global_rect().get_center()
	var mouse := InputEventMouseMotion.new()
	mouse.position = start
	mouse.global_position = start
	root.push_input(mouse, true)
	var down := InputEventMouseButton.new()
	down.position = start
	down.global_position = start
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down, true)
	await process_frame
	var previous := start
	for position: Vector2 in [start.lerp(finish, 0.5), finish]:
		var move := InputEventMouseMotion.new()
		move.position = position
		move.global_position = position
		move.relative = position - previous
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(move, true)
		previous = position
		await process_frame
	check(root.gui_is_dragging(), "the gear starts a native drag")
	var up := InputEventMouseButton.new()
	up.position = finish
	up.global_position = finish
	up.button_index = MOUSE_BUTTON_LEFT
	root.push_input(up, true)
	await settle()
