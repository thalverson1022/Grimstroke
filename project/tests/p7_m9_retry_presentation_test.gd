extends "res://tests/p7_contract_cards_test.gd"


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "retry uses isolated profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await check_retry(game, false, dimensions.x)
		if failed: break
		await check_retry(game, true, dimensions.x)
		if failed: break
	game.queue_free()
	await process_frame
	print("Combat retry: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_retry(game, contract: bool, width: int) -> void:
	await fresh_town(game)
	var state = root.get_node("BuildState")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "start fresh Tavern")
	if contract:
		state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
		state.run_phase = state.RunPhase.RESULT
		state.last_fight_won = true
		state.claimed_reward_encounter_indices.append(state.current_encounter_index)
		check(state.complete_expedition_to_town(), "finish Tavern fixture")
		check(state.acknowledge_ghit_introduction(), "unlock first contracts")
		var offer: ContractDef = state.pending_contract_offers[0]
		check(state.accept_adventure_offer(state.contract_offer_key(offer), offer.offer_node.next_nodes[0].id,
			state.phase7.revision, state.next_adventure_action_id()), "enter generated contract room")
	game._show_adventure_destination()
	await screen_settled(game)
	var combat = game._current_screen
	if not contract:
		await point_click(combat._tavern_arrival_story._proceed_button)

	var rotation: Array[Skill] = [load("res://data/skills/hold.tres")]
	state.set_rotation(rotation)
	state.set_locked(true)
	await settle()
	var stage: CombatStage = combat._combat_stage
	var target: Monster = state.current_target_monster()
	var lives: int = state.phase7.lives
	check(stage.player_actor_anchor.is_visible_in_tree(), "Rogue is visible before fighting")
	await point_click(combat._enemy_panel.fight_button())

	var deadline := Time.get_ticks_msec() + 5000
	while not combat._playback_active and Time.get_ticks_msec() < deadline:
		await process_frame
	check(combat._playback_active, "Fight starts a real playback")
	if not combat._playback_active: return
	combat._skip_playback()
	deadline = Time.get_ticks_msec() + 6000
	while not combat._outcome_retry_button.is_visible_in_tree() and Time.get_ticks_msec() < deadline:
		await process_frame
	await settle()
	check(state.can_retry_current_encounter() and state.phase7.lives == lives - 1, "defeat spends one life and enables Retry")
	check(combat._outcome_retry_button.is_visible_in_tree(), "Retry button appears")
	if not combat._outcome_retry_button.is_visible_in_tree(): return
	await point_click(combat._outcome_retry_button)

	check(state.run_phase == state.RunPhase.PLANNING and state.phase7.lives == lives - 1,
		"Retry returns to preparation without spending another life")
	check(state.current_target_monster().id == target.id, "Retry keeps the same opponent")
	check(combat.find_child("EarlyPreparationHint", true, false) == null and not combat._status_label.visible,
		"Retry preparation has no sequence hint or status text")
	check_ready_rogue(stage, "after clicking Retry")
	state.set_rotation(rotation)
	await settle()
	check_ready_rogue(stage, "after the preparation HUD refreshes")
	await shot("retry_%s_%d" % ["contract" if contract else "tavern", width])


func check_ready_rogue(stage: CombatStage, context: String) -> void:
	check(stage._player_sprite.is_visible_in_tree() and stage._player_sprite.texture != null,
		"Rogue sprite is visible " + context)
	check(stage.outcome_pose.is_empty() and stage.last_player_animation_key == "idle"
		and stage.player_actor_anchor.position.is_equal_approx(stage._player_base_position),
		"Rogue is in its idle preparation pose " + context)
