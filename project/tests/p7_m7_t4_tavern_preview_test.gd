extends "res://tests/p7_nov23_ui_followup_test.gd"
## Exercise the actual Tavern and combat screens with a disposable post-tutorial Adventure.


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Tavern profile")
	var old_preferences := ConfigFile.new()
	old_preferences.set_value("contracts", "skip_departure_confirmation", true)
	check(old_preferences.save("user://contract_preferences.cfg") == OK, "seed the retired account-wide departure preference")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		CombatEffectIcons.reduced_motion = false
		await size_to(dimensions)
		await fresh_town(game)
		check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "prepare tutorial expedition")
		state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.append(state.current_encounter_index)
		check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "reach generated offers through town completion")
		game._show_adventure_destination()
		await screen_settled(game)
		var town = game._current_screen
		await press(town, "TavernDestination")
		var offers := cards(town)
		check(offers.size() == 3 and town._background.texture == town.GHIT_BACKGROUND and not town._ghit_story.visible, "real Ghit board with three settled offers")
		var ids := offer_ids(state)
		var payload := routes(state)
		var stock := stock_signature(state)
		var revision: int = state.phase7.revision
		var gold: int = state.gold
		var lives: int = state.phase7.lives
		var first: ContractDef = state.pending_contract_offers[0]
		var other_index := 1
		for index in range(1, offers.size()):
			if state.pending_contract_offers[index].selected_biome != first.selected_biome:
				other_index = index
				break
		var other: ContractDef = state.pending_contract_offers[other_index]
		check(first.selected_biome != other.selected_biome, "fixture includes two real offer biomes")
		await shot("tavern_board_%d" % dimensions.x)

		await _click_now(offers[0])
		var preview = town._contract_map
		check(preview != null and preview.visible and town._preview_transitioning(), "pointer opens guarded scenic transition")
		if preview == null:
			quit(1)
			return
		var fade: Tween = town._contract_preview_tween
		var frame := 0
		var record: bool = dimensions.x == 1280
		fade.pause()
		if record: await shot("tavern_fade_frame_%02d" % frame)
		frame = await _advance_fade(fade, 0.12, frame, record)
		check(town._content_margin.visible and town._content_margin.modulate.a > 0 and town._content_margin.modulate.a < 1
			and not town._background_blend.visible and preview.modulate.a == 0, "board fades first over Ghit before the biome changes")
		await shot("tavern_board_fade_%d" % dimensions.x)
		await _click_now(offers[other_index])
		await _physical_key(KEY_ESCAPE)
		town._leave_for_contract()
		check(town._preview_offer_id == ids[0] and state.phase7.revision == revision and preview.visible
			and town.get_node_or_null("ContractDepartureConfirmation") == null, "rapid clicks and Escape cannot replace or depart during the fade")
		frame = await _advance_fade(fade, 0.38, frame, record)
		check(not town._content_margin.visible and town._background_blend.visible and town._background_blend.modulate.a > 0
			and town._background_blend.modulate.a < 1 and preview.modulate.a == 0, "biome crossfades before any nodes appear")
		await shot("tavern_biome_crossfade_%d" % dimensions.x)
		frame = await _advance_fade(fade, 0.39, frame, record)
		check(town._background_blend.modulate.a == 1 and preview.modulate.a > 0 and preview.modulate.a < 1, "nodes and actions fade in over the settled biome")
		await shot("tavern_nodes_reveal_%d" % dimensions.x)
		if record: await _advance_fade(fade, 0.32, frame, true)
		else: fade.play()
		await _preview_settled(town)
		check(preview.route_view._contract == first and town._background_blend.texture == preview.route_view.biome_texture(), "preview uses the exact offer and matching biome")
		check(preview.selected_node() == null and preview.accept_button.disabled, "arriving at preview leaves Accept disabled")
		fits(preview.back_button, "preview Back")
		fits(preview.accept_button, "preview Accept")
		check(preview.accept_button.position.x < preview.back_button.position.x, "preview Accept is left of Back")
		await shot("tavern_first_preview_%d" % dimensions.x)

		var first_node := first.offer_node.next_nodes[0]
		var boss := boss_node(first)
		await _move_to(preview.route_view.node_anchor(boss.id))
		check(preview.route_view._tip != null and preview.selected_node() == null and preview.accept_button.disabled, "pointer inspects locked boss without enabling Accept")
		await shot("tavern_encounter_tip_%d" % dimensions.x)
		await _click_now(preview.route_view.node_anchor(first_node.id))
		check(preview.selected_node() == first_node and not preview.accept_button.disabled, "physical node click enables Accept")
		await _click_now(preview.accept_button)
		var dialog = town.get_node_or_null("ContractDepartureConfirmation")
		check(dialog != null and dialog.dialog_text == ACCEPT_COPY, "the existing departure confirmation opens")
		if dialog == null:
			quit(1)
			return
		await shot("tavern_departure_confirmation_%d" % dimensions.x)
		var skip: CheckBox = dialog.find_child("SkipContractDepartureConfirmation", true, false)
		check(skip != null and not skip.button_pressed, "departure has a default-off skip checkbox")
		check(dialog.get_ok_button().global_position.x < dialog.get_cancel_button().global_position.x, "confirmation Accept is left of Cancel")
		skip.button_pressed = true
		await dialog_click(dialog, dialog.get_cancel_button())
		check(preview.visible and preview.selected_node() == first_node and state.phase7.revision == revision, "Cancel preserves both the preview selection and Adventure")
		await _click_now(preview.back_button)
		await _preview_settled(town)
		check(not preview.visible and town._content_margin.visible and not town._background_blend.visible
			and town._background.texture == town.GHIT_BACKGROUND and cards(town) == offers, "Back restores the same board and Ghit backdrop")

		offers[other_index].grab_focus()
		await _physical_key(KEY_ENTER)
		await _preview_settled(town)
		check(preview.visible and preview.route_view._contract == other and preview.selected_node() == null, "keyboard opens another biome with a fresh selection")
		await shot("tavern_second_preview_%d" % dimensions.x)
		await _physical_key(KEY_ESCAPE)
		await _preview_settled(town)
		check(not preview.visible and cards(town) == offers, "Escape returns to the same offer controls")
		check(offer_ids(state) == ids and routes(state) == payload and stock_signature(state) == stock
			and state.gold == gold and state.phase7.lives == lives and state.phase7.revision == revision
			and state.phase7.expedition.is_empty() and state.active_contract == null, "all inspections and exits preserve offers and Adventure state")

		CombatEffectIcons.reduced_motion = true
		await _click_now(offers[other_index])
		check(preview.visible and not town._preview_transitioning() and preview.modulate.a == 1
			and town._background_blend.modulate.a == 1 and not town._content_margin.visible, "Reduced Motion settles the scenic preview immediately")
		await _physical_key(KEY_ESCAPE)
		check(not preview.visible and not town._preview_transitioning() and town._content_margin.visible, "Reduced Motion settles Back immediately")
		CombatEffectIcons.reduced_motion = false
		await _click_now(offers[other_index])
		await _preview_settled(town)
		var chosen := other.offer_node.next_nodes[0]
		preview.route_view.node_anchor(chosen.id).grab_focus()
		await _physical_key(KEY_ENTER)
		check(preview.selected_node() == chosen and not preview.accept_button.disabled, "keyboard selects the eligible encounter")
		await _click_now(preview.accept_button)
		dialog = town.get_node_or_null("ContractDepartureConfirmation")
		check(dialog != null, "selected encounter has a departure confirmation")
		if dialog == null:
			quit(1)
			return
		if dimensions.x == 960:
			var remember: CheckBox = dialog.find_child("SkipContractDepartureConfirmation", true, false)
			check(not remember.button_pressed, "cancel did not opt into skipping")
			remember.button_pressed = true
		await dialog_click(dialog, dialog.get_ok_button())
		await screen_settled(game)
		check(game._current_screen != town and state.phase7.revision == revision + 1
			and state.phase7.expedition.get("offer_id", "") == ids[other_index]
			and state.phase7.expedition.get("entered_encounter", "") == chosen.id
			and state.phase7.lives == lives, "Confirm enters the exact encounter once without spending a life")
		await shot("tavern_contract_arrival_%d" % dimensions.x)
	check(state.skip_contract_departure_confirmation and not state.skip_temper_confirmation,
		"affirmative departure remembers only this Adventure's departure opt-out")
	await _click_now(game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	game._on_continue_pressed()
	await screen_settled(game)
	check(state.skip_contract_departure_confirmation, "Resume retains the departure opt-out")
	check(state.flee_encounter(), "leave the opening fight to make Abandon available")
	var combat = game._current_screen
	combat._on_contract_abandon_requested()
	var abandon = combat.get_node_or_null("AbandonContractConfirmation")
	check(abandon != null, "the departure opt-out leaves map abandonment confirmation available")
	if abandon != null:
		abandon.confirmed.emit()
		await screen_settled(game)
		await _verify_next_departure(game, state, true)
	await fresh_town(game)
	check(not state.skip_contract_departure_confirmation and not state.skip_temper_confirmation,
		"fresh Adventure resets every confirmation opt-out")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "prepare next Adventure's tutorial fixture")
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "settle next Adventure's tutorial fixture")
	game._show_adventure_destination()
	await screen_settled(game)
	await _verify_next_departure(game, state, false)
	game.queue_free()
	await process_frame
	if not failed: print("PASS: Tavern scenic preview ", checks, " checks")
	quit(1 if failed else 0)


func _verify_next_departure(game, state, skips_warning: bool) -> void:
	var next_town = game._current_screen
	await press(next_town, "TavernDestination")
	await _click_now(cards(next_town)[0])
	await _preview_settled(next_town)
	var next_preview = next_town._contract_map
	var next_node: ContractRouteNode = state.pending_contract_offers[0].offer_node.next_nodes[0]
	await _click_now(next_preview.route_view.node_anchor(next_node.id))
	await _click_now(next_preview.accept_button)
	var dialog = next_town.get_node_or_null("ContractDepartureConfirmation")
	check((dialog == null) == skips_warning, "departure warning follows this Adventure's preference")
	if dialog != null:
		await dialog_click(dialog, dialog.get_ok_button())
	await screen_settled(game)
	check(state.phase7.expedition.get("entered_encounter", "") == next_node.id, "departure enters the selected node")


func boss_node(offer: ContractDef) -> ContractRouteNode:
	var pending: Array[ContractRouteNode] = [offer.offer_node]
	while not pending.is_empty():
		var node: ContractRouteNode = pending.pop_back()
		if node.node_type == ContractRouteNode.NodeType.BOSS: return node
		pending.append_array(node.next_nodes)
	return null


func _move_to(control: Control) -> void:
	var event := InputEventMouseMotion.new()
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	root.push_input(event, true)
	await process_frame
	await process_frame


func _click_now(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _physical_key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _preview_settled(town) -> void:
	for frame in 360:
		if not town._preview_transitioning():
			await process_frame
			return
		await process_frame
	check(false, "scenic transition settles")


func _advance_fade(fade: Tween, elapsed: float, frame: int, record: bool) -> int:
	if not record:
		fade.custom_step(elapsed)
		return frame
	var count := ceili(elapsed * 20.0)
	for step in count:
		var moving := fade.custom_step(elapsed / count)
		frame += 1
		await shot("tavern_fade_frame_%02d" % frame)
		if not moving: break
	return frame
