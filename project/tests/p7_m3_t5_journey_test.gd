extends "res://tests/p7_m3_t4_training_test.gd"

const KEEN_EYE := "talent.keen_eye"


func open_talents(game) -> Control:
	game.activate_navigation("talents", game._settings_menu_layer._navigation_buttons["talents"])
	await settle()
	var screen = game._current_screen
	return screen._talent_overlay if screen.has_method("_show_talent_overlay") else screen._talents


func accept_draft(overlay) -> void:
	overlay.request_close()
	await settle()
	overlay._confirm.confirmed.emit()
	await settle()
	check(not overlay.visible, "Yes commits and closes Talents")


func enter_dojo(town) -> void:
	await click(town.find_child("WeaponMasterDestination", true, false))
	for beat in 2:
		if not town._dojo_story._proceed_button.visible: break
		await click(town._dojo_story._proceed_button)


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated profiles")
	# Reserve the only Adventure suspension for the end of this journey.
	checked_pending_snapshot = true
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	game._on_new_game_pressed(778899)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.thief"])
	game._on_subclass_select_advanced()
	await screen_settled(game)
	var run_id: String = state.phase7.run_id
	check(PracticeSaveSystem.save_setup(TrainingRoomState.new(), true), "write independent Practice setup")
	put(PracticeSaveSystem.core_save_path, "isolated Practice core fixture")
	var practice_hash := FileAccess.get_sha256(PracticeSaveSystem.save_path)
	var core_hash := FileAccess.get_sha256(PracticeSaveSystem.core_save_path)

	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "depart for tutorial")
	game._show_adventure_destination()
	await screen_settled(game)
	for encounter in RunFlow.tavern_encounter_count():
		check(state.choose_current_tavern_encounter(), "enter tutorial fight %d" % (encounter + 1))
		if encounter == 1:
			check(state.earned_talent_points == 1, "first reward supplies the point to refund")
			var overlay := await open_talents(game)
			check(overlay.edit_draft("buy", KEEN_EYE), "allocate first earned point")
			await accept_draft(overlay)
			var refund_gold: int = state.gold
			var sequence: Array = state.rotation.map(func(skill): return skill.id)
			overlay = await open_talents(game)
			check(overlay.edit_draft("refund", KEEN_EYE), "refund confirmed rank during tutorial")
			overlay.request_close()
			await settle()
			overlay._confirm.canceled.emit()
			await settle()
			check(overlay.visible and overlay.draft_changed() and state.ranked_build.rank_of(KEEN_EYE) == 1, "No keeps the detached refund open")
			await accept_draft(overlay)
			check(state.ranked_build.points_spent() == 0 and state.ranked_build.unspent_points() == 1, "Yes returns the point")
			check(state.rotation.map(func(skill): return skill.id) == sequence, "refund keeps still-unlocked skills in order")
			check(state.gold == refund_gold and state.phase7.paid_respec_count == 0 and state.dojo_respec_fee() == 0 and no_generations(), "tutorial refund is free and memory-only")
			overlay = await open_talents(game)
			check(overlay.edit_draft("buy", KEEN_EYE), "reuse the refunded point")
			await accept_draft(overlay)
		win_current(state)
		if encounter + 1 == RunFlow.tavern_encounter_count():
			check(state.complete_expedition_to_town(), "complete the tutorial")
		else:
			check(state.continue_after_win(), "advance the tutorial")
	check(state.acknowledge_ghit_introduction(), "acknowledge Ghit")

	# Use synthetic wins on a real generated route to earn the secondary offer.
	var offer: ContractDef = state.pending_contract_offers[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer), offer.offer_node.next_nodes[0].id, state.phase7.revision, state.next_adventure_action_id()), "accept first generated contract")
	for encounter in 20:
		var terminal: bool = state.current_route_node.next_nodes.is_empty()
		win_current(state)
		if terminal:
			check(state.complete_expedition_to_town(), "finish first generated contract")
			break
		check(state.continue_after_win(), "clear a contract node")
		check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "enter next owned contract node")
	check(state.completed_contract_count == 1 and state.needs_secondary_subclass_choice(), "earn secondary choices")
	game._show_adventure_destination()
	await screen_settled(game)
	var town = game._current_screen
	await enter_dojo(town)
	var choices: Array = state.secondary_subclass_offer_ids.duplicate()
	var before_respec: int = state.gold
	check(before_respec >= 60 and town._dojo_respec_button.find_child("PriceLabel", true, false).text == "Free", "earned gold covers the first paid correction")
	await click(town._dojo_respec_button)
	town._dojo_confirmation.canceled.emit()
	await settle()
	check(state.gold == before_respec and state.ranked_build.points_spent() == 1 and state.dojo_respec_fee() == 0, "cancel preserves wallet, ranks and quote")
	await click(town._dojo_respec_button)
	var first_confirmation = town._dojo_confirmation
	first_confirmation.confirmed.emit()
	first_confirmation.confirmed.emit()
	await settle()
	check(state.gold == before_respec and state.ranked_build.points_spent() == 0 and state.phase7.free_dojo_respec_used and state.phase7.paid_respec_count == 0 and state.dojo_respec_fee() == 60, "first free respec commits once")
	check(state.secondary_subclass_offer_ids == choices and state.needs_secondary_subclass_choice(), "free respec preserves pending secondary pair")

	var secondary: SubclassTree = state.secondary_subclass_choices()[0]
	var secondary_root: Talent
	for talent in secondary.talents:
		if talent.required_tree_points == 0 and talent.prerequisite_ids.is_empty() and not talent.get_meta("display_only", false):
			secondary_root = talent
			break
	var rebuilt := await open_talents(game)
	check(rebuilt.edit_draft("buy", KEEN_EYE), "begin rebuilding after respec")
	check(rebuilt.choose_secondary_tree_from_talents(secondary) and rebuilt.draft_changed() and state.ranked_build.points_spent() == 0, "secondary claim preserves uncommitted draft")
	check(rebuilt.edit_draft("buy", secondary_root.id), "draft includes a rank in both trees")
	await accept_draft(rebuilt)
	await click(town._dojo_respec_button)
	town._dojo_confirmation.confirmed.emit()
	await settle()
	check(state.gold == before_respec - 60 and state.ranked_build.points_spent() == 0 and state.ranked_build.unspent_points() == 9 and state.phase7.paid_respec_count == 1 and state.dojo_respec_fee() == 120, "first paid respec refunds both trees and quotes 120 gold")
	check(state.ranked_build.primary_tree().id == "tree.thief" and state.ranked_build.secondary_tree().id == secondary.id and no_generations(), "respec preserves both identities without saving")

	await click(town._back)
	var training = await enter_training(game)
	rebuilt = await open_talents(game)
	check(rebuilt.edit_draft("buy", KEEN_EYE), "spend a refunded point from Training")
	await accept_draft(rebuilt)
	var coin: GearItem = state.inventory[0]
	game._drawer_layer.gear_panel._on_inventory_slot_pressed(coin)
	var steal_sequence: Array[Skill] = state.unlocked_skills().filter(func(skill): return skill.id == "skill.steal")
	check(steal_sequence.size() == 1, "secondary and respec preserve the inherent Steal skill")
	state.set_rotation(steal_sequence)
	training._seconds.value = 70
	training._target_panel._defense_spins.hp.value = 500
	var earned_gold: int = state.gold
	var protected := game_state_except_action(state)
	for attempt in 2:
		var expected := seed_for_theft(training, state)
		check(expected != null, "find deterministic resolver theft for attempt %d" % (attempt + 1))
		await click(training._fight_button)
		check(training._result != null and training._result.gold_stolen == expected.gold_stolen, "actual training resolver uses current build")
		if training._playback_active: training._combat_view._on_playback_skip_pressed()
		await settle()
		check(state.gold == earned_gold and snapshot_equal(protected, game_state_except_action(state)), "attempt simulates theft and preserves the Adventure build and wallet")
	check(no_generations(), "entire journey remains memory-only before Save & Quit")

	var save_button: Control = game._settings_menu_layer._navigation_buttons["save"]
	SaveSystem.write_fault = func(stage): return stage == "write"
	game.activate_navigation("save", save_button)
	await settle()
	check(game._current_screen == training and training.navigation_capabilities().save and not SaveSystem.has_save() and state.gold == earned_gold, "failed Save & Quit keeps the trained build active and retryable")
	var save_error: AcceptDialog
	for child in training.get_children():
		if child is AcceptDialog and child.visible:
			save_error = child
			break
	check(is_instance_valid(save_error), "failed Save & Quit shows an error")
	save_error.confirmed.emit()
	await settle()
	SaveSystem.write_fault = Callable()
	game.activate_navigation("save", save_button)
	await screen_settled(game)
	check(SaveSystem.has_save() and game._current_screen.get_script().resource_path.ends_with("title.gd"), "Save & Quit from Training parks the connected journey")
	var parked := FileAccess.get_file_as_string(SaveSystem.save_path)
	state.gold = 0
	state.phase7.paid_respec_count = 0
	SaveSystem.write_fault = func(stage): return stage == "consume"
	game._on_continue_pressed()
	await screen_settled(game)
	check(state.gold == 0 and is_instance_valid(game._save_failure_notice) and FileAccess.get_file_as_string(SaveSystem.save_path) == parked, "failed Resume leaves the snapshot retryable and publishes no build")
	await key("ui_cancel")
	SaveSystem.write_fault = Callable()
	await click(game._current_screen.find_child("ResumeAdventureButton", true, false))
	await screen_settled(game)
	check(state.phase7.run_id == run_id and state.gold == earned_gold and state.phase7.paid_respec_count == 1 and state.phase7.free_dojo_respec_used and no_generations(), "Resume consumes snapshot and restores the same Adventure wallet and paid count")
	check(state.ranked_build.rank_of(KEEN_EYE) == 1 and state.ranked_build.secondary_tree().id == secondary.id and state.rotation.map(func(skill): return skill.id) == ["skill.steal"], "Resume restores trained ranks, secondary and sequence")
	check(state.equipped_item_for_slot(coin.slot).instance_id == coin.instance_id, "Resume restores equipment changed in Training")
	town = game._current_screen
	await enter_dojo(town)
	check(town._dojo_respec_button.find_child("PriceLabel", true, false).text == "120g", "resumed Dojo displays the next fee")
	check(FileAccess.get_sha256(PracticeSaveSystem.save_path) == practice_hash and FileAccess.get_sha256(PracticeSaveSystem.core_save_path) == core_hash, "both independent Practice files are unchanged")
	print("M3 T5 journey: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
