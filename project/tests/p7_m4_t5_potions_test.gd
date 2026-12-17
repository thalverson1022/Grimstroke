extends "res://tests/p7_memory_gameplay_test.gd"

const POTIONS = preload("res://scripts/systems/potion_catalog.gd")

func potion(id: String, rarity: String = "Basic") -> Dictionary:
	return {"id": id, "rarity": rarity}

func give(state, id: String, rarity: String = "Basic") -> String:
	var entry := potion(id, rarity)
	entry.instance_id = Phase7AdventureState.allocate(state.phase7, "instance")
	state.carried_potions.append(entry)
	return entry.instance_id

func effects_check() -> void:
	var batch := [potion("death_potion"), potion("death_potion", "Master"), potion("chrono_potion", "Epic")]
	var effects := POTIONS.attempt_effects(batch)
	batch.reverse()
	check(effects == POTIONS.attempt_effects(batch) and effects.health == 1250 and effects.extra_ms == 8000, "mixed rarity batch is order independent")
	check(POTIONS.attempt_effects([potion("weapon_master", "Legendary"), potion("weapon_master", "Legendary"), potion("weapon_master", "Legendary")]).physical == 4, "weapon master copies add multipliers")
	var player := PlayerStats.new()
	player.poison_damage_per_tick = 10
	player.bonus_poison_stacks = 30
	player.bonus_decay_stacks = 30
	var monster := Monster.new()
	monster.hp = 100000
	monster.armor = 400
	monster.block = 100
	monster.absorb = 90
	monster.poison_resistance = 0.8
	var action := Skill.new()
	action.id = "fixture.action"
	action.base_execution_ms = 1000
	var attack := PhysicalDamageEffect.new()
	attack.amount = 100
	action.effects.append(attack)
	var rotation: Array[Skill] = [action]
	var tears := CombatResolver.resolve_with_potions(rotation, player, monster, 12000, 5, false,
		[potion("fallen_angel", "Legendary"), potion("shatter_bomb", "Master"), potion("blood_vile")])
	check(tears.is_valid and tears.presentation_initial.shred == 100 and tears.presentation_initial.armor == -1000, "opening Shred applies while underlying armor is suppressed")
	check(tears.cast_events.size() >= 11 and tears.cast_events[0].status_snapshot.defenses.block == -25 and tears.cast_events[10].status_snapshot.defenses.block == 75, "Tears expires and Shatter remains")
	check(monster.block == 100 and monster.armor == 400, "enemy resource unchanged")
	var poison := CombatResolver.resolve_with_potions(rotation, player, monster, 5000, 7, false,
		[potion("poison_potion"), potion("everlasting_death", "Legendary"), potion("vile_of_ichor")])
	check(poison.is_valid and poison.presentation_initial.poison == 20 and poison.presentation_initial.decay == 100, "opening stacks ignore build extra stacks")
	check(not poison.tick_events.is_empty() and poison.tick_events[0].stacks_remaining == 20, "Everlasting Death preserves ticking fuel")

	var plain := Monster.new()
	plain.hp = 100000
	var normal := CombatResolver.resolve(rotation, player, plain, 5000, 9)
	var boosted := CombatResolver.resolve_with_potions(rotation, player, plain, 5000, 9, false,
		[potion("weapon_master", "Legendary"), potion("weapon_master", "Legendary")])
	check(is_equal_approx(boosted.total_damage, normal.total_damage * 3), "weapon damage stacking reaches the resolver")
	var accelerated := CombatResolver.resolve_with_potions(rotation, player, plain, 5000, 9, false,
		[potion("potion_of_speed", "Master"), potion("chrono_potion"), potion("liquid_luck", "Master")])
	check(accelerated.is_valid and accelerated.duration_ms == 8000 and accelerated.cast_events[0].time_ms < normal.cast_events[0].time_ms, "Chrono extends the window and Speed shortens cast times")
	var plain_poison := CombatResolver.resolve_with_potions(rotation, player, plain, 3000, 9, false, [potion("poison_potion")])
	var amplified_poison := CombatResolver.resolve_with_potions(rotation, player, plain, 3000, 9, false, [potion("poison_potion"), potion("poison_master", "Legendary")])
	check(is_equal_approx(amplified_poison.tick_events[0].damage, plain_poison.tick_events[0].damage * 2), "Poison Master doubles Poison damage")
	plain.cleanse_threshold = 1
	plain.stun_duration_ms = 500
	var holy := CombatResolver.resolve_with_potions(rotation, player, plain, 3000, 9, false, [potion("holy_water", "Epic"), potion("poison_potion"), potion("smoke_bomb", "Epic")])
	check(holy.is_valid and holy.cast_events[0].status_snapshot.defenses.absorb == -60 and not holy.cast_events[0].cleanse_triggered and holy.cast_events[0].stun_duration_ms == 0, "Holy Water prevents cleanse and stun while Smoke reduces Absorb")

	plain.hp = 20
	plain.cleanse_threshold = 0
	player.crit_chance = 1.0
	var steal := StealGoldOnCritEffect.new()
	steal.amount = 2
	action.effects.append(steal)
	var lethal := CombatResolver.resolve_with_potions(rotation, player, plain, 5000, 9, false, [potion("death_potion")])
	check(lethal.total_health_removed == 20 and lethal.gold_stolen > 0 and lethal.overkill_damage > 0 and lethal.duration_ms == 5000, "zero-health rotation earns theft and overkill throughout the fight")

func open_potion_menu(slot: Control) -> void:
	var event := InputEventMouseButton.new()
	event.position = slot.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	root.push_input(event, true)
	await process_frame


func absorb_text(screen) -> String:
	for chip in screen._hud_effect_row.get_children():
		if chip.get_meta("effect_id", "") == "absorb" and chip.get_node("Icon").texture != null:
			return chip.get_node("Text").text
	return ""


func defense_positions(screen) -> Dictionary:
	var positions := {}
	for chip: Control in screen._hud_effect_row.get_children():
		positions[chip.get_meta("effect_id")] = chip.get_global_rect()
	return positions


func check_catalog_cues(screen) -> void:
	var throws := ["death_potion", "poison_potion", "blood_vile", "vile_of_ichor", "shatter_bomb", "smoke_bomb", "fallen_angel"]
	for id in POTIONS.ENTRIES:
		screen._play_potion_use_cue(id)
		var cue = screen.find_child("PotionUseCue", true, false)
		check(cue != null and cue.thrown == throws.has(id) and cue.flask != null, "catalog cue and art for " + id)
		if cue != null:
			cue.get_parent().remove_child(cue)
			cue.queue_free()


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated potion attempt profile")
	effects_check()
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	await size_to(Vector2i(1280, 720))
	var state = root.get_node("BuildState")
	var town = await fresh_town(game)
	state.gold = 500
	var potion_stock := POTIONS.generate(state.adventure_seed, state.shop_round_index, state.phase7.run_id)
	check(state.town_potion_offers == potion_stock, "fresh Alchemist offers three randomly drawn potions")
	state.shop_intro_beat = 2
	state.alchemist_intro_beat = 3
	state.town_upgrade_offers = []
	for id in ["potion_belt", "backpack", "reroll_discount"]:
		state.town_upgrade_offers.append({
			"offer_id": "%s/upgrade/%d/%d" % [state.phase7.run_id, state.shop_round_index, state.town_upgrade_offers.size()],
			"id": id, "level": 1, "sold": false})
	await click(town.find_child("ShopDestination", true, false))
	while town._shop_reveal.active: await process_frame
	check(town._transact("buy", state.shop_offers[0].instance_id, state.phase7.revision), "buy gear before Tavern")
	await settle()
	await click(town._back)
	await click(town.find_child("AlchemistDestination", true, false))
	check(state.town_potion_offers == potion_stock, "entering Alchemist preserves the exact potion draw")
	for index in [0, 1]:
		var stock = town.find_child("UpgradeStock", true, false)
		await click(stock.get_child(index))
	check(state.potion_capacity() == 2 and state.backpack_capacity() == 6, "buy two relics before Tavern")
	var chrono := give(state, "chrono_potion")
	var unused := give(state, "smoke_bomb", "Master")
	await click(town._back)
	await click(town.find_child("TavernDestination", true, false))
	await click(town._tavern_story._proceed_button)
	await screen_settled(game)
	var screen = game._current_screen
	check(screen != town and screen._tavern_arrival.visible, "first Tavern Proceed opens the encounter story after purchases")
	await click(screen._tavern_arrival_story._proceed_button)
	await settle()
	check(not state.needs_tavern_map_choice() and not screen._tavern_arrival.visible, "second Proceed reaches fight preparation")
	check_catalog_cues(screen)
	state.rotation.assign(state.unlocked_skills().slice(0, 1))
	state.set_locked(true)
	var drawers = screen.shared_drawers
	if not drawers.inventory.is_open: drawers.toggle_inventory()
	await settle()
	drawers.gear_panel.refresh_potion_belt()
	await settle()
	var slot = drawers.gear_panel.find_child("PotionBeltSlot0", true, false)
	drawers.inventory_scroll.ensure_control_visible(slot)
	await settle()
	await shot("potion_before_selection")
	var base_duration: int = state.current_target_duration_ms()
	await open_potion_menu(slot)
	var menu: PopupMenu = drawers.gear_panel._potion_use_menu
	check(menu.visible and menu.get_item_text(0) == "Use" and menu.get_item_text(1) == "Sell" and not menu.is_item_disabled(0) and menu.is_item_disabled(1), "combat menu enables Use only")
	menu.id_pressed.emit(menu.get_item_id(0))
	var drink = screen.find_child("PotionUseCue", true, false)
	check(drink != null and not drink.thrown and drink.flask != null, "Use starts the drink animation")
	await shot("chrono_drink_cue")
	await create_timer(0.23).timeout
	await shot("chrono_drink_glow")
	await settle()
	check(state.applied_fight_potions[0].instance_id == chrono and state.carried_potions.size() == 1 and state.carried_potions[0].instance_id == unused, "Use spends the exact carried potion")
	check(screen._fight_timer_label.text == screen._format_fight_timer_ms(base_duration + 3000, false) and not screen._playback_active, "applied Chrono changes the static timer without starting it")
	check(drawers.gear_panel.find_child("PreparedPotionEffects", true, false) == null, "belt has no preparation status text")
	check(state.build_locked and not screen._enemy_panel.fight_button().disabled, "using a potion keeps Fight enabled for a locked rotation")
	await shot("potion_applied")
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and state.applied_fight_potions[0].instance_id == chrono and state.carried_potions.size() == 1, "spent potion effect survives Resume")
	state.set_locked(true)
	var lost := CombatResolver.CombatResult.new()
	var target: Monster = state.current_target_monster()
	check(not state.commit_fight_result(lost, target) and state.applied_fight_potions.size() == 1, "mismatched batch rejects safely")
	var spent: Array = state.applied_fight_potions.duplicate(true)
	game._show_adventure_destination()
	await screen_settled(game)
	screen = game._current_screen
	check(target.absorb == 0 and screen.potion_use_commit(unused), "use Smoke Bomb against zero Absorb")
	var arc = screen.find_child("PotionUseCue", true, false)
	check(arc != null and arc.thrown and arc.flask != null, "Smoke Bomb starts the throw animation")
	await shot("smoke_throw_cue")
	await create_timer(0.28).timeout
	await shot("smoke_throw_impact")
	check(absorb_text(screen) == "-25", "Smoke Bomb changes the visible Absorb readout to -25")
	var drawer_layer = screen.shared_drawers
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		if drawer_layer.inventory.is_open: drawer_layer.toggle_inventory()
		await settle()
		var positions := defense_positions(screen)
		var potion_row: HBoxContainer = screen._applied_potion_row
		var potion_rect := potion_row.get_global_rect()
		check(not positions.is_empty() and positions.has("absorb"), "Smoke Bomb displays Absorb in the enemy defense row")
		check(potion_row.get_child_count() == 2 and potion_row.get_parent() == screen._effect_icons.get_parent() and potion_row.get_child(1).tooltip_text.contains("Smoke Bomb"), "applied potion icons sit beside player buffs with their effect tooltips")
		await shot("potion_buff_area_%d" % dimensions.x)
		drawer_layer.toggle_inventory()
		await settle()
		check(drawer_layer.inventory.is_open and defense_positions(screen) == positions, "enemy defense icons stay fixed under the open Inventory drawer")
		check(potion_row.get_global_rect() == potion_rect, "opening Inventory keeps the potion icons fixed")
		await shot("defenses_under_inventory_%d" % dimensions.x)
	await size_to(Vector2i(1280, 720))
	await click(screen._enemy_panel.fight_button())
	check(screen._playback_active and absorb_text(screen) == "-25", "Absorb icon and value stay visible during playback")
	check(screen._applied_potion_row.visible and screen._applied_potion_row.get_child_count() == 2, "applied potion icons persist during playback")
	await shot("smoke_absorb_playback")
	screen._skip_playback()
	await settle()
	check(not screen._applied_potion_row.visible, "potion icons clear after playback")
	check(not state.last_fight_won and state.applied_fight_potions.is_empty() and state.carried_potions.is_empty(), "defeat clears used effects without refund")
	check(not state.commit_fight_result(lost, target, spent) and state.retry_current_encounter() and state.applied_fight_potions.is_empty(), "duplicate rejected and retry has no effects")
	if state.needs_tavern_map_choice(): state.choose_current_tavern_encounter()
	var flee_potion := give(state, "liquid_luck", "Master")
	check(state.use_fight_potion(flee_potion) and state.flee_encounter() and state.applied_fight_potions.is_empty() and state.carried_potions.is_empty(), "flee forfeits applied potion without returning it")
	for index in RunFlow.tavern_encounter_count():
		if not state.tavern_map_choice_made: state.choose_current_tavern_encounter()
		win_current(state)
		if index + 1 == RunFlow.tavern_encounter_count(): state.complete_expedition_to_town()
		else: state.continue_after_win()
	check(state.acknowledge_ghit_introduction(), "unlock broker")
	state.carried_potions.clear()
	state.town_services.levels.potion_belt = 2
	state._generate_town_upgrades()
	var death := give(state, "death_potion", "Legendary")
	var midas := give(state, "touch_of_midas", "Master")
	var gambler := give(state, "gamblers_brew", "Master")
	var offer: ContractDef = state.pending_contract_offers[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer), offer.offer_node.next_nodes[0].id, state.phase7.revision, state.next_adventure_action_id()), "enter contract")
	for index in 20:
		if state.current_reward().generated_gear_choice_count > 0 or state.current_route_node.next_nodes.is_empty(): break
		win_current(state)
		state.continue_after_win()
		state.choose_contract_route_node(state.current_route_node.next_nodes[0])
	state.rotation.assign(state.unlocked_skills().slice(0, 1))
	state.set_locked(true)
	for id in [death, midas, gambler]: check(state.use_fight_potion(id), "apply opening potion before fight")
	spent = state.applied_fight_potions.duplicate(true)
	target = state.current_target_monster()
	var rotation: Array[Skill] = BuildResolver.resolve_rotation(state.rotation, state.unlocked_skills())
	var result := CombatResolver.resolve_with_potions(rotation, state.current_player_stats(), target, state.current_target_duration_ms(), 5, false, spent)
	check(result.is_win and not result.cast_events.is_empty() and result.duration_ms == state.current_target_duration_ms() and result.total_health_removed == target.hp, "Death Potion clamps health removal and keeps the full rotation")
	game._show_adventure_destination()
	await screen_settled(game)
	screen = game._current_screen
	check(screen._hud_health_bar.value == 0 and not screen._playback_active, "enemy shows zero health before Fight")
	screen._set_playback_speed(1.0)
	await click(screen._enemy_panel.fight_button())
	check(state.last_fight_won and state.carried_potions.is_empty() and state.applied_fight_potions.is_empty() and screen._playback_active, "Fight runs playback after zero health and retires the effects")
	screen._skip_playback()
	await settle()
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "potion reward basis survives Resume")
	var base_gold: int = state.current_base_reward_gold()
	check(state.current_modified_reward_gold() >= state.modified_gold_reward(base_gold) * 2 and state.reward_result_basis.potion_midas == 1, "Midas modifies only victory reward")
	check(state.claim_current_reward() and state.reward_result_basis.bonus_gear_remaining == 1, "Gambler adds an extra independent gear roll")
	var choices: Array = state.visible_pending_reward_choices()
	check(state.pending_reward_choices.size() == choices.size() + 1, "extra roll remains separate from normal choices")
	check(state.skip_pending_reward_gear() and state.visible_pending_reward_choices().size() == 1, "ordinary skip still offers bonus roll")
	var extra_id: String = state.visible_pending_reward_choices()[0].instance_id
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and state.visible_pending_reward_choices()[0].instance_id == extra_id, "pending bonus survives Resume without reroll")
	check(state.skip_pending_reward_gear() and not state.has_pending_reward_choice() and not state.skip_pending_reward_gear(), "bonus resolves once")
	print("M4 T5 potions: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
