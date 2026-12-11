extends "res://tests/p7_m6_t3_ui_test.gd"

const Mountain = preload("res://scripts/systems/mountain_adventure_state.gd")

var _finisher_frame_span_at_1x := 0.0

func run() -> void:
	auto_finish_road_intro = false
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated T5 UI profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await prepare_town(game, false, false)
		# Reach the summit through valid lifecycle transactions; lower combat is
		# covered by T3/T4. All three finale rounds below use production Fight.
		var first := Mountain.round_entry()
		first.mirror_eligible_at_reveal = true
		var ascent: String = state.phase7.run_id + "/ascent/" + str(state.phase7.next_ascent)
		for seed_value in 4096:
			var opening_pair := Mountain.offers(seed_value, ascent, first)
			if "frosted_mirror" in opening_pair and "boiling_pool" in opening_pair:
				state.set_adventure_seed(seed_value)
				break
		var backpack_mirror: bool = dimensions.x == 960
		var mirror_gear := preload("res://data/gear/mithril_karambit.tres")
		check(state.add_inventory_item(mirror_gear), "fixture owns a Legendary before entering the Road")
		if not backpack_mirror:
			check(state.equip_from_inventory(state.inventory.back()), "fixture equips the Legendary")
		var backpack_count: int = state.inventory.size()
		check(state.begin_mountain_ascent(), "start summit fixture")
		for id in ["boarceratops", "gormac", "yeti_chieftain", "mysterious_hermit"]:
			check(state.enter_mountain_encounter(id), "fixture enters " + id)
			for round_index in Mountain.ROUNDS[id]:
				var result := CombatResolver.CombatResult.new()
				result.is_win = true
				result.duration_ms = 1000
				var context: Dictionary = state.mountain_round_context()
				check(state.commit_mountain_round_result(result, {}, context.revision, context.action_id), "fixture clears " + id)
				check(state.advance_mountain_round(), "fixture advances " + id)
		game._show_combat_screen()
		await screen_settled(game)
		var active_combat = game._current_screen
		await pointer(active_combat._mountain_map.node_buttons["finale"])
		check(not active_combat._mountain_map.entry_button.disabled, "summit is enterable")
		await pointer(active_combat._mountain_map.entry_button)
		var combat = game._current_screen
		check(state.inventory.size() == backpack_count, "entering the summit grants no free item")
		await settle()
		check(combat._road_intro != null and not combat._finale_overlay.visible, "Queen's story starts before the offerings")
		var audio = root.get_node("AudioManager")
		var story: Control = combat._road_intro._story
		for index in 4:
			var deadline := create_timer(5.0)
			while (not story.visible or story._proceed_button.disabled) and deadline.time_left > 0.0:
				await process_frame
			check(combat._combat_content.modulate.a == 0.0 and audio._ice_cave_player.playing,
				"cave ambience plays under the story with combat hidden")
			if index == 2:
				check(audio._queen_cry_player.playing and audio._harpee_music_duck_db < -10.0,
					"the Queen cries on the chamber beat while the music is lowered")
			await pointer(story._proceed_button)
		for round_number in range(1, 4):
			var panel = combat._finale_panel
			var entry: Dictionary = state.phase7.mountain.checkpoints.finale
			check(combat._finale_overlay.visible and panel.offer_buttons.size() == 2, "round reveals only its locked pair")
			check(not state.can_start_current_fight(), "choice required before Fight")
			check(combat._hud_name_label.text == ("Ice Queen" if round_number == 1 else "White Dragon"), "correct finale form")
			check(not combat._mountain_round_panel.visible, "the finale hides the round panel in every round")
			check(combat.find_child("FinaleOfferingsButton", true, false) == null, "combat has no Offerings button")
			var bounds: Rect2 = panel.get_global_rect()
			var overlay_bounds: Rect2 = combat._finale_overlay.get_global_rect()
			check(bounds.size.x < overlay_bounds.size.x * 0.62
				and bounds.get_center().distance_to(overlay_bounds.get_center()) < 2.0,
				"the compact offering window is centered in each round")
			var locked_pair: Array = entry.locked_offers.duplicate()
			check(not panel.summary.visible, "the offering window omits committed status in every round")
			check(panel.get_theme_stylebox("panel") is StyleBoxEmpty, "only the offering title and cards frame the choice")
			await shot("finale_choices_r%d_%d" % [round_number, dimensions.x])
			if round_number == 1:
				var pool: Button = panel.offer_buttons["boiling_pool"]
				var label_font: FontVariation = pool.get_theme_font("font") as FontVariation
				check(pool.text == "Dip your weapon in the Boiling Pool"
					and panel.offer_buttons["frosted_mirror"].text == "Gaze into the Frosted Mirror"
					and label_font != null and is_equal_approx(label_font.variation_embolden, 0.9),
					"both cards use action labels in the Cathedral tithe font")
				var away := InputEventMouseMotion.new()
				away.position = Vector2(12, 100)
				root.push_input(away, true)
				pool.grab_focus()
				await process_frame
				check(entry.selected_offerings.is_empty(), "keyboard focus alone does not commit or select")
				check(pool.has_node("KeyboardTooltip"), "keyboard focus opens the illustrated card's offering rule")
				await shot("finale_offering_keyboard_%d" % dimensions.x)
				pool.release_focus()
				var mirror: Button = panel.offer_buttons["frosted_mirror"]
				var mirror_icon := mirror.get_node("OfferingIcon") as TextureRect
				check(mirror_icon.texture != null and not mirror.tooltip_text.is_empty(),
					"the Queen's offering shows its artwork and puts the rule in the tooltip")
				check(pool.get_parent() == panel._offers_grid and mirror.get_parent() == panel._offers_grid,
					"the choices sit directly in the modal without individual panels")
				var pool_icon := pool.get_node("OfferingIcon") as TextureRect
				var icon_bounds := pool_icon.get_global_rect()
				var hover := InputEventMouseMotion.new()
				hover.position = pool.get_global_rect().get_center()
				root.push_input(hover, true)
				await settle()
				check(pool.is_hovered() and pool_icon.get_global_rect() == icon_bounds,
					"hover leaves the wrapped choice's artwork in the same place and size")
				var outline := pool.get_theme_stylebox("hover") as StyleBoxFlat
				check(outline.border_width_left >= 5 and outline.expand_margin_left >= 3.0,
					"hover draws a thick highlight around the outside of the card")
				await shot("finale_offering_hover_%d" % dimensions.x)
			if round_number == 1 and dimensions.x == 960:
				check(SaveSystem.suspend_run(state), "suspend before choice")
				game._on_continue_pressed()
				await screen_settled(game)
				combat = game._current_screen
				panel = combat._finale_panel
				check(state.phase7.mountain.checkpoints.finale.locked_offers == locked_pair and combat._finale_overlay.visible, "Resume restores same unchosen pair")
				await pointer(game._drawer_layer.inventory_button)
				check(game._drawer_layer.inventory.is_visible_in_tree(), "inventory remains inspectable before offering commitment")
				await shot("finale_inventory_%d" % dimensions.x)
				await pointer(game._drawer_layer.inventory_button)
				check(not panel.close_button.visible and combat.dismiss_latest_overlay() and combat._finale_overlay.visible
					and state.phase7.mountain.checkpoints.finale.locked_offers == locked_pair,
					"Escape keeps the required offer window and its locked pair")
			var choice: String = "frosted_mirror" if round_number == 1 else locked_pair[0]
			if round_number == 2:
				check(combat._road_intro.holds_enemy_pose and combat._road_intro._queen_pose.visible
					and not combat._road_intro._dragon_pose.visible and combat._combat_content.modulate.a == 0.0,
					"the Queen remains on screen for the second offering with the combat HUD hidden")
			await pointer(panel.offer_buttons[choice])
			var item_id := ""
			if choice == "frosted_mirror":
				check(panel.offer_buttons[choice].disabled and not panel.confirm_button.visible and entry.selected_offerings.is_empty(),
					"an empty Mirror ignores clicks and has no Commit Offering button")
				check(panel.mirror_slot.visible and panel.mirror_slot.text == "+", "Mirror has an empty gear placement slot")
				check(panel.mirror_slot.get_parent() == panel.offer_buttons[choice], "the gear slot is inside the Mirror tile")
				var gear_panel = game._drawer_layer.gear_panel
				var expected_backpack_position := -1
				await pointer(game._drawer_layer.inventory_button)
				if backpack_mirror:
					var gift: GearItem = state.inventory.back()
					item_id = gift.instance_id
					var source_position: int = state.backpack_position_of(gift)
					await drag_offering_gear(gear_panel._inventory_grid.get_child(source_position), panel.mirror_slot)
					check(gear_panel._slot_inventory_item(gear_panel._inventory_grid.get_child(source_position)) == null,
						"staging hides the Legendary in its original backpack position")
					var return_position: int = state.first_free_backpack_position()
					expected_backpack_position = return_position
					await drag_offering_gear(panel.mirror_slot, gear_panel._inventory_grid.get_child(return_position))
					var returned: GearItem = state.backpack_item_at(return_position)
					check(panel.mirror_slot.icon == null and panel.offer_buttons[choice].disabled
						and returned != null and returned.instance_id == item_id,
						"dragging back clears the Mirror and moves the Legendary into Inventory")
					await drag_offering_gear(gear_panel._inventory_grid.get_child(return_position), panel.mirror_slot)
				else:
					var weapon: GearItem = state.equipped_weapon
					item_id = weapon.instance_id
					await drag_offering_gear(gear_panel._weapon_slot, panel.mirror_slot)
					check(gear_panel._visible_gear(weapon) == null, "staging removes the Legendary from its equipment slot view")
				await pointer(game._drawer_layer.inventory_button)
				await settle()
				check(panel.mirror_slot.icon != null and panel._mirror_item_id == item_id,
					"placing a Legendary fills the slot with the exact item")
				check(not panel.offer_buttons[choice].disabled and not panel.confirm_button.visible
					and state.phase7.mountain.checkpoints.finale.selected_offerings.is_empty(),
					"staging enables the Mirror tile without applying the offering")
				await pointer(panel.offer_buttons[choice])
				var restored: GearItem = state.backpack_item_at(expected_backpack_position) if backpack_mirror else state.equipped_weapon
				check(restored != null and restored.instance_id == item_id and gear_panel._visible_gear(restored) == restored
					and state.finale_effect_context().mirror_instance_id == item_id,
					"one click returns the exact Legendary to its source slot and suppresses its effect")
			if round_number == 1:
				var closeup := create_timer(6.0)
				while combat._road_intro != null and closeup.time_left > 0.0:
					if audio._road_encounter_cue_player.stream == audio._road_encounter_cues.get("finale") and audio._road_encounter_cue_player.playing:
						break
					await process_frame
				check(combat._combat_world.scale.x > 1.4 and audio._road_encounter_cue_player.playing,
					"the Queen speaks at the close-up after the offering is committed (scale=%s, chosen=%s, overlay=%s, ready=%s)" %
					[combat._combat_world.scale.x, state.phase7.mountain.checkpoints.finale.selected_offerings, combat._finale_overlay.visible, combat._queen_offering_ready])
				await shot("queen_welcome_%d" % dimensions.x)
				while combat._road_intro != null and closeup.time_left > 0.0: await process_frame
			elif round_number == 2:
				await proceed_dragon_beat(combat._road_intro, "skin pulsate")
				var deadline := create_timer(14.0)
				while audio._road_encounter_cue_player.stream != audio._road_encounter_cues.get("queen_transform_scream") and deadline.time_left > 0.0:
					await process_frame
				check(combat._combat_world.scale.x > 1.4 and audio._road_encounter_cue_player.playing, "the Queen screams in close-up")
				while not combat._road_intro._dragon_pose.visible and deadline.time_left > 0.0: await process_frame
				await create_timer(0.45).timeout
				check(combat._road_intro._queen_pose.visible and combat._road_intro._dragon_pose.visible
					and combat._road_intro._dragon_pose.scale.x < 1.0, "both sprite forms overlap and the Dragon grows during the pullback")
				await shot("queen_dragon_morph_%d" % dimensions.x)
				while audio._road_encounter_cue_player.stream != audio._road_encounter_cues.get("white_dragon_reveal") and deadline.time_left > 0.0:
					await process_frame
				check(combat._combat_world.scale.x > 1.4 and audio._road_encounter_cue_player.playing
					and not combat._road_intro._queen_pose.visible, "the Dragon gets its own close-up and roar")
				await shot("white_dragon_roar_%d" % dimensions.x)
				while combat._road_intro != null and deadline.time_left > 0.0: await process_frame
			else:
				check(combat._road_intro._dragon_pose.visible and not combat._road_intro._fire_burst.visible
					and is_zero_approx(combat._road_intro._fire_pose.modulate.a),
					"the third offering is chosen before the fire reveal")
				await proceed_dragon_beat(combat._road_intro, "growing, terrifying sound")
				await proceed_dragon_beat(combat._road_intro, "explodes into flames")
				var ignition := create_timer(12.0)
				while not combat._road_intro._fire_burst.visible and ignition.time_left > 0.0: await process_frame
				check(audio._road_encounter_cue_player.stream == audio._road_encounter_cues.get("dragon_fire")
					and audio._road_encounter_cue_player.playing, "the Dragon ignites with the mixed fire cue")
				while combat._road_intro._fire_pose.modulate.a < 0.35 and ignition.time_left > 0.0: await process_frame
				check(combat._road_intro._fire_pose.modulate.a > 0.0 and combat._road_intro._fire_burst.visible
					and is_zero_approx(combat._combat_content.modulate.a), "localized flames reveal the fire form with the HUD hidden")
				await shot("dragon_fire_burst_%d" % dimensions.x)
				while audio._road_encounter_cue_player.stream != audio._road_encounter_cues.get("dragon_fire_roar") and ignition.time_left > 0.0:
					await process_frame
				check(combat._combat_world.scale.x > 1.4 and audio._road_encounter_cue_player.playing,
					"the fire Dragon gets its own close-up and fiery roar")
				await shot("dragon_fire_roar_%d" % dimensions.x)
				while combat._road_intro != null and ignition.time_left > 0.0: await process_frame
				check(combat._combat_stage._enemy_sprite.texture.resource_path.ends_with("ice_dragon_fire.png")
					and not combat._mountain_round_panel.visible, "round three retains the fire sprite without the round panel")
			await settle()
			check(not combat._finale_overlay.visible and state.phase7.mountain.checkpoints.finale.selected_offerings.size() == round_number, "confirmation commits once and allows final preparation")
			if round_number == 1: check(state.phase7.mountain.checkpoints.finale.mirror_instance_id == item_id, "Mirror records selected item identity")
			if round_number == 1:
				var chips: Array[Node] = combat._hud_effect_row.get_children()
				var matching := chips.filter(func(chip: Node): return chip.get_meta("effect_id", "") == choice)
				check(not matching.is_empty() and matching[0].get_node("Icon").size.is_equal_approx(combat._hud_armor_icon.get_combined_minimum_size()),
					"the committed offering matches the standard defense icon size")
				var chip := matching[0] as Control
				chip.grab_focus()
				await process_frame
				check(chip.has_node("KeyboardTooltip"), "keyboard focus opens the active mechanic's tooltip")
				await shot("finale_mechanic_keyboard_%d" % dimensions.x)
				chip.release_focus()
				check(not combat._mountain_round_panel.visible, "the round panel stays hidden in Queen preparation")
			check(not state.choose_mountain_offering(choice, item_id), "duplicate confirmation rejected")
			await shot("finale_prepared_r%d_%d" % [round_number, dimensions.x])
			if round_number == 3:
				CombatEffectIcons.reduced_motion = dimensions.x == 960
				await check_dragon_victory_sequence(combat, state, dimensions.x)
			else:
				await fight(combat, state, true)
			check(state.last_fight_won and state.phase7.mountain.checkpoints.finale.round == round_number, "production Fight wins current round")
			if round_number == 1: check(not combat._mountain_round_panel.visible, "the round panel stays hidden on the Queen result")
			await shot("finale_result_r%d_%d" % [round_number, dimensions.x])
			if round_number < 3: combat.instant_playback = false
			await pointer(combat._continue_button)
			if round_number == 1:
				await proceed_dragon_beat(combat._road_intro, "falls onto her back")
				check(is_zero_approx(combat._road_intro._queen_pose.rotation), "the Queen has no falling-over animation")
				await proceed_dragon_beat(combat._road_intro, "gestures for you")
				await settle()
			elif round_number == 2:
				await proceed_dragon_beat(combat._road_intro, "looks can be deceiving")
				await proceed_dragon_beat(combat._road_intro, "beckoning you")
				await settle()
			await settle()
		check(not state.is_mountain_ascent() and state.can_visit_town(), "final Continue returns to town")
		check(not state.phase7.first_conquest.is_empty(), "finishing the full route records conquest")
		await screen_settled(game)
		CombatEffectIcons.reduced_motion = false
	game.queue_free()
	await process_frame
	print("M6 T5 UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func proceed_dragon_beat(intro: Control, expected: String) -> void:
	if intro == null:
		check(false, "the Dragon interlude is staged")
		return
	var story: Control = intro._story
	var deadline := create_timer(5.0)
	while (not story.visible or story._proceed_button.disabled) and deadline.time_left > 0.0: await process_frame
	check(story.visible and story._story_label.text.contains(expected), "the Dragon interlude shows the %s beat" % expected)
	await pointer(story._proceed_button)


func check_dragon_victory_sequence(combat, state, width: int) -> void:
	var stats: PlayerStats = state.selected_class.base_stats
	var old_multiplier := stats.physical_damage_multiplier
	stats.physical_damage_multiplier = 50000.0
	var skills: Array[Skill] = [load("res://data/skills/stab.tres") as Skill]
	state.set_rotation(skills)
	state.set_locked(true)
	combat.instant_playback = false
	combat._set_playback_speed(1.0 if width == 1280 else 4.0)
	await pointer(combat._enemy_panel.fight_button())
	stats.physical_damage_multiplier = old_multiplier
	var deadline := create_timer(35.0)
	while combat._dragon_victory_sequence == null and deadline.time_left > 0.0:
		await process_frame
	check(combat._dragon_victory_sequence != null and state.MOUNTAIN.is_final_victory(state.phase7.result)
		and not combat._continue_button.is_visible_in_tree(), "Dragon death plays after the committed win and before Continue")
	if failed: return
	var sequence: Control = combat._dragon_victory_sequence
	var audio = root.get_node("AudioManager")
	var attack_frames := {}
	var impact_usec := 0
	while audio._road_encounter_cue_player.stream != audio._road_encounter_cues.get("dragon_dying_breath") and deadline.time_left > 0.0:
		var frame_index: int = combat._combat_stage._player_animation_frame_index
		if not attack_frames.has(frame_index): attack_frames[frame_index] = Time.get_ticks_usec()
		if impact_usec == 0:
			for player: AudioStreamPlayer in audio._attack_sfx_players:
				if player.playing and is_equal_approx(player.pitch_scale, 0.62):
					impact_usec = Time.get_ticks_usec()
					break
		await process_frame
	var impact_to_breath_sec := (Time.get_ticks_usec() - impact_usec) / 1000000.0
	check(impact_usec > 0 and impact_to_breath_sec >= 0.15 and impact_to_breath_sec < 0.38,
		"the dying breath starts on the tail of the pitched-down final hit")
	check(attack_frames.size() >= 3 and audio._road_encounter_cue_player.playing and combat._dragon_hit_fade_started
		and (combat._combat_world.scale.is_equal_approx(Vector2.ONE) if CombatEffectIcons.reduced_motion else combat._combat_world.scale.x > 1.3),
		"the stepped attack plays before the breath with still framing in Reduced Motion")
	if failed: return
	var frame_span: float = (attack_frames[2] - attack_frames[1]) / 1000000.0
	if width == 1280:
		_finisher_frame_span_at_1x = frame_span
	else:
		check(absf(frame_span - _finisher_frame_span_at_1x) < 0.10 and frame_span >= 0.12,
			"the killer swing holds each frame equally at 1x and 4x playback")
	await shot("dragon_death_closeup_%d" % width)
	while not sequence.has_node("DragonVictoryStory") and deadline.time_left > 0.0:
		await process_frame
	var story = sequence.get_node_or_null("DragonVictoryStory")
	check(story != null, "the dissolve opens the standard story overlay")
	if failed: return
	for beat: String in ["you are the victor", "conquered Peak Deeps", "To the victor go the spoils"]:
		await settle()
		check(story.visible and story._story_label.text.contains(beat) and story._proceed_button.visible
			and combat._combat_world.scale.is_equal_approx(Vector2.ONE), "Proceed advances the wide-shot story: " + beat)
		if failed: return
		if beat == "conquered Peak Deeps": await shot("dragon_victory_story_%d" % width)
		await pointer(story._proceed_button)
	while combat._dragon_victory_sequence != null and deadline.time_left > 0.0:
		await process_frame
	await settle()
	var choices: HBoxContainer = combat._reward_choice_overlay.options_container()
	check(state.peak_reward_pending() and choices.get_child_count() == 3, "victory offers a choice of three Legendaries before the recap")
	check(audio._ice_cave_player.playing and not audio._theme_player.playing,
		"the cave ambience continues through the Legendary reward without the title theme")
	if failed: return
	check(combat.dismiss_latest_overlay() and combat._reward_choice_overlay.visible, "Escape keeps the required Legendary choice on screen")
	await shot("peak_legendary_rewards_%d" % width)
	var pack_count: int = state.inventory.size()
	await pointer(choices.get_child(0))
	while not combat._retire_peak_button.is_visible_in_tree() and deadline.time_left > 0.0:
		await process_frame
	check(not state.peak_reward_pending() and state.inventory.size() == pack_count + 1 and combat._retire_peak_button.visible,
		"one Legendary is delivered and the recap reveals Continue and Retire")
	await settle()
	check(combat._dragon_death_played and combat._continue_button.is_visible_in_tree(), "the death sequence reveals the return action")
	check(not combat._continue_button.has_focus(), "the recap does not highlight Continue on arrival")
	check(audio._ice_cave_player.playing and not audio._theme_player.playing,
		"the recap keeps the cave ambience and never starts the title theme")
