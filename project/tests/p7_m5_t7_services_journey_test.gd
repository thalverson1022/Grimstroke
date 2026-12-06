extends "res://tests/p7_memory_gameplay_test.gd"

const Cathedral = preload("res://scripts/systems/cathedral_service.gd")
const Ranges = preload("res://scripts/systems/item_modification_catalog.gd")
const Tier = GearItem.Tier


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated M5 journey profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town = await fresh_town(game)
	var state = root.get_node("BuildState")
	check(_prepare_journey(state), "publish one seeded Adventure fixture")
	var offering_id: String = state.inventory[0].instance_id
	var item: GearItem = state.inventory[1]
	var item_id := item.instance_id
	var original_position: int = state.backpack_position_of(item)
	var token := item.affixes[0].slot_token
	var run_id: String = state.phase7.run_id
	await click(town.find_child("BlacksmithDestination", true, false))
	town.inventory_service_select(item_id)
	await _forge_action(town, state, "reroll", item_id, token)
	await _forge_action(town, state, "forge", item_id, token)
	item = state.blacksmith_owned_item(item_id)
	check(item.successful_rerolls == 1 and item.selected_affix_slot == token and item.forge_locked
		and item.forged_affix_slot == token and item.affixes[0].forge_component > 0.0,
		"the same carried item records Temper and Imbue separately")
	await click(town._back)
	await click(town.find_child("CathedralDestination", true, false))
	await _offer(town, state, offering_id)
	check(state.cathedral_pending_blessing.id == "damage_3", "collect the committed Angelic blessing from the altar")
	await click(town._cathedral_panel.slot)
	check(state.cathedral_blessings.size() == 1 and state.cathedral_blessings[0].attempts == 3, "altar collection activates a three-attempt blessing")
	await _offer(town, state, item_id)
	check(state.cathedral_pending_gear.size() == 1 and state.blacksmith_owned_item(item_id) == null,
		"the Cathedral holds the exact transformed gear until collection")
	var pending: Dictionary = canonical_snapshot(SaveSystem._gear_entry_to_data(state.cathedral_pending_gear[0]))
	var blessings: Array = state.cathedral_blessings.duplicate(true)
	var gold: int = state.gold
	var revision: int = state.phase7.revision
	game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	check(game._current_screen != town and SaveSystem.has_save(), "mounted Save & Quit parks the offering and blessing")
	game._on_continue_pressed()
	await screen_settled(game)
	town = game._current_screen
	check(state.phase7.run_id == run_id and state.gold == gold and state.phase7.revision == revision + 1
		and state.cathedral_blessings == blessings and no_generations(), "Resume consumes the suspension and restores the same run, gold, and active blessing")
	check(state.cathedral_pending_gear.size() == 1 and state.cathedral_return_position == original_position
		and snapshot_equal(canonical_snapshot(SaveSystem._gear_entry_to_data(state.cathedral_pending_gear[0])), pending),
		"Resume restores the exact altar reward, its rolls, history and return slot")
	await click(town.find_child("CathedralDestination", true, false))
	await click(town._cathedral_panel.slot)
	var restored: GearItem = state.backpack_item_at(original_position)
	check(restored != null and restored.instance_id == item_id and restored.tier == Tier.MASTER
		and restored.selected_affix_slot == token and restored.successful_rerolls == 1
		and restored.forged_affix_slot == token and restored.forge_locked and not state.has_pending_cathedral_rewards(),
		"collecting the restored upgrade returns it to its exact Backpack slot with both service histories")
	var affix: StatModifier = restored.affixes[0]
	check(Ranges.contains(Ranges.forge_range(restored, affix), affix.forge_component)
		and is_equal_approx(affix.value, affix.original_roll + affix.forge_component), "transformation keeps a separate legal Imbue bonus")
	check(not state.blacksmith_quote("forge", item_id, token).ok and not state.blacksmith_quote("reroll", item_id, token).ok,
		"the returned item retains the permanent lock against both services")
	_check_blessed_combat(state)
	print("M5-T7 connected services: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _prepare_journey(state) -> bool:
	var candidate = SaveSystem.detached_candidate(state)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7749
	candidate.gold = 1000
	candidate.blacksmith_intro_beat = 3
	candidate.cathedral_intro_beat = 2
	candidate.inventory = [GearGenerator.generate(Tier.BASIC, GearItem.SlotType.CHARM, rng),
		GearGenerator.generate(Tier.BASIC, GearItem.SlotType.HELM, rng)] as Array[GearItem]
	Phase7AdventureState.prepare_items(candidate)
	var offered_key: String = candidate.inventory[0].instance_id.get_slice("/", 2)
	var imbued_key: String = candidate.inventory[1].instance_id.get_slice("/", 2)
	var first_action: int = candidate.phase7.next_action + 1
	for seed in 100000:
		# Temper, Imbue, offer the charm, collect the blessing, then offer the helm.
		var blessing_rng := RunRng.rng_for_context(seed, "cathedral_ritual", [first_action + 2, offered_key])
		if Cathedral.draw(Tier.BASIC, 0, blessing_rng) != "damage_3": continue
		var upgrade_rng := RunRng.rng_for_context(seed, "cathedral_ritual", [first_action + 4, imbued_key])
		if Cathedral.draw(Tier.BASIC, 0, upgrade_rng) != "upgrade_master": continue
		candidate.adventure_seed = seed
		return state._commit_town_candidate(candidate)
	candidate.free()
	return false


func _forge_action(town, state, action: String, id: String, token: String) -> void:
	var forge = town._forge_panel
	await click(forge._actions[action])
	await click(forge._stat_rows[token])
	var quote: Dictionary = state.blacksmith_quote(action, id, token)
	var before: int = state.gold
	var revision: int = state.phase7.revision
	await click(forge.transaction_button)
	var dialog: ConfirmationDialog = forge._confirmation
	check(quote.ok and dialog != null, "mounted Forge opens paid %s confirmation" % action)
	dialog.confirmed.emit()
	dialog.confirmed.emit()
	check(state.gold == before - quote.fee and state.phase7.revision == revision + 1, "%s commits and charges once" % action)
	await settle()


func _offer(town, state, id: String) -> void:
	town.inventory_service_select(id)
	var altar = town._cathedral_panel
	var quote: Dictionary = state.cathedral_quote(id, 0)
	var before: int = state.gold
	var revision: int = state.phase7.revision
	await click(altar._ritual)
	var dialog: ConfirmationDialog = altar._confirmation
	check(quote.ok and dialog != null, "mounted Cathedral quotes the exact offering")
	dialog.confirmed.emit()
	dialog.confirmed.emit()
	check(state.gold == before - quote.fee and state.phase7.revision == revision + 1, "replayed Offer charges and resolves exactly once")
	await create_timer(1.0).timeout
	check(not altar._revealing, "ritual reveal releases collection")


func _check_blessed_combat(state) -> void:
	state.rotation.assign(state.unlocked_skills().filter(func(skill): return skill.id == "skill.stab"))
	var blessing: Array = state.cathedral_blessings.duplicate(true)
	var training: Dictionary = state.resolve_dojo_training({}, 20, 7, state.phase7.revision, state.next_adventure_action_id())
	check(training.has("result") and state.cathedral_blessings == blessing, "Training leaves all three blessing attempts")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id())
		and state.choose_current_tavern_encounter(), "the resumed Adventure enters its first actual fight")
	state.set_locked(true)
	var target: Monster = state.current_target_monster()
	var stats: PlayerStats = state.current_player_stats()
	var unblessed = SaveSystem.detached_candidate(state)
	unblessed.cathedral_blessings.clear()
	var base_stats: PlayerStats = unblessed.current_player_stats()
	unblessed.free()
	var duration: int = state.current_target_duration_ms()
	var seed: int = state.current_combat_rng_seed()
	var ordinary := CombatResolver.resolve(state.rotation, base_stats, target, duration, seed)
	var blessed := CombatResolver.resolve(state.rotation, stats, target, duration, seed)
	check(blessed.is_valid and ordinary.is_valid and not blessed.cast_events.is_empty() and not ordinary.cast_events.is_empty()
		and blessed.cast_events[0].physical_damage > ordinary.cast_events[0].physical_damage,
		"the real resolver applies the collected blessing to the same attack and seed")
	check(state.commit_fight_result(blessed, target) and state.cathedral_blessings[0].attempts == 2,
		"committing the actual resolved attempt consumes one blessing charge")
	check(not state.commit_fight_result(blessed, target) and state.cathedral_blessings[0].attempts == 2,
		"replaying the resolved attempt spends no second charge")
