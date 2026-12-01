extends "res://tests/p7_contract_cards_test.gd"
const ACCEPT_COPY := "Are you ready? Once you leave you can only return to town at the cost of 1 life."
const FLEE_COPY := "The coward's way out. This will cost you 1 life. Are you sure you want to runaway?"

func edge(control: Control, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = control.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)
	await process_frame

func dialog_keyboard(dialog: Window) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_TAB
		event.physical_keycode = KEY_TAB
		event.pressed = down
		dialog.push_input(event,true)
		await process_frame

func dialog_click(dialog: Window, button: Button) -> void:
	var pointer := InputEventMouseMotion.new()
	pointer.position = Vector2(dialog.position) + button.get_global_transform_with_canvas() * (button.size * 0.5)
	pointer.global_position = pointer.position
	root.push_input(pointer,true)
	await process_frame
	var events: Array[int] = [0,0,0]
	button.button_down.connect(func(): events[0] += 1)
	button.button_up.connect(func(): events[1] += 1)
	button.pressed.connect(func(): events[2] += 1)
	var label := button.text
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pointer.position
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	print("NATIVE_POINTER ",label," down/up/pressed=",events)
	check(events[2] == 1, "native pointer press/release activates " + label)

func win(state) -> CombatResolver.CombatResult:
	state.rotation.assign(state.unlocked_skills().slice(0,1))
	state.set_locked(true)
	var result := CombatResolver.CombatResult.new()
	result.is_win = true
	result.duration_ms = state.current_target_duration_ms()
	result.total_damage = state.current_target_monster().hp
	return result

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated followup profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		await fresh_town(game)
		check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "tutorial fixture")
		state.current_encounter_index = 2
		state.tavern_map_choice_made = true
		game._show_adventure_destination()
		await screen_settled(game)
		var combat = game._current_screen
		var result := win(state)
		check(state.commit_fight_result(result,state.current_target_monster()), "durable Bouncer victory")
		combat._show_victory_banner(result,state.current_target_monster())
		await settle()
		var gear = game._drawer_layer.gear_panel
		game._drawer_layer.inventory.open_drawer()
		await settle()
		check(state.claim_current_reward(), "fresh Hood goes to backpack")
		await process_frame
		var item_id: String = state.inventory[0].instance_id
		var slot: Button = gear._inventory_button_for_item(state.inventory[0])
		var control_id: int = slot.get_instance_id()
		await edge(slot,true)
		check(state.continue_after_win(), "actual continuation commits during first held click")
		await process_frame
		check(is_instance_id_valid(control_id) and gear._inventory_button_for_item(state.inventory[0]) == slot, "pressed item Control survives detached Resource replacement")
		await edge(slot,false)
		check(state.equipped_helm != null and state.equipped_helm.instance_id == item_id and not state.inventory.any(func(item): return item.instance_id == item_id), "first release equips freshly claimed Bouncer Hood without menu priming")
		await settle()
		await shot("bouncer_first_click_equipped_"+str(dimensions.x))
		check(SaveSystem.save_run(state), "persist the equipped build through the normal save API")
		check(SaveSystem.load_run_result(state).status == "loaded" and state.equipped_helm != null and state.equipped_helm.instance_id == item_id, "first click persists through explicit save and reload")
		for card in gear._inventory_grid.get_children(): check(card.get_node_or_null("SlotBevel") != null, "every backpack slot has shared bevel")
		game._drawer_layer.inventory.close_drawer()
		await settle()
		# Complete the last tutorial checkpoint; the tested Hood remains equipped.
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.append(3)
		check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "complete tutorial and reach real offers")
		game._show_adventure_destination()
		await screen_settled(game)
		var town = game._current_screen
		town.navigate_destination("Tavern")
		await settle()
		for card in cards(town): check(not card.has_focus() and card.focus_mode == Control.FOCUS_ALL, "offer starts neutral and remains keyboard focusable")
		check(town._back.tooltip_text.is_empty(), "Leave has no tooltip")
		await shot("offers_neutral_"+str(dimensions.x))
		await point_click(game._settings_menu_layer._navigation_buttons["abandon"])
		check(town._abandon_dialog.visible and town._abandon_dialog.gui_get_focus_owner() == null, "Abandon Run shares neutral confirmation behavior")
		await shot("abandon_reference_"+str(dimensions.x))
		await dialog_click(town._abandon_dialog,town._abandon_dialog.get_cancel_button())
		check(not town._abandon_dialog.visible and state.can_visit_town(), "native Abandon Cancel preserves Adventure")
		await point_click(cards(town)[0])
		var preview = town._contract_map
		preview._on_contract_route_node_previewed(preview.preview_contract.offer_node.next_nodes[0])
		await settle()
		check(preview._map_proceed_button.tooltip_text.is_empty(), "selected Accept has no tooltip")
		await point_click(preview._map_proceed_button)
		var dialog = town.get_node("ContractDepartureConfirmation")
		check(dialog.dialog_text == ACCEPT_COPY and dialog.get_ok_button().text == "Accept" and dialog.get_cancel_button().text == "Cancel", "exact Accept confirmation copy and labels")
		check(dialog.gui_get_focus_owner() == null, "Accept has no unsolicited initial focus")
		check(dialog.size.x <= 480 and dialog.size.y <= 180, "native confirmation stays compact")
		check(dialog.get_label().get_theme_font("font") == town._abandon_dialog.get_label().get_theme_font("font"), "confirmation uses Abandon Run typography")
		await shot("accept_compact_"+str(dimensions.x))
		await dialog_keyboard(dialog)
		check(dialog.gui_get_focus_owner() is Button, "Tab deliberately focuses a confirmation button")
		await dialog_click(dialog,dialog.get_cancel_button())
		await settle()
		check(town.get_node_or_null("ContractDepartureConfirmation") == null and state.can_visit_town(), "native pointer Cancel closes without departure")
		await point_click(preview._map_proceed_button)
		dialog = town.get_node("ContractDepartureConfirmation")
		var revision: int = state.phase7.revision
		await dialog_click(dialog,dialog.get_ok_button())
		for frame in 240:
			await process_frame
			combat = game._current_screen
			if combat.has_method("preparation_presentation_ready") and combat._combat_stage.player_run_in_count == 1: break
		var stage = combat._combat_stage
		check(stage.player_run_in_count == 1 and stage.player_actor_anchor.visible, "Town accept handoff starts first player run-in once")
		await create_timer(0.55).timeout
		check(stage.player_actor_anchor.position != stage._player_base_position, "player is visibly moving after completed screen fade")
		await shot("first_contract_run_in_"+str(dimensions.x))
		await create_timer(stage.last_player_run_in_duration_sec + 0.1).timeout
		check(stage.player_actor_anchor.visible and stage.player_actor_anchor.position.is_equal_approx(stage._player_base_position), "first entrance settles visible at combat position")
		check(state.phase7.revision == revision+1, "entrance animation adds no save or gameplay mutation")
		state.build_changed.emit()
		await settle()
		check(stage.player_run_in_count == 1 and stage.player_actor_anchor.visible, "ordinary build refresh does not replay or hide entrance")
		await shot("first_contract_ready_"+str(dimensions.x))
		await point_click(combat._flee_button)
		dialog = combat.get_node("FleeConfirmation")
		check(dialog.dialog_text == FLEE_COPY and dialog.get_ok_button().text == "Flee" and dialog.get_cancel_button().text == "Cancel" and dialog.gui_get_focus_owner() == null, "exact neutral Flee confirmation")
		await shot("flee_compact_"+str(dimensions.x))
		await dialog_click(dialog,dialog.get_cancel_button())
		await settle()
		check(combat.get_node_or_null("FleeConfirmation") == null and state.phase7.lives == 3, "native Flee Cancel preserves lives")
		# Production result/reward APIs walk until the first normal gear choice.
		for encounter in 10:
			result = win(state)
			check(state.commit_fight_result(result,state.current_target_monster()) and state.claim_current_reward(), "settle contract reward through durable APIs")
			if state.has_pending_reward_choice(): break
			check(state.continue_after_win(), "advance to next contract encounter")
			check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "enter next actual route node")
		check(state.has_pending_reward_choice(), "contract grants exact saved gear options")
		combat._show_reward_choice_overlay()
		combat._finish_reward_choice_reveal()
		game._drawer_layer.inventory.close_drawer()
		await settle()
		var options: Control = combat._reward_choice_overlay.options_container()
		var closed_rect := options.get_global_rect()
		var shell = options.get_parent().get_parent()
		check(shell.get_theme_stylebox("panel") is StyleBoxEmpty, "large reward window removed")
		check(combat._reward_choice_overlay._skip_button.get_global_rect().end.y + 8 <= combat._fight_button_row.get_global_rect().position.y, "reward actions clear permanent Fight Flee row")
		for card in options.get_children():
			check(card.size == Vector2(88,88) and card.get_node("Icon").size == Vector2(64,64) and card.get_node_or_null("SlotBevel") != null, "compact reward card uses inset art and Shop bevel")
		await shot("reward_centered_"+str(dimensions.x))
		game._drawer_layer.inventory.open_drawer()
		await settle()
		check(options.get_global_rect().is_equal_approx(closed_rect), "reward options remain fixed when Inventory opens")
		check(options.get_global_rect().end.x < game._drawer_layer.inventory.get_global_rect().position.x, "compact rewards clear Inventory")
		await shot("reward_inventory_"+str(dimensions.x))
	# A cold preparation mount respects reduced motion, while a result mount
	# never replays entry. Both remain read-only presentation boundaries.
	check(state.choose_pending_reward_gear(state.pending_reward_choices[0]), "settle the exact pending reward before reduced-motion continuation")
	if state._is_terminal_contract_victory_pending():
		check(state.complete_expedition_to_town(), "complete contract for reduced-motion fixture")
		var offer: ContractDef = state.pending_contract_offers[0]
		check(state.accept_adventure_offer(state.contract_offer_key(offer),offer.offer_node.next_nodes[0].id,state.phase7.revision,state.next_adventure_action_id()), "commit exact reduced-motion entry")
	else:
		check(state.continue_after_win(), "continue claimed contract reward")
		check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "commit next preparation for reduced-motion mount")
	CombatEffectIcons.reduced_motion = true
	var saved_revision: int = state.phase7.revision
	game._show_adventure_destination()
	await screen_settled(game)
	var reduced = game._current_screen
	check(reduced._combat_stage.player_run_in_count == 1 and reduced._combat_stage.player_actor_anchor.visible and reduced._combat_stage.player_actor_anchor.position.is_equal_approx(reduced._combat_stage._player_base_position), "reduced-motion preparation settles Rogue immediately visible")
	check(state.phase7.revision == saved_revision, "cold preparation presentation performs no save")
	await shot("first_contract_reduced_960")
	check(state.commit_fight_result(win(state),state.current_target_monster()), "commit result before resume presentation")
	saved_revision = state.phase7.revision
	game._show_adventure_destination()
	await screen_settled(game)
	check(game._current_screen._combat_stage.player_run_in_count == 0 and state.phase7.revision == saved_revision, "result resume does not replay entry or mutate state")
	CombatEffectIcons.reduced_motion = false
	print("November23 UI followup: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
