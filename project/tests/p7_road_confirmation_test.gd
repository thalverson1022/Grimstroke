extends "res://tests/p7_subclass_pointer_test.gd"


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Adventure profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await size_to(Vector2i(1280, 720))
	await screen_settled(game)
	await pointer(game.find_child("AdventureButton", true, false))
	for i in 2:
		await screen_settled(game)
		var buttons: Array[Node] = game._current_screen.find_children("*", "Button", true, false).filter(func(button): return button.text == "Select")
		await pointer(buttons.front())
	await screen_settled(game)
	var town = game._current_screen
	var state = root.get_node("BuildState")
	check(town._town_thunder.stream != null, "town thunder loads")
	await pointer(town._introduction._proceed_button)
	await screen_settled(game)
	await pointer(town.find_child("RoadDestination", true, false))
	var map = town._road_preview
	await pointer(map.node_buttons["boarceratops"])
	await pointer(map.entry_button)
	var dialog := town.get_node_or_null("MountainDepartureConfirmation") as ConfirmationDialog
	check(dialog != null and dialog.visible, "the departure confirmation opens")
	if failed:
		quit(1)
		return
	var revision: int = state.phase7.revision
	state.run_state_changed.connect(map.select_entry, CONNECT_ONE_SHOT)
	# Send input through the main viewport so Godot routes it into the modal.
	var accept_position := Vector2(dialog.position) + dialog.get_ok_button().get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = accept_position
	motion.global_position = accept_position
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = accept_position
		event.global_position = accept_position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	var timeout := create_timer(8.0)
	while timeout.time_left > 0.0 and (game._current_screen == town or game._transition_input_blocker.visible
		or game._current_screen._road_intro == null or not game._current_screen._road_intro._story.visible
		or game._current_screen._road_intro._story._proceed_button.disabled):
		await process_frame
	var combat = game._current_screen
	check(combat != town and not game._transition_input_blocker.visible, "mouse confirmation hands off the screen and releases input")
	check(state.phase7.revision == revision + 1 and state.phase7.mountain.active_encounter == "boarceratops",
		"selection refresh during the commit still enters Mountain Road exactly once")
	if not failed:
		var intro = combat._road_intro
		check(intro != null and intro._story.visible and not intro._story._proceed_button.disabled, "the Boarceratops story appears")
		if not failed:
			await shot("mountain_road_after_confirmation")
			await pointer(intro._story._proceed_button)
			check(intro._beat == 1, "the Proceed button advances the encounter story")
		for path: String in [combat.HERMIT_STUDY_ICON_PATH, combat.HERMIT_ADAPTATION_ICON_PATH]:
			var icon: Texture2D = combat._cached_scenic_texture(path)
			check(icon != null and icon.get_size() == Vector2(Image.load_from_file(path).get_size())
				and combat._cached_scenic_texture(path) == icon, "%s loads and caches at its authored size" % path.get_file())
	print("Road pointer confirmation: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
