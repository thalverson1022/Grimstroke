extends "res://tests/p7_m8_farming_probe.gd"
## Positive Magic Find from owned equipment, with matched native reward rolls.

func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	state = root.get_node("BuildState")
	case_name = "earned_magic_find_receipt"
	series = _new_series()
	if not _load_farm_checkpoint():
		quit(1)
		return
	var parent = state
	state = SaveSystem.detached_candidate(parent)
	primary = "assassin"
	policy = "ordinary"
	series["locked_outfit"] = true
	if not state.can_add_inventory_item() and not state.inventory.is_empty():
		_check(state.town_shop_transaction("sell", state.inventory[0].instance_id, state.phase7.revision), "keep room for the future gear swap")
	var offer := Policy.choose_offer(state, policy)
	var node := Policy.choose_route(offer.offer_node.next_nodes, policy, "low")
	_check(state.accept_adventure_offer(state.contract_offer_key(offer), node.id, state.phase7.revision,
		state.next_adventure_action_id()), "enter actual generated room")
	var combat: int = state.completed_contract_count + 1
	var result := _attempt(false, combat, 0)
	if not _check(result != null and result.is_win, "native victory for Magic Find comparison"):
		state.free()
		state = parent
		quit(1)
		return
	var kept = SaveSystem.detached_candidate(state)
	var base_mf: float = state.current_magic_find()
	state.unequip(GearItem.SlotType.LEGS)
	var swapped_mf: float = state.current_magic_find()
	var receipt: Dictionary = state.reward_result_basis.get("fought_rewards", {}).duplicate(true)
	_check(not receipt.is_empty() and is_equal_approx(receipt.get("magic_find", -1.0), base_mf)
		and swapped_mf < base_mf, "owned MF item changes live stats but not the fight-time value")
	var changed_if_live := 0
	for index in 48:
		var context := "/matched_t4_mf/%d" % index
		var before := _choice_data(kept, context)
		_check(_choice_data(state, context) == before, "matched generated roll keeps the same identity and quality")
		state.reward_result_basis.erase("fought_rewards")
		if _choice_data(state, context) != before: changed_if_live += 1
		state.reward_result_basis.fought_rewards = receipt
	_check(changed_if_live > 0, "roll sample detects a meaningful difference if using live Magic Find")
	_check(kept.claim_current_reward() and state.claim_current_reward(), "settle each claim once")
	_check(SaveSystem._gear_list_to_data(kept.pending_reward_choices) ==
		SaveSystem._gear_list_to_data(state.pending_reward_choices), "actual claims materialize the same pending loot")
	_write_json(report_dir.path_join("magic_find_receipt.json"), {"fight_magic_find": base_mf,
		"claim_outfit_magic_find": swapped_mf, "matched_rolls": 48, "would_differ_at_live_mf": changed_if_live})
	kept.free()
	state.free()
	state = parent
	if internal_errors == 0: print("PASS: earned Magic Find sticks to the same victory through loot selection")
	quit(1 if internal_errors else 0)


func _choice_data(branch, context: String) -> Array:
	return SaveSystem._gear_list_to_data(branch._gear_choices_for_reward(branch.current_reward(), context))
