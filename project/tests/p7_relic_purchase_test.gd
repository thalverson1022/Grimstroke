extends "res://tests/p7_m4_t2_stock_test.gd"

func offer_type(state, id: String) -> Dictionary:
	# Synthetic refresh picks a requested eligible type; transactions remain real.
	state._generate_town_upgrades()
	for offer in state.town_upgrade_offers:
		if offer.id == id: return offer
	state.town_upgrade_offers[0].id = id
	state.town_upgrade_offers[0].level = state.town_services.levels[id] + 1
	return state.town_upgrade_offers[0]

func buy(state, id: String) -> void:
	var offer: Dictionary = offer_type(state, id)
	var revision: int = state.phase7.revision
	var gold: int = state.gold
	var cost: int = UPGRADES.price(id, offer.level)
	var identity: String = offer.offer_id
	check(state.town_relic_transaction(identity, revision), "purchase " + id + ": " + SaveSystem.last_error)
	check(state.gold == gold - cost and state.town_upgrade_offers.any(func(o): return o.offer_id == identity and o.sold), "payment and sold receipt " + id)
	check(not state.town_relic_transaction(identity, revision) and not state.town_relic_transaction(identity, state.phase7.revision) and state.gold == gold - cost, "stale and repeated purchase inert " + id)

func run() -> void:
	check(Phase7AdventureBoundary.initialize(), "isolated relic profile")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "fresh stock")
	var offer: Dictionary = offer_type(state, "backpack")
	var before := stock(state)
	check(not state.town_relic_transaction(offer.offer_id, state.phase7.revision) and stock(state) == before, "insufficient gold is atomic")
	state.gold = 10000
	buy(state, "potion_belt")
	buy(state, "backpack")
	buy(state, "potion_belt")
	check(state.backpack_capacity() == 6 and state.potion_capacity() == 3 and state.relic_purchase_order == ["backpack", "potion_belt"], "higher belt replaces earlier belt at newest position")
	var slots: Array = state.town_shop_slots.duplicate(true)
	var potions: Array = state.town_potion_offers.duplicate(true)
	buy(state, "gear_offers")
	check(state.town_shop_slots.size() == 6 and state.town_shop_slots.slice(0, 3) == slots and state.town_potion_offers == potions, "Silver Coin appends exactly three gear slots")
	check(state.town_shop_transaction("buy", state.shop_offers[0].instance_id), "buy old gear slot")
	var moved_id: String = state.inventory[0].instance_id
	check(state.move_backpack_item(state.inventory[0], 5), "Bag of Holding unlocks the last backpack position")
	slots = state.town_shop_slots.duplicate(true)
	buy(state, "gear_offers")
	check(state.town_shop_slots.size() == 9 and state.town_shop_slots.slice(0, 6) == slots and state.town_potion_offers == potions, "Golden Coin retains old sold and unsold slots")
	for index in 5:
		check(state.town_shop_transaction("buy", state.shop_offers[0].instance_id), "expanded Backpack accepts another carried item")
	check(state.backpack_item_at(5).instance_id == moved_id and state.backpack_item_at(0).instance_id != moved_id, "purchases fill earlier gaps without moving gear in the expanded position")
	var full_gold: int = state.gold
	check(state.inventory.size() == 6 and not state.town_shop_transaction("buy", state.shop_offers[0].instance_id) and state.gold == full_gold, "six-slot Backpack enforces its new limit")
	buy(state, "purchase_discount")
	buy(state, "purchase_discount")
	check(is_equal_approx(state.current_shop_discount(), state.current_player_stats().shop_discount + 0.1), "additive ten percent shopping discount")
	check(state.town_shop_transaction("reroll"), "paid gear reroll")
	var rerolls: int = state.shop_reroll_count
	buy(state, "reroll_discount")
	buy(state, "reroll_discount")
	check(state.shop_reroll_count == rerolls and state.shop_reroll_cost == UPGRADES.reroll_price(state.town_services, rerolls), "reroll discount preserves escalation")
	offer = offer_type(state, "restore_life")
	before = stock(state)
	check(not state.town_relic_transaction(offer.offer_id, state.phase7.revision) and stock(state) == before, "full lives rejects Ruby without allowance")
	buy(state, "maximum_lives")
	buy(state, "maximum_lives")
	check(state.phase7.max_lives == 5 and state.phase7.lives == 5, "two feathers add maximum and current lives")
	for index in 4:
		state.phase7.lives -= 1
		buy(state, "restore_life")
	check(state.phase7.lives == 5 and state.town_services.levels.restore_life == 4 and state.relic_purchase_order.count("maximum_lives") == 1 and state.relic_purchase_order.count("restore_life") == 1, "repeat relics accumulate once in display order")
	state._generate_town_upgrades()
	check(state.town_upgrade_offers.is_empty(), "finite catalog exhausted; no potion-stock upgrade")
	var order: Array = state.relic_purchase_order.duplicate()
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and state.relic_purchase_order == order and state.phase7.max_lives == 5 and state.potion_capacity() == 3, "exact relic state survives consuming Resume")
	var data := SaveSystem._serialize(state)
	data.relic_purchase_order.append("backpack")
	check(SaveSystem._data_error(data) != "", "duplicate owned relic rejected")
	data = SaveSystem._serialize(state)
	data.relic_purchase_order.erase("backpack")
	check(SaveSystem._data_error(data) != "", "missing owned relic rejected")
	# Legacy M4 saves had no purchases, but could contain the removed stock upgrade.
	state.reset()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "legacy fixture initialized")
	data = SaveSystem._serialize(state)
	data.erase("relic_purchase_order")
	data.town_upgrade_offers[0].id = "potion_offers"
	data.town_upgrade_offers[0].level = 1
	check(SaveSystem._data_error(data) == "", "existing M4 stock remains readable")
	var other_offers: Array = data.town_upgrade_offers.slice(1).duplicate(true)
	check(SaveSystem._deserialize(data, state) and not state.town_upgrade_offers.any(func(o): return o.id == "potion_offers") and state.town_upgrade_offers.slice(1) == other_offers and state.town_potion_offers.size() == 3, "retired offer replaced without rerolling other stock")
	check(SaveSystem._data_error(SaveSystem._serialize(state)) == "", "migrated stock validates")
	var exhausted: Dictionary = UPGRADES.fresh()
	for id in UPGRADES.LIMITS: exhausted.levels[id] = UPGRADES.LIMITS[id]
	var retired: Array = [{"offer_id": "run/upgrade/0/0", "id": "potion_offers", "level": 1, "sold": false}]
	UPGRADES.retire_potion_offer(retired, exhausted)
	check(retired.is_empty(), "retired offer removed when all replacements exhausted")
	state.gold = 1000
	offer = offer_type(state, "restore_life")
	state.phase7.lives = 0
	check(not state.town_relic_transaction(offer.offer_id, state.phase7.revision) and state.phase7.lives == 0 and state.gold == 1000, "relic cannot revive zero-life Adventure")
	state.phase7.lives = 2
	state.phase7.status = "failed"
	check(not state.town_relic_transaction(offer.offer_id, state.phase7.revision), "ended Adventure cannot buy relics")
	state.phase7.status = "alive"
	state.is_test_mode = true
	check(not state.town_relic_transaction(offer.offer_id, state.phase7.revision), "Practice cannot buy Adventure relics")
	print("Relic purchases: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
