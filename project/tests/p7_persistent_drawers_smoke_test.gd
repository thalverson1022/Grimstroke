extends "res://tests/p7_m2_t3b_ui_test.gd"

func wait_ui(game) -> void:
	for i in 240:
		var active := false
		if game._transition_input_blocker != null and game._transition_input_blocker.visible: active = true
		var screen = game._current_screen
		if screen.has_method("navigate_destination") and screen._navigation_busy: active = true
		for control in root.find_children("*", "Control", true, false):
			if UI_MOTION.active(control): active = true
		for drawer in [game._drawer_layer.character, game._drawer_layer.inventory]:
			if drawer._tween != null and drawer._tween.is_running(): active = true
		if not active:
			await process_frame
			return
		await process_frame
	check(false, "bounded UI transition settled")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "smoke isolated")
	check(SaveSystem.delete_save(), "smoke fresh profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await wait_ui(game)
	check(game._drawer_layer.stats_button.disabled and game._drawer_layer.inventory_button.disabled, "title has inactive persistent arrows")
	var state = root.get_node("BuildState")
	game._on_new_game_pressed(445566)
	await wait_ui(game)
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await wait_ui(game)
	var layer = game._drawer_layer
	var town = game._current_screen
	check(town._gear_panel == layer.gear_panel, "town uses root gear")
	layer.toggle_inventory()
	layer.toggle_character()
	await wait_ui(game)
	await shot("shared_town")
	town.navigate_destination("Tavern")
	await wait_ui(game)
	town._on_tavern_enter()
	await wait_ui(game)
	var combat = game._current_screen
	check(combat._gear_panel == layer.gear_panel and combat._equipment_drawer == layer.inventory and layer.inventory.is_open and layer.character.is_open, "same open drawers survive Tavern entry")
	check(combat.find_child("DrawerToggles", true, false) == null, "combat has no text drawer toggles")
	await shot("shared_tavern_room")
	combat._on_tavern_arrival_proceed()
	await create_timer(UI_MOTION.CONTENT + 0.05).timeout
	await wait_ui(game)
	await shot("shared_preparation")
	combat.activate_navigation("talents", game._settings_menu_layer._navigation_buttons["talents"])
	await wait_ui(game)
	await shot("shared_talents")
	check(layer.inventory.is_visible_in_tree() and layer.character.is_visible_in_tree(), "drawers stay above full Talents")
	combat._talent_overlay.close_overlay()
	await wait_ui(game)
	combat._on_monster_manual_pressed()
	await wait_ui(game)
	await shot("shared_manual")
	check(layer.inventory.is_visible_in_tree(), "drawers stay above manual")
	game.queue_free()
	await process_frame
	print("Phase7 persistent drawers smoke: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
