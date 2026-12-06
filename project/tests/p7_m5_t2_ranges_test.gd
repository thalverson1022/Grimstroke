extends "res://tests/p7_m2_t3b_ui_test.gd"

const Catalog := preload("res://scripts/systems/item_modification_catalog.gd")
const ItemState := preload("res://scripts/systems/item_modification_state.gd")
const BASIC := StatModifier.StatCategory.BASIC
const RARE := StatModifier.StatCategory.RARE


func run() -> void:
	check_generated()
	check_authored()
	check_legendary_round_trips()
	check_components()
	print("M5 T2 ranges: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_generated() -> void:
	var missing_forge_keys := PackedStringArray()
	var rejected_rolls := PackedStringArray()
	for slot in GearItem.universal_slot_order():
		for category in [BASIC, RARE]:
			var source_category := StatCatalog.CATEGORY_BASIC if category == BASIC else StatCatalog.CATEGORY_RARE
			for entry in StatCatalog.pool_for_slot(slot, source_category):
				if entry.weight <= 0:
					continue
				var item := generated_item(slot, GearItem.Tier.EPIC)
				var modifier := affix(entry.stat_id, category)
				if Catalog.forge_range_for(item, modifier).is_empty():
					missing_forge_keys.append("%d/%d/%s" % [slot, category, entry.stat_id])
		for tier in [GearItem.Tier.BASIC, GearItem.Tier.MASTER, GearItem.Tier.EPIC,
				GearItem.Tier.CURSED, GearItem.Tier.CHAOS, GearItem.Tier.UNIQUE]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 231 + slot * 7 + tier
			var generated := GearGenerator.generate_from_request({"slot": slot, "tier": tier, "rng": rng,
				"value_scale": 1.25, "contract_depth": 12})
			var item: GearItem = generated.get("item")
			if item == null:
				rejected_rolls.append("missing item %d/%d" % [slot, tier])
				continue
			for modifier in item.affixes:
				Catalog.initialize_original_range(item, modifier)
				if not Catalog.contains(Catalog.original_range(item, modifier), modifier.value):
					rejected_rolls.append("%d/%d/%s" % [slot, tier, modifier.stat_id])
				if modifier.category == StatModifier.StatCategory.SPECIAL and not Catalog.forge_range_for(item, modifier).is_empty():
					missing_forge_keys.append("unexpected special key %d/%s" % [slot, modifier.stat_id])
	check(missing_forge_keys.is_empty(), "eligible procedural forge keys and excluded Unique Specials: " + str(missing_forge_keys))
	check(rejected_rolls.is_empty(), "production rolls match saved range bounds and precision: " + str(rejected_rolls))


func check_authored() -> void:
	var roster := LegendaryCatalog.all_items()
	var normal_stats := {}
	var rejected_affixes := PackedStringArray()
	var excluded_payloads := 0
	for definition in roster:
		var item := definition.duplicate(true) as GearItem
		for modifier in item.affixes:
			Catalog.initialize_original_range(item, modifier)
			var original := Catalog.original_range(item, modifier)
			if not Catalog.contains(original, modifier.value) or original.get("min") != original.get("max"):
				rejected_affixes.append(item.id + "/" + modifier.stat_id)
			var forge := Catalog.forge_range_for(item, modifier)
			if modifier.category in [BASIC, RARE]:
				normal_stats[modifier.stat_id] = true
				if forge.is_empty():
					rejected_affixes.append(item.id + "/forge/" + modifier.stat_id)
			else:
				if forge.is_empty():
					excluded_payloads += 1
				else:
					rejected_affixes.append(item.id + "/unexpected forge payload")
	check(roster.size() == 20 and normal_stats.size() == 20 and rejected_affixes.is_empty(),
		"all 20 Legendary items retain fixed original rolls and their 20 normal stat types support forging: " + str(rejected_affixes))
	check(excluded_payloads == 1, "Wyvern Poison-interval compatibility payload is excluded from forging")
	var checked_tutorial := 0
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	for primary_id in ["tree.assassin", "tree.shadow", "tree.bladedancer", "tree.thief"]:
		state.selected_trees.assign([registry.trees[primary_id]])
		for encounter_index in [2, 3]:
			state.current_encounter_index = encounter_index
			var item: GearItem = state._tutorial_subclass_reward()
			var modifier := item.affixes[0]
			Catalog.initialize_original_range(item, modifier)
			var range := Catalog.original_range(item, modifier)
			if Catalog.contains(range, modifier.value) and range.get("min") == range.get("max") \
					and modifier.range_id.begins_with("tutorial:") and not Catalog.forge_range_for(item, modifier).is_empty():
				checked_tutorial += 1
	check(checked_tutorial == 8, "all eight subclass tutorial rewards resolve to fixed originals and approved forge ranges")
	var coin := (load("res://data/gear/lucky_coin.tres") as GearItem).duplicate(true) as GearItem
	var coin_affix := coin.affixes[0]
	Catalog.initialize_original_range(coin, coin_affix)
	check(bounds(Catalog.original_range(coin, coin_affix), 0.05, 0.05, 0.0)
		and bounds(Catalog.forge_range_for(coin, coin_affix), 0.01, 0.02, 0.01), "Lucky Coin has fixed original and separate forge bonus")
	coin.tier = GearItem.Tier.MASTER
	var regenerated := affix(StatCatalog.BASE_DAMAGE)
	Catalog.initialize_original_range(coin, regenerated)
	check(coin.source_kind == GearItem.SourceKind.FIXED and regenerated.range_id.begins_with("roll:")
		and bounds(Catalog.original_range(coin, regenerated), 7.0, 11.0, 1.0),
		"rarity regeneration can install procedural bounds without changing Lucky Coin definition identity")
	var crude := load("res://data/gear/crude_dagger.tres") as GearItem
	check(crude.affixes.is_empty() and Catalog.forge_range_for(crude, affix(StatCatalog.BASE_DAMAGE)).is_empty(), "Crude Dagger has no forge stat")
	var arctic := LegendaryCatalog.all_items().filter(func(item: GearItem): return item.id.ends_with("arctic_mittens"))[0] as GearItem
	var arctic_cooldown := arctic.affixes[2]
	check(bounds(Catalog.forge_range_for(arctic, arctic_cooldown), 0.01, 0.02, 0.01)
		and Catalog.forge_range_for(generated_item(GearItem.SlotType.HANDS, GearItem.Tier.EPIC), arctic_cooldown).is_empty(),
		"Arctic Mittens' authored Basic cooldown mapping leaves the procedural Basic pool unchanged")


func check_legendary_round_trips() -> void:
	var record := Phase7AdventureState.fresh()
	var checked_items := 0
	var found_bandit_payload := false
	var found_bejeweled_payload := false
	for definition in LegendaryCatalog.all_items():
		var item := Phase7AdventureState._identify(definition, record)
		item.set_meta("save_source_path", definition.resource_path)
		for modifier in item.affixes:
			var forge := Catalog.forge_range_for(item, modifier)
			if forge.is_empty():
				continue
			modifier.forge_range_id = forge.id
			modifier.forge_component = forge.max
			modifier.value = modifier.original_roll + modifier.forge_component
			item.forged_affix_slot = modifier.slot_token
			item.forge_locked = true
			break
		var encoded: Dictionary = SaveSystem._gear_entry_to_data(item)
		var parsed := StrictSaveJson.read(JSON.stringify(encoded, "", true, true))
		check(parsed.error == "" and parsed.data is Dictionary, item.id + " parses as a serialized item")
		if not parsed.data is Dictionary:
			continue
		var entry: Dictionary = parsed.data
		var error := ItemState.entry_error(entry)
		check(item.forge_locked and error.is_empty(), item.id + " validates with one normal forge bonus " + error)
		if not error.is_empty():
			continue
		var restored := SaveSystem._gear_from_entry(entry)
		var restored_entry: Dictionary = SaveSystem._gear_entry_to_data(restored)
		check(restored_entry.affixes == entry.affixes and restored_entry.item_history == entry.item_history
			and restored.instance_id == item.instance_id and restored.id == definition.id,
			item.id + " restores exact components, slot identities and forge history")
		check(restored.legendary_effect_id == definition.legendary_effect_id
			and SaveSystem._skill_ids(restored.unlocked_skills) == SaveSystem._skill_ids(definition.unlocked_skills)
			and restored.triggered_skill_effects.size() == definition.triggered_skill_effects.size()
			and restored.physical_damage_per_gold == definition.physical_damage_per_gold
			and restored.min_cast_time_proc_chance == definition.min_cast_time_proc_chance,
			item.id + " restores signature, granted skills, triggers and effect values")
		if item.id.ends_with("bandit_blade"):
			found_bandit_payload = restored.physical_damage_per_gold == 0.1
		if item.id.ends_with("bejeweled_push_dagger"):
			found_bejeweled_payload = restored.min_cast_time_proc_chance == 0.4
		checked_items += 1
		if item.legendary_effect_id == "wyvern":
			check_invalid_legendary_affixes(entry)
	check(checked_items == 20 and found_bandit_payload and found_bejeweled_payload,
		"all 20 forged Legendary instances restore, including Bandit Blade and Bejeweled Push Dagger effect values")


func check_invalid_legendary_affixes(entry: Dictionary) -> void:
	var omitted := entry.duplicate(true)
	var removed: Dictionary = omitted.affixes.pop_back()
	omitted.item_history.retired_slots.append(removed.slot_token)
	check(not ItemState.entry_error(omitted).is_empty(), "Legendary compatibility affix omission rejected despite a valid tombstone")
	var duplicate := entry.duplicate(true)
	var duplicate_row: Dictionary = duplicate.affixes[1].duplicate(true)
	duplicate_row.slot_token = removed.slot_token
	duplicate.affixes[duplicate.affixes.size() - 1] = duplicate_row
	check(not ItemState.entry_error(duplicate).is_empty(), "duplicated Legendary normal affix rejected despite distinct slot tokens and unchanged count")


func check_components() -> void:
	var item := generated_item(GearItem.SlotType.WEAPON, GearItem.Tier.EPIC)
	item.generation_value_scale = 0.8
	item.generation_contract_depth = 12
	var modifier := affix(StatCatalog.INCREASED_GOLD, RARE)
	Catalog.initialize_original_range(item, modifier)
	var original := Catalog.original_range(item, modifier)
	var forge := Catalog.forge_range_for(item, modifier)
	check(bounds(original, 1.08, 2.16, 0.01), "Epic original gold roll uses the Rare category, rarity, depth and value scale")
	check(bounds(forge, 0.10, 0.20, 0.01) and Catalog.contains(forge, 0.19) and not Catalog.contains(forge, 0.195),
		"Master-category forge gold uses independent scale and 0.01 precision")
	modifier.forge_range_id = forge.id
	check(Catalog.forge_range(item, modifier) == forge, "stored forge key resolves its own bounds")
	modifier.forge_range_id = Catalog.forge_range_for(item, affix(StatCatalog.INCREASED_GOLD)).id
	check(Catalog.forge_range(item, modifier).is_empty(), "wrong forge category key rejected")
	modifier.range_id = "roll:unknown"
	check(Catalog.original_range(item, modifier).is_empty(), "unknown original key rejected")
	modifier.range_id = original.id
	modifier.stat_id = "unknown_stat"
	check(Catalog.original_range(item, modifier).is_empty(), "unknown stat cannot fall back to a procedural legacy projection")
	var ring := generated_item(GearItem.SlotType.TRINKET, GearItem.Tier.MASTER)
	var damage := affix(StatCatalog.BASE_DAMAGE)
	var damage_forge := Catalog.forge_range_for(ring, damage)
	check(bounds(damage_forge, 1.0, 3.0, 1.0) and not Catalog.contains(damage_forge, 2.5)
		and Catalog.forge_range_for(item, damage).id != damage_forge.id, "ring base damage has slot-specific key, range and integer precision")
	var chaos := generated_item(GearItem.SlotType.WEAPON, GearItem.Tier.CHAOS)
	var drawback := affix(StatCatalog.BASE_DAMAGE, StatModifier.StatCategory.DRAWBACK)
	Catalog.initialize_original_range(chaos, drawback)
	var negative := Catalog.original_range(chaos, drawback)
	var negative_forge := Catalog.forge_range_for(chaos, drawback)
	check(bounds(negative, -15.0, -6.0, 1.0) and bounds(negative_forge, -2.0, -1.0, 1.0),
		"largest legal values are the least harmful endpoints of both Chaos components")
	drawback.range_id = Catalog.generated_original_range(chaos, drawback, true).id
	drawback.category = BASIC
	drawback.is_drawback = false
	drawback.forge_range_id = Catalog.forge_range_for(chaos, drawback).id
	check(bounds(Catalog.original_range(chaos, drawback), 6.0, 15.0, 1.0)
		and bounds(Catalog.forge_range(chaos, drawback), 1.0, 2.0, 1.0), "converted Chaos ranges preserve the original magnitudes of both components")
	chaos.tier = GearItem.Tier.CURSED
	drawback.category = StatModifier.StatCategory.DRAWBACK
	drawback.is_drawback = true
	drawback.range_id = Catalog.BASELINE_ID
	Catalog.initialize_original_range(chaos, drawback)
	check(bounds(Catalog.original_range(chaos, drawback), -13.0, -5.0, 1.0)
		and Catalog.forge_range_for(chaos, drawback).is_empty(), "Cursed drawback preserves its least harmful roll and cannot receive a forge bonus")


func generated_item(slot: GearItem.SlotType, tier: GearItem.Tier) -> GearItem:
	var item := GearItem.new()
	item.slot = slot
	item.tier = tier
	item.source_kind = GearItem.SourceKind.GENERATED
	return item


func affix(stat_id: String, category: int = BASIC) -> StatModifier:
	var modifier := StatModifier.new()
	modifier.stat_id = stat_id
	modifier.stat = GearGenerator._legacy_stat_for_stat_id(stat_id)
	modifier.category = category
	modifier.is_drawback = category == StatModifier.StatCategory.DRAWBACK
	return modifier


func bounds(range: Dictionary, minimum: float, maximum: float, step: float) -> bool:
	return not range.is_empty() and is_equal_approx(range.min, minimum) and is_equal_approx(range.max, maximum) and range.step == step
