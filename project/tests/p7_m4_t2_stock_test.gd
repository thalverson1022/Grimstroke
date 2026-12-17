extends "res://tests/p7_memory_gameplay_test.gd"
const UPGRADES = preload("res://scripts/systems/town_upgrade_catalog.gd")
const POTIONS = preload("res://scripts/systems/potion_catalog.gd")

func stock(state) -> Array:
	return [state.town_shop_slots.duplicate(true), state.town_potion_offers.duplicate(true), state.town_upgrade_offers.duplicate(true), state.town_services.duplicate(true), state.shop_reroll_count, state.shop_reroll_cost]

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated stock paths")
	check(Phase7AdventureBoundary.initialize(), "release initialized")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	state.gold = 10000
	check(state.initialize_town_shop(), "initialize stock")
	check(state.town_shop_slots.size() == 3 and state.town_potion_offers.size() == 3 and state.town_upgrade_offers.size() == 3, "fresh three independent sets")
	var initial := stock(state)
	check(state.initialize_town_shop() and stock(state) == initial, "ordinary visit retains exact offers")
	var id: String = state.shop_offers[0].instance_id
	check(state.town_shop_transaction("buy", id), "gear purchase sells out exact slot")
	check(not state.town_shop_transaction("buy", id), "duplicate buy rejected")
	# T3/T4 purchases are outside T2; seed valid post-purchase records to test storage.
	state.town_potion_offers[0].sold = true
	var upgrade: Dictionary = state.town_upgrade_offers[0]
	state.town_services.levels[upgrade.id] = upgrade.level
	state.relic_purchase_order = UPGRADES.legacy_order(state.town_services)
	upgrade.sold = true
	check(state.append_town_stock_capacity(), "apply capacity foundation for synthetic level")
	state.shop_reroll_cost = UPGRADES.reroll_price(state.town_services, state.shop_reroll_count)
	var partial := stock(state)
	check(SaveSystem.suspend_run(state), "save exact partial sold stock: " + SaveSystem.last_error)
	check(SaveSystem.resume_run_result(state).status == "loaded" and stock(state) == partial and no_generations(), "consuming Resume retains partial stock and allowances")
	check(state.initialize_town_shop() and stock(state) == partial, "reopening never replenishes sold slots")
	var potions: Array = state.town_potion_offers.duplicate(true)
	var relics: Array = state.town_upgrade_offers.duplicate(true)
	var revision: int = state.phase7.revision
	check(state.town_shop_transaction("reroll", "", revision), "paid gear reroll")
	check(not state.town_shop_transaction("reroll", "", revision), "stale reroll rejected")
	check(state.town_potion_offers == potions and state.town_upgrade_offers == relics and state.shop_reroll_count == 1, "reroll preserves other sets and increments once")
	# Exercise each capacity transition with existing sold slots and exact payloads.
	for level in [1, 2]:
		state.town_services.levels.gear_offers = level
		state.relic_purchase_order = UPGRADES.legacy_order(state.town_services)
		state._generate_town_upgrades()
		var old_gear: Array = state.town_shop_slots.duplicate(true)
		var old_potions: Array = state.town_potion_offers.duplicate(true)
		var old_fee: int = state.shop_reroll_cost
		check(state.append_town_stock_capacity(), "append capacity level " + str(level))
		check(state.town_shop_slots.size() == 3 + 3 * level and state.town_potion_offers.size() == 3, "expanded counts")
		state.shop_reroll_cost = UPGRADES.reroll_price(state.town_services, state.shop_reroll_count)
		check(state.town_shop_slots.slice(0, old_gear.size()) == old_gear and state.town_potion_offers.slice(0, old_potions.size()) == old_potions, "append preserves old slots")
		check(state.shop_reroll_cost > old_fee, "expanded stock reprices the next reroll")
		var expanded := stock(state)
		check(state.append_town_stock_capacity() and stock(state) == expanded, "repeated append cannot grant twice")
		check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and stock(state) == expanded, "expanded stock exact round trip")
	check(state.town_shop_transaction("reroll") and state.shop_offers.size() == 9, "reroll uses expanded capacity")
	# Untrusted snapshots must fail before publishing state.
	var good := SaveSystem._serialize(state)
	for mutation in ["missing", "level", "unknown", "potion_duplicate", "potion_sold", "gear_id", "fee", "allowance", "upgrade_level"]:
		var bad := good.duplicate(true)
		match mutation:
			"missing": bad.erase("town_services")
			"level": bad.town_services.levels.gear_offers = 3
			"unknown": bad.town_services.levels.extra = 0
			"potion_duplicate": bad.town_potion_offers[1].id = bad.town_potion_offers[0].id; bad.town_potion_offers[1].rarity = bad.town_potion_offers[0].rarity
			"potion_sold": bad.town_potion_offers[0].sold = 1
			"gear_id": bad.town_shop_slots[0].offer_id = "foreign"
			"fee": bad.shop_reroll_cost += 1
			"allowance": bad.town_services.levels.restore_life = 5
			"upgrade_level": bad.town_upgrade_offers[0].level = 99
		check(SaveSystem._data_error(bad) != "", "reject malformed stock " + mutation)
		bad.suspension = SaveSystem.SUSPENSION
		put(SaveSystem.save_path, JSON.stringify(bad))
		var before := stock(state)
		check(SaveSystem.resume_run_result(state).status == "failed" and stock(state) == before and FileAccess.file_exists(SaveSystem.save_path), "invalid Resume preserves live state and file " + mutation)
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path)) == OK, "remove malformed test snapshot")
	var candidate = SaveSystem.detached_candidate(state)
	candidate.town_potion_offers[0].sold = 1
	var unchanged := stock(state)
	check(not SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()) and stock(state) == unchanged, "invalid candidate leaves live stock unchanged")
	candidate.free()
	for seed_value in 100:
		var generated: Array = POTIONS.generate(seed_value, 0, state.phase7.run_id, 5)
		check(POTIONS.stock_error(generated, state.phase7.run_id, 0, 5) == "", "five distinct valid potion types")
	var promoted := 0
	var all_valid := true
	var never_lower := true
	for seed_value in range(100):
		var ordinary := POTIONS.generate(seed_value, 0, state.phase7.run_id, 3, [], 1)
		var lucky := POTIONS.generate(seed_value, 0, state.phase7.run_id, 3, [], 1, 0.5)
		all_valid = all_valid and POTIONS.stock_error(lucky, state.phase7.run_id, 0, 3, 1) == ""
		for index in 3:
			var rank_before := POTIONS.RARITIES.find(ordinary[index].rarity)
			var rank_after := POTIONS.RARITIES.find(lucky[index].rarity)
			never_lower = never_lower and rank_after >= rank_before
			if rank_after > rank_before: promoted += 1
	check(promoted > 0 and never_lower and all_valid, "Magic Find upgrades deterministic rarity rolls while preserving valid distinct offers")
	var services := UPGRADES.fresh()
	services.initialized = true
	for key in UPGRADES.LIMITS: services.levels[key] = UPGRADES.LIMITS[key]
	check(UPGRADES.generate(1, 0, state.phase7.run_id, services).is_empty(), "exhausted catalog has no offers")
	services.levels.restore_life = 3
	var last: Array = UPGRADES.generate(1, 0, state.phase7.run_id, services)
	check(last.size() == 1 and last[0].id == "restore_life" and last[0].level == 4, "last restoration allowance remains eligible")
	services.levels.gear_offers = 1
	last = UPGRADES.generate(1, 0, state.phase7.run_id, services)
	check(last.size() == 2 and UPGRADES.stock_error(last, state.phase7.run_id, 0, services) == "", "fewer eligible types and next ordered level")
	check(UPGRADES.reroll_price(services, 0) == 4 and UPGRADES.reroll_price(services, 2) == 19, "gear reroll discount applies after escalation and capacity")
	check(UPGRADES.potion_reroll_price(services, 0) == 20 and UPGRADES.potion_reroll_price(services, 2) == 54, "potion discount applies to its own reroll curve")
	print("M4 T2 stock: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
