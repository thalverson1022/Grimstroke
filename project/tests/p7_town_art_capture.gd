extends "res://tests/p7_town_abandon_test.gd"
## Disposable visual inspection fixture for town artwork and longer labels.
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "art inspection uses isolated profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town = await prepare_town(game, false, false)
	for viewport_size in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(viewport_size)
		for place in ["", "Shop", "Blacksmith", "Alchemist", "Cathedral", "Weapon Master"]:
			town.navigate_destination(place)
			await settle()
			await shot("town_art_%s_%d" % [place.replace(" ", "_") if place != "" else "menu", viewport_size.x])
	game.queue_free()
	await process_frame
	print("Town artwork capture: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
