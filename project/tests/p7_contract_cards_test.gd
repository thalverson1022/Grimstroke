extends "res://tests/p7_ghit_story_test.gd"
## Original illustrated cards with Town reservation semantics. Isolated runner only.

func cards(town) -> Array[Node]:
	return town._body.find_children("ContractOfferCard*", "Button", true, false)

func boss_reward(offer: ContractDef) -> EncounterReward:
	var waiting: Array[ContractRouteNode] = [offer.offer_node]
	var seen: Array[String] = []
	while not waiting.is_empty():
		var node := waiting.pop_front() as ContractRouteNode
		if node == null or node.id in seen: continue
		seen.append(node.id)
		if node.node_type == ContractRouteNode.NodeType.BOSS: return node.reward
		waiting.append_array(node.next_nodes)
	return null

func routes(state) -> String:
	return JSON.stringify(state.pending_contract_offers.map(func(offer): return offer.generated_route_state()))

func badge(card, badge_name: String) -> Label:
	return card.find_child(badge_name, true, false).find_child("ContractRewardAmount", true, false)

func point_click(control: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = control.get_global_rect().get_center()
	motion.global_position = motion.position
	root.push_input(motion, true)
	await process_frame
	await click(control)

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "contract menu profiles isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		await fresh_town(game)
		check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "prepare tutorial")
		state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.append(state.current_encounter_index)
		check(state.complete_expedition_to_town(), "prepare completed tutorial")
		await settle()
		check(state.acknowledge_ghit_introduction(), "prepare acknowledged broker")
		game._show_adventure_destination()
		await ghit_settled(game)
		var town = game._current_screen
		town.show_destination("Tavern")
		await settle()
		var ids := offer_ids(state)
		var payload := routes(state)
		var gold: int = state.gold
		var stock := stock_signature(state)
		var revision: int = state.phase7.revision
		var current := cards(town)
		check(current.size() == 3 and town._background.texture == town.GHIT_BACKGROUND and town._main_panel.size.x <= 640 and town._main_panel.size.y < town.size.y * 0.7, "compact centered contract window exposes Ghit landscape")
		check(town._back.text == "Back" and town._back.size.x < 120, "Back fits its text")
		for i in current.size():
			var card := current[i] as Button
			var offer = state.pending_contract_offers[i]
			var reward := boss_reward(offer)
			check(card.get_meta("offer_id") == ids[i] and card.find_child("ContractBossNameLabel",true,false).text == offer.target_display_name and card.find_child("ContractLocationLabel",true,false).text == "Location: " + offer.selected_biome, "parchment card retains exact boss and biome")
			check(badge(card,"ContractGearReward").text == "x %d" % reward.generated_gear_choice_count and badge(card,"ContractTalentReward").text == "x %d" % reward.talent_points and badge(card,"ContractGoldReward").text == "%dg" % reward.gold_amount, "badges retain exact reward data")
			check(card.find_child("ContractBossNameLabel",true,false).get_theme_font_size("font_size") == 24 and card.find_child("ContractLocationLabel",true,false).get_theme_font_size("font_size") == 18, "cards use existing menu font sizes")
			fits(card,"compact contract card")
		await shot("contract_menu_" + str(dimensions.x))
		await point_click(current[0])
		var preview = town._contract_map
		check(preview.is_visible_in_tree() and preview.preview_contract == state.pending_contract_offers[0] and preview._map_node_buttons.size() > 0 and preview._map_node_buttons.all(func(button): return button.disabled), "card opens existing exact route visuals in read-only preview")
		check(state.phase7.revision == revision and state.phase7.reserved_offer_id == "" and state.phase7.expedition.is_empty() and state.active_contract == null and routes(state) == payload, "preview never reserves regenerates or departs")
		preview._on_map_proceed_pressed()
		preview._on_tavern_node_previewed(0)
		preview._on_contract_route_node_previewed(preview.preview_contract.offer_node)
		check(state.phase7.revision == revision and state.active_contract == null and preview._pending_contract_route_node == null and preview._tavern_preview_index == -1 and not preview._map_proceed_button.visible, "stale node and Proceed handlers cannot mutate previewed offer")
		fits(town._preview_reserve,"preview Reserve")
		fits(town._preview_leave,"preview Leave")
		check(town._preview_leave.disabled, "Leave requires explicit reservation")
		for button in [town._preview_reserve, town._preview_leave]:
			check(not button.clip_text and button.size.x >= button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x + button.get_theme_stylebox("normal").get_minimum_size().x - 1, "preview action fits its full text")
		await shot("contract_route_preview_" + str(dimensions.x))
		await point_click(game._settings_menu_layer._navigation_buttons["talents"])
		check(town._talents.is_visible_in_tree() and preview.visible and town._talents.get_index() > preview.get_index() and town._talents.z_index > preview.z_index + 20, "top star presents Talents above route preview")
		await shot("contract_preview_talents_" + str(dimensions.x))
		await key("ui_cancel")
		check(not town._talents.visible and preview.visible and town.destination == "Tavern", "Escape returns from Talents to original route preview")
		await key("ui_cancel")
		check(not preview.visible and town.destination == "Tavern", "next Escape returns from route preview to offers")
		await point_click(cards(town)[0])
		SaveSystem.write_fault = func(stage): return stage == "write"
		await point_click(town._preview_reserve)
		check(state.phase7.reserved_offer_id == "" and state.phase7.revision == revision and preview.visible and preview._map_story_label.text.contains("Could not reserve"), "failed reservation preserves retryable preview and committed state")
		SaveSystem.write_fault = Callable()
		await point_click(town._preview_reserve)
		check(state.phase7.reserved_offer_id == ids[0] and state.phase7.revision == revision + 1 and preview.visible and not UI_MOTION.active(preview) and town._preview_reserve.disabled and not town._preview_leave.disabled, "reservation saves once and keeps preview open with Leave enabled")
		town._reserve_preview()
		check(state.phase7.revision == revision + 1 and state.phase7.expedition.is_empty(), "duplicate Reserve never resaves or departs")
		preview.close_offer_preview()
		var fade: Tween = preview.get_meta("ui_motion_tween")
		fade.custom_step(0.10)
		town._leave_for_contract()
		town.navigate_destination("Road")
		town._show_talents()
		check(preview.visible and preview.modulate.a > 0 and preview.modulate.a < 1 and state.phase7.expedition.is_empty() and state.phase7.revision == revision + 1 and town.destination == "Tavern" and not town._talents.visible, "preview fade shields Leave navigation and Talents without click-through")
		await shot("contract_preview_fade_" + str(dimensions.x))
		await settle()
		check(not preview.visible and town.destination == "Tavern", "preview fade returns to compact offers")
		current = cards(town)
		check(not current[0].disabled and current[0].find_child("ContractReservedLabel",true,false).is_visible_in_tree(), "reserved card remains previewable with discernible state")
		await shot("contract_menu_reserved_" + str(dimensions.x))
		await point_click(town._back)
		await press(town,"RoadDestination")
		check(cards(town).is_empty() and text_button(town,"Leave for Contract") == null and town._body.find_children("*","Label",true,false).any(func(label): return label.text.contains("Mountain")), "Road is exclusively the Mountain Road shell")
		await shot("mountain_road_" + str(dimensions.x))
		await point_click(town._back)
		await press(town,"TavernDestination")
		await point_click(game._settings_menu_layer._navigation_buttons["save"])
		await screen_settled(game)
		game._on_continue_pressed()
		await screen_settled(game)
		town = game._current_screen
		town.show_destination("Tavern")
		await settle()
		check(state.phase7.reserved_offer_id == ids[0] and offer_ids(state) == ids and routes(state) == payload and state.active_contract == null, "Save Quit preserves exact reservation and offers without departure")
		await point_click(cards(town)[1])
		preview = town._contract_map
		check(town._preview_leave.disabled and state.phase7.reserved_offer_id == ids[0], "previewing another offer cannot leave on a different reservation")
		await point_click(town._preview_reserve)
		check(state.phase7.reserved_offer_id == ids[1] and not town._preview_leave.disabled and state.phase7.expedition.is_empty(), "explicit reservation switches to previewed exact offer")
		revision = state.phase7.revision
		SaveSystem.write_fault = func(stage): return stage == "write"
		await point_click(town._preview_leave)
		check(preview.visible and not town._leaving and state.phase7.expedition.is_empty() and state.phase7.revision == revision and preview._map_story_label.text.contains("Departure was not saved"), "failed departure retains preview reservation and retry control")
		SaveSystem.write_fault = Callable()
		town._preview_leave.pressed.connect(town._leave_for_contract)
		await point_click(town._preview_leave)
		await screen_settled(game)
		check(state.phase7.expedition.get("kind","") == "contract" and state.phase7.expedition.get("offer_id","") == ids[1] and state.contract_offer_key(state.active_contract) == ids[1] and state.phase7.revision == revision + 1, "Leave commits selected reservation once directly from contract preview")
		check(offer_ids(state) == ids and routes(state) == payload and stock_signature(state) == stock and state.gold == gold, "preview reserve and leave preserve exact offers routes stock and wallet")
		var combat = game._current_screen
		check(not combat._playback_active and state.run_phase == state.RunPhase.CONTRACT_ROUTE and combat._map_overlay.preview_contract == null, "departure enters normal route map without starting a fight or retaining read-only mode")
		await shot("departed_contract_route_" + str(dimensions.x))
	game.queue_free()
	await process_frame
	if not failed: print("PASS: compact contract menu ",checks," checks")
	quit(1 if failed else 0)
