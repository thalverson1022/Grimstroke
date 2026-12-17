extends "res://tests/p7_tavern_story_test.gd"
## Shared focus must leave the hovered button fill visible.

func hover_focused(button: Button, label: String) -> void:
	button.grab_focus()
	var motion := InputEventMouseMotion.new()
	motion.position = button.get_global_rect().get_center()
	motion.global_position = motion.position
	root.push_input(motion, true)
	await settle()
	check(button.has_focus() and button.get_draw_mode() == BaseButton.DRAW_HOVER, label + " retains focus while hovered")
	var focus := button.get_theme_stylebox("focus")
	check(focus is StyleBoxEmpty or (focus is StyleBoxFlat and not focus.draw_center and focus.border_width_left > 0), label + " focus leaves the hover treatment visible")
	check(button.focus_mode == Control.FOCUS_ALL, label + " remains keyboard accessible")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated hover fixture")
	check(SaveSystem.delete_save(), "fresh isolated profile")
	var generated := CardStyle.make_action_button_stylebox(UIColors.BUTTON_FILL, UIColors.PANEL_BORDER, "focus")
	check(not generated.draw_center, "generated focus style also leaves state fill visible")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		var inn := town.find_child("TavernDestination", true, false) as Button
		await hover_focused(inn, "Noob Inn")
		await shot("focused_inn_hover_" + str(dimensions.x))
		await key("ui_focus_next")
		check(root.gui_get_focus_owner() != inn, "Tab still moves focus")
		await key("ui_focus_prev")
		check(root.gui_get_focus_owner() == inn, "Shift Tab returns focus")
		await hover_focused(town.find_child("ShopDestination", true, false), "Shop")
		inn.grab_focus()
		await key("ui_accept")
		check(town.destination == "Tavern", "keyboard Enter opens Inn")
		await hover_focused(town._tavern_story._proceed_button, "Tavern Enter")
		await shot("focused_enter_hover_" + str(dimensions.x))
		await hover_focused(town._back, "Leave")
		await click(town._tavern_story._proceed_button)
		await screen_settled(game)
		var combat = game._current_screen
		await hover_focused(combat._tavern_arrival_story._proceed_button, "Opponent Proceed")
		await shot("focused_proceed_hover_" + str(dimensions.x))
	game.queue_free()
	await process_frame
	print("Phase7 button hover: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

