extends "res://tests/p7_m8_t3_power_probe.gd"
## Isolate early choices on detached copies of an earned Adventure.

var controls := []
var shop_controls := []
var seen := {}
var guided := false


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(report_dir.path_join("checkpoints")))
	state = root.get_node("BuildState")
	guided = OS.get_environment("M8_T8_GUIDED") == "1"
	for tree: String in ["assassin", "bladedancer", "shadow", "thief"]:
		primary = tree
		policy = "ordinary"
		max_contracts = 3 if guided else 1
		probe_road = false
		probe_controls = false
		_journey(1006)
	if not guided:
		primary = "thief"
		policy = "optimized"
		seen.clear()
		_journey(1006)
	_write_json(report_dir.path_join("agency.json"), {"controls": controls, "shop_and_route": shop_controls})
	if internal_errors == 0: print("PASS: matched earned early choice controls")
	quit(1 if internal_errors else 0)


func _attempt(road: bool, number: int, retries: int) -> CombatResolver.CombatResult:
	var target: Monster = state.current_target_monster()
	var label := "%s/%s" % [primary, target.id]
	var tavern_test: bool = state.is_tavern_planning() and state.current_encounter_index >= 2
	var first_boss: bool = number == 1 and state.current_route_node.node_type == ContractRouteNode.NodeType.BOSS
	if not guided and retries == 0 and (tavern_test or first_boss) and not seen.has(label):
		seen[label] = true
		_compare_attempt(target)
	return super._attempt(road, number, retries)


func _compare_attempt(target: Monster) -> void:
	var parent = state
	var original_series := series
	var source_scene := _snapshot()
	state = SaveSystem.detached_candidate(parent)
	series = _new_series()
	_allocate()
	var source_gear: Array[GearItem] = state.equipped_gear()
	_equip_upgrades()
	var gear: Array[GearItem] = state.equipped_gear()
	var actual := _resolve(state.ranked_build, gear, [])
	var current := _skill_ids(Policy.rotation(state, primary, policy, 0))
	var bar := _adapt(actual, current, target, state.current_target_duration_ms())
	var window: int = state.current_target_duration_ms()
	var variants := {
		"ordinary": _measure(actual, current, target, window),
		"sequence": _measure(actual, bar, target, window),
		"leave_reward_in_bag": _measure(_resolve(state.ranked_build, source_gear, []), current, target, window),
	}
	if not state.is_tavern_planning() and target.armor >= 150 and target.block > 5.0:
		var reduced_block := target.duplicate() as Monster
		reduced_block.block = 5.0
		variants["reduced_block"] = _measure(actual, current, reduced_block, window)
	var ranks := RankedBuild.new()
	var source: RankedBuild = state.ranked_build
	_check(ranks.configure(source.primary_tree(), source.secondary_tree(), state.earned_talent_points,
		source_scene.ranks), "unspent control uses the earned pre-allocation ranks")
	variants["leave_points_unspent"] = _measure(_resolve(ranks, gear, []), current, target, window)
	if state.is_tavern_planning() and primary == "thief" and state.current_encounter_index == 3:
		var pick := _choose_tavern_plan(target, true)
		if not pick.is_empty():
			var refit := RankedBuild.new()
			_check(refit.configure(source.primary_tree(), null, state.earned_talent_points, pick.ranks),
				"Thief alternate ranks use only the earned budget")
			var rebuilt := _resolve(refit, gear, [])
			variants["same_sequence_new_ranks"] = _measure(rebuilt, current, target, window)
			variants["new_ranks_and_sequence"] = _measure(rebuilt, pick.rotation, target, window)
			variants["new_ranks_and_sequence"]["ranks"] = pick.ranks
	controls.append({"primary": primary, "target": _target(target, window), "source": source_scene,
		"prepared": _snapshot(), "variants": variants})
	state.free()
	state = parent
	series = original_series


func _contract(pressure: String = "", fixed_offer_id: String = "", prepare: bool = true) -> bool:
	if not guided and state.completed_contract_count == 0 and prepare:
		_compare_town()
	return super._contract(pressure, fixed_offer_id, prepare)


func _attempt_rotation(retries: int) -> Array[Skill]:
	var needs_correction: bool = retries > 0 or state.phase7.lives == 1
	if guided and needs_correction and state.is_tavern_planning():
		var target: Monster = state.current_target_monster()
		var pick := _choose_tavern_plan(target, true)
		if not pick.is_empty() and _install_tavern_plan(pick, true):
			series.events.append({"kind": "guided_tavern_sequence", "monster": target.display_name,
				"retry": retries, "lives": state.phase7.lives, "rotation": pick.rotation})
			return state.rotation
	return super._attempt_rotation(retries)


func _compare_town() -> void:
	var parent = state
	var original_series := series
	var offer: ContractDef = Policy.choose_offer(state, "ordinary")
	var offer_id: String = state.contract_offer_key(offer)
	for kind: String in ["first_route", "alternate_opening", "buy_gear", "buy_potion"]:
		state = SaveSystem.detached_candidate(parent)
		series = _new_series()
		var before := _snapshot()
		var purchased := _one_purchase(kind)
		var visible: ContractDef = state.pending_contract_offer_by_id(offer_id)
		var opening: ContractRouteNode = visible.offer_node.next_nodes[0]
		if kind == "alternate_opening" and visible.offer_node.next_nodes.size() > 1:
			opening = visible.offer_node.next_nodes[1]
		if _check(state.accept_adventure_offer(offer_id, opening.id, state.phase7.revision,
				state.next_adventure_action_id()), "depart a visible C1 room"):
			var potion_used := false
			if kind == "buy_potion" and not purchased.is_empty():
				potion_used = state.use_fight_potion(state.carried_potions.back().instance_id)
				_check(potion_used, "apply the legally bought Basic potion")
			var result := super._attempt(false, 1, 0)
			if result != null:
				shop_controls.append({"primary": primary, "policy": policy, "plan": kind, "opening": opening.id,
					"source": before, "purchase": purchased, "potion_used": potion_used, "fight": series.fights[0]})
		state.free()
		state = parent
	series = original_series


func _one_purchase(kind: String) -> Dictionary:
	if kind == "buy_gear":
		for item: GearItem in state.shop_offers:
			if item.tier not in [GearItem.Tier.BASIC, GearItem.Tier.MASTER] or not state.can_store_shop_offer(item): continue
			var price: int = state.shop_purchase_price_for(item)
			if price > state.gold or Policy.gear_delta(state, item, "ordinary", primary) <= 0.06: continue
			if _check(state.town_shop_transaction("buy", item.instance_id, state.phase7.revision), "buy one visible ordinary item"):
				return {"name": item.display_name, "cost": price}
	if kind == "buy_potion":
		for offer: Dictionary in state.town_potion_offers:
			if offer.rarity != "Basic" or not state.potion_purchase_error(offer).is_empty(): continue
			var price: int = state.potion_purchase_price(offer)
			if _check(state.town_potion_transaction("buy", offer.offer_id, state.phase7.revision), "buy one visible Basic potion"):
				return {"name": offer.id, "cost": price}
	return {}
