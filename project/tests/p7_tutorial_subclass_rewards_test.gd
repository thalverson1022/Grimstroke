extends "res://tests/p7_m2_t3_town_test.gd"
## Synthetic profiles only, through the isolated P7 runner.

const EXPECTED := {
	"assassin": [["percent_elemental_damage", 0.30], ["increased_all_stacks", 2.0]],
	"shadow": [["percent_physical_damage", 0.23], ["percent_elemental_damage", 0.35]],
	"bladedancer": [["increased_all_stacks", 2.0], ["crit_chance", 0.03]],
	"thief": [["crit_chance", 0.04], ["increased_gold", 0.25]],
}

func verify_item(item: GearItem, primary: String, encounter: int, label: String) -> void:
	var expected: Array = EXPECTED[primary][encounter - 2]
	check(item != null and item.tier == GearItem.Tier.BASIC and item.slot == (GearItem.SlotType.HELM if encounter == 2 else GearItem.SlotType.ARMOR), label + " Basic slot")
	if item == null: return
	check(item.affixes.size() == 1, label + " exactly one affix")
	if item.affixes.size() != 1: return
	var affix := item.affixes[0]
	check(affix.stat_id == expected[0] and is_equal_approx(affix.value, expected[1]), label + " exact canonical stat and value")
	check(affix.category == StatModifier.StatCategory.BASIC and affix.operation == StatModifier.OperationType.ADD and not affix.is_drawback, label + " Basic positive additive affix")
	check(item.triggered_skill_effects.is_empty() and item.unlocked_skills.is_empty() and not item.reward_magic_find_upgraded, label + " no additional effects or upgrade")

func item_contents(item: GearItem) -> Dictionary:
	return {"id": item.id, "name": item.display_name, "slot": item.slot, "tier": item.tier,
		"stat": item.affixes[0].stat_id, "value": item.affixes[0].value,
		"source": item.source_context, "key": item.deterministic_key}

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated subclass reward paths")
	if failed:
		quit(1)
		return
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	for primary in EXPECTED:
		for encounter in [2, 3]:
			var label := "%s fight %d" % [primary, encounter]
			check(SaveSystem.delete_save(), label + " fresh profile")
			state.reset()
			state.set_class(registry.classes["class.rogue"])
			state.select_tree(registry.trees["tree." + primary])
			check(SaveSystem.save_run(state) and state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), label + " tutorial departure")
			state.current_encounter_index = encounter
			state.run_phase = state.RunPhase.RESULT
			state.last_fight_won = true
			var preview: GearItem = state.current_reward().fixed_gear_rewards[0]
			verify_item(preview, primary, encounter, label + " preview")
			var contents := item_contents(preview)
			check(item_contents(state.current_reward().fixed_gear_rewards[0]) == contents, label + " repeat preview stable")
			state.is_test_mode = true
			check(state.current_reward().fixed_gear_rewards.is_empty(), label + " Test and Practice retain authored encounter rewards")
			state.is_test_mode = false
			var seed_before: int = state.adventure_seed
			state.adventure_seed += 739
			verify_item(state.current_reward().fixed_gear_rewards[0], primary, encounter, label + " another seed")
			state.adventure_seed = seed_before
			# Even a synthetic secondary selection cannot replace the primary rule.
			state.selected_trees.append(registry.trees["tree.thief" if primary != "thief" else "tree.assassin"])
			check(item_contents(state.current_reward().fixed_gear_rewards[0]) == contents, label + " secondary cannot override")
			state.selected_trees.pop_back()
			check(SaveSystem.save_run(state), label + " result saved")
			var gold_before: int = state.gold
			var points_before: int = state.earned_talent_points
			SaveSystem.write_fault = func(stage): return stage == "replacement"
			check(not state.claim_current_reward() and not state.has_claimed_current_reward() and state.gold == gold_before and state.earned_talent_points == points_before and state.equipped_item_for_slot(preview.slot) == null, label + " failed claim atomic")
			SaveSystem.write_fault = Callable()
			check(state.claim_current_reward() and not state.claim_current_reward(), label + " claim exactly once")
			var owned: GearItem = state.inventory.back()
			verify_item(owned, primary, encounter, label + " backpack")
			check(item_contents(owned) == contents and not owned.instance_id.is_empty(), label + " delivered preview with durable identity")
			var payload: Dictionary = SaveSystem._gear_entry_to_data(owned)
			check(SaveSystem.load_run_result(state).status == "loaded" and state.has_claimed_current_reward() and SaveSystem._gear_entry_to_data(state.inventory.back()) == payload and state.equipped_item_for_slot(preview.slot) == null, label + " owned exact reload")
			# Explicit player equip remains preserved by later deliveries.
			state.inventory.clear()
			state.equip(owned)
			state.claimed_reward_encounter_indices.erase(encounter)
			check(SaveSystem.save_run(state) and state.claim_current_reward(), label + " occupied slot claim")
			check(state.inventory.size() == 1 and item_contents(state.inventory[0]) == contents and state.equipped_item_for_slot(preview.slot).instance_id == owned.instance_id, label + " backpack preserves equipped item")
			state.claimed_reward_encounter_indices.erase(encounter)
			for i in state.INVENTORY_CAPACITY - 1:
				state.inventory.append(load("res://data/gear/crude_dagger.tres").duplicate(true))
			check(SaveSystem.save_run(state) and state.claim_current_reward(), label + " full backpack durable claim")
			check(state.has_pending_reward_choice() and state.inventory.size() == state.INVENTORY_CAPACITY, label + " pending without overflow")
			var pending: GearItem = state.pending_reward_choices[0]
			verify_item(pending, primary, encounter, label + " pending")
			check(item_contents(pending) == contents, label + " overflow preserves preview")
			payload = SaveSystem._gear_entry_to_data(pending)
			check(SaveSystem.load_run_result(state).status == "loaded" and SaveSystem._gear_entry_to_data(state.pending_reward_choices[0]) == payload, label + " exact pending reload")
			state.inventory.pop_back()
			check(SaveSystem.save_run(state), label + " make room")
			SaveSystem.write_fault = func(stage): return stage == "replacement"
			check(not state.choose_pending_reward_gear(state.pending_reward_choices[0]) and SaveSystem._gear_entry_to_data(state.pending_reward_choices[0]) == payload, label + " failed overflow delivery preserves item")
			SaveSystem.write_fault = Callable()
			check(state.choose_pending_reward_gear(state.pending_reward_choices[0]) and not state.has_pending_reward_choice(), label + " overflow delivered")
			check(SaveSystem.load_run_result(state).status == "loaded" and SaveSystem._gear_entry_to_data(state.inventory.back()) == payload, label + " delivered overflow exact reload")
	# A previously committed randomized item must survive the new reward table.
	state.inventory.pop_back()
	var legacy_rng := RandomNumberGenerator.new()
	legacy_rng.seed = 78237
	var legacy: GearItem = GearGenerator.generate_from_request({"tier": GearItem.Tier.BASIC,
		"slot": GearItem.SlotType.ARMOR, "rng": legacy_rng, "id": "gear.generated.legacy_tutorial",
		"source_context": "reward_choice:tutorial:3", "source_seed": state.adventure_seed,
		"contract_depth": 1}).item
	# Use a legal arbitrary roll distinct from the current Thief Doublet.
	legacy.affixes[0].stat_id = StatCatalog.PERCENT_PHYSICAL_DAMAGE
	legacy.affixes[0].stat = StatModifier.StatType.PHYSICAL_DAMAGE
	legacy.affixes[0].value = 0.17
	legacy.affixes[0].display_label = StatCatalog.label_for(StatCatalog.PERCENT_PHYSICAL_DAMAGE)
	legacy.display_name = GearGenerator._display_name_for(legacy)
	state.pending_reward_choices.append(legacy)
	check(SaveSystem.save_run(state), "legacy randomized pending fixture committed")
	var legacy_payload: Dictionary = SaveSystem._gear_entry_to_data(state.pending_reward_choices[0])
	check(SaveSystem.load_run_result(state).status == "loaded" and SaveSystem._gear_entry_to_data(state.pending_reward_choices[0]) == legacy_payload, "legacy randomized pending exact reload")
	check(state.choose_pending_reward_gear(state.pending_reward_choices[0]), "legacy randomized pending delivery")
	check(SaveSystem.load_run_result(state).status == "loaded" and SaveSystem._gear_entry_to_data(state.inventory.back()) == legacy_payload, "legacy randomized owned item remains unchanged")
	print("Phase7 tutorial subclass rewards: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
