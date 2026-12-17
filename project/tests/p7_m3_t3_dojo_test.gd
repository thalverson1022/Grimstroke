extends "res://tests/p7_memory_gameplay_test.gd"

func allocate_test_ranks(state) -> void:
	var model: RankedBuild = state.ranked_build
	var ranks := {"talent.bladedancer.wet_stone":3}
	if model.secondary_tree() != null:
		for talent in model.secondary_tree().talents:
			if talent.required_tree_points == 0 and talent.prerequisite_ids.is_empty() and not talent.get_meta("display_only",false):
				ranks[talent.id] = 1
				break
	check(model.configure(model.primary_tree(),model.secondary_tree(),model.budget(),ranks), "allocate legal fixture ranks")
	state.rotation.assign(state.unlocked_skills())
	state.build_changed.emit()

func open_dojo(town) -> void:
	await click(town.find_child("WeaponMasterDestination",true,false))
	check(town.destination == "Weapon Master", "entered Dojo from town menu")
	for beat in 2:
		if not town._dojo_story._proceed_button.visible: break
		await click(town._dojo_story._proceed_button)

func confirm_by_pointer(dialog: ConfirmationDialog) -> void:
	var button := dialog.get_ok_button()
	var position := Vector2(dialog.position) + button.get_global_transform_with_canvas() * (button.size * 0.5)
	var pointer := InputEventMouseMotion.new()
	pointer.position = position
	pointer.global_position = position
	root.push_input(pointer,true)
	await process_frame
	var pressed_signals := [0]
	button.pressed.connect(func(): pressed_signals[0] += 1)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.global_position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame
	check(pressed_signals[0] == 1, "pointer activates Respec exactly once")


func check_receipt(state, gold: int, count: int, expected_fee: int) -> void:
	check(state.gold == gold and state.phase7.paid_respec_count == count and state.dojo_respec_fee() == expected_fee, "wallet and next fee after paid respec %d" % count)
	check(state.ranked_build.points_spent() == 0 and state.ranked_build.unspent_points() == state.earned_talent_points, "all allocated points refunded")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town = await fresh_town(game)
	var state = root.get_node("BuildState")
	await open_dojo(town)
	check(town._dojo_respec_button.disabled and town._dojo_respec_button.tooltip_text.contains("tutorial"), "paid service unavailable before tutorial completion")
	check(not state.commit_dojo_respec("Weapon Master",0,state.phase7.revision,state.next_adventure_action_id()), "state rejects paid tutorial respec")
	check(state.depart_adventure("tutorial",state.phase7.revision,state.next_adventure_action_id()), "enter tutorial")
	check(not state.commit_dojo_respec("Weapon Master",0,state.phase7.revision,state.next_adventure_action_id()), "no Dojo service while committed to expedition")
	game._show_adventure_destination()
	await screen_settled(game)
	for index in RunFlow.tavern_encounter_count():
		check(state.choose_current_tavern_encounter(), "enter tutorial fight " + str(index))
		win_current(state)
		if index + 1 == RunFlow.tavern_encounter_count():
			check(state.complete_expedition_to_town(), "complete tutorial through production transaction")
		else:
			check(state.continue_after_win(), "continue tutorial")
	check(state.acknowledge_ghit_introduction(), "acknowledge Ghit")
	var offer: ContractDef = state.pending_contract_offers[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer),offer.offer_node.next_nodes[0].id,state.phase7.revision,state.next_adventure_action_id()), "start first contract")
	var completed := false
	for step in 20:
		var terminal: bool = state.current_route_node.next_nodes.is_empty()
		win_current(state)
		if terminal:
			completed = state.complete_expedition_to_town()
			break
		check(state.continue_after_win(), "clear contract route node")
		check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "enter next encounter")
	check(completed and state.needs_secondary_subclass_choice(), "first contract earns pending secondary choices")
	game._show_adventure_destination()
	await screen_settled(game)
	town = game._current_screen
	var pair: Array = state.secondary_subclass_offer_ids.duplicate()
	var primary: String = state.ranked_build.primary_tree().id
	var budget: int = state.earned_talent_points
	var weapon: String = state.equipped_weapon.instance_id
	var bag: Array = state.inventory.map(func(item): return item.instance_id)
	state.gold = 450
	allocate_test_ranks(state)
	await open_dojo(town)
	check(town._dojo_respec_button.text == "Respec" and town._dojo_respec_button.find_child("PriceLabel",true,false).text == "Free" and not town._dojo_respec_button.disabled, "first quote is free")
	check(not state.commit_dojo_respec("Shop",0,state.phase7.revision,state.next_adventure_action_id()), "wrong destination cannot charge")
	check(not state.commit_dojo_respec("Weapon Master",1,state.phase7.revision,state.next_adventure_action_id()), "wrong quoted fee cannot charge")
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		fits(town._dojo_respec_button,"Dojo button")
		var train: Button = town.find_child("DojoTraining",true,false)
		var train_rect := train.get_global_rect()
		var respec_rect: Rect2 = town._dojo_respec_button.get_global_rect()
		check(train_rect.end.x < respec_rect.position.x and is_equal_approx(train_rect.position.y,respec_rect.position.y), "Train and Respec are aligned side by side")
		check(town._dojo_respec_button.find_child("GoldIcon",true,false).is_visible_in_tree(), "Shop gold icon is visible in the price pill")
		await shot("dojo_" + str(dimensions.x))
		await click(town._dojo_respec_button)
		var dialog: ConfirmationDialog = town._dojo_confirmation
		check(is_instance_valid(dialog), "pointer opens Dojo confirmation")
		check(dialog.dialog_text.contains("free Dojo respec") and dialog.dialog_text.contains("all 3 allocated talent points"), "confirmation states fee and refund scope")
		await shot("dojo_confirmation_" + str(dimensions.x))
		dialog.canceled.emit()
		dialog.confirmed.emit()
		await settle()
		check(state.gold == 450 and state.ranked_build.points_spent() == 3 and state.phase7.paid_respec_count == 0 and no_generations(), "cancel and stale canceled signal leave state untouched")
	await click(town._dojo_respec_button)
	var stale: ConfirmationDialog = town._dojo_confirmation
	state.build_changed.emit()
	stale.confirmed.emit()
	await settle()
	check(state.gold == 450 and state.ranked_build.points_spent() == 3 and state.phase7.paid_respec_count == 0, "revision change invalidates displayed offer")
	var prior_lives: int = state.phase7.lives
	state.phase7.lives = -1
	check(not state.commit_dojo_respec("Weapon Master",0,state.phase7.revision,state.next_adventure_action_id()), "invalid detached candidate is rejected")
	check(state.gold == 450 and state.ranked_build.points_spent() == 3 and state.phase7.paid_respec_count == 0, "validation failure does not partially refund or charge")
	state.phase7.lives = prior_lives
	var previous_queue: Array = state.rotation.map(func(skill): return skill.id)
	var first_revision: int = state.phase7.revision
	var first_action: String = state.next_adventure_action_id()
	state.gold = 0
	town._refresh_dojo_respec()
	await click(town._dojo_respec_button)
	await confirm_by_pointer(town._dojo_confirmation)
	check_receipt(state,0,0,60)
	check(state.phase7.free_dojo_respec_used, "free respec allowance consumed")
	check(not state.commit_dojo_respec("Weapon Master",0,first_revision,first_action), "same receipt cannot charge twice")
	check(state.secondary_subclass_offer_ids == pair and state.needs_secondary_subclass_choice(), "first respec preserves pending secondary choices")
	var unlocked: Array = state.unlocked_skills().map(func(skill): return skill.id)
	check(state.rotation.map(func(skill): return skill.id) == previous_queue.filter(func(id): return id in unlocked) and state.rotation.size() < previous_queue.size(), "prune locked skills while retaining order")
	check(town._dojo_respec_button.disabled and town._dojo_respec_button.tooltip_text.contains("Allocate"), "zero allocated points disables price action")
	check(not state.commit_dojo_respec("Weapon Master",60,state.phase7.revision,state.next_adventure_action_id()), "zero points cannot charge")
	var secondary: SubclassTree = state.secondary_subclass_choices()[0]
	check(state.choose_secondary_tree(secondary), "claim earned secondary")
	allocate_test_ranks(state)
	await settle()
	check(state.ranked_build.tree_points(state.ranked_build.secondary_tree()) == 1, "secondary ranks in paid refund fixture")
	state.gold = 59
	town._refresh_dojo_respec()
	check(town._dojo_respec_button.disabled and town._dojo_respec_button.tooltip_text.contains("more gold"), "insufficient gold disables action")
	check(not state.commit_dojo_respec("Weapon Master",60,state.phase7.revision,state.next_adventure_action_id()) and state.gold == 59 and state.ranked_build.points_spent() == 4, "insufficient gold preserves both trees and wallet")
	state.gold = 400
	town._refresh_dojo_respec()
	await click(town._dojo_respec_button)
	town._dojo_confirmation.confirmed.emit()
	check_receipt(state,340,1,120)
	check(state.ranked_build.primary_tree().id == primary and state.ranked_build.secondary_tree().id == secondary.id and state.earned_talent_points == budget, "both subclass identities and earned points retained")
	check(state.equipped_weapon.instance_id == weapon and state.inventory.map(func(item): return item.instance_id) == bag, "equipped and backpack gear identities retained")
	check(no_generations(), "respec creates no suspension")
	game.activate_navigation("save",game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	check(SaveSystem.has_save() and game._current_screen.get_script().resource_path.ends_with("title.gd"), "Save & Quit returns to Title with respec suspension")
	# Change the detached-from-Title live values so this check requires a restore.
	state.gold = 0
	state.phase7.paid_respec_count = 0
	state.phase7.free_dojo_respec_used = false
	game._on_continue_pressed()
	await screen_settled(game)
	check(no_generations() and state.phase7.free_dojo_respec_used and state.phase7.paid_respec_count == 1 and state.dojo_respec_fee() == 120 and state.gold == 340, "Resume consumes snapshot and restores fee and wallet")
	check(state.ranked_build.points_spent() == 0 and state.ranked_build.secondary_tree().id == secondary.id and state.equipped_weapon.instance_id == weapon, "resumed build preserves identities and refunded ranks")
	town = game._current_screen
	await open_dojo(town)
	check(town._dojo_respec_button.find_child("PriceLabel",true,false).text == "120g", "resumed Dojo displays the next fee")
	allocate_test_ranks(state)
	await settle()
	await click(town._dojo_respec_button)
	town._dojo_confirmation.confirmed.emit()
	check_receipt(state,220,2,240)

	# Preserve paid history from a suspension created before the free allowance.
	check(SaveSystem.suspend_run(state), "park disposable compatibility fixture")
	var old: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(SaveSystem.save_path)).data
	old.phase7.erase("free_dojo_respec_used")
	put(SaveSystem.save_path, JSON.stringify(old,"",true,true))
	check(SaveSystem.has_save(), "pre-T6 suspension remains visible")
	check(SaveSystem.resume_run_result(state).status == "loaded" and no_generations(), "pre-T6 snapshot resumes and is consumed")
	check(not state.phase7.free_dojo_respec_used and state.phase7.paid_respec_count == 2 and state.dojo_respec_fee() == 0,
		"legacy paid history survives with the new allowance available")
	allocate_test_ranks(state)
	check(state.commit_dojo_respec("Weapon Master", 0, state.phase7.revision, state.next_adventure_action_id()), "legacy Adventure uses its allowance")
	check_receipt(state,220,2,240)
	var invalid: Dictionary = state.phase7.duplicate(true)
	invalid.paid_respec_count = -1
	check(Phase7AdventureState.error(invalid) != "", "negative count rejected")
	invalid.paid_respec_count = "2"
	check(Phase7AdventureState.error(invalid) != "", "wrong-type count rejected")
	invalid.erase("paid_respec_count")
	check(Phase7AdventureState.error(invalid,true) != "", "current schema requires paid count")
	print("M3 T3 Dojo: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
