extends "res://tests/p7_explicit_suspend_test.gd"

func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		await click(town.find_child("BlacksmithDestination", true, false))
		for beat in 3:
			check(state.blacksmith_intro_beat == beat and town._blacksmith_story.visible and not town._main_panel.visible and not town.shared_drawers.inventory.is_open, "dwarf story precedes Forge")
			check(town._blacksmith_story._story_label.text == town.BLACKSMITH_STORIES[beat], "exact dwarf story at Blacksmith")
			await shot("forge_story_%d_%d" % [beat, dimensions.x])
			town._blacksmith_story.proceed_pressed.emit()
			town._blacksmith_story.proceed_pressed.emit()
			check(state.blacksmith_intro_beat == beat + 1, "duplicate Proceed guarded")
			await settle()
			check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and state.blacksmith_intro_beat == beat + 1, "Blacksmith story persists")
			await settle()
		check(not town._blacksmith_story.visible and town.find_child("ForgeInterface", true, false) != null and town.shared_drawers.inventory.is_open, "Forge and Inventory revealed")
		await shot("forge_after_story_%d" % dimensions.x)
		await click(town._back)
		await click(town.find_child("BlacksmithDestination", true, false))
		check(not town._blacksmith_story.visible and state.alchemist_intro_beat == 0, "independent introductions do not replay")
	print("Blacksmith story: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
