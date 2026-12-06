extends "res://tests/p7_m6_t3_ui_test.gd"

const BACKGROUNDS := {"boarceratops": "mountain_road.jpg", "gormac": "Bridge.jpg", "ezmerelda": "magic_forest.jpg",
	"yeti_chieftain": "mountain_pass.jpg", "mysterious_hermit": "shack.jpg", "pumacorn": "tundra.jpg",
	"banshee_harpee": "cliffs.jpg", "finale": "ice_cave.jpg"}

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated background profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		for long_route in [false, true]:
			var town = await prepare_town(game, false, false)
			await pointer(town.find_child("RoadDestination", true, false))
			await pointer(town._road_preview.node_buttons["boarceratops"])
			await pointer(town._road_preview.entry_button)
			await confirmation(town, "MountainDepartureConfirmation", true)
			await screen_settled(game)
			var combat = game._current_screen
			var route := ["boarceratops", "ezmerelda" if long_route else "gormac", "yeti_chieftain"]
			route.append_array(["pumacorn", "banshee_harpee"] if long_route else ["mysterious_hermit"])
			route.append("finale")
			for id: String in route:
				if id != "boarceratops":
					combat.instant_playback = false
					await pointer(combat._mountain_map.node_buttons[id])
					combat._mountain_map.entry_button.pressed.emit()
					check(combat._mountain_entry_transitioning or DisplayServer.get_name() == "headless", "selected-dot handoff starts for " + id)
					await screen_settled(game)
				for index in state.MOUNTAIN.ROUNDS[id]:
					if id == "finale":
						var entry: Dictionary = state.phase7.mountain.checkpoints.finale
						var choice: String = entry.locked_offers[0]
						if choice == "frosted_mirror": choice = entry.locked_offers[1]
						check(state.choose_mountain_offering(choice), "choose finale fixture offering")
						await pointer(combat._finale_panel.close_button)
					await settle()
					check_background(combat, id)
					if not long_route or id in ["ezmerelda", "pumacorn", "banshee_harpee"]:
						await shot("background_%s_r%d_%d" % [id, index + 1, dimensions.x])
					if id == "finale" and index == 1:
						check(SaveSystem.suspend_run(state), "suspend Dragon preparation")
						game._on_continue_pressed()
						await screen_settled(game)
						combat = game._current_screen
						check_background(combat, id)
					await fight(combat, state, true)
					check_background(combat, id)
					await pointer(combat._continue_button)
					await settle()
			await screen_settled(game)
	game.queue_free()
	await process_frame
	print("Road backgrounds: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

func check_background(combat, id: String) -> void:
	check(combat._tavern_background.flip_h == (id == "mysterious_hermit"), "only the Hermit background is mirrored")
	var texture: Texture2D = combat._tavern_background.texture
	var path: String = "res://assets/backgrounds/road/" + BACKGROUNDS[id]
	check(texture != null and combat._tavern_background.is_visible_in_tree(), id + " background is visible")
	if texture == null: return
	check(texture.resource_path == path or (texture is ImageTexture and texture.get_image().get_data() == Image.load_from_file(path).get_data()), id + " uses the supplied background")
	check(not combat._tavern_fireplace_overlay.visible and not combat._contract_moon_bat_overlay.visible, "unrelated background effects stay hidden")
