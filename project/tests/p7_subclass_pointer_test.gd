extends "res://tests/p7_town_abandon_test.gd"

func pointer(control: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = control.get_global_rect().get_center()
	motion.global_position = motion.position
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = motion.position
		event.global_position = motion.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await settle()

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated subclass profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for index in 4:
		game._on_new_game_pressed(45678 + index)
		await screen_settled(game)
		var buttons = game._current_screen.find_children("*", "Button", true, false).filter(func(button): return button.text == "Select")
		check(not buttons.is_empty(), "class select button exists")
		await pointer(buttons[0])
		await screen_settled(game)
		check(game._current_screen.get_script().resource_path.ends_with("subclass_select.gd"), "class pointer opens subclasses")
		buttons = game._current_screen.find_children("*", "Button", true, false).filter(func(button): return button.text == "Select")
		check(buttons.size() == 4, "four subclass buttons exist")
		await shot("subclass_before_" + str(index))
		await pointer(buttons[index])
		await screen_settled(game)
		print("SUBCLASS_RESULT ", index, " screen=", game._current_screen.get_script().resource_path, " save_error=", SaveSystem.last_error)
		check(game._current_screen.get_script().resource_path.ends_with("town_screen.gd"), "subclass pointer reaches town introduction " + str(index))
		await shot("subclass_after_" + str(index))
		if failed: break
	game.queue_free()
	await process_frame
	print("Subclass pointer: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
