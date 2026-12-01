extends "res://tests/p7_m2_t3_town_test.gd"
const CATALOG = preload("res://scripts/systems/potion_catalog.gd")
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated stock paths")
	check(SaveSystem.delete_save(), "initialize synthetic release boundary")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	state.gold = 1000
	check(SaveSystem.save_run(state), "synthetic pre-stock save: " + SaveSystem.last_error)
	if failed:
		quit(1)
		return
	SaveSystem.write_fault = func(stage): return stage == "write"
	check(not state.initialize_town_shop() and state.town_potion_offers.is_empty(), "failed initialization publishes no potions")
	SaveSystem.write_fault = Callable()
	check(state.initialize_town_shop(), "retry initializes stock: " + SaveSystem.last_error)
	if failed:
		quit(1)
		return
	var offers: Array = state.town_potion_offers.duplicate(true)
	check(offers.size() == 3 and CATALOG.stock_error(offers, state.phase7.run_id, state.shop_round_index) == "", "three valid exact offers")
	check(state.initialize_town_shop() and state.town_potion_offers == offers, "reopening preserves stock")
	check(state.town_shop_transaction("reroll") and state.town_potion_offers == offers, "gear reroll preserves potions")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.town_potion_offers == offers, "exact stock reload")
	var counts := {"Basic": 0, "Master": 0, "Epic": 0, "Legendary": 0}
	for roll in 100: counts[CATALOG.rarity_for_roll(roll)] += 1
	check(counts == {"Basic": 50, "Master": 30, "Epic": 15, "Legendary": 5}, "exact rarity weight boundaries")
	check(CATALOG.generate(55, 0, state.phase7.run_id) == CATALOG.generate(55, 0, state.phase7.run_id), "deterministic failure retry")
	var malformed: Array = offers.duplicate(true)
	malformed[0].rarity = "Crude"
	check(CATALOG.stock_error(malformed, state.phase7.run_id, state.shop_round_index) != "", "unknown rarity rejected")
	malformed = offers.duplicate(true)
	malformed[0].id = "unknown"
	check(CATALOG.stock_error(malformed, state.phase7.run_id, state.shop_round_index) != "", "unknown type rejected")
	check(CATALOG.stock_error(offers, "other-run", state.shop_round_index) != "", "foreign identity rejected")
	# Earlier saves lack potion stock; backfill without replenishing sold gear.
	var item_id: String = state.shop_offers[0].instance_id
	check(state.town_shop_transaction("buy", item_id), "sell out gear before backfill")
	var slots: Array = state.town_shop_slots.duplicate(true)
	state.town_potion_offers = []
	check(SaveSystem.save_run(state) and state.initialize_town_shop(), "pre-potion run backfill")
	check(state.town_shop_slots == slots and state.town_potion_offers == offers, "backfill preserves sold gear and deterministic offers")
	for seed_value in 250:
		var generated: Array = CATALOG.generate(seed_value, 0, state.phase7.run_id)
		check(generated[0].id != generated[1].id and generated[0].id != generated[2].id and generated[1].id != generated[2].id, "new stock excludes duplicate types across rarities")
	var duplicate: Array = offers.duplicate(true)
	duplicate[0].id = "death_potion"
	duplicate[0].rarity = "Basic"
	duplicate[1].id = "death_potion"
	duplicate[1].rarity = "Legendary"
	duplicate[2].id = "shatter_bomb"
	duplicate[2].rarity = "Master"
	state.town_potion_offers = duplicate.duplicate(true)
	check(SaveSystem.save_run(state), "legacy duplicate stock remains schema-compatible")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.town_potion_offers == duplicate, "old duplicates load without invalidation")
	var revision: int = state.phase7.revision
	var stock_gear: Array = state.town_shop_slots.duplicate(true)
	SaveSystem.write_fault = func(stage): return stage == "write"
	check(not state.initialize_town_shop() and state.town_potion_offers == duplicate and state.phase7.revision == revision, "failed detached repair preserves exact stock and revision")
	SaveSystem.write_fault = Callable()
	check(state.initialize_town_shop(), "repair retries successfully")
	var repaired: Array = state.town_potion_offers.duplicate(true)
	check(repaired[0] == duplicate[0] and repaired[2] == duplicate[2] and repaired[1].id not in ["death_potion", "shatter_bomb"], "repair preserves unaffected earlier/later slots")
	check(repaired[1].offer_id == duplicate[1].offer_id and repaired[1].rarity == duplicate[1].rarity and state.town_shop_slots == stock_gear, "repair preserves slot identity rarity and gear")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.town_potion_offers == repaired, "repaired exact stock durable")
	check(state.initialize_town_shop() and state.town_potion_offers == repaired, "repair does not reroll on reopen")
	state.reset()
	check(state.town_potion_offers.is_empty(), "new-run reset clears potion stock")
	print("Potion stock: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
