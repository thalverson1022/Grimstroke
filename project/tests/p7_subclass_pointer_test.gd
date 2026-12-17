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
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var start := game.find_child("AdventureButton", true, false) as Button
		var resume := game.find_child("ResumeAdventureButton", true, false) as Button
		check(start != null and start.is_visible_in_tree() and not start.disabled and resume != null and resume.is_visible_in_tree(), "main menu renders Adventure and Resume at %sx%s" % [dimensions.x, dimensions.y])
		await shot("main_menu_" + str(dimensions.x))
	if failed:
		quit(1)
		return
	await size_to(Vector2i(1280, 720))
	for index in 4:
		if index == 0:
			await pointer(game.find_child("AdventureButton", true, false))
		else:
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
		if root.get_node("BuildState").selected_trees[0].id == "tree.shadow":
			await enter_noob_inn_as_shadow(game)
		if failed: break
	game.queue_free()
	await process_frame
	print("Subclass pointer: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func enter_noob_inn_as_shadow(game) -> void:
	var town = game._current_screen
	var log_button := game.find_child("CombatLogButton", true, false) as Button
	check(log_button != null and log_button.icon != null, "the toolbar loads the Combat Log icon")
	await pointer(town._introduction._proceed_button)
	await pointer(town.find_child("TavernDestination", true, false))
	check(town._tavern_story.visible, "the Noob Inn opens its exterior story")
	await pointer(town._tavern_story._proceed_button)
	await screen_settled(game)
	var combat = game._current_screen
	check(combat != town and combat.has_signal("combat_log_ready"), "Enter mounts the combat screen")
	if failed: return
	check(combat._tavern_arrival.visible and combat._flee_button.icon != null,
		"the Shadow arrival story and Flee icon load")
	await pointer(combat._tavern_arrival_story._proceed_button)
	check(not combat._tavern_arrival.visible and combat._enemy_panel.fight_button().visible,
		"the first Tavern fight reaches preparation")
	await shot("shadow_noob_inn_preparation")
