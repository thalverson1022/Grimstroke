extends "res://tests/p7_m8_farming_probe.gd"
## Controlled outfit comparison using only an earned wallet and visible stock.

const ECONOMY_AFFIXES := [StatCatalog.INCREASED_GOLD, StatCatalog.INCREASED_MAGIC_FIND, StatCatalog.SHOP_DISCOUNT]


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var reports := ProjectSettings.globalize_path("res://reports/").replace("\\", "/")
	var output := ProjectSettings.globalize_path(report_dir).replace("\\", "/").simplify_path()
	if actual.to_lower() != (appdata + "/Grimstroke").to_lower() \
			or SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid() \
			or not output.begins_with(reports) or FileAccess.file_exists(SaveSystem.save_path):
		push_error("Run the economy swap probe with the isolated Phase 7 runner and a fresh synthetic save path.")
		quit(2)
		return
	state = root.get_node("BuildState")
	case_name = "earned_checkpoint_economy_swap"
	series = _new_series()
	if not FileAccess.file_exists(FARM_CHECKPOINT):
		_write_swap({"status": "blocked", "reason": "No earned town checkpoint supplied."})
		return
	var source_hash := FileAccess.get_sha256(FARM_CHECKPOINT)
	if not _load_farm_checkpoint():
		_write_swap({"status": "blocked", "reason": "The supplied checkpoint did not restore to eligible town.", "checkpoint_sha256": source_hash})
		return
	var parent = state
	var original := JSON.stringify(SaveSystem._serialize(parent))
	var subject = SaveSystem.detached_candidate(parent)
	state = subject
	var evidence := {"status": "started", "checkpoint_sha256": source_hash,
		"seed": str(state.adventure_seed), "completed_contracts": state.completed_contract_count,
		"primary": state.selected_trees[0].id, "wallet_before_acquisition": state.gold,
		"selection": "First identified same-slot economic gain in backpack order, then first affordable matching committed offer. If a qualifying offer needs backpack space, sell the lowest-resale carried item, breaking ties by backpack position. No rerolls or future draws.",
		"metric_scope": "Same target, seed and legal rotation. One first-room attempt per outfit. Acquisition is paid once before branching. Pre-claim branches reuse one committed win and do not rerun combat."}
	_compare_outfits(evidence)
	subject.free()
	var combined = SaveSystem.detached_candidate(parent)
	state = combined
	var diagnostic := {"status": "started", "name": "combined_economic_outfit",
		"selection": "Replace equipped negative economy affixes with the first neutral owned replacement in slot/backpack order. Then buy at most one eligible positive economy item from committed stock in a different slot."}
	_compare_outfits(diagnostic, true)
	evidence.combined_economic_outfit = diagnostic
	combined.free()
	state = parent
	_check(JSON.stringify(SaveSystem._serialize(parent)) == original, "earned checkpoint state remains unchanged")
	_check(FileAccess.get_sha256(FARM_CHECKPOINT) == source_hash, "earned checkpoint source bytes remain unchanged")
	_write_swap(evidence)


func _compare_outfits(evidence: Dictionary, combined: bool = false) -> void:
	if not _check(state.initialize_town_shop(), "initialize or retain real committed Shop stock"):
		evidence.status = "internal_error"
		return
	evidence.committed_gear_count = state.shop_offers.size()
	evidence.carried_gear_count = state.inventory.size()
	var swaps: Array[Dictionary] = []
	var protected: Array[String] = []
	var removal_ids: Array[String] = []
	var restored_ids: Array[String] = []
	var occupied: Array[int] = []
	if combined:
		swaps = _plan_drawback_removals()
		evidence.drawback_removals = swaps.duplicate(true)
		for swap in swaps:
			protected.append(swap.item.instance_id)
			protected.append(swap.original.instance_id)
			removal_ids.append(swap.item.instance_id)
			restored_ids.append(swap.original.instance_id)
			occupied.append(swap.slot)
		if swaps.is_empty():
			evidence.status = "no_eligible_drawback_replacement"
			return
		if not _check(_equip_owned_items(state, removal_ids), "remove owned economy drawbacks before Shop checkout"): return
	var acquisition := _acquire_outfit_item(combined, protected, occupied)
	evidence.acquisition = acquisition
	if acquisition.is_empty():
		evidence.status = "no_eligible_item"
		evidence.reason = "No identified same-slot economic upgrade in the backpack or affordable live stock with usable backpack space."
		return
	if combined and not _check(_equip_owned_items(state, restored_ids), "restore the original combat outfit before creating matched copies"): return
	swaps.append(acquisition)
	var normal = SaveSystem.detached_candidate(state)
	var economic = SaveSystem.detached_candidate(state)
	var economic_ids: Array[String] = []
	var original_ids: Array[String] = []
	for swap in swaps:
		economic_ids.append(swap.item.instance_id)
		original_ids.append(swap.original.instance_id)
	evidence.outfit_changes = swaps
	if combined:
		var removal_only = SaveSystem.detached_candidate(state)
		if _check(_equip_owned_items(removal_only, removal_ids), "resolve only the owned drawback replacements"):
			evidence.drawback_removal_only = {"combat_outfit": _stats(normal.current_player_stats()),
				"after_removals": _stats(removal_only.current_player_stats())}
		removal_only.free()
	if _check(_equip_owned_items(economic, economic_ids), "equip the matched economic outfit"):
		evidence.wallet_after_acquisition = normal.gold
		_check(normal.gold == economic.gold and _owned_ids(normal) == _owned_ids(economic),
			"both outfits retain exactly the same paid wallet and owned items")
		var baseline_prices := _quotes(normal)
		var economic_prices := _quotes(economic)
		evidence.shop_quotes = {"combat_outfit": baseline_prices, "economic_outfit": economic_prices}
		_check(baseline_prices.gear.keys() == economic_prices.gear.keys() \
			and baseline_prices.potions.keys() == economic_prices.potions.keys(), "quotes refer to the exact same live offers")
		_compare_opening(normal, economic, original_ids, economic_ids, evidence)
	economic.free()
	normal.free()


func _acquire_outfit_item(shop_only: bool, protected: Array[String], occupied: Array[int]) -> Dictionary:
	if not shop_only:
		for position in state.backpack_capacity():
			var item: GearItem = state.backpack_item_at(position)
			if not _economic_gain(item): continue
			return {"source": "owned", "price": 0, "item": _item(item), "original": _item(state.equipped_item_for_slot(item.slot))}
	for offer: GearItem in state.shop_offers:
		var price: int = state.shop_purchase_price_for(offer)
		if price <= 0 or price > state.gold or not _economic_gain(offer): continue
		if offer.slot in occupied or (shop_only and not _has_positive_economy_affix(offer)): continue
		if offer.tier == GearItem.Tier.LEGENDARY and not state._legendary_claim_eligible(offer): continue
		var item_id: String = offer.instance_id
		var original := _item(state.equipped_item_for_slot(offer.slot))
		var resale := {}
		if state.first_free_backpack_position() < 0:
			resale = _free_acquisition_slot(protected)
			if resale.is_empty(): return {}
			# The sale commits a detached state, so resolve the committed offer again by ID.
			for current: GearItem in state.shop_offers:
				if current.instance_id != item_id: continue
				offer = current
				break
		if not _check(state.can_store_shop_offer(offer), "eligible offer still fits after preparing capacity"): return {}
		price = state.shop_purchase_price_for(offer)
		var wallet: int = state.gold
		if not _check(state.town_shop_transaction("buy", item_id, state.phase7.revision), "purchase eligible visible stock through Shop"): return {}
		var item := _carried_item(state, item_id)
		if not _check(item != null and wallet - state.gold == price, "one purchase delivered exact item and paid its quote"): return {}
		return {"source": "committed_shop", "price": price, "item": _item(item), "original": original, "capacity_sale": resale}
	return {}


func _free_acquisition_slot(protected: Array[String]) -> Dictionary:
	var cheapest: GearItem
	for position in state.backpack_capacity():
		var item: GearItem = state.backpack_item_at(position)
		if item != null and item.instance_id not in protected \
				and (cheapest == null or state.sell_value_for(item) < state.sell_value_for(cheapest)):
			cheapest = item
	if cheapest == null: return {}
	var wallet: int = state.gold
	var sold := _item(cheapest)
	var price: int = state.sell_value_for(cheapest)
	if not _check(state.town_shop_transaction("sell", cheapest.instance_id, state.phase7.revision), "sell one owned carried item to make space"): return {}
	if not _check(state.gold - wallet == price and state.first_free_backpack_position() >= 0, "capacity sale paid its exact live quote and freed one slot"): return {}
	return {"item": sold, "gold": price}


func _economic_gain(item: GearItem) -> bool:
	if item == null or item.is_unidentified: return false
	var old: GearItem = state.equipped_item_for_slot(item.slot)
	if old == null: return false
	# Choose from the two displayed items' affixes. Resolve the actual whole-build
	# change after the legal acquisition, where ownership can affect passives.
	var before := StatSheet.new()
	var after := StatSheet.new()
	before.add_gear(old)
	after.add_gear(item)
	for stat_id: String in ECONOMY_AFFIXES:
		if after.value_for_raw(stat_id) > before.value_for_raw(stat_id) + 0.00001: return true
	return false


func _plan_drawback_removals() -> Array[Dictionary]:
	var swaps: Array[Dictionary] = []
	for slot in GearItem.universal_slot_order():
		var old: GearItem = state.equipped_item_for_slot(slot)
		if old == null or not _has_negative_economy_affix(old): continue
		for position in state.backpack_capacity():
			var item: GearItem = state.backpack_item_at(position)
			if item == null or item.slot != slot or item.is_unidentified or _has_negative_economy_affix(item): continue
			swaps.append({"source": "owned_drawback_replacement", "slot": slot,
				"item": _item(item), "original": _item(old)})
			break
	return swaps


func _has_negative_economy_affix(item: GearItem) -> bool:
	var sheet := StatSheet.new()
	sheet.add_gear(item)
	for stat_id: String in ECONOMY_AFFIXES:
		if sheet.value_for_raw(stat_id) < -0.00001: return true
	return false


func _has_positive_economy_affix(item: GearItem) -> bool:
	var sheet := StatSheet.new()
	sheet.add_gear(item)
	for stat_id: String in ECONOMY_AFFIXES:
		if sheet.value_for_raw(stat_id) > 0.00001: return true
	return false


func _compare_opening(normal, economic, original_ids: Array[String], economic_ids: Array[String], evidence: Dictionary) -> void:
	if state.pending_contract_offers.is_empty():
		evidence.status = "blocked"
		evidence.reason = "No visible contract offers at the checkpoint."
		return
	var offer: ContractDef = state.pending_contract_offers[0]
	var room := Policy.choose_route(offer.offer_node.next_nodes, "optimized", "low")
	if room == null:
		evidence.status = "blocked"
		evidence.reason = "The first visible offer has no eligible opening room."
		return
	var offer_id: String = state.contract_offer_key(offer)
	var rotation := _shared_rotation(normal, economic)
	if rotation.is_empty():
		evidence.status = "blocked"
		evidence.reason = "The outfits have no common available skill."
		return
	evidence.contract = {"offer": offer_id, "first_room": room.id, "rotation": rotation}
	var a := _fight_outfit(normal, offer_id, room.id, rotation)
	var b := _fight_outfit(economic, offer_id, room.id, rotation)
	if a.is_empty() or b.is_empty():
		evidence.status = "internal_error"
		return
	_check(a.seed == b.seed and a.enemy_hp == b.enemy_hp and a.window_ms == b.window_ms,
		"both outfits faced the same production target and RNG seed")
	evidence.opening = {"combat_outfit": a, "economic_outfit": b}
	evidence.economic_minus_combat = {"dps": b.dps - a.dps, "theft_gold": b.theft_gold - a.theft_gold,
		"overkill_gold": b.overkill_gold - a.overkill_gold}
	for pair in [[normal, a], [economic, b]]:
		if pair[1].won:
			var claim = SaveSystem.detached_candidate(pair[0])
			pair[1].reward = _claim_value(claim)
			claim.free()
	if a.won or b.won:
		var winner = normal if a.won else economic
		evidence.preclaim = _compare_claims(winner, original_ids, economic_ids, a.won)
	else:
		evidence.preclaim = {"status": "blocked", "reason": "Neither earned outfit won the fixed encounter."}
	evidence.status = "observed"


func _fight_outfit(branch, offer_id: String, room_id: String, rotation: Array[String]) -> Dictionary:
	if branch.ghit_introduction_pending and not _check(branch.acknowledge_ghit_introduction(), "finish broker introduction"): return {}
	if not _check(branch.accept_adventure_offer(offer_id, room_id, branch.phase7.revision,
			branch.next_adventure_action_id()), "enter the same visible first room"): return {}
	var skills: Array[Skill] = []
	for id in rotation:
		for skill: Skill in branch.unlocked_skills():
			if skill.id != id: continue
			skills.append(skill)
			break
	branch.set_rotation(skills)
	branch.set_locked(true)
	if not _check(branch.can_start_current_fight(), "production fight readiness with the shared legal rotation"): return {}
	var stats: PlayerStats = branch.current_player_stats()
	var enemy: Monster = branch.current_target_monster()
	var seed_value: int = branch.current_combat_rng_seed()
	var window_ms: int = branch.current_target_duration_ms()
	var wallet: int = branch.gold
	var active := BuildResolver.resolve_rotation(branch.rotation, branch.unlocked_skills())
	var result := CombatResolver.resolve(active, stats, enemy, window_ms, seed_value)
	if not _check(result.is_valid and branch.commit_fight_result(result, enemy), "commit native first-room outcome once"): return {}
	return {"stats": _stats(stats), "seed": str(seed_value), "enemy": enemy.display_name, "enemy_hp": enemy.hp,
		"window_ms": window_ms, "resolver_ms": result.duration_ms, "won": result.is_win,
		"dps": result.dps, "damage": result.total_damage, "health_loss": result.total_health_loss(),
		"overkill_damage": result.overkill_damage, "overkill_gold": branch.current_overkill_gold(),
		"theft_gold": result.gold_stolen, "wallet_delta_at_result": branch.gold - wallet, "lives_after": branch.phase7.lives}


func _compare_claims(winner, original_ids: Array[String], economic_ids: Array[String], fought_in_original: bool) -> Dictionary:
	var a = SaveSystem.detached_candidate(winner)
	var b = SaveSystem.detached_candidate(winner)
	var okay := _equip_owned_items(b, economic_ids) if fought_in_original else _equip_owned_items(a, original_ids)
	var matched := {"status": "blocked", "fought_in": "combat_outfit" if fought_in_original else "economic_outfit"}
	if _check(okay and a.gold == b.gold and a.reward_result_basis == b.reward_result_basis,
			"one settled win branches into matched-wallet claims without a second fight"):
		matched.status = "observed"
		matched.combat_outfit = _claim_value(a)
		matched.economic_outfit = _claim_value(b)
		if not matched.combat_outfit.is_empty() and not matched.economic_outfit.is_empty():
			matched.gold_delta = matched.economic_outfit.payout - matched.combat_outfit.payout
			matched.choices_changed = matched.combat_outfit.choices != matched.economic_outfit.choices
	a.free()
	b.free()
	return matched


func _claim_value(branch) -> Dictionary:
	var before: int = branch.gold
	var stats: PlayerStats = branch.current_player_stats()
	var expected: int = branch.current_modified_reward_gold()
	if not _check(branch.claim_current_reward(), "claim once using the production transaction"): return {}
	_check(branch.gold - before == branch.committed_reward_gold, "payout matches committed reward gold")
	var choices: Array[Dictionary] = []
	for gear: GearItem in branch.visible_pending_reward_choices(): choices.append(_item(gear))
	return {"quote": expected, "payout": branch.gold - before, "committed_gold": branch.committed_reward_gold,
		"gold_find": stats.gold_reward_multiplier, "magic_find": stats.magic_find, "choices": choices}


func _quotes(branch) -> Dictionary:
	var gear := {}
	var potions := {}
	for item: GearItem in branch.shop_offers: gear[item.instance_id] = branch.shop_purchase_price_for(item)
	for item: Dictionary in branch.town_potion_offers:
		if not item.sold: potions[item.offer_id] = branch.potion_purchase_price(item)
	return {"gear": gear, "potions": potions, "effective_discount": branch.current_shop_discount(),
		"gear_reroll": branch.shop_reroll_cost, "potion_reroll": branch.potion_reroll_price(), "wallet": branch.gold}


func _shared_rotation(normal, economic) -> Array[String]:
	var allowed_a := _skill_ids(normal.unlocked_skills())
	var allowed_b := _skill_ids(economic.unlocked_skills())
	var matched: Array[String] = []
	for skill: Skill in normal.rotation:
		if skill.id in allowed_a and skill.id in allowed_b: matched.append(skill.id)
	if not matched.is_empty(): return matched
	for id: String in allowed_a:
		if id != "skill.hold" and id in allowed_b:
			matched.append(id)
			break
	return matched


func _carried_item(branch, item_id: String) -> GearItem:
	for item: GearItem in branch.inventory:
		if item.instance_id == item_id: return item
	return null


func _equip_owned_items(branch, item_ids: Array[String]) -> bool:
	for item_id in item_ids:
		var item := _carried_item(branch, item_id)
		if item == null or not branch.equip_from_inventory(item): return false
	return true


func _owned_ids(branch) -> Array[String]:
	var ids: Array[String] = []
	for item: GearItem in branch.equipped_gear() + branch.inventory: ids.append(item.instance_id)
	ids.sort()
	return ids


func _write_swap(evidence: Dictionary) -> void:
	evidence.schema = 1
	evidence.errors = series.errors
	if internal_errors > 0: evidence.status = "internal_error"
	_write_json(report_dir.path_join("economy_swap.json"), evidence)
	print("M8_ECONOMY_SWAP status=", evidence.status, " errors=", internal_errors)
	if internal_errors == 0: print("PASS: earned economic outfit evidence or its eligibility limit recorded")
	quit(1 if internal_errors > 0 else 0)
