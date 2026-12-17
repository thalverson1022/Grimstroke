extends "res://tests/p7_m8_farming_probe.gd"
## Native spending from one earned wallet, with controlled capacity and discount levels.

const SERVICES = preload("res://scripts/systems/town_upgrade_catalog.gd")
const POTION_CATALOG = preload("res://scripts/systems/potion_catalog.gd")
const FORGE = preload("res://scripts/systems/blacksmith_service.gd")
const CATHEDRAL = preload("res://scripts/systems/cathedral_service.gd")


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	state = root.get_node("BuildState")
	case_name = "t6_earned_pricing"
	series = _new_series()
	if not _load_farm_checkpoint() or not Phase7AdventureBoundary.initialize():
		quit(1)
		return
	var parent = state
	primary = state.selected_trees[0].id.get_slice(".", 1)
	policy = "optimized"
	var snapshot := _snapshot()
	var quotes := _base_fees()
	var branches := []
	for levels: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 2)]:
		state = SaveSystem.detached_candidate(parent)
		var data := _rolls(levels)
		branches.append(data)
		state.free()
	state = SaveSystem.detached_candidate(parent)
	var recovery := _recovery()
	state.free()
	state = SaveSystem.detached_candidate(parent)
	var trade := _trade_roundtrip()
	state.free()
	state = SaveSystem.detached_candidate(parent)
	var services := _town_services()
	state.free()
	state = parent
	_write_json(report_dir.path_join("t6_prices.json"), {"earned": snapshot, "prices": quotes, "rolls": branches,
		"recovery": recovery, "trade": trade, "services": services, "source": FileAccess.get_sha256(FARM_CHECKPOINT)})
	if internal_errors == 0:
		print("PASS: earned wallet, recovery, reroll quotes, trades and Resume")
	quit(1 if internal_errors else 0)


func _base_fees() -> Dictionary:
	var items := {}
	for tier: int in GearItem.rarity_order():
		if tier == GearItem.Tier.CRUDE: continue
		items[GearGenerator.tier_name(tier)] = [
			GearGenerator.price_for_tier(tier), FORGE.reroll_fee(tier, 0),
			FORGE.FORGE_FEES.get(tier, 0), CATHEDRAL.price(tier, 0), CATHEDRAL.price(tier, 2)]
	var relics := {}
	for id: String in SERVICES.RELICS:
		var fees := []
		for rank in range(1, SERVICES.LIMITS[id] + 1):
			fees.append(SERVICES.price(id, rank))
		relics[id] = fees
	return {"gear_temper_imbue_tithe_and_high_tithe": items, "potions": POTION_CATALOG.BASE_PRICES,
		"relics": relics}


func _rolls(levels: Vector2i) -> Dictionary:
	state.town_services.levels.gear_offers = levels.x
	state.town_services.levels.reroll_discount = levels.y
	for id in ["gear_offers", "reroll_discount"]:
		state.relic_purchase_order.erase(id)
		if state.town_services.levels[id] > 0: state.relic_purchase_order.append(id)
	state._generate_town_upgrades()
	_check(state.append_town_stock_capacity(), "prepare controlled unlocked stock")
	state.shop_reroll_cost = SERVICES.reroll_price(state.town_services, state.shop_reroll_count)
	var result := {"gear_slots": state.town_shop_slots.size(), "reroll_discount_rank": levels.y,
		"gear_fees": [], "potion_fees": [], "useful_offers": 0, "useful_slots": [], "legendary_offers": 0}
	var round_index: int = state.shop_round_index
	var potions: Array = state.town_potion_offers.duplicate(true)
	for index in 5:
		var fee: int = state.shop_reroll_cost
		var before: int = state.gold
		var revision: int = state.phase7.revision
		if not _check(state.town_shop_transaction("reroll", "", revision), "pay gear quote"): return result
		_check(before - state.gold == fee and not state.town_shop_transaction("reroll", "", revision),
			"gear quote charges once")
		result.gear_fees.append(fee)
		for item: GearItem in state.shop_offers:
			if item.tier == GearItem.Tier.LEGENDARY: result.legendary_offers += 1
			if state.shop_purchase_price_for(item) <= state.gold and Policy.gear_delta(state, item, policy, primary) > 0.0:
				result.useful_offers += 1
				if item.slot not in result.useful_slots: result.useful_slots.append(item.slot)
	_check(state.town_potion_offers == potions, "gear rerolls preserve Alchemist stock")
	var gear: Array = state.town_shop_slots.duplicate(true)
	for index in 3:
		var fee: int = state.potion_reroll_price()
		var before: int = state.gold
		var revision: int = state.phase7.revision
		if not _check(state.town_potion_transaction("reroll", "", revision), "pay potion quote"): return result
		_check(before - state.gold == fee and not state.town_potion_transaction("reroll", "", revision),
			"potion quote charges once")
		result.potion_fees.append(fee)
	_check(state.town_shop_slots == gear and state.shop_round_index == round_index, "Alchemist rerolls preserve gear stock and cycle")
	if levels == Vector2i(2, 2):
		var exact := _stock_witness()
		var original_path := SaveSystem.save_path
		SaveSystem.save_path = report_dir.path_join("priced_stock_resume.json")
		_check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded"
			and _stock_witness() == exact, "Resume preserves exact stock and new quotes")
		_check(SaveSystem.suspend_run(state), "suspend a priced stock fixture for migration")
		var old: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(SaveSystem.save_path)).data
		old.shop_reroll_cost = SERVICES.legacy_reroll_price(state.town_services, state.shop_reroll_count)
		_check(old.shop_reroll_cost != exact[2], "old quote differs at the saved count")
		var test_save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
		if _check(test_save != null, "replace isolated fixture quote"):
			test_save.store_string(JSON.stringify(old))
			test_save.close()
			_check(SaveSystem.resume_run_result(state).status == "loaded" and _stock_witness() == exact,
				"Resume updates a legacy fee and preserves wallet, stock and reroll history")
		SaveSystem.save_path = original_path
	return result


func _stock_witness() -> Array:
	return [state.gold, state.shop_reroll_count, state.shop_reroll_cost, state.potion_reroll_count,
		state.potion_reroll_price(), state.town_shop_slots.duplicate(true),
		state.town_potion_offers.duplicate(true), SaveSystem._gear_list_to_data(state.shop_offers)]


func _recovery() -> Dictionary:
	state.phase7.lives = state.phase7.max_lives - 1
	var stock: Array = state.town_upgrade_offers
	var found: Dictionary = {}
	for offer: Dictionary in stock:
		if offer.id == "restore_life" and not offer.sold: found = offer
	if found.is_empty():
		return {"visible": false, "quote_if_stocked": SERVICES.price("restore_life", 1)}
	var fee := SERVICES.price(found.id, found.level)
	var before: int = state.gold
	var revision: int = state.phase7.revision
	_check(state.town_relic_transaction(found.offer_id, revision), "buy visible recovery")
	_check(state.gold == before - fee and state.phase7.lives == state.phase7.max_lives
		and not state.town_relic_transaction(found.offer_id, revision), "restoration charges once and recovers one life")
	return {"visible": true, "price": fee, "before": before, "after": state.gold}


func _trade_roundtrip() -> Dictionary:
	if not state.can_add_inventory_item() and not state.inventory.is_empty():
		_check(state.town_shop_transaction("sell", state.inventory[0].instance_id, state.phase7.revision), "prepare one backpack slot")
	var old_discount: float = state.current_shop_discount()
	state.town_services.levels.purchase_discount = 2
	if not state.relic_purchase_order.has("purchase_discount"): state.relic_purchase_order.append("purchase_discount")
	state._generate_town_upgrades()
	var trades := []
	for item: GearItem in state.shop_offers.duplicate():
		if not state.can_store_shop_offer(item): continue
		var before: int = state.gold
		var quote: int = state.shop_purchase_price_for(item)
		if not _check(state.town_shop_transaction("buy", item.instance_id, state.phase7.revision), "pay visible gear price"): break
		var paid: int = before - state.gold
		_check(paid == quote and state.town_shop_transaction("sell", item.instance_id, state.phase7.revision),
			"resell the purchased item")
		trades.append({"tier": item.tier, "paid": paid, "net": state.gold - before})
	var gear_floor := {}
	var potion_floor := []
	for tier: int in GearItem.rarity_order():
		if tier == GearItem.Tier.CRUDE: continue
		var gear := GearItem.new()
		gear.tier = tier
		gear_floor[GearGenerator.tier_name(tier)] = state.shop_purchase_price_for(gear) - state.sell_value_for(gear)
	for potion: Dictionary in state.town_potion_offers:
		potion_floor.append(state.potion_purchase_price(potion) - state.potion_sell_value(potion))
	var potion_trade := {}
	if state.carried_potions.size() >= state.potion_capacity():
		_check(state.town_potion_transaction("sell", state.carried_potions[0].instance_id, state.phase7.revision), "free potion belt space")
	for potion: Dictionary in state.town_potion_offers:
		if potion.sold: continue
		var before: int = state.gold
		var price: int = state.potion_purchase_price(potion)
		if not _check(state.town_potion_transaction("buy", potion.offer_id, state.phase7.revision), "pay visible potion price"): break
		var purchased: Dictionary = state.carried_potions.back()
		_check(state.gold == before - price and state.town_potion_transaction("sell", purchased.instance_id, state.phase7.revision),
			"resell the purchased potion")
		potion_trade = {"paid": price, "net": state.gold - before, "rarity": purchased.rarity}
		break
	return {"trades": trades, "earned_discount": old_discount, "max_relic_discount_total": state.current_shop_discount(),
		"gear_margins": gear_floor, "potion_margins": potion_floor, "potion_trade": potion_trade}


func _town_services() -> Dictionary:
	var receipts := {}
	for action: String in ["reroll", "forge"]:
		for item: GearItem in state.equipped_gear() + state.inventory:
			if item == null: continue
			var matched := false
			for affix: StatModifier in item.affixes:
				var quote: Dictionary = state.blacksmith_quote(action, item.instance_id, affix.slot_token)
				if not quote.ok: continue
				var before: int = state.gold
				var revision: int = state.phase7.revision
				var action_id: String = state.next_adventure_action_id()
				var identity := item.instance_id
				var token := affix.slot_token
				_check(state.commit_blacksmith(action, identity, token, quote.fee, revision, action_id),
					"commit Blacksmith quote")
				_check(state.gold == before - quote.fee and not state.commit_blacksmith(action, identity, token, quote.fee, revision, action_id),
					"Blacksmith charges once")
				receipts[action] = quote.fee
				matched = true
				break
			if matched: break
		_check(receipts.has(action), "earned gear qualifies for " + action)
	state.cathedral_intro_beat = 2
	for item: GearItem in state.inventory + state.equipped_gear():
		if item == null: continue
		var quote: Dictionary = state.cathedral_quote(item.instance_id, 1)
		if not quote.ok: continue
		var before: int = state.gold
		var revision: int = state.phase7.revision
		var action_id: String = state.next_adventure_action_id()
		var identity := item.instance_id
		_check(state.commit_cathedral(identity, 1, quote.fee, revision, action_id), "commit middle tithe")
		_check(state.gold == before - quote.fee and not state.commit_cathedral(identity, 1, quote.fee, revision, action_id),
			"Cathedral charges once")
		receipts["cathedral"] = quote.fee
		break
	_check(receipts.has("cathedral"), "earned gear qualifies for Cathedral")
	return receipts
