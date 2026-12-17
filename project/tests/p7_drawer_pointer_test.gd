extends "res://tests/p7_persistent_drawers_test.gd"

func exercise_arrows(layer, label: String) -> void:
	for pair in [[layer.stats_button, layer.character], [layer.inventory_button, layer.inventory]]:
		var button: Button = pair[0]
		var drawer = pair[1]
		check(not button.disabled, label + " arrow enabled")
		var before: bool = drawer.is_open
		await click(button)
		check(drawer.is_open != before, label + " mouse click toggles drawer")
		await click(button)
		check(drawer.is_open == before, label + " second mouse click restores drawer")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "pointer test isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	game._on_new_game_pressed(445566)
	await settle()
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	var layer = game._drawer_layer
	var town = game._current_screen
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		await exercise_arrows(layer, "Town " + str(dimensions.x))
		if failed:
			quit(1)
			return
	town.navigate_destination("Shop")
	await settle()
	check(layer.inventory.is_open and layer.inventory_button.disabled, "Shop inventory remains fixed open")
	await click(layer.stats_button)
	check(layer.character.is_open, "Shop character opens by mouse")
	await click(layer.stats_button)
	check(not layer.character.is_open, "Shop character closes by mouse")
	town.navigate_destination("")
	await settle()
	town.navigate_destination("Tavern")
	await settle()
	await exercise_arrows(layer, "Tavern exterior")
	town._on_tavern_enter()
	await settle()
	var combat = game._current_screen
	await exercise_arrows(layer, "Tavern story")
	combat._on_tavern_arrival_proceed()
	await settle()
	await exercise_arrows(layer, "Combat preparation")
	combat.activate_navigation("talents", game._settings_menu_layer._navigation_buttons["talents"])
	await settle()
	await exercise_arrows(layer, "Talents")
	game._settings_menu_layer._show_overlay()
	await settle()
	var was_open: bool = layer.character.is_open
	await click(layer.stats_button)
	check(layer.character.is_open == was_open and layer.stats_button.disabled, "Settings still blocks drawer mouse input")
	game._settings_menu_layer._hide_overlay()
	await settle()
	combat._talent_overlay.close_overlay()
	await settle()
	game._settings_menu_layer.toggle_manual()
	await settle()
	await exercise_arrows(layer, "Monster Manual")
	await click(layer.stats_button)
	if not layer.inventory.is_open: await click(layer.inventory_button)
	await shot("pointer_open_drawers_960")
	game.queue_free()
	await process_frame
	print("Phase7 drawer pointer: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
