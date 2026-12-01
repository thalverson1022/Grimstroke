extends SceneTree
var failed := false
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print("CHECK ", checks, ": ", label)
	if not ok:
		failed = true
		push_error("FAILED: " + label)
func key(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
	await process_frame
func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(SaveSystem.save_path.get_base_dir().path_join(name + ".png")) == OK, "saved " + name)
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated UI paths")
	if failed:
		quit(1)
		return
	check(SaveSystem.delete_save(), "fresh isolated UI profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await create_timer(0.3).timeout
	var town = game._current_screen
	check(town.get_script().resource_path == "res://scenes/town/town_screen.gd" and state.can_visit_town(), "subclass confirmation reaches saved town")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.shop_offers.size() == 6, "fresh town and initial stock survive reload")
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	check(town.find_children("*Destination", "Button", true, false).size() == 7, "all seven town destinations visible")
	var first := town.find_child("TavernDestination", true, false) as Button
	check(first != null and root.gui_get_focus_owner() == first, "town starts with keyboard focus")
	await shot("town_1280")
	await key("ui_accept")
	check(town.destination == "Tavern", "keyboard accepts focused town destination")
	await key("ui_cancel")
	check(town.destination == "", "Escape returns from Tavern")

	await key("ui_focus_next")
	check(root.gui_get_focus_owner() != first and root.gui_get_focus_owner() is Button, "Tab traverses town destination focus")
	for destination in ["Shop", "Blacksmith", "Alchemist", "Cathedral", "Weapon Master", "Road"]:
		var destination_button := town.find_child(destination.replace(" ", "") + "Destination", true, false) as Button
		check(destination_button != null, destination + " destination button exists")
		if destination_button != null:
			destination_button.grab_focus()
			await key("ui_accept")
		await process_frame
		await process_frame
		check(town.destination == destination and is_instance_valid(root.gui_get_focus_owner()), destination + " opens with focus")
		if destination in ["Shop", "Blacksmith", "Road"]: await shot("town_" + destination.to_lower().replace(" ", "_") + "_1280")
		await key("ui_cancel")
		check(town.destination == "", destination + " has keyboard back path")
	DisplayServer.window_set_size(Vector2i(960, 540))
	root.size = Vector2i(960, 540)
	await process_frame
	await process_frame
	await shot("town_960")
	check(town._back.get_global_rect().end.y <= root.get_visible_rect().size.y + 1, "small town back fits viewport")
	town.show_destination("Shop")
	await process_frame
	await shot("town_shop_960")
	check(town._back.get_global_rect().end.y <= root.get_visible_rect().size.y + 1, "small Shop back fits viewport")
	town.show_destination("Road")
	await process_frame
	await shot("town_road_960")
	town.show_destination("Cathedral")
	await process_frame
	await shot("town_service_960")
	check(root.gui_get_focus_owner() == town._back, "unavailable service focuses back")
	await key("ui_cancel")
	state.gold = 10000
	check(SaveSystem.save_run(state), "fund synthetic Shop fixture")
	town.show_destination("Shop")
	await process_frame
	var old_reroll: Button
	for button in town._body.find_children("*", "Button", true, false):
		if button.text.begins_with("Reroll gear"): old_reroll = button
	check(old_reroll != null, "reroll button available")
	if old_reroll != null:
		old_reroll.pressed.emit()
		var gold: int = state.gold
		old_reroll.pressed.emit()
		check(state.gold == gold, "duplicate old reroll callback cannot charge twice")
	# Resume town uses the same saved destination, while an active expedition is guarded.
	game._on_continue_pressed()
	await create_timer(0.3).timeout
	check(game._current_screen.get_script().resource_path == "res://scenes/town/town_screen.gd", "Resume routes to town")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "UI tutorial departure fixture")
	game._show_town()
	await create_timer(0.3).timeout
	check(game._current_screen.get_script().resource_path == "res://scenes/combat/combat_screen.gd", "active tutorial refuses direct town entry")


	# Duplicate Continue while reward visuals are pending cannot advance past deposits.
	var first_combat = game._current_screen
	state.run_phase = state.RunPhase.RESULT
	state.run_outcome = state.RunOutcome.FIGHT_WIN
	state.last_fight_won = true
	var before_gold: int = state.gold
	var expected_gold: int = state.current_modified_reward_gold()
	first_combat._on_continue_pressed()
	first_combat._on_continue_pressed()
	check(state.current_encounter_index == 0 and first_combat._reward_continue_busy, "duplicate Continue cannot bypass pending deposits")
	await create_timer(2.0).timeout
	check(state.current_encounter_index == 1 and state.gold == before_gold + expected_gold, "reward deposits and progression occur once")
	# Saved result reconstruction must retain pending gear, then offer Continue.
	state.run_phase = state.RunPhase.RESULT
	state.run_outcome = state.RunOutcome.FIGHT_WIN
	state.last_fight_won = true
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	state.pending_reward_choices.append(load("res://data/gear/bandit_blade.tres").duplicate(true))
	check(SaveSystem.save_run(state), "pending result fixture saved")
	game._on_continue_pressed()
	await create_timer(0.3).timeout
	var combat = game._current_screen
	check(combat._reward_choice_overlay.visible and not state.can_visit_town(), "Resume preserves pending gear result")
	state.pending_reward_choices.clear()
	check(SaveSystem.save_run(state), "claimed result fixture saved")
	game._on_continue_pressed()
	await create_timer(0.3).timeout
	combat = game._current_screen
	check(combat._victory_overlay.visible and combat._continue_button.visible and not combat._continue_button.disabled, "Resume claimed result exposes Continue")
	check(not combat._restart_adventure_button.visible and not combat._outcome_title_label.visible, "resumed victory hides contradictory ending chrome")
	check(combat._continue_button.text == "Return to town" and combat._next_action_text() == "Return to town." and combat._run_phase_text() == "Victory - Rewards settled", "claimed terminal result has accurate continuation labels")
	await shot("town_resumed_result_960")
	SaveSystem.write_fault = func(stage): return stage == "write"
	combat._continue_button.pressed.emit()
	await process_frame
	check(combat._victory_overlay.visible and not combat._continue_button.disabled and not state.phase7.expedition.is_empty(), "failed town completion remains retryable")
	check(combat._victory_recap_label.text.begins_with("Could not save your return to town"), "completion failure reason is visible in recap")
	await shot("town_completion_save_failure_960")
	check(not combat._status_label.visible and combat._victory_recap_label.get_global_rect().end.x <= root.get_visible_rect().size.x + 1 and combat._gear_panel.get_global_rect().end.x <= root.get_visible_rect().size.x + 1, "failed completion recap and gear fit small viewport")
	SaveSystem.write_fault = Callable()
	if FileAccess.file_exists(SaveSystem.save_path + ".tmp"): DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
	combat._continue_button.pressed.emit()
	await create_timer(0.3).timeout
	check(game._current_screen.get_script().resource_path == "res://scenes/town/town_screen.gd" and state.can_visit_town(), "retrying claimed result reaches town")

	var offer_id: String = state.contract_offer_key(state.pending_contract_offers[0])
	check(state.reserve_adventure_offer(offer_id, state.phase7.revision, state.next_adventure_action_id()), "UI reserved contract fixture")
	town = game._current_screen
	town.show_destination("Road")
	await process_frame
	var depart: Button
	for button in town._body.find_children("*", "Button", true, false):
		if button.text == "Depart on reserved contract": depart = button
	check(depart != null, "Road exposes saved reserved contract departure")
	if depart != null:
		depart.grab_focus()
		await key("ui_accept")
		await create_timer(0.3).timeout
		combat = game._current_screen
		check(combat.get_script().resource_path == "res://scenes/combat/combat_screen.gd" and combat._map_overlay.visible, "Road keyboard departure opens committed route map")
		await shot("town_contract_departure_960")
		check(not state.can_return_to_contract_offer(), "Road departure cannot return to offer switching")
	game.queue_free()
	await process_frame
	print("Phase7 M2 T3 UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
