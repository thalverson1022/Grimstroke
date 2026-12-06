extends "res://tests/p7_tavern_story_test.gd"

func inventory_edge(position: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event, true)
	await process_frame

func check_story_talents(game, overlay, story, state) -> void:
	var star: Button = game._settings_menu_layer._navigation_buttons["talents"]
	await click(star)
	check(overlay.visible and story.visible, "Talents opens above the current story")
	if not overlay.visible or overlay.draft_state == null: return
	var primary: SubclassTree = state.ranked_build.primary_tree()
	for talent in primary.talents:
		var action: Control = overlay._talent_panel._ranked_view.actions.get("buy:" + talent.id)
		if talent.required_tree_points != 0 or not talent.prerequisite_ids.is_empty() or talent.get_meta("display_only", false) or action == null:
			continue
		await click(action)
		check(overlay.draft_state.ranked_build.rank_of(talent.id) == 1 and state.ranked_build.rank_of(talent.id) == 0, "pointer edits the draft during the story")
		check(overlay.reset_tree_draft(primary.id) and not overlay.draft_changed(), "refunding the new rank leaves no confirmation pending")
		break
	await settle()
	await click(star)
	await settle()
	check(not overlay.visible and story.visible, "closing Talents returns to the same story")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Tavern fade fixture")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var audio = root.get_node("AudioManager")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		await press(town, "TavernDestination")
		town._tavern_story._proceed_button.pressed.emit()
		await screen_settled(game)
		var combat = game._current_screen
		var gear_panel = game._drawer_layer.gear_panel
		game._drawer_layer.inventory.open_drawer()
		await settle()
		for index in RunFlow.tavern_encounter_count():
			await click(combat._tavern_arrival_story._proceed_button)
			check(state.tavern_map_choice_made and not combat._tavern_arrival.visible, "Proceed fades to preparation for encounter %d" % index)
			if index == 0:
				check(state.current_target_monster().hp == 130 and state.current_target_duration_ms() == 12000, "Mouthy Drunk uses 130 HP and the 12-second clock")
				await shot("mouthy_drunk_preparation_" + str(dimensions.x))
				state.rotation.assign(state.unlocked_skills().filter(func(skill): return skill.id in ["skill.stab", "skill.heavy_slash"]))
			else:
				state.rotation.assign(state.unlocked_skills().slice(0, 1))
			state.set_locked(true)
			var monster: Monster = state.current_target_monster()
			var result := CombatResolver.CombatResult.new()
			if index == 0:
				result = CombatResolver.resolve(state.rotation, state.current_player_stats(), monster, state.current_target_duration_ms(), state.current_combat_rng_seed())
				check(result.is_valid and result.is_win, "the suggested attacks win the live first encounter")
			else:
				result.is_win = true
				result.duration_ms = state.current_target_duration_ms()
				result.total_damage = monster.hp
			check(state.commit_fight_result(result, monster), "commit Tavern victory %d" % index)
			combat._show_victory_banner(result, monster)
			await settle()
			combat._continue_button.pressed.emit()
			if index == 1 or index == 3:
				await process_frame
				await process_frame
				var reward_gear: GearItem = state.inventory.back()
				var slot: Button = gear_panel._inventory_button_for_item(reward_gear)
				var item_id := reward_gear.instance_id
				check(slot != null and state.equipped_item_for_slot(reward_gear.slot) == null, "claimed reward is carried and not auto-equipped")
				if slot == null:
					quit(1)
					return
				var position := slot.get_global_rect().get_center()
				await inventory_edge(position, true)
				await inventory_edge(position, false)
				var equipped: GearItem = state.equipped_item_for_slot(reward_gear.slot)
				check(equipped != null and equipped.instance_id == item_id, "first backpack click equips fresh Tavern reward %d" % index)
			for frame in 300:
				if combat._tavern_arrival.visible or game._current_screen != combat: break
				await process_frame
			if index + 1 < RunFlow.tavern_encounter_count():
				var fade: Tween = combat._tavern_arrival.get_meta("ui_motion_tween", null)
				check(fade != null and fade.is_running(), "Claim Rewards starts next opponent story fade")
				if fade == null:
					quit(1)
					return
				fade.pause()
				fade.custom_step(0.10)
				check(combat._tavern_arrival.modulate.a > 0.0 and combat._tavern_arrival.modulate.a < 1.0, "incoming story renders at partial opacity")
				combat._tavern_arrival_story._proceed_button.pressed.emit()
				check(not state.tavern_map_choice_made and combat._tavern_arrival_story._proceed_button.disabled, "Proceed waits for the incoming fade")
				if index == 0: await shot("tavern_victory_to_story_" + str(dimensions.x))
				fade.play()
				await settle()
				check(combat._tavern_arrival.modulate.a == 1.0 and not combat._tavern_arrival_story._proceed_button.disabled, "story settles and enables Proceed")
				if index == 2:
					state.set_locked(true)
					var hood: GearItem = state.inventory.back()
					var slot: Button = gear_panel._inventory_button_for_item(hood)
					var position := slot.get_global_rect().get_center()
					var pointer := InputEventMouseMotion.new()
					pointer.position = position
					pointer.global_position = position
					root.push_input(pointer, true)
					await process_frame
					check(state.build_locked and not gear_panel._editing_locked(), "a locked rotation leaves gear usable in the story")
					await inventory_edge(position, true)
					await inventory_edge(position, false)
					check(state.equipped_helm != null and state.equipped_helm.instance_id == hood.instance_id, "first Hood click equips during the story")
					game._drawer_layer.inventory.close_drawer()
					await settle()
					await check_story_talents(game, combat._talent_overlay, combat._tavern_arrival, state)
					game._drawer_layer.inventory.open_drawer()
					await settle()
			else:
				check(game._current_screen != combat and state.ghit_introduction_pending, "final victory enters Ghit story")
				if game._current_screen == combat:
					quit(1)
					return
				var fade: Tween = game._screen_tween
				fade.pause()
				fade.custom_step(0.15)
				var opacity: float = game._current_screen.modulate.a
				check(opacity > 0.0 and opacity < 1.0, "Ghit scene retains the screen crossfade")
				await shot("tavern_victory_to_ghit_" + str(dimensions.x))
				fade.play()
				await screen_settled(game)
				town = game._current_screen
				check(audio._pending_audio_scene == audio.AUDIO_SCENE_TAVERN and audio._tavern_theme_player.playing, "Ghit story plays Tavern music")
				await click(gear_panel._armor_slot)
				check(state.equipped_armor == null, "Ghit story allows gear changes")
				var doublet: GearItem = state.inventory.back()
				await click(gear_panel._inventory_button_for_item(doublet))
				check(state.equipped_armor != null and state.equipped_armor.instance_id == doublet.instance_id, "Ghit story accepts first backpack click")
				game._drawer_layer.inventory.close_drawer()
				await settle()
				await check_story_talents(game, town._talents, town._ghit_story, state)
				await click(town._ghit_story._proceed_button)
				await click(town._ghit_story._proceed_button)
				while town._ghit_fading: await process_frame
				check(not state.ghit_introduction_pending and town._main_panel.visible and audio._pending_audio_scene == audio.AUDIO_SCENE_TAVERN, "contract board keeps Tavern music")
				var cards: Array[Node] = town._body.find_children("ContractOfferCard*", "Button", true, false)
				check(cards.size() == 3 and town._main_panel.get_theme_stylebox("panel") is StyleBoxEmpty, "three contract cards appear directly over the artwork")
				var board_center: Vector2 = cards[0].get_parent().get_global_rect().get_center()
				check(board_center.y > town.size.y * 0.55 and board_center.y < town.size.y * 0.72, "contract row sits below the midpoint")
				check(is_equal_approx(cards[0].global_position.y, cards[2].global_position.y) and cards[0].global_position.x < cards[2].global_position.x, "contract offers are arranged left to right")
				for card in cards:
					var content: Control = card.get_node("ContractOfferContent")
					check(card.size.x <= 361 and card.get_global_rect().encloses(content.get_global_rect()), "narrow card contains the boss, location and rewards")
					fits(card, "contract card")
				await shot("frameless_contract_board_" + str(dimensions.x))
				await click(cards[0])
				check(town._contract_map != null and town._contract_map.visible, "narrow contract card still opens its map")
				await click(town._contract_map._map_preview_back_button)
				check(not town._contract_map.visible, "Back closes the offer preview and returns to the cards")
				await click(town._back)
				check(town.destination == "" and audio._pending_audio_scene == audio.AUDIO_SCENE_TOWN, "leaving the Tavern restores town rain")
				await press(town, "TavernDestination")
				check(town.destination == "Tavern" and audio._pending_audio_scene == audio.AUDIO_SCENE_TAVERN, "reopening the contract board restores Tavern music")
	game.queue_free()
	await process_frame
	print("Tavern victory fades: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
