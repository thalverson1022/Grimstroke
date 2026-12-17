extends "res://tests/p7_m7_t4_tavern_preview_test.gd"
## Render an earned post-Tavern journey checkpoint through the production UI.

const CHECKPOINT := "res://tests/fixtures/m8_observation_checkpoint.json"
var observation: Dictionary = {"schema": 1, "status": "started", "navigation_ms": {}, "screenshots": []}
var measured_state


func run() -> void:
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid() \
			or actual.to_lower() != (appdata + "/Grimstroke").to_lower() \
			or not SaveSystem.save_path.begins_with("res://reports/"):
		push_error("Run this fixture with the isolated Phase 7 runner.")
		quit(2)
		return
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(CHECKPOINT):
		_finish("blocked", "A rendered run and an earned post-Tavern town checkpoint are required.")
		return
	var checkpoint_error := _stage_earned_suspension()
	if not checkpoint_error.is_empty():
		_finish("failed", checkpoint_error)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	await size_to(Vector2i(1280, 720))
	var started := Time.get_ticks_msec()
	game._on_continue_pressed()
	await screen_settled(game)
	observation.navigation_ms.resume = Time.get_ticks_msec() - started
	measured_state = root.get_node("BuildState")
	if FileAccess.file_exists(SaveSystem.save_path) or not measured_state.can_visit_town() \
			or not measured_state.phase7.tutorial_completed or measured_state.pending_contract_offers.is_empty():
		_finish("blocked", "Resume did not yield a living post-Tavern town checkpoint with contract offers. " + SaveSystem.last_error)
		return
	observation.checkpoint = {"seed": measured_state.adventure_seed, "run_id": measured_state.phase7.run_id,
		"completed_contracts": measured_state.completed_contract_count, "wallet": measured_state.gold,
		"points": measured_state.earned_talent_points, "lives": measured_state.phase7.lives,
		"primary": measured_state.selected_trees[0].id}
	await _capture("01_town")
	await _visit_shop(game._current_screen)
	await _visit_dojo(game)
	if game._current_screen.has_method("navigate_destination"):
		await _observe_contract(game)
	check(FileAccess.get_sha256(CHECKPOINT) == observation.checkpoint_sha256, "source checkpoint bytes remain unchanged")
	_finish("failed" if failed else "observed", "Rendered probe used the checkpoint's existing wallet, build and items.")


func _stage_earned_suspension() -> String:
	if FileAccess.file_exists(SaveSystem.save_path): return "The isolated Adventure path is already occupied."
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(CHECKPOINT))
	if parsed.error != "" or not parsed.data is Dictionary: return "Invalid earned checkpoint JSON. " + parsed.error
	var data: Dictionary = parsed.data
	if data.has("suspension") and data.suspension != SaveSystem.SUSPENSION: return "Unexpected checkpoint suspension marker."
	observation.checkpoint_sha256 = FileAccess.get_sha256(CHECKPOINT)
	observation.checkpoint_staging = "Only the explicit suspension marker is added if absent. Mounted Resume validates and consumes the isolated copy."
	data["suspension"] = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if save == null: return "Could not stage the checkpoint in the isolated save path."
	save.store_string(JSON.stringify(data, "", true, true))
	save.close()
	return ""


func _visit_shop(town) -> void:
	var started := Time.get_ticks_msec()
	await click(town.find_child("ShopDestination", true, false))
	observation.navigation_ms.town_to_shop = Time.get_ticks_msec() - started
	for beat in range(2):
		if not town._shop_story.visible or not town._shop_story._proceed_button.is_visible_in_tree(): break
		await click(town._shop_story._proceed_button)
	var reveal_started := Time.get_ticks_msec()
	while town._shop_reveal != null and town._shop_reveal.active and Time.get_ticks_msec() - reveal_started < 15000:
		await process_frame
	check(town.destination == "Shop" and town._main_panel.visible, "production Shop reaches real stock")
	observation.shop = {"offers": measured_state.shop_offers.size(), "reroll_cost": measured_state.shop_reroll_cost,
		"remaining_reveal_ms": Time.get_ticks_msec() - reveal_started, "wallet": measured_state.gold}
	await _capture("02_shop_stock")
	await click(town._back)


func _visit_dojo(game) -> void:
	var town = game._current_screen
	var started := Time.get_ticks_msec()
	await click(town.find_child("WeaponMasterDestination", true, false))
	observation.navigation_ms.town_to_dojo = Time.get_ticks_msec() - started
	for beat in range(2):
		if not town._dojo_story.visible or not town._dojo_story._proceed_button.is_visible_in_tree(): break
		await click(town._dojo_story._proceed_button)
	var train := town.find_child("DojoTraining", true, false) as Button
	var respec := town.find_child("DojoRespec", true, false) as Button
	observation.dojo = {"respec_cost": measured_state.dojo_respec_fee(), "wallet": measured_state.gold,
		"respec_enabled": respec != null and respec.is_visible_in_tree() and not respec.disabled}
	await _capture("03_dojo_services")
	if train != null and train.is_visible_in_tree() and not train.disabled:
		started = Time.get_ticks_msec()
		await _click_now(train)
		await screen_settled(game)
		var training = game._current_screen
		if training.name == "DojoTraining":
			var ready_deadline := Time.get_ticks_msec() + 8000
			while training._entering and Time.get_ticks_msec() < ready_deadline: await process_frame
			observation.navigation_ms.dojo_to_training = Time.get_ticks_msec() - started
			await _capture("04_dojo_training")
			await _click_now(training._leave_button)
			await screen_settled(game)
			town = game._current_screen
	if town.has_method("navigate_destination") and town.destination != "": await click(town._back)


func _observe_contract(game) -> void:
	var town = game._current_screen
	var started := Time.get_ticks_msec()
	await click(town.find_child("TavernDestination", true, false))
	observation.navigation_ms.town_to_tavern = Time.get_ticks_msec() - started
	for beat in range(2):
		if not town._ghit_story.visible or not town._ghit_story._proceed_button.is_visible_in_tree(): break
		await click(town._ghit_story._proceed_button)
	var offers := cards(town)
	if offers.is_empty() or measured_state.pending_contract_offers[0].offer_node.next_nodes.is_empty():
		observation.combat = {"status": "blocked", "reason": "No visible first contract path."}
		return
	await _capture("05_contract_board")
	var first: ContractRouteNode = measured_state.pending_contract_offers[0].offer_node.next_nodes[0]
	started = Time.get_ticks_msec()
	await _click_now(offers[0])
	await _preview_settled(town)
	observation.navigation_ms.board_to_preview = Time.get_ticks_msec() - started
	await _capture("06_route_preview")
	await _click_now(town._contract_map.route_view.node_anchor(first.id))
	await _click_now(town._contract_map.accept_button)
	var dialog = town.get_node_or_null("ContractDepartureConfirmation")
	if dialog == null:
		check(false, "real departure created the native confirmation")
		return
	started = Time.get_ticks_msec()
	await dialog_click(dialog, dialog.get_ok_button())
	await screen_settled(game)
	observation.navigation_ms.departure_to_combat = Time.get_ticks_msec() - started
	var combat = game._current_screen
	if not combat.has_method("_on_fight_pressed") or measured_state.current_route_node == null:
		check(false, "real departure reached the live combat screen")
		return
	await _capture("07_combat_preparation")
	await _observe_rendered_fight(game, combat)
	if observation.get("combat", {}).get("status") == "settled" and measured_state.last_fight_won:
		await _observe_reward_swap(game, combat)
	else:
		observation.preclaim_swap = {"status": "blocked", "reason": "A settled victory is required."}


func _observe_rendered_fight(game, combat) -> void:
	if measured_state.rotation.is_empty():
		for skill: Skill in measured_state.unlocked_skills():
			if skill.id == "skill.hold": continue
			var starting_rotation: Array[Skill] = [skill]
			measured_state.set_rotation(starting_rotation)
			break
	measured_state.set_locked(true)
	var fight_button: Button = combat._enemy_panel.fight_button()
	var ready_started := Time.get_ticks_msec()
	while not _fight_ready(game, combat, fight_button) and Time.get_ticks_msec() - ready_started < 10000:
		await process_frame
	var ready_wait_ms := Time.get_ticks_msec() - ready_started
	if not _fight_ready(game, combat, fight_button):
		observation.combat = {"status": "blocked", "reason": "The real Fight button did not become available.",
			"ready_wait_ms": ready_wait_ms, "readiness": _fight_readiness(game, combat, fight_button)}
		return
	var playback = combat._playback_controls
	var encounter: String = measured_state.current_fight_label()
	var duration: int = measured_state.current_target_duration_ms()
	var fight_seed: int = measured_state.current_combat_rng_seed()
	var revision: int = measured_state.phase7.revision
	var pressed := [false]
	fight_button.pressed.connect(func(): pressed[0] = true, CONNECT_ONE_SHOT)
	var started := Time.get_ticks_msec()
	await _click_now(fight_button)
	var input_ms := Time.get_ticks_msec() - started
	# Production acknowledges input with a rendered frame, then resolves the attempt.
	# A click's mouse-release frame can finish before that deferred result appears.
	while not combat._playback_active and Time.get_ticks_msec() - started < 10000:
		if pressed[0] and not combat._fight_start_pending and measured_state.phase7.revision > revision: break
		await process_frame
	var playback_started := Time.get_ticks_msec()
	if not combat._playback_active:
		observation.combat = {"status": "blocked", "reason": "Fight did not start rendered playback.",
			"input_ms": input_ms, "button_pressed": pressed[0], "ready_wait_ms": ready_wait_ms,
			"revision_delta": measured_state.phase7.revision - revision,
			"readiness": _fight_readiness(game, combat, fight_button), "game_status": combat._status_label.text}
		return
	var speed_button: Button = playback._speed_buttons[1]
	if speed_button.is_visible_in_tree() and not speed_button.disabled: await _click_now(speed_button)
	var observed_speed: float = combat._last_playback_speed
	await create_timer(0.8).timeout
	await _capture("08_combat_playback")
	var skip_started := Time.get_ticks_msec()
	var skip_pressed := [false]
	if combat._playback_active and playback._skip_button.is_visible_in_tree() and not playback._skip_button.disabled:
		playback._skip_button.pressed.connect(func(): skip_pressed[0] = true, CONNECT_ONE_SHOT)
		await _click_now(playback._skip_button)
	while combat._playback_active and Time.get_ticks_msec() - skip_started < 15000: await process_frame
	observation.combat = {"status": "settled" if not combat._playback_active else "playback_timeout",
		"encounter": encounter, "rng_seed": fight_seed, "resolver_window_ms": duration, "observed_speed": observed_speed,
		"fight_input_ms": input_ms, "button_pressed": pressed[0], "ready_wait_ms": ready_wait_ms,
		"click_to_playback_ms": playback_started - started, "playback_before_skip_ms": skip_started - playback_started,
		"skip_pressed": skip_pressed[0], "revision_delta": measured_state.phase7.revision - revision,
		"skip_to_settled_ms": Time.get_ticks_msec() - skip_started,
		"won": measured_state.last_fight_won, "wallet_after_attempt": measured_state.gold}
	await _capture("09_combat_result")


func _fight_ready(game, combat, button: Button) -> bool:
	var readiness := _fight_readiness(game, combat, button)
	return readiness.eligible and readiness.visible and not readiness.disabled and not readiness.handoff \
		and not readiness.save_pending and not readiness.map_visible and not readiness.fight_start_pending


func _fight_readiness(game, combat, button: Button) -> Dictionary:
	return {"eligible": measured_state.can_start_current_fight(), "visible": button.is_visible_in_tree(),
		"disabled": button.disabled, "map_visible": combat._fight_map_is_visible(),
		"handoff": game._transition_input_blocker != null and game._transition_input_blocker.visible,
		"save_pending": SaveSystem.town_save_status().pending, "fight_start_pending": combat._fight_start_pending,
		"prepared_frames": combat._preparation_warmup_finished, "button_tooltip": button.tooltip_text}


func _observe_reward_swap(game, combat) -> void:
	var before := _economy(measured_state)
	var matching_id := ""
	for gear: GearItem in measured_state.inventory:
		var candidate = SaveSystem.detached_candidate(measured_state)
		var copy: GearItem = candidate.backpack_item_at(measured_state.backpack_position_of(gear))
		candidate.equip_from_inventory(copy)
		var alternative := _economy(candidate)
		candidate.free()
		if alternative.gold_find > before.gold_find or alternative.magic_find > before.magic_find \
				or alternative.overkill_gold > before.overkill_gold:
			matching_id = gear.instance_id
			break
	if matching_id.is_empty():
		observation.preclaim_swap = {"status": "blocked", "reason": "No earned carried item improves combat reward stats.", "before": before}
		return
	var drawers = game._drawer_layer
	if not drawers.inventory.is_open: await click(drawers.inventory_button)
	var panel = drawers.gear_panel
	var clicked := false
	for slot in panel._inventory_grid.get_children():
		if not slot is Button: continue
		var gear: GearItem = panel._slot_inventory_item(slot)
		if gear == null or gear.instance_id != matching_id: continue
		await click(slot)
		var equipped: GearItem = measured_state.equipped_item_for_slot(gear.slot)
		clicked = equipped != null and equipped.instance_id == matching_id
		break
	var after := _economy(measured_state)
	observation.preclaim_swap = {"status": "observed" if clicked else "blocked", "item": matching_id,
		"before": before, "after": after, "claim_visible": combat._continue_button.is_visible_in_tree()}
	await _capture("10_preclaim_inventory")
	if not clicked: return
	var wallet_before: int = measured_state.gold
	await _click_now(combat._continue_button)
	await settle()
	observation.preclaim_swap.claimed = measured_state.has_claimed_current_reward()
	observation.preclaim_swap.wallet_delta = measured_state.gold - wallet_before
	observation.preclaim_swap.committed_gold = measured_state.committed_reward_gold
	await _capture("11_claimed_reward")


func _economy(source) -> Dictionary:
	var stats: PlayerStats = source.current_player_stats()
	return {"gold_find": stats.gold_reward_multiplier, "magic_find": stats.magic_find,
		"overkill_gold": source.current_overkill_gold(), "reward_gold": source.current_modified_reward_gold()}


func _capture(label: String) -> void:
	await shot(label)
	observation.screenshots.append(label + ".png")


func _finish(status: String, note: String) -> void:
	observation.status = status
	observation.note = note
	observation.timing_note = "Process wall time includes pointer-frame waits, rendered transitions and test settle waits. Resolver window is game time."
	var report := FileAccess.open(SaveSystem.save_path.get_base_dir().path_join("m8_observation.json"), FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify(observation, "\t"))
		report.close()
	print("M8_OBSERVATION ", JSON.stringify(observation))
	if not failed and report != null and status != "failed": print("PASS: rendered observation or its eligibility limit recorded")
	quit(1 if failed or report == null or status == "failed" else 0)
