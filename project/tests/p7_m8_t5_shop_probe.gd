extends "res://tests/p7_m8_economy_swap_probe.gd"
## Inspect three paid rerolls with two owned outfits from the same C10 wallet.

var fit_reference


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if actual.to_lower() != (appdata + "/Grimstroke").to_lower() \
			or SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	state = root.get_node("BuildState")
	series = _new_series()
	if not _load_farm_checkpoint():
		quit(1)
		return
	var parent = state
	state = SaveSystem.detached_candidate(parent)
	primary = state.selected_trees[0].id.get_slice(".", 1)
	policy = "optimized"
	_check(state.initialize_town_shop(), "retained committed Shop")
	var source_wallet: int = state.gold
	var capacity_sale := {}
	if not state.can_add_inventory_item():
		capacity_sale = _free_acquisition_slot([])
	var original = state
	fit_reference = original
	var cases := []
	for keep_find: bool in [true, false]:
		state = SaveSystem.detached_candidate(original)
		var same_stock := _stock_data()
		var original_mf: float = state.current_magic_find()
		if not keep_find:
			state.unequip(GearItem.SlotType.LEGS)
			_check(state.current_magic_find() < original_mf, "owned pants provide positive Magic Find")
			_check(_stock_signatures(same_stock) == _stock_signatures(_stock_data()), "existing stock survives gear swap")
		var batches := []
		var starting_wallet: int = state.gold
		for index in 4:
			var fee := 0
			if index > 0:
				var previous: int = state.gold
				if not _check(state.town_shop_transaction("reroll", "", state.phase7.revision), "paid native Shop reroll"):
					break
				fee = previous - state.gold
			batches.append({"fee": fee, "offers": _stock_data(), "wallet": state.gold,
				"potions": state.town_potion_offers.duplicate(true)})
		cases.append({"kept_find": keep_find, "magic_find": state.current_magic_find(),
			"reroll_spend": starting_wallet - state.gold, "batches": batches})
		state.free()
	original.free()
	state = parent
	_write_json(report_dir.path_join("t5_shop.json"), {"complete": internal_errors == 0,
		"wallet_before_capacity_sale": source_wallet, "capacity_sale": capacity_sale, "branches": cases,
		"checkpoint_sha256": FileAccess.get_sha256(FARM_CHECKPOINT), "earned_through": state.completed_contract_count})
	if internal_errors == 0:
		print("PASS: committed stock and paid rerolls compared at one earned wallet")
	quit(1 if internal_errors else 0)


func _stock_data() -> Array:
	var data := []
	for item: GearItem in state.shop_offers:
		var delta := Policy.gear_delta(fit_reference, item, policy, primary)
		data.append({"id": item.instance_id, "tier": item.tier, "slot": item.slot,
			"signature": state._shop_offer_signature(item),
			"price": state.shop_purchase_price_for(item), "power_delta": delta if is_finite(delta) else null})
	return data


func _stock_signatures(offers: Array) -> Array:
	return offers.map(func(offer: Dictionary) -> Array: return [offer.id, offer.signature])
