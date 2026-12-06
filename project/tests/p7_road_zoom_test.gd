extends "res://tests/p7_m6_t3_ui_test.gd"

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Road prototype")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await prepare_town(game, false, false)
		town._town_lightning.hide()
		var revision: int = state.phase7.revision
		await shot("town_before_%d" % dimensions.x)
		# Use the production navigation callback and inspect a real intermediate frame.
		town.find_child("RoadDestination", true, false).pressed.emit()
		check(town._navigation_busy, "Road starts the animated destination transition")
		await create_timer(0.65).timeout
		await shot("mountain_zoom_mid_%d" % dimensions.x)
		check(town._road_zoom > 0 and town._road_zoom < 1, "camera interpolates rather than snapping to the mountain")
		await settle()
		var road = town.find_child("MountainRoadMap", true, false)
		check(road != null and town.destination == "Road" and not town._content_margin.visible, "town menu gives way to the mountain")
		if road == null: break
		check(town._background.scale == Vector2.ONE * 1.75 and road.node_buttons.size() == 8, "moderate zoom and all eight authored encounters")
		for id: String in road.node_buttons:
			fits(road.node_buttons[id], id + " mountain marker")
			check(not road.node_buttons[id].get_global_rect().intersects(road._details.get_global_rect()), "marker clears encounter details: " + id)
		fits(road._details, "encounter details")
		fits(road.depart_button, "explicit departure action")
		await pointer(road.node_buttons["mysterious_hermit"])
		check(road.selection_label.text == "Mysterious Hermit" and road.detail_label.text.contains("faint light"), "pointer selects cryptic encounter details")
		road.node_buttons["finale"].grab_focus()
		await process_frame
		check(road.selection_label.text == "Ice Queen / White Dragon", "keyboard focus inspects the summit")
		check(state.phase7.revision == revision and state.phase7.mountain.is_empty(), "inspection neither departs nor changes progress")
		await shot("mountain_route_%d" % dimensions.x)
		await key("ui_cancel")
		check(town.destination == "" and town._content_margin.visible and town._background.scale == Vector2.ONE and town._background.position == Vector2.ZERO, "Escape reverses the zoom and restores town")
		check(town.find_child("RoadDestination", true, false).has_focus(), "return restores keyboard focus to Road")
		await shot("town_return_%d" % dimensions.x)
		await pointer(town.find_child("RoadDestination", true, false))
		road = town.find_child("MountainRoadMap", true, false)
		await pointer(road.depart_button)
		await confirmation(town, "MountainDepartureConfirmation", false)
		check(town.destination == "Road" and state.phase7.mountain.is_empty(), "cancel departure keeps the scenic preview")
		await pointer(road.depart_button)
		await confirmation(town, "MountainDepartureConfirmation", true)
		await screen_settled(game)
		check(state.is_mountain_ascent() and game._current_screen._mountain_map.is_visible_in_tree(), "confirmed departure enters the existing authored ascent")
	game.queue_free()
	await process_frame
	print("Road zoom prototype: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
