extends "res://tests/p7_memory_gameplay_test.gd"

const TARGET_RULES := preload("res://scripts/systems/training_target_rules.gd")

func enter_training(game) -> Control:
	var town = game._current_screen
	await click(town.find_child("WeaponMasterDestination",true,false))
	for beat in 2:
		if not town._dojo_story._proceed_button.visible: break
		await click(town._dojo_story._proceed_button)
	var stages: Array[String] = []
	var town_id: int = town.get_instance_id()
	var observe := func():
		var current = game._current_screen
		var stage := ""
		if current.get_instance_id() == town_id and current._main_panel.modulate.a < 1.0:
			stage = "buttons"
		elif current.name == "DojoTraining":
			var view: TrainingRoomCombatView = current._combat_view
			if view._dojo_tint.modulate.a < 1.0 and is_zero_approx(view._combat_stage.modulate.a): stage = "shade"
			if view._dojo_tint.modulate.a == 1.0 and view._combat_stage.modulate.a < 1.0 and is_zero_approx(view._content.modulate.a): stage = "sprites"
			if view._combat_stage.modulate.a == 1.0 and view._content.modulate.a < 1.0: stage = "interface"
		if stage != "" and not stages.has(stage): stages.append(stage)
	process_frame.connect(observe)
	await click(town.find_child("DojoTraining",true,false))
	await screen_settled(game)
	check(game._current_screen.name == "DojoTraining", "Dojo Train opens Adventure training")
	var screen = game._current_screen
	for frame in range(240):
		if not screen._entering: break
		await process_frame
	process_frame.disconnect(observe)
	check(not screen._entering, "training reveal finishes before interaction")
	if DisplayServer.get_name() != "headless":
		check(stages == ["buttons","shade","sprites","interface"], "outgoing buttons fade before shade, sprites and interface: " + str(stages))
	return game._current_screen

func game_state_except_action(state) -> Dictionary:
	var snapshot: Dictionary = canonical_snapshot(SaveSystem._serialize(state))
	for field in ["revision", "next_action", "actions"]:
		snapshot.phase7.erase(field)
	return snapshot

func seed_for_theft(screen, state) -> CombatResolver.CombatResult:
	var target := TARGET_RULES.make_dummy(screen._defenses)
	var stats: PlayerStats = state.current_player_stats()
	var rng := RandomNumberGenerator.new()
	for value in range(1, 40):
		rng.seed = value
		var result := CombatResolver.resolve(state.rotation, stats, target, int(screen._seconds.value) * 1000, rng.randi())
		if result.is_valid and result.gold_stolen > 0:
			screen._rng.seed = value
			return result
	return null

func cleanse_text(view: TrainingRoomCombatView) -> String:
	for chip in view._control_row.get_children():
		if chip.get_meta("effect_id", "") == "cleanse_threshold":
			return chip.get_node("Text").text
	return ""


func check_actor_alignment(view: TrainingRoomCombatView, fight: Button) -> void:
	var stage = view._combat_stage
	var player_foot: Vector2 = stage._player_contact_shadow.get_global_rect().get_center()
	var dummy_foot: Vector2 = stage._enemy_contact_shadow.get_global_rect().get_center()
	check(is_equal_approx(player_foot.y - dummy_foot.y, 12.0), "dummy sits slightly above the rogue")
	check(is_equal_approx((player_foot.x + dummy_foot.x) * 0.5, root.get_visible_rect().get_center().x), "actors are centered as a pair")
	var separation := dummy_foot.x - player_foot.x
	check(separation > 0.0 and separation < stage.size.x * 0.14, "actors stay close together")
	check(fight.get_global_rect().position.y - player_foot.y > 55.0, "actors clear the Fight row")


func check_dojo_feedback(view: TrainingRoomCombatView, dimensions: Vector2i) -> void:
	var progress: Array[String] = [cleanse_text(view)]
	var saw_popup := false
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		var current := cleanse_text(view)
		if current != progress[-1]: progress.append(current)
		for popup in view._popup_layer.get_children():
			if not saw_popup and popup is Control and popup.visible and popup.has_meta("cue_lane"):
				var stage = view._combat_stage
				var player_x: float = stage.player_actor_anchor.global_position.x + stage.ACTOR_SIZE.x * 0.5
				var enemy: Vector2 = stage.enemy_popup_global_position()
				var popup_center: Vector2 = popup.get_global_rect().get_center()
				check(absf(popup_center.x - (player_x + enemy.x) * 0.5) < 170.0 and absf(popup_center.y - enemy.y) < 180.0, "damage text appears near the actors")
				saw_popup = true
				await shot("dojo_impact_" + str(dimensions.x))
				break
		if saw_popup and progress.size() >= 4: break
		await process_frame
	check(saw_popup, "Dojo playback presents a damage popup")
	check(progress.slice(0,4) == ["0/3","1/3","2/3","0/3"], "Cleanse counts connecting attacks and resets at threshold: " + str(progress))


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated profiles")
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
	var screen = await enter_training(game)
	check(screen._fight_button.disabled, "empty live sequence disables Fight")
	await click(screen._leave_button)
	await screen_settled(game)
	check(game._current_screen.destination == "Weapon Master", "Leave returns to Dojo")
	check(state.depart_adventure("tutorial",state.phase7.revision,state.next_adventure_action_id()), "begin tutorial commitment")
	check(not state.can_enter_dojo_training() and state.resolve_dojo_training({},20,1,state.phase7.revision,state.next_adventure_action_id()).has("error"), "committed tutorial rejects training")
	game._show_adventure_destination()
	await screen_settled(game)
	for index in RunFlow.tavern_encounter_count():
		check(state.choose_current_tavern_encounter(), "enter tutorial fight")
		win_current(state)
		if index + 1 == RunFlow.tavern_encounter_count(): check(state.complete_expedition_to_town(), "finish tutorial")
		else: check(state.continue_after_win(), "advance tutorial")
	check(state.acknowledge_ghit_introduction(), "acknowledge Ghit")
	game._show_adventure_destination()
	await screen_settled(game)
	var practice := TrainingRoomState.new()
	check(PracticeSaveSystem.save_setup(practice,true), "create valid separate Practice fixture")
	var practice_hash := FileAccess.get_sha256(PracticeSaveSystem.save_path)
	var had_core := FileAccess.file_exists(PracticeSaveSystem.core_save_path)
	screen = await enter_training(game)
	check(not screen._target_panel.find_child("RollGeneratedMonsterButton",true,false), "only dummy controls offered")
	var gear_panel = game._drawer_layer.gear_panel
	check(not gear_panel.find_child("TownPotionBelt",true,false).visible and not gear_panel.find_child("PotionBeltHeading",true,false).visible, "potion belt unavailable in training")
	var real_gear: GearItem = state.inventory[0]
	var item_id := real_gear.instance_id
	check(state.equipped_item_for_slot(real_gear.slot) == null, "fixture gear is initially carried")
	gear_panel._on_inventory_slot_pressed(real_gear)
	await settle()
	check(state.equipped_item_for_slot(real_gear.slot).instance_id == item_id, "training Inventory changes the actual Adventure gear")
	game.activate_navigation("talents", game._settings_menu_layer._navigation_buttons["talents"])
	await settle()
	check(screen._talents.edit_draft("buy","talent.keen_eye") and state.ranked_build.rank_of("talent.keen_eye") == 0, "Talents uses the live Adventure draft")
	screen._talents.request_close()
	screen._talents._confirm.confirmed.emit()
	await settle()
	check(state.ranked_build.rank_of("talent.keen_eye") == 1, "training talent edit confirms into Adventure")
	var empty_sequence: Array[Skill] = []
	state.set_rotation(empty_sequence)
	var steal: Skill
	for skill in state.unlocked_skills():
		if skill.id == "skill.steal": steal = skill
	check(steal != null, "real Thief skill unlocked")
	screen._available_skills._on_skill_pressed(steal)
	check(state.rotation.size() == 1 and state.rotation[0].id == "skill.steal" and not screen._fight_button.disabled, "training skill palette sets the actual sequence")
	check(screen._combat_view.find_child("Background",true,false).texture.resource_path.ends_with("weapon_master_background.jpg"), "training keeps full-screen Dojo art")
	check(screen._target_panel._defense_spins.keys().slice(0,3) == ["time","hp","armor"], "target starts with Time, Health and Armor")
	screen._seconds.value = 70
	screen._target_panel._defense_spins.hp.value = 500
	check(screen._combat_view._dojo_health_bar.max_value == 500 and screen._combat_view._dojo_health_bar.value == 500, "Health sets full bar in preparation")
	screen._target_panel._defense_spins.armor.value = 22
	screen._target_panel._defense_spins.poison_resistance.value = 25
	screen._target_panel._defense_spins.crit_negation.value = 0
	screen._target_panel._defense_spins.cleanse_threshold.value = 3
	check(cleanse_text(screen._combat_view) == "0/3", "target preview initializes Cleanse progress")
	check(screen._combat_view._dojo_health_bar.has_node("HealthBarDepthOverlay"), "Dojo uses the standard health bar with its depth overlay")
	check(screen._seconds.min_value == 1 and screen._seconds.max_value == 120 and screen._target_panel._defense_spins.armor.max_value == 999, "Practice limits reused")
	var quote_revision: int = state.phase7.revision
	var quote_action: String = state.next_adventure_action_id()
	check(state.resolve_dojo_training({"armor":1000},20,1,quote_revision,quote_action).has("error") and state.resolve_dojo_training({},121,1,quote_revision,quote_action).has("error"), "transaction rejects out-of-range settings")
	check(state.phase7.revision == quote_revision, "invalid settings publish no attempt")
	var earned: int = state.gold
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		var playback = screen._combat_view._controls_row
		var buttons: Rect2 = playback._button_group.get_global_rect()
		check(playback._button_group.get_child_count() == 4
			and playback._button_group.get_children().all(func(button):
				return is_equal_approx(button.size.y, 22.0) and button.custom_minimum_size == Vector2(42, 22))
			and absf(buttons.get_center().x - screen.get_global_rect().get_center().x) < 1.0
			and playback._playback_label.get_global_rect().end.x < buttons.position.x,
			"Dojo centers the four Tavern-size playback buttons with the caption to their left")
		fits(screen._fight_button,"Fight control")
		check_actor_alignment(screen._combat_view, screen._fight_button)
		check(screen._fight_button.get_global_rect().end.y < screen._skill_cluster.get_global_rect().position.y, "Fight row is above the skill panels")
		fits(screen._seconds,"Duration control")
		fits(screen._leave_button,"Leave control")
		fits(screen._target_panel,"target mechanics")
		var target_rect: Rect2 = screen._target_panel.get_global_rect()
		var leave_rect: Rect2 = screen._leave_button.get_global_rect()
		check(target_rect.position.x > root.get_visible_rect().get_center().x and target_rect.end.x > leave_rect.position.x and target_rect.end.y <= leave_rect.position.y, "target panel sits in the bottom right above Leave")
		await shot("dojo_training_" + str(dimensions.x))
		var expected := seed_for_theft(screen,state)
		check(expected != null, "deterministic real resolver result contains theft")
		var protected := game_state_except_action(state)
		var before_revision: int = state.phase7.revision
		var before_action: String = state.next_adventure_action_id()
		await click(screen._fight_button)
		check(screen._result != null, "pointer starts a resolved training attempt")
		check(screen._result.gold_stolen == expected.gold_stolen and is_equal_approx(screen._result.total_damage,expected.total_damage), "result matches real build gear, talents, wallet and target")
		check(screen._attempt_target.hp == 500 and screen._attempt_target.armor == 22 and screen._attempt_target.poison_resistance == 0.25 and screen._result.duration_ms == 70000, "defenses and duration reach resolver")
		check(state.gold == earned and state.phase7.revision == before_revision + 1, "valid attempt records the action and leaves the wallet unchanged")
		check(snapshot_equal(protected,game_state_except_action(state)), "other Adventure state unchanged")
		if screen._playback_active:
			check(not screen.navigation_capabilities().talents and screen.drawer_editing_locked(), "playback locks gear and talents")
			screen._fight()
			check(state.phase7.revision == before_revision + 1, "repeated Fight input is inert during playback")
			await shot("dojo_playback_" + str(dimensions.x))
			if DisplayServer.get_name() != "headless": await check_dojo_feedback(screen._combat_view, dimensions)
			screen._combat_view._on_playback_skip_pressed()
			await settle()
		screen._on_playback_finished()
		check(not screen._playback_active and state.gold == earned and state.phase7.revision == before_revision + 1, "Skip and redundant finish preserve wallet and revision")
		check(is_equal_approx(screen._combat_view._dojo_health_bar.value, maxf(0,500 - expected.total_health_loss())), "health bar settles from actual combat result")
		var final_cleanse := 0
		for cast in expected.cast_events:
			if cast.cleanse_triggered or cast.cleanse_counter > 0: final_cleanse = cast.cleanse_counter
		check(cleanse_text(screen._combat_view) == "%d/3" % final_cleanse, "Skip settles Cleanse from the final recorded event")
		check(state.resolve_dojo_training(screen._defenses,70,1,before_revision,before_action).has("error"), "stale attempt action cannot resolve twice")
		check(screen.navigation_capabilities().get("log", false) and screen._log._category_result == screen._result, "local log available")
		var log_button: Button = game._settings_menu_layer._navigation_buttons["log"]
		await click(log_button)
		check(screen._log.visible and log_button.button_pressed, "toolbar opens training combat log and stays inset")
		await shot("dojo_log_" + str(dimensions.x))
		await click(log_button)
		check(not screen._log.visible and not log_button.button_pressed, "the top menu toggle closes the training log")
	check(no_generations(), "training and actual build edits create no Adventure suspension")
	check(FileAccess.get_sha256(PracticeSaveSystem.save_path) == practice_hash and FileAccess.file_exists(PracticeSaveSystem.core_save_path) == had_core, "independent Practice data unchanged")
	game.activate_navigation("save",game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	check(SaveSystem.has_save() and game._current_screen.get_script().resource_path.ends_with("title.gd"), "Save & Quit from training parks Adventure")
	state.gold = 0
	game._on_continue_pressed()
	await screen_settled(game)
	check(state.gold == earned and no_generations() and game._current_screen.destination == "", "Resume consumes suspension and restores gold to town")
	check(state.ranked_build.rank_of("talent.keen_eye") == 1 and state.rotation[0].id == "skill.steal" and state.equipped_item_for_slot(real_gear.slot).instance_id == item_id, "Resume restores actual training build edits")
	check(gear_panel.find_child("TownPotionBelt",true,false).visible, "potion belt returns in town")
	var offer: ContractDef = state.pending_contract_offers[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer),offer.offer_node.next_nodes[0].id,state.phase7.revision,state.next_adventure_action_id()), "accept contract from town")
	check(not state.can_enter_dojo_training() and state.resolve_dojo_training({},20,1,state.phase7.revision,state.next_adventure_action_id()).has("error"), "committed contract rejects training")
	var adventure_before_practice := game_state_except_action(state)
	game._show_training_room()
	await screen_settled(game)
	var standalone = game._current_screen
	check(standalone.find_child("RollGeneratedMonsterButton",true,false) != null, "standalone Practice retains its generated target controls")
	check(snapshot_equal(adventure_before_practice,game_state_except_action(state)) and state.gold == earned, "entering Practice leaves Adventure state alone")
	print("M3 T4 training: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
