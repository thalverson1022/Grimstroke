extends "res://tests/p7_talent_draft_test.gd"
func raw_click(control: Control) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=control.get_global_rect().get_center()
	motion.global_position=motion.position
	root.push_input(motion,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=motion.position
		e.global_position=e.position
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)

func run() -> void:
	var game=load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town=await fresh_town(game)
	var state=root.get_node("BuildState")
	var layer=game._drawer_layer
	var gear=layer.gear_panel
	layer.character.open_drawer()
	await settle()
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		var quiet := true
		for node in layer.character.find_children("*","Control",true,false):
			if not node.tooltip_text.is_empty(): quiet=false
		check(quiet,"all Character descendants have no hover tooltips")
		check(layer.stats_button.tooltip_text.is_empty() and layer.stats_panel.body_font_size==20 and layer.stats_panel.section_font_size==24,"larger Character text and neutral arrow")
		await shot("character_larger_"+str(dimensions.x))
		layer.stats_panel._stats_label.scroll_to_line(maxi(0,layer.stats_panel._stats_label.get_line_count()-1))
		await shot("character_bottom_"+str(dimensions.x))
	layer.character.close_drawer()
	layer.inventory.open_drawer()
	await settle()
	var weapon_id: String=state.equipped_weapon.instance_id
	raw_click(gear._equipped_panel_for_slot(state.equipped_weapon.slot))
	check(state.equipped_weapon==null and town._save_queue.status().pending,"actual unequip starts coalesced confirmed save")
	gear._show_inventory_action_menu(state.inventory[0])
	var menu: PopupMenu=gear._inventory_action_menu
	check(not menu.is_item_disabled(menu.get_item_index(gear.ACTION_EQUIP_ID)) and not menu.is_item_disabled(menu.get_item_index(gear.ACTION_DESTROY_ID)) and menu.is_item_disabled(menu.get_item_index(gear.ACTION_SELL_ID)),"pending save keeps Equip Destroy legal while Sell remains guarded")
	menu.hide()
	gear._on_inventory_action_selected(gear.ACTION_EQUIP_ID)
	gear._unequip_to_inventory_with_animation(GearItem.SlotType.WEAPON)
	check(await town._save_queue.drain(false),"rapid ordinary gear edits drain latest snapshot")
	var loaded=state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status=="loaded" and loaded.equipped_weapon==null and loaded.inventory.size()==1 and loaded.inventory[0].instance_id==weapon_id,"latest unequip reloads without duplication")
	loaded.free()
	SaveSystem.write_fault=func(stage):return stage=="write"
	gear._on_inventory_slot_pressed(state.inventory[0],gear._inventory_button_for_item(state.inventory[0]))
	await settle()
	check(town._save_dirty and state.equipped_weapon!=null,"failed gear save retains latest live equip")
	SaveSystem.write_fault=Callable()
	town._retry_pending_save()
	check(await town._save_queue.drain(false),"ordinary gear save retries safely")
	layer.inventory.close_drawer()
	await settle()
	# Preserve the actual mounted Town -> tutorial -> Town ownership boundary.
	check(state.depart_adventure("tutorial",state.phase7.revision,state.next_adventure_action_id()),"depart tutorial fixture")
	game._show_adventure_destination()
	await screen_settled(game)
	state.current_encounter_index=3
	state.run_phase=state.RunPhase.RESULT
	state.last_fight_won=true
	state.claimed_reward_encounter_indices.append(3)
	check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(),"settle tutorial and broker")
	game._show_adventure_destination()
	await screen_settled(game)
	town=game._current_screen
	town.show_destination("Tavern")
	await settle()
	await point_click(cards(town)[0])
	var preview=town._contract_map
	preview._on_contract_route_node_previewed(preview.preview_contract.offer_node.next_nodes[0])
	await settle()
	await point_click(preview._map_proceed_button)
	await dialog_click(town.get_node("ContractDepartureConfirmation"),town.get_node("ContractDepartureConfirmation").get_ok_button())
	await screen_settled(game)
	var combat=game._current_screen
	var result:=win(state)
	check(state.commit_fight_result(result,state.current_target_monster()),"commit actual contract reward obligation")
	combat._show_enemy_hud_post_fight(result,state.current_target_monster())
	combat._show_victory_banner(result,state.current_target_monster())
	await settle()
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		var dim: Control=combat._victory_overlay.get_node("VictoryClickBlocker")
		check(dim.get_global_rect().position.y==0 and dim.size==combat.size and dim.color==UIColors.RESULT_DIM,"victory dim covers screen behind persistent chrome")
		await shot("victory_top_dim_"+str(dimensions.x))
	await point_click(combat._continue_button)
	for frame in 600:
		await process_frame
		if combat._reward_choice_overlay.visible: break
	check(state.has_pending_reward_choice(),"saved contract gear choices are available")
	combat._finish_reward_choice_reveal()
	await settle()
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		check(combat._reward_choice_overlay._status_label.text.is_empty(),"reward animation has no rolling status")
		check(combat._reward_choice_overlay._skip_button.get_global_rect().end.y+24<combat._fight_button_row.get_global_rect().position.y,"raised reward group clears permanent actions")
		await shot("reward_raised_"+str(dimensions.x))
	var item: GearItem=state.pending_reward_choices[0]
	var id: String=item.instance_id
	var source: Button=combat._reward_choice_reveal_buttons[0]
	var options: Array=state.pending_reward_choices.map(func(g):return g.instance_id)
	var observed: Dictionary={"frame":0}
	SaveSystem.write_fault=func(stage):
		if stage=="write": observed.frame=Engine.get_frames_drawn();return true
		return false
	var frame_before: int=Engine.get_frames_drawn()
	var start: int=Time.get_ticks_usec()
	combat._on_reward_choice_pressed(item,source)
	print("REWARD_ACK_CALLBACK_US=",Time.get_ticks_usec()-start)
	check(combat._reward_continue_busy and source.disabled and state.pending_reward_choices.map(func(g):return g.instance_id)==options,"acknowledgement is immediate before durable grant")
	combat._on_reward_choice_pressed(item,source)
	combat._on_reward_choice_skip_pressed()
	for frame in 180:
		await process_frame
		if not combat._reward_continue_busy: break
	check(observed.frame>frame_before,"acknowledgement paints before synchronous save begins")
	check(state.pending_reward_choices.map(func(g):return g.instance_id)==options and game.get_node_or_null("GearItemFlight")==null,"failed save keeps exact options and emits no item flight")
	SaveSystem.write_fault=Callable()
	combat._on_reward_choice_pressed(item,source)
	var flight: Control
	for frame in 180:
		await process_frame
		flight=game.get_node_or_null("GearItemFlight")
		if flight!=null:break
	check(flight!=null and flight.is_visible_in_tree() and flight.get_meta("item_id")==id and state.inventory.any(func(g):return g.instance_id==id),"successful durable grant flies current owned identity above closed drawer")
	if flight==null:
		quit(1)
		return
	var tween: Tween=flight.get_meta("gear_flight_tween")
	tween.pause()
	tween.custom_step(0.1)
	check(flight.get_meta("to_rect").is_equal_approx(layer.inventory_button.get_global_rect()),"closed drawer flight targets visible Inventory arrow")
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		await shot("gear_reward_flight_"+str(dimensions.x))
	tween.custom_step(0.14)
	check(flight.get_global_rect().end.x<=game.get_global_rect().end.x+1,"shrunk arrow endpoint stays inside screen")
	tween.play()
	for frame in 180:
		await process_frame
		if not combat._reward_continue_busy:break
	check(state.inventory.filter(func(g):return g.instance_id==id).size()==1,"duplicate inputs cannot grant gear twice")
	check(observed.frame>frame_before,"acknowledgement was drawn before failing disk write")
	# A second real reward verifies the visible open-drawer item-slot target.
	check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]),"enter next actual encounter for open target")
	check(state.commit_fight_result(win(state),state.current_target_monster()) and state.claim_current_reward(),"commit next exact reward obligation")
	combat._show_reward_choice_overlay()
	combat._finish_reward_choice_reveal()
	layer.inventory.open_drawer()
	await settle()
	item=state.pending_reward_choices[0]
	id=item.instance_id
	source=combat._reward_choice_reveal_buttons[0]
	combat._on_reward_choice_pressed(item,source)
	flight=null
	for frame in 180:
		await process_frame
		flight=game.get_node_or_null("GearItemFlight")
		if flight!=null:break
	check(flight!=null and flight.is_visible_in_tree(),"open-drawer committed reward starts visible flight")
	if flight==null:
		quit(1)
		return
	var owned: GearItem
	for current in state.inventory:
		if current.instance_id==id:owned=current
	check(owned!=null and flight.get_meta("to_rect").is_equal_approx(gear._inventory_button_for_item(owned).get_global_rect()),"open flight resolves current owned slot by persistent identity")
	tween=flight.get_meta("gear_flight_tween")
	tween.pause()
	tween.custom_step(0.1)
	await shot("gear_reward_flight_open_960")
	tween.play()
	await create_timer(0.5).timeout
	check(game.get_node_or_null("GearItemFlight")==null,"flight owner cleans up without lingering ghosts")
	print("REWARD_DURABLE_COMMIT_US=",combat.get_meta("reward_choice_commit_us",-1))
	print("Followup feedback: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
