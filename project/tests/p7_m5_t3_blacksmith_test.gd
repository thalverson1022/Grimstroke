extends "res://tests/p7_memory_gameplay_test.gd"

const Blacksmith = preload("res://scripts/systems/blacksmith_service.gd")
const ItemState = preload("res://scripts/systems/item_modification_state.gd")
const Ranges = preload("res://scripts/systems/item_modification_catalog.gd")


func _find_slot(item: GearItem, category: int) -> String:
	for modifier in item.affixes:
		if modifier.category == category:
			return modifier.slot_token
	return ""


func _modifier_in_slot(item: GearItem, token: String) -> StatModifier:
	for modifier in item.affixes:
		if modifier.slot_token == token:
			return modifier
	return null


func _item_snapshot(item: GearItem) -> Dictionary:
	return canonical_snapshot(SaveSystem._gear_entry_to_data(item))


func _pay(state, action: String, item_id: String, token: String, fee: int) -> bool:
	var quote: Dictionary = state.blacksmith_quote(action, item_id, token)
	check(quote.ok and quote.fee == fee, "quote exact %s fee %d" % [action, fee])
	var before: int = state.gold
	var revision: int = state.phase7.revision
	var receipt: String = state.next_adventure_action_id()
	var success: bool = state.commit_blacksmith(action, item_id, token, fee, revision, receipt)
	check(success, "commit %s: %s" % [action, SaveSystem.last_error])
	check(state.gold == before - fee and state.phase7.revision == revision + 1 and state.phase7.actions.count(receipt) == 1, "commit charges and issues one receipt")
	check(not state.commit_blacksmith(action, item_id, token, fee, revision, receipt) and state.gold == before - fee, "repeat confirmation has no effect")
	return success


func _forge_checks(item: GearItem, before: GearItem) -> void:
	check(item.forge_locked and not item.forged_affix_slot.is_empty(), "Forge permanently locks the whole item")
	for modifier in item.affixes:
		var old := _modifier_in_slot(before, modifier.slot_token)
		check(old != null and modifier.original_roll == old.original_roll and modifier.range_id == old.range_id and modifier.stat_id == old.stat_id, "Forge preserves each original roll and identity")
		if modifier.slot_token == item.forged_affix_slot:
			var base := Ranges.forge_range_for(item, modifier)
			var actual := Ranges.forge_range(item, modifier)
			var multiplier := 1.0 if base.max < 0.0 else 2.0
			check(is_equal_approx(actual.min, base.min * multiplier) and is_equal_approx(actual.max, base.max * multiplier)
				and Ranges.contains(actual, modifier.forge_component) and is_equal_approx(modifier.value, old.value + modifier.forge_component),
				"Imbue uses doubled beneficial bonus bounds and preserves drawback bounds")
		else:
			check(modifier.forge_component == 0.0 and modifier.value == old.value, "Each unselected stat retains its full value")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated M5 Blacksmith paths")
	check(Phase7AdventureBoundary.initialize(), "M5 release initialized")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "materialize initial town stock")
	var candidate = SaveSystem.detached_candidate(state)
	candidate.gold = 1500
	candidate.town_services.levels.purchase_discount = 1
	candidate.town_services.levels.reroll_discount = 1
	candidate.relic_purchase_order = ["purchase_discount", "reroll_discount"]
	candidate.shop_reroll_cost = 4
	candidate._generate_town_upgrades()
	var rng := RandomNumberGenerator.new()
	rng.seed = 835213
	var wyvern := load("res://data/gear/wyvern_kriss.tres") as GearItem
	var coin := load("res://data/gear/lucky_coin.tres") as GearItem
	candidate.equipped_weapon = candidate._detach_catalog_gear(wyvern)
	candidate.equipped_trinket = candidate._detach_catalog_gear(coin)
	var hood := GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.HELM, rng)
	hood.source_context = "reward_choice:tutorial:2"
	var hood_roll := GearGenerator._make_modifier_from_stat_id(StatCatalog.PERCENT_ELEMENTAL_DAMAGE, StatCatalog.CATEGORY_BASIC, false, hood.tier, hood.slot, rng, 1.0, 0)
	hood.affixes[0] = hood_roll.modifier
	hood.affixes[0].value = 0.30
	candidate.equipped_helm = hood
	candidate.equipped_charm = GearGenerator.generate(GearItem.Tier.UNIQUE, GearItem.SlotType.CHARM, rng)
	var gloves := GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.HANDS, rng)
	var damage := GearGenerator._make_modifier_from_stat_id(StatCatalog.BASE_DAMAGE, StatCatalog.CATEGORY_BASIC, false, gloves.tier, gloves.slot, rng, 1.0, 0)
	gloves.affixes[0] = damage.modifier
	candidate.equipped_hands = gloves
	for draw in 64:
		var chaos := GearGenerator.generate(GearItem.Tier.CHAOS, GearItem.SlotType.LEGS, rng)
		if chaos.affixes.any(func(modifier): return modifier.is_drawback) and chaos.affixes.any(func(modifier): return not modifier.is_drawback):
			candidate.equipped_legs = chaos
			break
	candidate.inventory = [GearGenerator.generate(GearItem.Tier.EPIC, GearItem.SlotType.HELM, rng),
		GearGenerator.generate(GearItem.Tier.CURSED, GearItem.SlotType.ARMOR, rng),
		GearGenerator.generate(GearItem.Tier.MASTER, GearItem.SlotType.TRINKET, rng)] as Array[GearItem]
	if not SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()):
		check(false, "publish Blacksmith fixture: " + SaveSystem.last_error)
		candidate.free()
		quit(1)
		return
	candidate.free()
	check(state.equipped_legs != null and state.inventory_space_available() == 0, "mixed-sign Chaos and full backpack fixture")
	var epic: GearItem = state.inventory[0]
	var epic_id := epic.instance_id
	var rare := _find_slot(epic, Ranges.RARE)
	var basic := _find_slot(epic, Ranges.BASIC)
	var before := _item_snapshot(epic)
	var before_gold: int = state.gold
	var revision: int = state.phase7.revision
	var receipt: String = state.next_adventure_action_id()
	var quote: Dictionary = state.blacksmith_quote("reroll", epic_id, rare)
	check(quote.ok and quote.fee == 37 and quote.targets.size() == 1 and quote.targets[0].probability == 1.0, "Epic RARE selected reroll quote")
	check(state.current_shop_discount() >= 0.05 and state.shop_reroll_cost == 4 and quote.fee == 37 and state.blacksmith_quote("forge", epic_id, rare).fee == 170, "active Shop and reroll discounts do not change either Blacksmith fee")
	check(not state.commit_blacksmith("reroll", epic_id, rare, 36, revision, receipt), "reject misquoted price")
	check(not state.commit_blacksmith("reroll", epic_id, rare, 37, revision - 1, receipt), "reject stale revision")
	check(not state.commit_blacksmith("reroll", epic_id, rare, 37, revision, receipt + "0"), "reject foreign receipt")
	check(not state.commit_blacksmith("reroll", epic_id, rare, 37, revision, receipt, "Shop"), "reject wrong destination")
	check(not state.commit_blacksmith("reroll", epic_id, rare + "9", 37, revision, receipt), "reject unknown slot")
	check(not state.commit_blacksmith("sell", epic_id, rare, 37, revision, receipt), "reject unknown action")
	check(not state.blacksmith_quote("forge", state.shop_offers[0].instance_id, state.shop_offers[0].affixes[0].slot_token).ok, "unsold stock is outside service ownership")
	state.is_test_mode = true
	check(not state.blacksmith_quote("reroll", epic_id, rare).ok, "test mode cannot use Adventure services")
	state.is_test_mode = false
	var phase: int = state.run_phase
	for unavailable in [state.RunPhase.FIGHTING, state.RunPhase.RESULT, state.RunPhase.RUN_ENDED]:
		state.run_phase = unavailable
		check(not state.blacksmith_quote("reroll", epic_id, rare).ok, "Blacksmith disabled outside town planning phase " + str(unavailable))
	state.run_phase = phase
	state.gold = 36
	check(not state.blacksmith_quote("reroll", epic_id, rare).ok and not state.commit_blacksmith("reroll", epic_id, rare, 37, revision, receipt), "reject unaffordable action")
	state.gold = before_gold
	var prediction := epic.duplicate(true) as GearItem
	check(Blacksmith.apply(prediction, "reroll", rare, quote, state.adventure_seed), "predict deterministic committed reroll for comparison")
	for preview in 8:
		check(state.blacksmith_quote("reroll", epic_id, basic).ok and state.blacksmith_quote("forge", epic_id, basic).ok, "preview and cancel independently of selected slot")
	check(state.phase7.revision == revision and state.next_adventure_action_id() == receipt and state.gold == before_gold and snapshot_equal(_item_snapshot(epic), before), "quotes and rejected confirmations preserve wallet, history, revision and actions")
	_pay(state, "reroll", epic_id, rare, 37)
	epic = state.blacksmith_owned_item(epic_id)
	check(snapshot_equal(_item_snapshot(epic), _item_snapshot(prediction)), "canceled quotes did not advance seeded outcome")
	check(epic.selected_affix_slot == rare and epic.successful_rerolls == 1 and _modifier_in_slot(epic, rare).category == Ranges.RARE, "first paid reroll preserves RARE category and fixes slot")
	check(not state.blacksmith_quote("reroll", epic_id, basic).ok and state.blacksmith_quote("reroll", epic_id, rare).fee == 75, "only selected slot is eligible and charges half the original next fee")
	check(state.blacksmith_quote("forge", epic_id, rare).fee == 170, "Forge price is independent of reroll history")
	check(state.blacksmith_quote("reroll", state.inventory[2].instance_id, state.inventory[2].affixes[0].slot_token).fee == 27, "another item retains its own base fee")
	check(state.equip_from_inventory(epic) and state.equipped_helm.instance_id == epic_id and state.blacksmith_quote("reroll", epic_id, rare).fee == 75, "equipping preserves reroll slot and fee")
	_pay(state, "reroll", epic_id, rare, 75)
	check(state.equipped_helm.successful_rerolls == 2 and state.blacksmith_quote("reroll", epic_id, rare).fee == 150, "equipped reroll publishes immediately at the next discounted fee")
	var stat_ids := {}
	for modifier in state.equipped_helm.affixes:
		stat_ids[StatCatalog.canonical_id_for_modifier(modifier)] = true
	check(stat_ids.size() == state.equipped_helm.affixes.size(), "reroll never duplicates a different slot's canonical stat")
	check(Blacksmith.reroll_fee(GearItem.Tier.BASIC, 58) == 5044031582654955520 and Blacksmith.reroll_fee(GearItem.Tier.BASIC, 59) == 0 and Blacksmith.reroll_fee(GearItem.Tier.BASIC, 2147483647) == 0, "checked escalation rejects the first overflow and large shifts")
	var too_costly := state.equipped_helm.duplicate(true) as GearItem
	too_costly.successful_rerolls = 59
	quote = Blacksmith.quote(too_costly, "reroll", rare, Blacksmith.MAX_FEE)
	check(not quote.ok and quote.fee == 0, "an overflowing fee cannot become a cheap or negative purchase")
	var fixed_coin: GearItem = state.equipped_trinket
	var coin_token := fixed_coin.affixes[0].slot_token
	check(fixed_coin.affixes[0].range_id.begins_with("authored:"), "Lucky Coin begins with authored singleton range")
	_pay(state, "reroll", fixed_coin.instance_id, coin_token, 17)
	check(state.equipped_trinket.affixes[0].range_id.begins_with("roll:") and state.equipped_trinket.selected_affix_slot == coin_token and coin.instance_id == "" and coin.affixes[0].value == 0.05, "Lucky Coin reroll gets procedural range without mutating its definition")
	var fixed_hood: GearItem = state.inventory.back()
	var hood_token := fixed_hood.affixes[0].slot_token
	check(fixed_hood.affixes[0].range_id.begins_with("tutorial:"), "tutorial Hood begins with authored singleton range")
	_pay(state, "reroll", fixed_hood.instance_id, hood_token, 17)
	check(state.inventory.back().affixes[0].range_id.begins_with("roll:") and state.inventory.back().selected_affix_slot == hood_token, "tutorial reroll installs the procedural range")
	var cursed: GearItem = state.inventory[0]
	var cursed_id := cursed.instance_id
	var curse := _find_slot(cursed, Ranges.DRAWBACK)
	var cursed_basic := _find_slot(cursed, Ranges.BASIC)
	check(not state.blacksmith_quote("forge", cursed_id, curse).ok, "Cursed negative cannot be a forge preference")
	quote = state.blacksmith_quote("forge", cursed_id, cursed_basic)
	check(quote.ok and quote.fee == 170 and quote.targets.size() == 3 and quote.targets.all(func(target): return not target.harmful), "Cursed only allows positive forge targets")
	_pay(state, "reroll", cursed_id, curse, 37)
	cursed = state.blacksmith_owned_item(cursed_id)
	var curse_roll := _modifier_in_slot(cursed, curse)
	check(curse_roll.category == Ranges.DRAWBACK and curse_roll.is_drawback and curse_roll.value < 0.0 and StatCatalog.is_drawback_allowed(curse_roll.stat_id), "curse stays a curse with a legal negative roll")
	var purified := cursed.duplicate(true) as GearItem
	check(ItemState.retire_slot(purified, curse) and Blacksmith.quote(purified, "reroll", cursed_basic, state.gold).targets.is_empty(), "retired selected curse does not open replacement slot")
	var unique: GearItem = state.equipped_charm
	var special := _find_slot(unique, Ranges.SPECIAL)
	check(not state.blacksmith_quote("reroll", unique.instance_id, special).ok and not state.blacksmith_quote("forge", unique.instance_id, special).ok, "Unique special is excluded from both services")
	quote = state.blacksmith_quote("forge", unique.instance_id, _find_slot(unique, Ranges.BASIC))
	check(quote.ok and quote.fee == 265 and quote.targets.size() == 4 and quote.targets.all(func(target): return target.slot_token != special), "Unique special cannot receive an accidental forge")
	check(not state.blacksmith_quote("forge", "", "").ok and Blacksmith.reroll_fee(GearItem.Tier.CRUDE, 0) == 0, "no unowned or Crude reroll target")
	var legendary: GearItem = state.equipped_weapon
	var legendary_id := legendary.instance_id
	var compatibility := _find_slot(legendary, StatModifier.StatCategory.COMPATIBILITY)
	check(compatibility != "" and not state.blacksmith_quote("forge", legendary_id, compatibility).ok, "Legendary signature affix cannot be preferred")
	var normal := _find_slot(legendary, Ranges.BASIC)
	quote = state.blacksmith_quote("forge", legendary_id, normal)
	check(quote.ok and quote.targets.all(func(target): return target.slot_token != compatibility) and not state.blacksmith_quote("reroll", legendary_id, normal).ok, "Legendary compatibility affix cannot be hit and item cannot reroll")
	_pay(state, "forge", legendary_id, normal, 350)
	_forge_checks(state.equipped_weapon, legendary)
	check(state.equipped_weapon.legendary_effect_id == wyvern.legendary_effect_id and not wyvern.forge_locked, "Legendary signature and authored definition stay intact")
	var equipped_gloves: GearItem = state.equipped_hands
	var gloves_id := equipped_gloves.instance_id
	var glove_token := equipped_gloves.affixes[0].slot_token
	quote = state.blacksmith_quote("forge", gloves_id, glove_token)
	check(quote.ok and quote.targets.size() == 1 and quote.targets[0].probability == 1.0, "sole eligible stat receives 100 percent")
	var damage_before: float = state.current_player_stats().bonus_physical_damage
	var signal_results: Array[float] = []
	var observe := func(): signal_results.append(state.current_player_stats().bonus_physical_damage)
	state.build_changed.connect(observe)
	_pay(state, "forge", gloves_id, glove_token, 90)
	state.build_changed.disconnect(observe)
	_forge_checks(state.equipped_hands, equipped_gloves)
	check(signal_results.size() == 1 and signal_results[0] > damage_before and state.equipped_hands.instance_id == gloves_id and state.inventory_space_available() == 0, "full backpack does not block immediate equipped stat update")
	check(not state.blacksmith_quote("reroll", gloves_id, glove_token).ok and not state.blacksmith_quote("forge", gloves_id, glove_token).ok, "whole item cannot reroll or forge after locking")
	var chaos: GearItem = state.equipped_legs
	var chaos_id := chaos.instance_id
	var positive: String = state.blacksmith_quote("forge", chaos_id, "").targets[0].slot_token
	var negative := _find_slot(chaos, Ranges.DRAWBACK)
	check(not state.blacksmith_quote("reroll", chaos_id, positive).ok and not state.blacksmith_quote("forge", chaos_id, negative).ok, "Chaos cannot reroll or prefer a negative target")
	var all_negative := chaos.duplicate(true) as GearItem
	var drawback := _modifier_in_slot(chaos, negative)
	for index in all_negative.affixes.size():
		var duplicate := drawback.duplicate(true) as StatModifier
		duplicate.slot_token = all_negative.affixes[index].slot_token
		all_negative.affixes[index] = duplicate
	check(ItemState.entry_error(SaveSystem._gear_entry_to_data(all_negative)) == "", "all-negative Chaos is an otherwise legal item")
	var all_negative_quote := Blacksmith.quote(all_negative, "forge", negative, state.gold)
	check(not all_negative_quote.ok and all_negative_quote.targets.is_empty(), "all-negative Chaos cannot receive a Forge")
	quote = state.blacksmith_quote("forge", chaos_id, positive)
	var odds := 0.0
	for target in quote.targets:
		var expected := 0.8 if target.slot_token == positive else 0.2 / 3.0
		check(is_equal_approx(target.probability, expected), "Chaos odds are 80 percent preferred and uniform across all other stats")
		odds += float(target.probability)
	check(quote.ok and quote.targets.size() == 4 and is_equal_approx(odds, 1.0) and quote.targets.any(func(target): return target.harmful), "Chaos odds include and disclose the negative risk")
	var miss_seed := -1
	for seed in 128:
		var seeded := chaos.duplicate(true) as GearItem
		if Blacksmith.apply(seeded, "forge", positive, quote, seed) and _modifier_in_slot(seeded, seeded.forged_affix_slot).forge_component < 0.0:
			miss_seed = seed
			break
	check(miss_seed >= 0, "deterministic fixture finds a Chaos miss that worsens a negative roll")
	state.adventure_seed = miss_seed
	_pay(state, "forge", chaos_id, positive, 220)
	_forge_checks(state.equipped_legs, chaos)
	var worsened := _modifier_in_slot(state.equipped_legs, state.equipped_legs.forged_affix_slot)
	check(worsened.slot_token != positive and worsened.forge_component < 0.0 and worsened.value < worsened.original_roll, "Chaos miss applies a negative component and worsens the original stat")
	print("M5 T3 Chaos miss seed: ", miss_seed)
	check(no_generations(), "Blacksmith actions never write a snapshot")
	var expected_gear: Array = canonical_snapshot(SaveSystem._serialize(state).inventory)
	var expected_epic := _item_snapshot(state.equipped_helm)
	var expected_chaos := _item_snapshot(state.equipped_legs)
	var expected_legendary := _item_snapshot(state.equipped_weapon)
	var expected_gold: int = state.gold
	check(SaveSystem.suspend_run(state), "Blacksmith Save & Quit: " + SaveSystem.last_error)
	check(SaveSystem.resume_run_result(state).status == "loaded" and no_generations(), "Blacksmith consuming Resume: " + SaveSystem.last_error)
	check(state.gold == expected_gold and snapshot_equal(expected_gear, canonical_snapshot(SaveSystem._serialize(state).inventory)), "carried reroll history and wallet round-trip exactly")
	check(snapshot_equal(expected_epic, _item_snapshot(state.equipped_helm)) and snapshot_equal(expected_chaos, _item_snapshot(state.equipped_legs)) and snapshot_equal(expected_legendary, _item_snapshot(state.equipped_weapon)), "equipped originals, bonus, lock, and history round-trip exactly")
	check(state.blacksmith_quote("reroll", epic_id, rare).fee == 150 and not state.blacksmith_quote("forge", chaos_id, positive).ok, "Resume cannot reset price or unlock forged item")
	print("M5 T3 Blacksmith: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
