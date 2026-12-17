extends "res://tests/p7_tavern_story_test.gd"


func press_pointer(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated town profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		game._on_new_game_pressed(778899)
		await screen_settled(game)
		var state = root.get_node("BuildState")
		var registry := BuildContentRegistry.adventure()
		state.set_class(registry.classes["class.rogue"])
		state.select_tree(registry.trees["tree.bladedancer"])
		game._on_subclass_select_advanced()
		await screen_settled(game)
		var town = game._current_screen
		var map = town._town_map
		check(town._introduction.visible and not map.visible, "arrival story hides the destination markers")
		var closeup := check_sign_closeup(town)
		fits(town._introduction._proceed_button, "opening story Proceed")
		await shot("town_sign_intro_%d" % dimensions.x)
		await press_pointer(town._introduction._proceed_button)
		var reveal: Tween = town._introduction_tween
		if reveal == null:
			check(false, "Proceed starts the introduction reveal")
			break
		reveal.pause()
		reveal.custom_step(0.12)
		check(town._introduction.visible and town._introduction.modulate.a < 1.0
			and town._background.scale.x == closeup and not map.visible, "story fades over the sign before the camera moves")
		reveal.custom_step(0.65)
		check(not town._introduction.visible and not map.visible
			and town._background.scale.x > 1.0 and town._background.scale.x < closeup,
			"camera pulls back before the destination signs appear")
		await shot("town_intro_pullback_%d" % dimensions.x)
		reveal.custom_step(0.5)
		check(town._background.scale == Vector2.ONE and town._background.position == Vector2.ZERO
			and map.visible and map.modulate.a > 0.0 and map.modulate.a < 1.0
			and map.process_mode == Node.PROCESS_MODE_DISABLED, "the full town frame reveals its populated signs")
		reveal.play()
		await settle()
		check(map.visible and not town._main_panel.visible and map._buttons.size() == 7
			and map.process_mode == Node.PROCESS_MODE_INHERIT, "town opens on seven interactive destination signs")
		var sign_bounds: Array[Rect2] = []
		var icons: Array[Texture2D] = []
		for place: String in town.DESTINATIONS:
			var button: Button = map._buttons[place]
			check(button.accessibility_name == button.text and button.focus_mode == Control.FOCUS_ALL,
				"visible sign is keyboard-accessible: " + place)
			var bounds := button.get_rect()
			var tip: Vector2 = map.sign_pointer_position(place)
			check(absf(bounds.get_center().x - tip.x) <= 1.0
				and absf(bounds.end.y + map.POINTER_HEIGHT - tip.y) <= 1.0,
				"sign points down to its landmark: " + place)
			check(tip.y < map.marker_position(place).y or place == "Road", "town sign sits above the travel target: " + place)
			check(sign_bounds.all(func(other): return not other.intersects(bounds)), "sign has its own click target: " + place)
			check(button.icon != null and not icons.has(button.icon), "sign has a destination icon: " + place)
			sign_bounds.append(bounds)
			icons.append(button.icon)
			fits(button, "destination sign " + place)
		var peak: Button = map._buttons["Road"]
		check(peak.size.y > map._buttons["Shop"].size.y, "Ascend the Peak uses the larger sign")
		map.refresh(true)
		check(peak.disabled and not peak.tooltip_text.is_empty(), "conquered Peak disables its sign")
		map.refresh(false)
		check(not peak.disabled and peak.tooltip_text.is_empty(), "available Peak can be selected")
		var inn: Button = map._buttons["Tavern"]
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(30, 60)
		root.push_input(motion, true)
		await settle()
		check(inn.has_focus() and not inn.is_hovered() and inn.has_theme_stylebox_override("focus"),
			"the focused sign has a keyboard outline without mouse hover")
		await shot("town_map_%d" % dimensions.x)
		motion.position = inn.get_global_rect().get_center()
		root.push_input(motion, true)
		await settle()
		check(inn.get_draw_mode() == BaseButton.DRAW_HOVER and not map._buttons["Shop"].is_hovered(),
			"only the pointed sign enters the hover state")
		await shot("town_hover_%d" % dimensions.x)
		await press_pointer(inn)
		check(town._navigation_busy, "clicking the Inn marker starts travel")
		if not town._navigation_busy: break
		var travel: Tween = town._activity_tween
		travel.pause()
		travel.custom_step(0.59)
		check(town.destination.is_empty() and town._background.scale.x > 1.0 and not town._background_blend.visible,
			"the town zooms toward the marker before the fade")
		check(town._background.position.x < 0.0 and map.modulate.a == 0.0, "markers clear during the zoom")
		await shot("town_zoom_in_%d" % dimensions.x)
		travel.custom_step(0.56)
		check(town._background_blend.visible and town._background_blend.modulate.a > 0.0 and town._background_blend.modulate.a < 1.0,
			"the zoomed town crossfades into the Inn artwork")
		await shot("town_inn_crossfade_%d" % dimensions.x)
		travel.play()
		await settle()
		check(town.destination == "Tavern" and town._tavern_story.visible and not map.visible, "arriving reveals the existing Inn story")

		await press_pointer(town._back)
		var returning: Tween = town._activity_tween
		returning.pause()
		returning.custom_step(0.49)
		check(town.destination == "Tavern" and town._background_blend.visible
			and town._background_blend.scale.x > 1.0 and town._background_blend.scale.x < 2.65,
			"Leave crossfades into the town while it zooms out")
		returning.custom_step(0.57)
		check(town.destination.is_empty() and town._background.scale.x > 1.0 and town._background.scale.x < 2.65,
			"town zooms out after the reverse crossfade")
		await shot("town_zoom_out_%d" % dimensions.x)
		returning.play()
		await settle()
		check(map.visible and map.modulate.a == 1.0 and town._background.scale == Vector2.ONE
			and town._background.position == Vector2.ZERO and inn.has_focus(), "return restores the full map and marker focus")

		if dimensions.x == 1280:
			town._save_and_title()
			await screen_settled(game)
			check(FileAccess.file_exists(SaveSystem.save_path), "Save & Quit writes the disposable Adventure")
			game._on_continue_pressed()
			await screen_settled(game)
			town = game._current_screen
			map = town._town_map
			check(map.visible and map._buttons.size() == 7 and not town._main_panel.visible,
				"Resume returns to the seven signs with the activity panel hidden")
			check(map._buttons.values().all(func(button): return button.icon != null),
				"all destination icons survive Resume")
			await shot("town_resumed_1280")

		CombatEffectIcons.reduced_motion = true
		for place: String in town.DESTINATIONS:
			await press_pointer(map._buttons[place])
			check(town.destination == place and not town._navigation_busy and not map.visible,
				"Reduced Motion enters immediately: " + place)
			town._go_back()
			check(town.destination.is_empty() and map.visible and not town._navigation_busy,
				"Reduced Motion returns immediately: " + place)
		CombatEffectIcons.reduced_motion = false
		town.navigate_destination("Tavern")
		await settle()
		await check_tavern_entry_zoom(game, town, dimensions.x)
	CombatEffectIcons.reduced_motion = true
	game._on_new_game_pressed(778900)
	await screen_settled(game)
	state_for_reduced_motion(game)
	await screen_settled(game)
	var reduced_town = game._current_screen
	check_sign_closeup(reduced_town)
	reduced_town._on_introduction_proceed()
	check(reduced_town._background.scale == Vector2.ONE and reduced_town._town_map.visible
		and not reduced_town._introduction.visible and not reduced_town._introduction_fading,
		"Reduced Motion cuts directly from the sign to the town map")
	CombatEffectIcons.reduced_motion = false
	game.queue_free()
	await process_frame
	print("Ponesville map: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func state_for_reduced_motion(game) -> void:
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()


func check_sign_closeup(town) -> float:
	var background: TextureRect = town._background
	var mapper := preload("res://scripts/ui/mountain_road_preview.gd")
	var scale_factor := background.scale.x
	var sign := background.position + mapper.source_point(town.INTRO_SIGN_UV, background.size) * scale_factor
	check(scale_factor > 2.0 and sign.distance_to(background.size * town.INTRO_SIGN_SCREEN) < 8.0,
		"opening camera frames the Ponesville sign")
	check(town._introduction._story_label.get_global_rect().position.y > sign.y,
		"opening story sits below the sign")
	return scale_factor


func check_tavern_entry_zoom(game, town, width: int) -> void:
	var exterior: TextureRect = town._background
	var door := preload("res://scripts/ui/mountain_road_preview.gd").source_point(town.TAVERN_DOOR_UV, exterior.size)
	var enter: Button = town._tavern_story._proceed_button
	check(town.destination == "Tavern" and enter.is_visible_in_tree(), "Noob Inn exterior has a visible Enter button")
	var motion := InputEventMouseMotion.new()
	motion.position = enter.get_global_rect().get_center()
	motion.global_position = motion.position
	root.push_input(motion, true)
	await process_frame
	await press_pointer(enter)
	await process_frame
	var transition: Tween = game._screen_tween
	var interior = game._current_screen
	check(interior != town and game._transition_input_blocker.visible,
		"Enter mounts the tavern room and shields transition input (destination %s, entered %s, hovered %s)" %
		[town.destination, town._tavern_entering, enter.is_hovered()])
	if interior == town: return
	transition.pause()
	transition.custom_step(0.38)
	check(exterior.scale.x > 1.0 and interior.modulate.a == 0.0 and town._tavern_story.modulate.a == 0.0,
		"Enter clears the exterior story and pushes toward the door before the fade")
	transition.custom_step(0.28)
	var door_on_screen := exterior.position + door * exterior.scale.x
	check(door_on_screen.distance_to(exterior.size * 0.5) < 1.0, "the zoom centers on the front door")
	await shot("tavern_door_zoom_%d" % width)
	transition.custom_step(0.22)
	check(interior.modulate.a > 0.0 and interior.modulate.a < 1.0 and town.modulate.a == 1.0,
		"the tavern interior crossfades over the zoomed exterior")
	await shot("tavern_door_crossfade_%d" % width)
	transition.play()
	await screen_settled(game)
	check(interior._tavern_arrival.visible and interior.modulate.a == 1.0, "the first opponent story finishes the handoff")
