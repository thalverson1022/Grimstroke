extends "res://tests/p7_m8_farming_probe.gd"
## Live buy/sell quotes on the highest equipped discount observed in T2.

func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	state = root.get_node("BuildState")
	series = _new_series()
	case_name = "earned_resale_loop"
	if not _load_farm_checkpoint():
		quit(1)
		return
	var parent = state
	var initial := JSON.stringify(SaveSystem._serialize(parent))
	var source_sha := FileAccess.get_sha256(FARM_CHECKPOINT)
	state = SaveSystem.detached_candidate(parent)
	if not state.can_add_inventory_item() and not state.inventory.is_empty():
		_check(state.town_shop_transaction("sell", state.inventory[0].instance_id, state.phase7.revision), "make one legal backpack space")
	var start: int = state.gold
	var discount: float = state.current_shop_discount()
	var matches := []
	for offer: GearItem in state.shop_offers.duplicate():
		if offer.is_unidentified or not state.can_store_shop_offer(offer): continue
		var quote: int = state.shop_purchase_price_for(offer)
		var before: int = state.gold
		if not _check(state.town_shop_transaction("buy", offer.instance_id, state.phase7.revision), "buy visible offer"): continue
		var paid: int = before - state.gold
		if not _check(state.town_shop_transaction("sell", offer.instance_id, state.phase7.revision), "sell the actual purchased copy"): continue
		_check(quote == paid, "checkout matches effective discount quote")
		matches.append({"name": offer.display_name, "paid": paid, "resold": state.gold - before + paid, "net": state.gold - before})
	var stock_delta: int = state.gold - start
	var fee: int = state.shop_reroll_cost
	var reroll: bool = state.town_shop_transaction("reroll", "", state.phase7.revision)
	var final_delta: int = state.gold - start
	_check(not matches.is_empty() and reroll and final_delta == stock_delta - fee, "repurchase requires the actual further-stock charge")
	state.free()
	state = parent
	_check(JSON.stringify(SaveSystem._serialize(parent)) == initial and FileAccess.get_sha256(FARM_CHECKPOINT) == source_sha,
		"the source checkpoint remains untouched")
	_write_json(report_dir.path_join("earned_resale.json"), {"discount": discount, "offers": matches,
		"stock_net": stock_delta, "reroll_fee": fee, "net_with_reroll": final_delta, "source": source_sha})
	if internal_errors == 0: print("PASS: actual earned-wallet buy/sell and reroll cycle measured")
	quit(1 if internal_errors else 0)
