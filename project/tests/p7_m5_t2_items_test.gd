extends "res://tests/p7_memory_gameplay_test.gd"
const ItemState = preload("res://scripts/systems/item_modification_state.gd")
const Ranges = preload("res://scripts/systems/item_modification_catalog.gd")

func gear_snapshot(state) -> Dictionary:
	var result := {}
	for field in Phase7AdventureState.EQUIPMENT:
		result[field] = SaveSystem._gear_entry_to_data(state.get(field))
	for field in ["inventory", "shop_offers", "pending_reward_choices"]:
		result[field] = SaveSystem._gear_list_to_data(state.get(field))
	return canonical_snapshot(result)

func apply_fixture_forge(item: GearItem, index: int) -> void:
	var modifier := item.affixes[index]
	var bounds := Ranges.forge_range_for(item, modifier)
	check(not bounds.is_empty(), "fixture has legal separate forge range")
	if bounds.is_empty(): return
	modifier.forge_range_id = bounds.id
	modifier.forge_component = bounds.min
	modifier.value = modifier.original_roll + modifier.forge_component
	item.forged_affix_slot = modifier.slot_token
	item.forge_locked = true

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated M5 item paths")
	check(Phase7AdventureBoundary.initialize(), "M5 release initialized")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "initial stock has range provenance")
	var candidate = SaveSystem.detached_candidate(state)
	var rng := RandomNumberGenerator.new()
	rng.seed = 54618
	for index in Phase7AdventureState.EQUIPMENT.size():
		var slot: int = GearItem.universal_slot_order()[index]
		candidate.set(Phase7AdventureState.EQUIPMENT[index], GearGenerator.generate(GearItem.Tier.EPIC, slot, rng))
	var authored := load("res://data/gear/wyvern_kriss.tres") as GearItem
	var authored_value := authored.affixes[0].value
	candidate.inventory = [candidate._detach_catalog_gear(authored), GearGenerator.generate(GearItem.Tier.CURSED, GearItem.SlotType.HELM, rng)] as Array[GearItem]
	candidate.inventory.append(candidate._detach_catalog_gear(load("res://data/gear/lucky_coin.tres")))
	candidate.pending_reward_choices = [GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.HANDS, rng)] as Array[GearItem]
	Phase7AdventureState.prepare_items(candidate)
	for field in Phase7AdventureState.EQUIPMENT: apply_fixture_forge(candidate.get(field), 0)
	apply_fixture_forge(candidate.inventory[0], 0)
	# Model a returned Master Coin without changing its instance or Blacksmith history.
	var coin: GearItem = candidate.inventory[2]
	var coin_token := coin.affixes[0].slot_token
	var generated := GearGenerator.generate(GearItem.Tier.MASTER, GearItem.SlotType.TRINKET, rng)
	coin.tier = GearItem.Tier.MASTER
	coin.affixes = generated.affixes
	coin.affixes[0].slot_token = coin_token
	coin.affixes[1].slot_token = ItemState.allocate_slot(coin)
	coin.selected_affix_slot = coin_token
	coin.successful_rerolls = 2
	for affix in coin.affixes:
		affix.original_roll = affix.value
		affix.range_id = Ranges.generated_original_range(coin, affix).id
	apply_fixture_forge(coin, 0)
	var cursed: GearItem = candidate.inventory[1]
	var removed := ""
	for affix in cursed.affixes:
		if affix.is_drawback:
			removed = affix.slot_token
			break
	check(removed != "", "cursed fixture contains removable curse")
	cursed.selected_affix_slot = removed
	cursed.successful_rerolls = 3
	var old_next := cursed.next_affix_slot
	check(ItemState.retire_slot(cursed, removed), "purification records removed selected-slot tombstone")
	check(cursed.selected_affix_slot == removed and cursed.successful_rerolls == 3 and cursed.next_affix_slot == old_next, "purification cannot replace reroll target or reduce fee history")
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "modified fixture commits atomically: " + SaveSystem.last_error)
	candidate.free()
	check(authored.affixes[0].value == authored_value and authored.instance_id == "" and not authored.forge_locked, "cached Legendary definition is untouched")
	var exact := gear_snapshot(state)
	for failure in ["write", "flush", "replacement"]:
		SaveSystem.write_fault = func(stage): return stage == failure
		check(not SaveSystem.suspend_run(state) and snapshot_equal(gear_snapshot(state), exact) and not SaveSystem.has_save(), "failed modified-item suspension preserves state " + failure)
		SaveSystem.write_fault = Callable()
		check(SaveSystem.suspend_run(state), "modified-item Save & Quit retry " + failure + ": " + SaveSystem.last_error)
		check(SaveSystem.resume_run_result(state).status == "loaded", "modified-item consuming Resume " + failure + ": " + SaveSystem.last_error)
		check(snapshot_equal(gear_snapshot(state), exact) and no_generations(), "all equipped/carried/stock/pending components and history restore exactly")
	check(state.inventory[0].legendary_effect_id == "wyvern" and state.inventory[0].affixes[0].value > authored_value, "Legendary normal bonus survives without canonical reset")
	var before_revision: int = state.phase7.revision
	candidate = SaveSystem.detached_candidate(state)
	candidate.inventory[0].affixes[0].value += 1.0
	candidate.gold -= 10
	check(not SaveSystem.commit_candidate(state, candidate, before_revision, state.next_adventure_action_id()) and state.phase7.revision == before_revision and snapshot_equal(gear_snapshot(state), exact), "invalid component candidate cannot spend or mutate live items")
	candidate.free()
	# Mutations are untrusted snapshots, not live fixtures repaired by prepare_items.
	var valid := SaveSystem._serialize(state)
	valid.suspension = SaveSystem.SUSPENSION
	for mutation in ["total", "original_nan", "unknown_range", "revision", "forge_range", "missing_lock", "double_forge", "count", "unknown_selected", "reused_tombstone", "counter", "foreign_token", "old_schema", "special_forge", "resource_shortcut", "definition_path", "signature", "effect_payload", "duplicate_stat", "missing_affix", "label_type"]:
		var bad := valid.duplicate(true)
		var item: Dictionary = bad.inventory[0]
		match mutation:
			"label_type": item.affixes[0].display_label = {}
			"duplicate_stat":
				var duplicate: Dictionary = bad.equipped_weapon.affixes[1].duplicate(true)
				duplicate.slot_token = bad.equipped_weapon.affixes[2].slot_token
				bad.equipped_weapon.affixes[2] = duplicate
			"missing_affix":
				item.affixes.pop_back()
				item.item_history.next_slot -= 1
			"resource_shortcut": item.resource_path = "res://data/gear/lucky_coin.tres"
			"definition_path": item.definition_path = "res://data/gear/lucky_coin.tres"
			"signature": item.legendary_effect_id = "bandit"
			"effect_payload": item.min_cast_time_proc_chance = 1.0
			"total": item.affixes[0].value += 1
			"original_nan": item.affixes[0].original_roll = INF
			"unknown_range": item.affixes[0].range_id = "unknown:future"
			"revision": item.affixes[0].range_revision = 999
			"forge_range": item.affixes[0].forge_range_id = "unknown:future"
			"missing_lock": item.item_history.forge_locked = false
			"double_forge":
				item.affixes[1].forge_component = 0.1
				item.affixes[1].value += 0.1
			"count": item.item_history.reroll_count = 1
			"unknown_selected":
				bad.inventory[1].item_history.selected_slot = bad.inventory[1].instance_id + "/affix/999"
			"reused_tombstone": bad.inventory[1].affixes[0].slot_token = removed
			"counter": item.item_history.next_slot = 0
			"foreign_token": item.affixes[0].slot_token = bad.inventory[1].affixes[0].slot_token
			"old_schema": item.item_schema = 1
			"special_forge":
				item.affixes[0].category = StatModifier.StatCategory.SPECIAL
		check(SaveSystem._data_error(bad) != "", "reject invalid item semantics: " + mutation)
		if mutation == "original_nan": continue # JSON cannot represent infinity faithfully.
		var bytes := JSON.stringify(bad)
		put(SaveSystem.save_path, bytes)
		check(SaveSystem.resume_run_result(state).status == "failed" and snapshot_equal(gear_snapshot(state), exact) and FileAccess.get_file_as_string(SaveSystem.save_path) == bytes, "malformed item Resume preserves file/live state: " + mutation)
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path)) == OK, "remove isolated invalid snapshot")
	# Slot allocation is monotonic even after removal and array compaction.
	var detached: GearItem = state.inventory[1].duplicate(true)
	var token := ItemState.allocate_slot(detached)
	check(token != removed and token.ends_with("/" + str(old_next)) and detached.next_affix_slot == old_next + 1, "next affix never reuses removed identity")
	check(not ItemState.retire_slot(state.inventory[0].duplicate(true), state.inventory[0].forged_affix_slot), "cannot retire a forged slot")
	var practice := TrainingRoomState.new()
	practice.content_registry = registry
	check(PracticeSaveSystem.save_setup(practice, true), "Practice keeps independent schema")
	var practice_data: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(PracticeSaveSystem.save_path)).data
	for item in practice_data.items.values():
		if item != null: check(item.item_schema == 1 and item.item_history.size() == 4, "Practice retains schema-1 item representation")
	var restored_practice := TrainingRoomState.new()
	restored_practice.content_registry = registry
	check(PracticeSaveSystem.load_setup(restored_practice).status == "loaded", "independent Practice still restores")
	print("M5 T2 items: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
