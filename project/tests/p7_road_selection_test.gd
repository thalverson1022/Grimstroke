extends "res://tests/p7_m6_t3_ui_test.gd"

func run() -> void:
	auto_finish_road_intro = false
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Road selection profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var audio = root.get_node("AudioManager")
	var battle_cry := audio.get_node("RoadEncounterCue") as AudioStreamPlayer
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await prepare_town(game, false, false)
		var road_destination: Button = town.find_child("RoadDestination", true, false)
		check(road_destination.accessibility_name == "Ascend the Peak", "town names the mountain destination Ascend the Peak")
		await pointer(road_destination)
		var map = town._road_preview
		check(town._town_lightning.is_visible_in_tree() and audio._rain_player.playing, "zoomed town map keeps the storm")
		var flash_rect: Rect2 = town._town_lightning._displayed_background_rect()
		var flash_center: Vector2 = flash_rect.position + flash_rect.size * town._town_lightning.localized_flash_uv
		check(flash_center.is_equal_approx(map.source_point(town._town_lightning.localized_flash_uv, map.size) * map.ZOOM + map.camera_offset(map.size, 1.0))
			and flash_center.x / map.size.x > 0.78 and flash_center.y / map.size.y < 0.33, "the flash tracks the right-hand lightning in the art")
		check(map.entry_button.size == map.town_button.size and map.town_button.size.y == town._back.get_combined_minimum_size().y
			and map.town_button.size.x < 176, "map actions match the compact town Leave button height")
		var first_dot: Button = map.node_buttons["boarceratops"]
		check(map.selected_id == "" and map.entry_button.disabled and not first_dot.has_focus()
			and first_dot.get_theme_stylebox("focus") is StyleBoxEmpty, "the map opens without a selection or focus underline")
		check(map._dot_tint("boarceratops") == UIColors.HEALTH_BAR_FILL_LIGHT and map._dot_tint("gormac") == map.DOT_UNAVAILABLE,
			"the available first dot is red and unavailable dots are gray")
		check(not map.has_node("MountainTrail/MountainTrailDetails"), "no persistent information window")
		for id: String in map.node_buttons:
			fits(map.node_buttons[id], "solid dot " + id)
			fits(map.location_labels[id], "location label " + id)
			check(map.node_buttons[id].text.is_empty() and map.node_buttons[id].tooltip_text == "%s\n\n%s" % [map.NODES[id][0], map.NODES[id][1]],
				"tooltip contains only the enemy name and clue: " + id)
		var tooltip: Control = map._node_tooltip("finale")
		var heading: Label = tooltip.find_child("TooltipHeading", true, false)
		check(heading != null and heading.text == "The White Dragon" and map.NODES["finale"][1] == "???????????" and heading.get_theme_font("font") is FontVariation
			and heading.get_theme_font_size("font_size") > map.get_theme_default_font_size(), "summit tooltip shows The White Dragon and conceals the finale details")
		tooltip.free()
		await pointer(map.node_buttons["gormac"])
		check(map.entry_button.disabled, "unreachable node cannot activate Accept")
		await pointer(map.node_buttons["finale"])
		check(map.entry_button.disabled and map.selected_id.is_empty(), "Frozen Summit can be inspected from town but cannot activate Accept")
		await pointer(map.node_buttons["gormac"])
		map.node_buttons["boarceratops"].grab_focus()
		await process_frame
		check(map.entry_button.disabled, "keyboard inspection does not select")
		var keyboard_tip := first_dot.get_node_or_null("KeyboardTooltip") as Control
		check(keyboard_tip != null and keyboard_tip.find_child("TooltipHeading", true, false).text == "Boarceratops",
			"keyboard focus opens the same marker clue")
		await shot("road_keyboard_tooltip_%d" % dimensions.x)
		first_dot.release_focus()
		await shot("centered_road_%d" % dimensions.x)
		var motion := InputEventMouseMotion.new()
		motion.position = map.node_buttons["gormac"].get_global_rect().get_center()
		motion.global_position = motion.position
		root.push_input(motion, true)
		await create_timer(1.0).timeout
		await shot("road_tooltip_%d" % dimensions.x)
		await pointer(map.town_button)
		check(town.destination == "" and state.phase7.lives == 3 and state.phase7.mountain.is_empty(), "Leave before entry returns directly and costs nothing")
		await pointer(town.find_child("RoadDestination", true, false))
		map = town._road_preview
		await pointer(map.node_buttons["boarceratops"])
		check(not map.entry_button.disabled, "explicit first-node selection enables Accept")
		await pointer(map.entry_button)
		var dialog = town.get_node("MountainDepartureConfirmation")
		check(dialog.title == "Ascend the Mountain" and dialog.dialog_text.begins_with("CAUTION:\n")
			and dialog.dialog_text.contains("cost you 1 life to return") and state.phase7.mountain.is_empty(), "first-node warning precedes any expedition commitment")
		await shot("first_node_warning_%d" % dimensions.x)
		await confirmation(town, "MountainDepartureConfirmation", false)
		check(state.phase7.mountain.is_empty() and state.phase7.lives == 3, "cancel does not enter or spend a life")
		var revision: int = state.phase7.revision
		await pointer(map.entry_button)
		await begin_mountain_transition(game, town, dimensions.x)
		await complete_road_intro(game, audio, battle_cry, dimensions.x)
		var combat = game._current_screen
		combat.instant_playback = true
		check(state.phase7.revision == revision + 1 and state.phase7.mountain.active_encounter == "boarceratops" and state.run_phase == state.RunPhase.PLANNING, "first acceptance atomically starts the first encounter")
		combat._show_mountain_map()
		await settle()
		map = combat._mountain_map
		check(map.entry_button.disabled, "opening active map does not select a node")
		await pointer(map.town_button)
		check(combat.get_node("AbandonMountainConfirmation").dialog_text.contains("1 life"), "Leave after entry warns about cost")
		await shot("leave_warning_%d" % dimensions.x)
		await confirmation(combat, "AbandonMountainConfirmation", false)
		check(state.phase7.lives == 3 and state.is_mountain_ascent(), "cancel preserves ascent and lives")
		await pointer(map.node_buttons["boarceratops"])
		await pointer(map.entry_button)
		check(not combat._mountain_overlay.visible, "Accept current encounter returns to preparation without replaying entry")
		check(not battle_cry.playing, "entering Boarceratops preparation keeps its battle cry silent")
		await fight(combat, state, true)
		check(not battle_cry.playing, "Fight does not repeat the intro roar")
		check(combat._continue_button.text == "Continue", "a cleared Road encounter offers Continue")
		await pointer(combat._continue_button)
		check(map.entry_button.disabled and map.eligible("gormac") and map.eligible("ezmerelda"), "victory reveals both eligible branches without auto-selection")
		check(map._dot_tint("gormac") == map.DOT_AVAILABLE and map._dot_tint("yeti_chieftain") == map.DOT_UNAVAILABLE
			and map._dot_tint("boarceratops") == map.DOT_UNAVAILABLE, "available branch is red, and future and cleared markers are gray")
		await shot("road_branch_choice_%d" % dimensions.x)
		await pointer(map.node_buttons["yeti_chieftain"])
		check(map.entry_button.disabled, "mandatory uncleared branch cannot be skipped")
		await pointer(map.node_buttons["gormac"])
		check(not map.entry_button.disabled, "reachable branch activates Accept")
		check(map._dot_tint("gormac") == map.DOT_CHOSEN and map._dot_tint("ezmerelda") == map.DOT_AVAILABLE
			and map._trail_tint("boarceratops", "gormac") == map.TRAIL_CHOSEN
			and map._trail_tint("boarceratops", "ezmerelda") == map.TRAIL_UNAVAILABLE, "selection lights its trail and dims the other while preserving its availability")
		await pointer(map.node_buttons["ezmerelda"])
		check(map._trail_tint("boarceratops", "gormac") == map.TRAIL_UNAVAILABLE
			and map._trail_tint("boarceratops", "ezmerelda") == map.TRAIL_CHOSEN, "changing the pending choice swaps the highlighted trail")
		var branch := "gormac" if dimensions.x == 1280 else "ezmerelda"
		var other := "ezmerelda" if branch == "gormac" else "gormac"
		await pointer(map.node_buttons[branch])
		await shot("road_branch_selected_%d" % dimensions.x)
		combat.instant_playback = false
		await enter_branch(combat, dimensions.x)
		check(state.phase7.mountain.active_encounter == branch, "Accept enters the chosen branch")
		await complete_road_intro(game, audio, battle_cry, dimensions.x)
		check(combat._hud_name_label.text == ("Gormac" if branch == "gormac" else "Ezmerelda"),
			"the branch introduction hands off to the authored fight")
		combat._show_mountain_map()
		await settle()
		check(map._dot_tint(other) == map.DOT_UNAVAILABLE, "the alternative marker changes to unavailable when the branch is entered")
		await pointer(map.node_buttons[branch])
		await pointer(map.entry_button)
		await fight(combat, state, true)
		await pointer(combat._continue_button)
		await pointer(map.node_buttons["yeti_chieftain"])
		combat.instant_playback = false
		await enter_branch(combat, dimensions.x)
		check(state.phase7.mountain.active_encounter == "yeti_chieftain", "both branches lead into the Yeti encounter")
		await complete_road_intro(game, audio, battle_cry, dimensions.x)
		check(combat._hud_name_label.text == "Yeti Chieftain", "the Yeti reveal hands off to the authored fight")
		combat._show_mountain_map()
		await settle()
		await pointer(map.town_button)
		await confirmation(combat, "AbandonMountainConfirmation", true)
		await screen_settled(game)
		check(state.phase7.lives == 2 and state.can_visit_town() and not state.is_mountain_ascent(), "confirmed Leave charges one life and resets ascent")
		check(audio._pending_audio_scene == audio.AUDIO_SCENE_TOWN and audio._last_road_track.is_empty(), "town cancels the Road playlist")
	game.queue_free()
	await process_frame
	print("Road selection UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func begin_mountain_transition(game, town, width: int) -> void:
	var initial_marker: Vector2 = town.mountain_departure_anchor()
	town.get_node("MountainDepartureConfirmation").get_ok_button().pressed.emit()
	if DisplayServer.get_name() == "headless": return
	var departure_deadline := create_timer(2.0)
	while game._current_screen == town and departure_deadline.time_left > 0.0: await process_frame
	check(game._current_screen != town, "confirmed departure hands off after the dialog closes")
	if game._current_screen == town: return
	var combat = game._current_screen
	var deadline := create_timer(2.0)
	while combat.modulate.a < 0.26 and deadline.time_left > 0.0: await process_frame
	check(is_instance_valid(town) and town.scale.x > 1.3 and combat.modulate.a > 0.0 and combat.modulate.a < 1.0,
		"the map zooms while the new combat background crossfades in")
	if not is_instance_valid(town): return
	var midpoint: Vector2 = town.size * 0.5
	var moving_marker: Vector2 = town.get_transform() * town.mountain_departure_anchor()
	check(moving_marker.distance_to(midpoint) < initial_marker.distance_to(midpoint), "the camera pushes toward the selected map dot")
	await shot("boar_map_handoff_%d" % width)


func enter_branch(combat, width: int) -> void:
	var overlay: Control = combat._mountain_overlay
	var encounter: String = combat._mountain_map.selected_id
	combat._mountain_map.entry_button.pressed.emit()
	var deadline := create_timer(3.0)
	while overlay.modulate.a > 0.72 and deadline.time_left > 0.0: await process_frame
	check(combat._mountain_entry_transitioning and overlay.scale.x > 1.3 and overlay.modulate.a > 0.0 and combat._combat_content.modulate.a == 0.0,
		"the active Road map pushes in and fades over the selected encounter background")
	await shot("%s_map_handoff_%d" % [encounter, width])
	await settle()
	check(not overlay.visible and overlay.scale == Vector2.ONE and overlay.position == Vector2.ZERO,
		"the Road map returns to its normal framing after the handoff")


func complete_road_intro(game, audio, cue: AudioStreamPlayer, width: int) -> void:
	await super.screen_settled(game)
	var combat = game._current_screen
	var intro = combat._road_intro
	var is_boar: bool = intro != null and intro._encounter_id == "boarceratops"
	check(intro != null and combat._combat_content.modulate.a == 0.0 and not game._settings_menu_layer.visible
		and not game._drawer_layer.visible and (not is_boar or not audio._road_music_player.playing), "the approach hides the combat interface and persistent controls")
	if intro == null: return
	var prefix: String = {"boarceratops": "boar", "gormac": "ogre", "ezmerelda": "pixie", "yeti_chieftain": "yeti"}[intro._encounter_id]
	if prefix == "ogre":
		check(intro.story_beats.size() == 2 and intro.story_beats[0].contains("raging icy river")
			and intro.story_beats[1].contains("towering ogre"), "the Bridge Troll intro uses both authored bridge story beats")
		check(is_equal_approx(audio.road_encounter_cue_duration("gormac"), 1.65), "Gormac uses the tightened 1.65-second cue")
	if prefix == "yeti":
		check(intro.story_beats.size() == 2 and intro.story_beats[0].contains("towering cliffs")
			and intro.story_beats[1].contains("charging toward you"), "the Yeti intro uses both mountain pass story beats")
		check(is_equal_approx(audio.road_encounter_cue_duration("yeti_chieftain"), 3.40), "the Yeti uses the mixed entrance roar")
	var expected_run_ins := 3 if prefix == "yeti" else (1 if is_boar else 2)
	check(combat._combat_stage.player_run_in_count == expected_run_ins and combat._combat_stage.enemy_actor_anchor.modulate.a == 0.0,
		"Rogue runs onto a stage with the boss concealed")
	await create_timer(0.23).timeout
	await shot("%s_approach_%d" % [prefix, width])
	var story: Control = intro._story
	for line: String in intro.story_beats:
		var deadline := create_timer(5.0)
		while (not story.visible or story._proceed_button.disabled) and deadline.time_left > 0.0: await process_frame
		check(story.visible and not story._proceed_button.disabled and story._story_label.text == line
			and story._story_label.get_global_rect().end.y < combat._combat_stage.player_actor_anchor.get_global_rect().get_center().y
			and combat._combat_content.modulate.a == 0.0, "story beat sits above the Rogue before preparation")
		await shot("%s_story_%d_%d" % [prefix, intro._beat, width])
		await pointer(story._proceed_button)
	var roar_deadline := create_timer(5.0)
	while not cue.playing and roar_deadline.time_left > 0.0: await process_frame
	check(cue.playing and cue.bus == &"Effects" and combat._combat_world.scale.x > 1.4
		and cue.stream == audio._road_encounter_cues[intro._encounter_id]
		and combat._combat_stage.enemy_actor_anchor.modulate.a == 1.0 and (not is_boar or not audio._road_music_player.playing),
		"the fully revealed boss plays the correct sound during the close-up")
	var bus := AudioServer.get_bus_index("Effects")
	var capture := AudioEffectRecord.new()
	capture.format = AudioStreamWAV.FORMAT_16_BITS
	var effect_index := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, capture)
	capture.set_recording_active(true)
	var actor: Control = combat._combat_stage.enemy_actor_anchor
	var wobble_deadline := create_timer(0.4)
	while absf(actor.rotation) < 0.01 and wobble_deadline.time_left > 0.0: await process_frame
	check(absf(actor.rotation) >= 0.01 and cue.playing, "the boss sprite wobbles during its cue")
	await shot("%s_close_up_%d" % [prefix, width])
	await create_timer(1.2 if not is_boar else 0.70).timeout
	capture.set_recording_active(false)
	var mix := capture.get_recording()
	AudioServer.remove_bus_effect(bus, effect_index)
	var peak := 0.0
	if mix != null:
		var pcm := mix.data
		for i in range(0, pcm.size() - 1, 2):
			peak = maxf(peak, absf(float(pcm.decode_s16(i)) / 32768.0))
		mix.save_to_wav(SaveSystem.save_path.get_base_dir().path_join("%s_effects_mix_%d.wav" % [prefix, width]))
	check(peak > 0.08, "the Effects mix contains the boss cue (peak %.1f dBFS)" % linear_to_db(maxf(peak, 0.0001)))
	var finish_deadline := create_timer(8.0)
	while combat._road_intro != null and finish_deadline.time_left > 0.0: await process_frame
	await process_frame
	check(combat._road_intro == null and combat._combat_world.scale.is_equal_approx(Vector2.ONE)
		and is_zero_approx(actor.rotation) and combat._combat_content.modulate.a == 1.0
		and game._settings_menu_layer.visible and game._drawer_layer.visible,
		"camera pulls back and the complete combat interface fades back in")
	check(audio._road_music_player.playing and audio._road_music_player.bus == &"Music", "Road score starts after the interface reveal")
	await shot("%s_preparation_%d" % [prefix, width])
	if is_boar and width == 1280: check_road_playlist(audio)


func check_road_playlist(audio) -> void:
	var player: AudioStreamPlayer = audio._road_music_player
	var paths := [audio._last_road_track]
	var fade_time: float = audio.ROAD_MUSIC_FADE
	var track_length := player.stream.get_length()
	audio._road_music_tween.custom_step(fade_time)
	var mix_volume := player.volume_db
	audio._road_music_tween.custom_step(track_length - fade_time * 1.5)
	check(player.volume_db < mix_volume and player.volume_db > -60.0, "the current track fades down near its end")
	for index in 3:
		player.finished.emit()
		check(player.playing and is_equal_approx(player.volume_db, -60.0), "the next track starts at the bottom of its fade-in")
		paths.append(audio._last_road_track)
	check(paths.slice(0, 3).all(func(path): return path in audio.ROAD_MUSIC_PATHS)
		and paths.slice(0, 3).count(paths[0]) == 1 and paths[1] != paths[2] and paths[2] != paths[3],
		"each shuffle plays all three tracks and avoids a repeat at the boundary")
