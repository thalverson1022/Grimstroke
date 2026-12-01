extends "res://tests/p7_m4_t2_stock_test.gd"

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.initialize(), "isolated trading profile")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "fresh trading stock")
	var offer: Dictionary = state.town_potion_offers[0].duplicate(true)
	var before := stock(state)
	check(not state.town_potion_transaction("buy", offer.offer_id, state.phase7.revision) and state.carried_potions.is_empty() and stock(state) == before and SaveSystem.last_error.contains("gold"), "insufficient gold preserves stock and belt")
	state.gold = 10000
	var revision: int = state.phase7.revision
	var gold: int = state.gold
	var cost: int = state.potion_purchase_price(offer)
	check(state.town_potion_transaction("buy", offer.offer_id, revision), "buy potion")
	check(state.gold == gold - cost and state.carried_potions.size() == 1 and state.town_potion_offers[0].sold, "charge transfer and sold receipt commit together")
	var potion: Dictionary = state.carried_potions[0].duplicate(true)
	check(potion.id == offer.id and potion.rarity == offer.rarity and potion.instance_id != state.equipped_weapon.instance_id, "exact type rarity and unique ownership")
	gold = state.gold
	check(not state.town_potion_transaction("buy", offer.offer_id, revision) and not state.town_potion_transaction("buy", offer.offer_id, state.phase7.revision) and state.gold == gold, "stale and duplicate purchases cannot charge twice")
	before = stock(state)
	check(not state.town_potion_transaction("buy", state.town_potion_offers[1].offer_id, state.phase7.revision) and stock(state) == before and state.gold == gold and SaveSystem.last_error.contains("full"), "full belt rejects purchase without mutation")
	check(state.town_shop_transaction("reroll") and state.carried_potions == [potion] and state.town_potion_offers == before[1], "gear reroll leaves owned and offered potions intact")
	var exact := stock(state)
	check(SaveSystem.suspend_run(state), "suspend carried potion")
	check(SaveSystem.resume_run_result(state).status == "loaded" and state.carried_potions == [potion] and stock(state) == exact and no_generations(), "consuming Resume preserves exact potion and stock")
	# Additive upgrade discount applies equally to gear and potion prices.
	state.town_services.levels.purchase_discount = 2
	state.relic_purchase_order.append("purchase_discount")
	state._generate_town_upgrades()
	var expected_discount: float = state.current_player_stats().shop_discount + 0.1
	check(is_equal_approx(state.current_shop_discount(), expected_discount), "purchase upgrade combines additively with build")
	check(state.potion_purchase_price(offer) == maxi(1, int(floor(POTIONS.base_price(offer) * maxf(0.0, 1.0 - expected_discount)))), "actual potion discount price")
	check(state.shop_purchase_price_for(state.shop_offers[0]) == maxi(1, int(floor(GearGenerator.price_for_tier(state.shop_offers[0].tier) * maxf(0.0, 1.0 - expected_discount)))), "same discount for gear")
	var resale: int = state.potion_sell_value(potion)
	check(resale == int(floor(POTIONS.base_price(potion) * 0.5)), "resale uses undiscounted base")
	gold = state.gold
	revision = state.phase7.revision
	before = stock(state)
	check(state.town_potion_transaction("sell", potion.instance_id, revision) and state.carried_potions.is_empty() and state.gold == gold + resale and stock(state) == before, "sale frees belt and preserves all stock")
	check(not state.town_potion_transaction("sell", potion.instance_id, state.phase7.revision) and state.gold == gold + resale, "duplicate sale grants nothing")
	# Multiple identical carried types consume separate ordered slots.
	state.town_services.levels.potion_belt = 2
	state.relic_purchase_order.append("potion_belt")
	state._generate_town_upgrades()
	for index in 3:
		state.shop_round_index += 1
		state.shop_reroll_count = 0
		state.shop_reroll_used = false
		state.shop_reroll_cost = 5
		state.shop_offers = state._generate_tavern_shop_offers(state.shop_round_index, false)
		state._record_town_shop_slots()
		state._generate_town_potions()
		state._generate_town_upgrades()
		state.town_potion_offers[0].id = "death_potion"
		state.town_potion_offers[0].rarity = "Basic"
		for other in range(1, 3):
			state.town_potion_offers[other].id = "shatter_bomb" if other == 1 else "smoke_bomb"
		check(state.town_potion_transaction("buy", state.town_potion_offers[0].offer_id, state.phase7.revision), "buy separate duplicate copy")
	var carried: Array = state.carried_potions.duplicate(true)
	check(carried.size() == 3 and carried[0].instance_id != carried[1].instance_id and carried[1].instance_id != carried[2].instance_id, "duplicates never stack or share identity")
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and state.carried_potions == carried, "ordered full belt round trip")
	var data := SaveSystem._serialize(state)
	for fault in ["duplicate", "gear_collision", "foreign", "unknown", "rarity", "overflow", "schema"]:
		var bad := data.duplicate(true)
		match fault:
			"duplicate": bad.carried_potions[1].instance_id = bad.carried_potions[0].instance_id
			"gear_collision": bad.carried_potions[0].instance_id = bad.equipped_weapon.instance_id
			"foreign": bad.carried_potions[0].instance_id = "foreign/instance/1"
			"unknown": bad.carried_potions[0].id = "unknown"
			"rarity": bad.carried_potions[0].rarity = "Crude"
			"overflow": bad.carried_potions.append(bad.carried_potions[0].duplicate(true))
			"schema": bad.carried_potions[0].extra = true
		bad.suspension = SaveSystem.SUSPENSION
		put(SaveSystem.save_path, JSON.stringify(bad))
		check(SaveSystem.resume_run_result(state).status == "failed" and state.carried_potions == carried, "reject invalid ownership " + fault)
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path)) == OK, "remove synthetic invalid snapshot")
	data.carried_potions = []
	data.erase("carried_potions")
	data.suspension = SaveSystem.SUSPENSION
	put(SaveSystem.save_path, JSON.stringify(data))
	check(SaveSystem.resume_run_result(state).status == "loaded" and state.carried_potions.is_empty(), "T2 snapshots without ownership restore empty belt")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "depart for trade lock check")
	gold = state.gold
	check(not state.town_potion_transaction("buy", state.town_potion_offers[1].offer_id, state.phase7.revision) and state.gold == gold, "expedition cannot trade")
	state.reset()
	check(state.carried_potions.is_empty(), "new run clears belt")
	print("M4 T3 trading: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
