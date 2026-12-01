extends "res://tests/p7_persistent_drawers_test.gd"
## Actual combat claim hooks plus presenter lifetime; disposable P7 runner only.
func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	var state = root.get_node("BuildState")
	var layer = game._drawer_layer
	var menu = game._settings_menu_layer
	check(not menu._talent_attention.visible and not layer._gear_attention.visible, "title has no reward cues")
	game._on_new_game_pressed(988771)
	await settle()
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	var town = game._current_screen
	town.navigate_destination("Tavern")
	await settle()
	town._on_tavern_enter()
	await settle()
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await settle()
	# Real fixed reward claim: Drunk Buddy grants Lucky Coin.
	state.current_encounter_index = 1
	state.run_phase = state.RunPhase.RESULT
	state.run_outcome = state.RunOutcome.FIGHT_WIN
	state.last_fight_won = true
	combat._on_continue_pressed()
	check(state.has_claimed_current_reward() and layer._unseen_gear_reward, "actual fixed gear claim marks closed inventory unseen")
	await settle()
	# Add an actual available point; star is model-derived, opening never acknowledges it.
	state.add_talent_points(1)
	state.build_changed.emit()
	await settle()
	check(menu._talent_attention.visible, "unspent reward points glow on enabled star")
	var dialog := AcceptDialog.new()
	game.add_child(dialog)
	dialog.popup_centered()
	await settle()
	check(layer.inventory_button.disabled and not layer._gear_attention.visible and not menu._talent_attention.visible and layer._external_gear_modal(), "registered native modal suppresses cues and gear interaction")
	dialog.hide()
	game.remove_child(dialog)
	game.add_child(dialog)
	dialog.popup_centered()
	await settle()
	check(layer.inventory_button.disabled and layer._modal_windows.count(dialog) == 1, "reentered native modal registers exactly once")
	dialog.hide()
	dialog.queue_free()
	await settle()
	check(layer._gear_attention.visible and menu._talent_attention.visible, "removing native modal restores pending cues")
	var gear_popup = layer.gear_panel._inventory_action_menu
	gear_popup.add_item("Synthetic inspect")
	gear_popup.popup(Rect2i(400, 250, 150, 100))
	await settle()
	check(layer.inventory_button.disabled and not layer._external_gear_modal(), "gear popup blocks handles but is excluded from its own external guard")
	gear_popup.hide()
	await settle()
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		check(layer._gear_attention.visible, "closed inventory gear cue remains visible")
		await shot("reward_attention_" + str(dimensions.x))
	await click(layer.inventory_button)
	check(not layer._unseen_gear_reward and not layer._gear_attention.visible, "opening inventory acknowledges gear reward")
	await click(layer.inventory_button)
	check(not layer._gear_attention.visible, "closing inspected inventory does not relight")
	# Equip and build edits cannot manufacture reward attention.
	if not state.inventory.is_empty(): state.equip(state.inventory[0])
	await settle()
	check(not layer._unseen_gear_reward, "ordinary equip never marks reward")
	await click(menu._navigation_buttons["talents"])
	check(menu._talent_attention.visible, "opening Talents retains unspent-point cue")
	var ranked = combat._talent_overlay._talent_panel._ranked_view
	for action in ranked.actions:
		if str(action).begins_with("buy:"):
			var talent = RankedBuild._talent(state.ranked_build.primary_tree(), str(action).trim_prefix("buy:"))
			if talent != null and ranked.reason(talent, "buy") == "":
				await click(ranked.actions[action])
				break
	check(state.ranked_build.unspent_points() == 0 and not menu._talent_attention.visible, "spending last point clears star glow")
	await click(menu._navigation_buttons["talents"])
	# Choice hook: a failed full-inventory claim leaves the cue clear.
	state.inventory.clear()
	for i in state.INVENTORY_CAPACITY:
		state.inventory.append(load("res://data/gear/crude_dagger.tres").duplicate(true))
	var choice = load("res://data/gear/crude_dagger.tres").duplicate(true)
	state.pending_reward_choices.assign([choice])
	combat._reward_continue_busy = false
	combat._on_reward_choice_pressed(choice)
	check(not layer._unseen_gear_reward and state.has_pending_reward_choice(), "full-inventory failed choice has no cue")
	combat._on_reward_choice_skip_pressed()
	await settle()
	check(not layer._unseen_gear_reward and not state.has_pending_reward_choice(), "declining gear never marks reward")
	state.pending_reward_choices.assign([choice])
	state.inventory.clear()
	combat._on_reward_choice_pressed(choice)
	check(layer._unseen_gear_reward and not state.has_pending_reward_choice(), "successful actual choice marks reward")
	await settle()
	# Context/lock suppression retains attention until the player can inspect.
	state.add_talent_points(1)
	combat._playback_active = true
	await settle()
	check(menu._navigation_buttons["talents"].disabled and not menu._talent_attention.visible, "disabled playback star suppresses glow")
	combat._playback_active = false
	await settle()
	check(menu._talent_attention.visible, "result re-enables unspent-point glow")
	layer.bind_screen(combat)
	check(layer._unseen_gear_reward, "same-run screen bind preserves unseen reward")
	state.phase7.run_id = "synthetic-new-run"
	layer.bind_screen(combat)
	check(not layer._unseen_gear_reward and not layer._gear_attention.visible, "new run clears gear attention")
	game._show_training_room()
	await settle()
	check(not menu._talent_attention.visible and not layer._gear_attention.visible, "Practice suppresses Adventure reward cues despite unspent points")
	state.is_test_mode = true
	await settle()
	check(not menu._talent_attention.visible, "test mode never glows for Adventure points")
	game.queue_free()
	await process_frame
	print("PASS reward attention: ", checks, " checks")
	quit(1 if failed else 0)
