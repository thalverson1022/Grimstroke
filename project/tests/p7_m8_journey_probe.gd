extends SceneTree
## Seeded, native Adventure combat and accounting for the M8 unchanged baseline.
## Run on a disposable Phase 7 project copy with the isolated runner.

const Policy = preload("res://tests/p7_m8_journey_policy.gd")
const PRIMARIES := ["assassin", "bladedancer", "shadow", "thief"]
const POLICIES := ["ordinary", "competent", "optimized"]
const CHECKPOINTS := [0, 1, 2, 3, 5, 8, 9, 10, 13, 15, 18, 20, 25, 30]
const ROAD_CHECKPOINTS := [8, 10, 15, 18]
const SNAPSHOTS := [0, 8, 10, 15, 18]
const ROAD_ROUTES := {
	"hermit": ["boarceratops", "gormac", "yeti_chieftain", "mysterious_hermit", "finale"],
	"ridge": ["boarceratops", "ezmerelda", "yeti_chieftain", "pumacorn", "banshee_harpee", "finale"],
}

var report_dir := ""
var max_contracts := 30
var probe_road := true
var probe_controls := false
var use_road_services := false
var state
var primary := ""
var policy := ""
var case_name := ""
var report: Dictionary = {}
var series: Dictionary = {}
var internal_errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var reports := ProjectSettings.globalize_path("res://reports/").replace("\\", "/")
	var output := ProjectSettings.globalize_path(report_dir).replace("\\", "/").simplify_path()
	if actual.to_lower() != (appdata + "/Grimstroke").to_lower() \
			or SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid() \
			or not output.begins_with(reports):
		push_error("Run the journey probe with the isolated Phase 7 runner.")
		quit(2)
		return
	var seeds := _args("M8_SEEDS", "1")
	var primaries := _args("M8_PRIMARIES", ",".join(PRIMARIES))
	var policies := _args("M8_POLICIES", ",".join(POLICIES))
	for id in primaries:
		if id not in PRIMARIES: _bad_argument("M8_PRIMARIES", id)
	for id in policies:
		if id not in POLICIES: _bad_argument("M8_POLICIES", id)
	for seed_text in seeds:
		if not seed_text.is_valid_int() or int(seed_text) < 0: _bad_argument("M8_SEEDS", seed_text)
	var contract_limit := OS.get_environment("M8_MAX_CONTRACTS")
	if not contract_limit.is_empty():
		if not contract_limit.is_valid_int() or int(contract_limit) not in range(31):
			_bad_argument("M8_MAX_CONTRACTS", contract_limit)
		max_contracts = int(contract_limit)
	probe_road = OS.get_environment("M8_ROAD") != "0"
	probe_controls = OS.get_environment("M8_CONTROLS") == "1"
	use_road_services = OS.get_environment("M8_ROAD_SERVICES") == "1"
	if internal_errors > 0:
		quit(2)
		return
	for path in [report_dir, report_dir.path_join("checkpoints")]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	state = root.get_node("BuildState")
	for seed_text in seeds:
		for primary_id in primaries:
			for policy_id in policies:
				primary = primary_id
				policy = policy_id
				_journey(int(seed_text))
	print("M8_JOURNEY_COMPLETE internal_errors=", internal_errors)
	if internal_errors == 0: print("PASS: native Adventure journeys and earned checkpoint diagnostics recorded")
	quit(1 if internal_errors > 0 else 0)


func _args(key: String, defaults: String) -> PackedStringArray:
	var value := OS.get_environment(key)
	if value.is_empty(): value = defaults
	return value.replace(" ", "").split(",", false)


func _bad_argument(key: String, value: String) -> void:
	push_error("Invalid %s value %s" % [key, value])
	internal_errors += 1


func _journey(seed_value: int) -> void:
	case_name = "%d_%s_%s" % [seed_value, primary, policy]
	state.reset()
	state.set_adventure_seed(seed_value)
	# Standard fresh state with a seed-derived synthetic identity, fixed before stock.
	state.phase7.run_id = "run-%032x" % seed_value
	state.introduction_pending = true
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree." + primary])
	var started := Time.get_ticks_msec()
	report = _new_series()
	series = report
	report.merge({"schema": 1, "policy_revision": 3, "seed": seed_value, "primary": primary, "policy": policy,
		"engine": Engine.get_version_info().string, "max_contracts": max_contracts,
		"scope": "Connected native Adventure; independent Road branches share only their earned starting state.",
		"policy_details": _policy_description(), "run_id": state.phase7.run_id, "checkpoints": [], "road": [], "controls": [],
		"policy_limitations": "Route heuristic uses the visible next room role and archetype tags. Item selection evaluates identified gear and declines unidentified offers. Macro calibration uses a modeled target, independent RNG, and the displayed precision of enemy defenses. It does not transact in the Dojo or credit training income. CPU milliseconds are harness runtime. Native seconds sum actual committed resolver windows, excluding playback, calibration, and navigation."})
	var settled := _check(state.ranked_build != null and state.gold == 0 and state.earned_talent_points == 0
		and state.equipped_weapon != null and state.equipped_weapon.id == "gear.crude_dagger", "fresh ranked Adventure")
	if settled:
		settled = _check(state.initialize_town_shop() and state.acknowledge_introduction(), "initialize normal town")
	if settled: settled = _tutorial()
	if settled:
		_checkpoint()
		while state.completed_contract_count < max_contracts and state.phase7.status == "alive":
			if not _contract(): break
			_choose_secondary()
			_checkpoint()
	report["final"] = _snapshot()
	report["outcome"] = "internal_error" if not report.errors.is_empty() else (
		"adventure_failed" if state.phase7.status == "failed" else (
		"c30_complete" if state.has_c30_completion() else "requested_checkpoint"))
	report["cpu_ms"] = Time.get_ticks_msec() - started
	_write_json(report_dir.path_join(case_name + ".json"), report)
	print("M8_JOURNEY ", case_name, " ", report.outcome, " C", state.completed_contract_count,
		" attempts=", report.fights.size(), " failures=", report.losses, " wallet=", state.gold)


func _new_series() -> Dictionary:
	return {"fights": [], "events": [], "errors": [], "losses": 0, "native_seconds": 0.0,
		"income": {"theft": 0, "fight_reward": 0, "resale": 0},
		"spending": {"gear": 0, "potion": 0, "reroll": 0, "relic": 0, "forge": 0, "cathedral": 0}}


func _policy_description() -> String:
	match policy:
		"ordinary":
			return "First visible contract and route option, spread ranks, fixed subclass macro, one affordable gear upgrade, occasional basic potion. Adapts macro after loss."
		"competent":
			return "Prefer lower-pressure visible first rooms, concentrate ranks, select macro on independent practice target, buy up to two gear upgrades and one useful potion."
		_:
			return "Prefer lower-pressure visible first rooms, deeper primary rank investment, same independent macro calibration, buy up to three gear upgrades, reroll once if no available upgrade, use affordable tactical potions and buy life recovery when available."


func _check(ok: bool, label: String) -> bool:
	if not ok:
		var error := "%s: %s" % [label, SaveSystem.last_error]
		series.errors.append(error)
		internal_errors += 1
		push_error(case_name + " " + error)
	return ok


func _tutorial() -> bool:
	if not _check(state.depart_adventure("tutorial", state.phase7.revision,
			state.next_adventure_action_id()), "depart Tutorial"): return false
	for index in RunFlow.tavern_encounter_count():
		var entered: bool = state.commit_first_tavern_encounter() if index == 0 else state.choose_current_tavern_encounter()
		if not _check(entered, "enter Tavern fight %d" % (index + 1)): return false
		if not _fight_with_retries(false, 0): return false
		if index + 1 == RunFlow.tavern_encounter_count():
			return _check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "complete Tavern")
		if not _check(state.continue_after_win(), "advance Tavern"): return false
	return false


func _contract(pressure: String = "", fixed_offer_id: String = "", prepare: bool = true) -> bool:
	var number: int = state.completed_contract_count + 1
	if prepare: _prepare_town(false)
	var offer: ContractDef = Policy.choose_offer(state, policy) if fixed_offer_id.is_empty() else state.pending_contract_offer_by_id(fixed_offer_id)
	if not _check(offer != null and offer.offer_node != null, "visible contract offer"): return false
	var first := Policy.choose_route(offer.offer_node.next_nodes, policy, pressure)
	if not _check(first != null, "visible opening route"): return false
	var board: Array[String] = []
	for item: ContractDef in state.pending_contract_offers: board.append(state.contract_offer_key(item))
	series.events.append({"kind": "contract_choice", "contract": number,
		"offered": board, "chosen": state.contract_offer_key(offer), "name": offer.display_name,
		"biome": offer.selected_biome, "offer_difficulty": offer.route_difficulty, "pressure_policy": pressure})
	_record_route(offer.offer_node.next_nodes, first, number)
	if not _check(state.accept_adventure_offer(state.contract_offer_key(offer), first.id,
		state.phase7.revision, state.next_adventure_action_id()), "depart C%d" % number): return false
	while state.phase7.status == "alive":
		if not _fight_with_retries(false, number): return false
		var node: ContractRouteNode = state.current_route_node
		if node.next_nodes.is_empty():
			if number == 30: return _check(state.finish_c30_rewards(), "settle C30 ending")
			return _check(state.complete_expedition_to_town(), "complete C%d" % number)
		if not _check(state.continue_after_win(), "continue contract route"): return false
		var next := Policy.choose_route(state.current_route_node.next_nodes, policy, pressure)
		if not _check(next != null, "visible continuation"): return false
		_record_route(state.current_route_node.next_nodes, next, number)
		if not _check(state.choose_contract_route_node(next), "enter contract node " + next.id): return false
	return false


func _record_route(nodes: Array[ContractRouteNode], next: ContractRouteNode, number: int) -> void:
	var options: Array[Dictionary] = []
	for node: ContractRouteNode in nodes:
		options.append({"id": node.id, "name": node.display_name, "role": ContractRouteNode.NodeType.keys()[node.node_type],
			"depth": node.depth, "visible_tags": node.route_preview.get("archetype_tags", []),
			"internal_modifiers": Array(node.generated_modifier_ids), "internal_intent": node.branch_intent})
	series.events.append({"kind": "route_choice", "contract": number, "options": options, "chosen": next.id})


func _choose_secondary() -> void:
	if not state.needs_secondary_subclass_choice(): return
	var offers: Array[String] = []
	for tree: SubclassTree in state.secondary_subclass_choices(): offers.append(tree.id)
	var chosen := Policy.choose_secondary(state, primary)
	if not _check(chosen != null and state.choose_secondary_tree(chosen), "commit earned non-Thief secondary"): return
	series.events.append({"kind": "secondary", "contract": state.completed_contract_count,
		"offered": offers, "chosen": chosen.id})
	_allocate()


func _allocate() -> void:
	var ranks := Policy.allocate(state, policy)
	if not ranks.is_empty():
		series.events.append({"kind": "talent_ranks", "completed_contracts": state.completed_contract_count,
			"purchases": ranks, "rank_map": state.ranked_build.rank_map(), "earned": state.earned_talent_points})


func _fight_with_retries(road: bool, contract: int) -> bool:
	var retries := 0
	while state.phase7.status == "alive":
		var result := _attempt(road, contract, retries)
		if result == null: return false
		if result.is_win:
			return true if road else _claim_rewards()
		if state.phase7.status != "alive": return false
		var retried: bool = state.retry_mountain_round() if road else state.retry_current_encounter()
		if not _check(retried, "retry native defeat"): return false
		retries += 1
	return false


func _attempt(road: bool, number: int, retries: int) -> CombatResolver.CombatResult:
	_allocate()
	if not series.get("locked_outfit", false): _equip_upgrades()
	var monster: Monster = state.current_target_monster()
	if not _check(monster != null, "current encounter target"): return null
	_use_potion(road, retries, monster)
	var calibration_start := Time.get_ticks_usec()
	var rotation := _attempt_rotation(retries)
	var calibration_ms := (Time.get_ticks_usec() - calibration_start) / 1000.0
	state.set_rotation(rotation)
	state.set_locked(true)
	if not _check(state.can_start_current_fight(), "normal fight readiness"): return null
	var stats: PlayerStats = state.current_player_stats()
	var potions: Array = state.applied_fight_potions.duplicate(true)
	var window: int = state.current_target_duration_ms()
	var seed_value: int = state.current_combat_rng_seed()
	var context: Dictionary = state.mountain_round_context() if road else {}
	var result: CombatResolver.CombatResult
	if road:
		result = state.resolve_mountain_round(context)
	else:
		var active := BuildResolver.resolve_rotation(state.rotation, state.unlocked_skills())
		result = CombatResolver.resolve_with_potions(active, stats, monster, window, seed_value, false, potions)
	var reward: EncounterReward = null if road else state.current_reward()
	var row := {"contract": number, "tavern_fight": state.current_encounter_index + 1 if number == 0 and not road else 0,
		"node": context.get("encounter", "") if road else (state.current_route_node.id if number > 0 else ""),
		"round": context.get("entry", {}).get("round", 1), "retry": retries, "combat_seed": str(seed_value),
		"monster": monster.display_name, "monster_id": monster.id, "role": monster.combat_role, "max_hp": monster.hp,
		"armor": monster.armor, "resistance": monster.poison_resistance, "block": monster.block, "absorb": monster.absorb,
		"crit_negation": monster.crit_negation, "cleanse_threshold": monster.cleanse_threshold,
		"dodge_chance": monster.dodge_chance, "slow": monster.slow, "suppress": monster.suppress,
		"valid": result.is_valid, "failure": result.failure, "won": result.is_win, "damage": result.total_damage,
		"net_health_loss": result.total_health_loss(), "overkill_damage": result.overkill_damage,
		"healing": result.enemy_healing, "dps": result.dps, "seconds": result.duration_ms / 1000.0,
		"window_s": window / 1000.0, "effective_window_s": result.effective_window_ms / 1000.0,
		"victory_time_s": result.victory_time_ms / 1000.0 if result.victory_time_ms >= 0 else null,
		"theft": result.gold_stolen, "base_reward_gold": reward.gold_amount if reward != null else 0,
		"rotation": _skill_ids(state.rotation), "potions": potions, "stats": _stats(stats), "macro_policy_ms": calibration_ms,
		"earned_points": state.earned_talent_points, "lives_before": state.phase7.lives, "wallet_before": state.gold}
	series.fights.append(row)
	if not _check(result.is_valid, "valid native resolver result for " + monster.display_name): return null
	var committed: bool = state.commit_mountain_round_result(result, result.mountain_signature,
		context.revision, context.action_id) if road else state.commit_fight_result(result, monster, potions)
	if not _check(committed, "commit native resolver result for " + monster.display_name): return null
	row["lives_after"] = state.phase7.lives
	row["wallet_after_fight"] = state.gold
	row["overkill_gold"] = 0 if road else state.current_overkill_gold()
	series.income.theft += result.gold_stolen
	series.native_seconds += row.seconds
	if not result.is_win: series.losses += 1
	return result


func _attempt_rotation(retries: int) -> Array[Skill]:
	return Policy.rotation(state, primary, policy, retries)


func _claim_rewards() -> bool:
	var row: Dictionary = series.fights.back()
	var wallet: int = state.gold
	var points: int = state.earned_talent_points
	var authored_points := 0
	var reward: EncounterReward = state.current_reward()
	if reward != null:
		if state.is_contract_fight_active() and state.current_route_node.node_type == ContractRouteNode.NodeType.BOSS:
			authored_points = BuildProgression.CONTRACT_POINTS
		elif not state.is_contract_fight_active() and state.current_encounter_index < BuildProgression.TAVERN_POINTS.size():
			authored_points = BuildProgression.TAVERN_POINTS[state.current_encounter_index]
	_make_room_for_fixed_reward(reward)
	wallet = state.gold
	if not _check(state.claim_current_reward(), "claim native victory reward"): return false
	row["reward_gold"] = state.gold - wallet
	row["reward_points"] = state.earned_talent_points - points
	row["authored_points"] = authored_points
	row["points_lost_to_cap"] = authored_points - row.reward_points
	if points < state.TALENT_POINT_CAP and state.earned_talent_points == state.TALENT_POINT_CAP:
		series.events.append({"kind": "talent_cap", "contract": row.contract, "node": row.node, "point_cap": state.TALENT_POINT_CAP})
	series.income.fight_reward += row.reward_gold
	while state.has_pending_reward_choice():
		var best: GearItem
		var best_score := -INF
		var offered_items: Array[Dictionary] = []
		for item: GearItem in state.visible_pending_reward_choices():
			offered_items.append(_item(item))
			if item.is_unidentified or not state.can_choose_pending_reward_gear(item): continue
			var score := Policy.gear_delta(state, item, policy, primary)
			if score > best_score:
				best_score = score
				best = item
		var choice := {}
		if best != null and (best_score > 0.0 or state.inventory_space_available() > 0):
			choice = _item(best)
			var free_wallet: int = state.gold
			if not _check(state.choose_pending_reward_gear(best), "choose actual offered gear"): return false
			series.income.resale += state.gold - free_wallet
		else:
			if not _check(state.skip_pending_reward_gear(), "decline optional gear"): return false
		series.events.append({"kind": "reward_gear", "contract": row.contract, "node": row.node,
			"offered": offered_items, "chosen": choice})
		if not series.get("locked_outfit", false): _equip_upgrades()
	# Fixed tutorial gear is awarded and possibly auto-equipped by the actual reward path.
	if not series.get("locked_outfit", false): _equip_upgrades()
	row["gear_after_reward"] = _equipped()
	row["wallet_after_reward"] = state.gold
	return true


func _make_room_for_fixed_reward(reward: EncounterReward) -> void:
	if reward == null: return
	for unused in range(reward.fixed_gear_rewards.size()):
		if state.inventory_space_available() >= reward.fixed_gear_rewards.size() or state.inventory.is_empty(): break
		_sell_surplus(false)


func _equip_upgrades() -> void:
	for item: GearItem in state.inventory.duplicate():
		if Policy.gear_delta(state, item, policy, primary) <= 0.025: continue
		var before: int = state.gold
		if state.equip_from_inventory(item):
			series.income.resale += state.gold - before
			series.events.append({"kind": "equip", "contract": state.completed_contract_count + 1,
				"item": _item(item), "displacement_resale": state.gold - before})


func _sell_surplus(town: bool) -> void:
	var spare: GearItem
	var weakest := INF
	for item: GearItem in state.inventory:
		var delta := Policy.gear_delta(state, item, policy, primary)
		if delta < weakest:
			spare = item
			weakest = delta
	if spare == null: return
	var before: int = state.gold
	var removed: bool = state.town_shop_transaction("sell", spare.instance_id, state.phase7.revision) \
		if town else state.destroy_inventory_item(spare)
	if removed:
		series.income.resale += state.gold - before
		series.events.append({"kind": "sell" if town else "destroy", "completed_contracts": state.completed_contract_count, "item": _item(spare),
			"gold": state.gold - before, "town": town})


func _prepare_town(road: bool) -> void:
	_equip_upgrades()
	_allocate()
	while not state.inventory.is_empty():
		var previous: int = state.inventory.size()
		_sell_surplus(true)
		if state.inventory.size() == previous: break
	if policy == "optimized" or state.phase7.lives == 1:
		for relic: Dictionary in state.town_upgrade_offers.duplicate(true):
			var want: bool = relic.id in ["restore_life", "maximum_lives"] and state.phase7.lives <= 2
			if road and policy == "optimized":
				want = want or relic.id == "potion_belt" or relic.id == "maximum_lives"
			if not want or not state.relic_purchase_error(relic).is_empty(): continue
			var before: int = state.gold
			if state.town_relic_transaction(relic.offer_id, state.phase7.revision):
				_record_purchase("relic", state.gold - before, relic)
	var limit: int = {"ordinary": 1, "competent": 2, "optimized": 3}[policy]
	var rerolled := false
	for index in range(limit + 1):
		var best: GearItem
		var best_score := 0.06 if policy == "ordinary" else 0.035
		for item: GearItem in state.shop_offers:
			if item.is_unidentified or not state.can_store_shop_offer(item): continue
			if OS.get_environment("M8_T8_COMMON_ONLY") == "1" and item.tier not in [GearItem.Tier.BASIC, GearItem.Tier.MASTER]: continue
			var price: int = state.shop_purchase_price_for(item)
			if price > state.gold or (policy == "ordinary" and price > maxi(35, state.gold / 3)): continue
			var score := Policy.gear_delta(state, item, policy, primary)
			if policy == "optimized": score /= sqrt(maxf(1.0, price / 20.0))
			if score > best_score:
				best = item
				best_score = score
		if index >= limit: break
		if best == null:
			if policy != "optimized" or rerolled or state.gold < maxi(30, state.shop_reroll_cost * 3): break
			var before: int = state.gold
			if not state.town_shop_transaction("reroll", "", state.phase7.revision): break
			rerolled = true
			_record_purchase("reroll", state.gold - before, {})
			continue
		var before: int = state.gold
		if not _check(state.town_shop_transaction("buy", best.instance_id, state.phase7.revision), "buy affordable visible gear"): return
		_record_purchase("gear", state.gold - before, _item(best))
		_equip_upgrades()
	while state.carried_potions.size() < (state.potion_capacity() if road else 1):
		var best: Dictionary = {}
		var best_priority := 0.0
		for offer: Dictionary in state.town_potion_offers:
			if not state.potion_purchase_error(offer).is_empty(): continue
			var price: int = state.potion_purchase_price(offer)
			if policy == "ordinary" and (offer.rarity != "Basic" or state.gold < price * 2): continue
			if not road and policy == "competent" and price > maxi(20, state.gold / 2): continue
			var priority := Policy.potion_priority(offer, primary, road) / sqrt(maxf(1.0, price / 20.0))
			if priority > best_priority:
				best = offer
				best_priority = priority
		if best.is_empty(): break
		var before: int = state.gold
		if not _check(state.town_potion_transaction("buy", best.offer_id, state.phase7.revision), "buy affordable potion"): return
		_record_purchase("potion", state.gold - before, best)


func _record_purchase(kind: String, cost: int, purchase: Dictionary) -> void:
	series.spending[kind] += cost
	series.events.append({"kind": "purchase", "category": kind, "completed_contracts": state.completed_contract_count,
		"cost": cost, "wallet": state.gold, "purchase": purchase.duplicate(true)})


func _use_potion(road: bool, retries: int, monster: Monster) -> void:
	if not state.can_prepare_fight_potions() or state.carried_potions.is_empty(): return
	var use: bool = retries > 0
	if road:
		var context: Dictionary = state.mountain_round_context()
		use = use or context.encounter == "finale" or (policy == "optimized" and context.encounter in [
			"boarceratops", "mysterious_hermit", "pumacorn", "banshee_harpee"])
	elif state.current_route_node != null:
		var role: int = state.current_route_node.node_type
		use = use or role == ContractRouteNode.NodeType.BOSS
		if policy == "optimized": use = use or role == ContractRouteNode.NodeType.ELITE
	if not use: return
	var best: Dictionary = {}
	var best_priority := 0.0
	for potion: Dictionary in state.carried_potions:
		var priority := Policy.potion_priority(potion, primary, road)
		if potion.id == "shatter_bomb" and monster.block > 0.0: priority += 5.0
		if potion.id == "smoke_bomb" and monster.absorb > 0.0: priority += 5.0
		if potion.id == "holy_water" and monster.cleanse_threshold > 0: priority += 7.0
		if potion.id == "fallen_angel" and (monster.armor > 0 or monster.poison_resistance > 0): priority += 5.0
		if priority > best_priority:
			best = potion
			best_priority = priority
	if not best.is_empty():
		_check(state.use_fight_potion(best.instance_id), "apply owned potion")


func _checkpoint() -> void:
	var count: int = state.completed_contract_count
	if count not in CHECKPOINTS: return
	report.checkpoints.append(_snapshot())
	if count in SNAPSHOTS:
		var file := "%s_c%d.json" % [case_name, count]
		_write_json(report_dir.path_join("checkpoints").path_join(file), SaveSystem._serialize(state))
	if probe_controls and count in [8, 10]: _checkpoint_controls(count)
	if not probe_road or count not in ROAD_CHECKPOINTS: return
	var parent = state
	for route: String in ROAD_ROUTES:
		state = SaveSystem.detached_candidate(parent)
		var branch := _new_series()
		branch.merge({"diagnostic": true, "source_completed_contracts": count, "route": route,
			"initial": _snapshot(), "town_services_enabled": use_road_services})
		series = branch
		_prepare_town(true)
		if use_road_services: _road_services()
		branch["departure"] = _snapshot()
		var conquered := _road(route)
		branch["outcome"] = "internal_error" if not branch.errors.is_empty() else (
			"conquered" if conquered else "adventure_failed")
		branch["final"] = _snapshot()
		report.road.append(branch)
		state.free()
		state = parent
		series = report


func _checkpoint_controls(count: int) -> void:
	var offer := Policy.choose_offer(state, policy)
	if offer == null or offer.offer_node == null: return
	var offer_id: String = state.contract_offer_key(offer)
	var parent = state
	var baseline_prices := _shop_prices()
	var baseline_stats := _stats(state.current_player_stats())
	for kind: String in ["pressure_low", "pressure_high", "economic_swap"]:
		state = SaveSystem.detached_candidate(parent)
		var branch := _new_series()
		branch.merge({"diagnostic": true, "kind": kind, "source_completed_contracts": count,
			"fixed_offer": offer_id, "locked_outfit": true, "baseline_prices": baseline_prices,
			"baseline_stats": baseline_stats})
		series = branch
		var swaps: Array[Dictionary] = []
		if kind == "economic_swap":
			swaps = _equip_economic()
		branch["swaps"] = swaps
		branch["initial"] = _snapshot()
		branch["shop_prices"] = _shop_prices()
		if kind == "economic_swap" and swaps.is_empty():
			branch["outcome"] = "no_owned_economic_upgrade"
		else:
			var completed := _contract("high" if kind == "pressure_high" else "low", offer_id, false)
			branch["outcome"] = "internal_error" if not branch.errors.is_empty() else (
				"completed" if completed else "adventure_failed")
		branch["final"] = _snapshot()
		report.controls.append(branch)
		state.free()
		state = parent
		series = report


func _equip_economic() -> Array[Dictionary]:
	var swaps: Array[Dictionary] = []
	while true:
		var best_delta := 0.001
		var best: GearItem
		for item: GearItem in state.inventory:
			var delta := Policy.economic_delta(state, item)
			if delta > best_delta:
				best_delta = delta
				best = item
		if best == null: return swaps
		var displaced: GearItem = state.equipped_item_for_slot(best.slot)
		var wallet: int = state.gold
		if not _check(state.equip_from_inventory(best), "equip an owned economic upgrade"): return swaps
		series.income.resale += state.gold - wallet
		swaps.append({"equipped": _item(best), "displaced": _item(displaced) if displaced != null else {},
			"estimated_economic_delta": best_delta, "resale_if_displaced": state.gold - wallet})
	return swaps


func _shop_prices() -> Dictionary:
	var gear := {}
	var potions := {}
	for item: GearItem in state.shop_offers:
		gear[item.instance_id] = state.shop_purchase_price_for(item)
	for item: Dictionary in state.town_potion_offers:
		if not item.sold: potions[item.offer_id] = state.potion_purchase_price(item)
	return {"gear": gear, "potions": potions}


func _road_services() -> void:
	_forge_for_road()
	_sacrifice_for_road()
	_equip_upgrades()


func _forge_for_road() -> void:
	var intro_ready: bool = state.blacksmith_intro_beat >= 2
	if not intro_ready:
		intro_ready = state.advance_blacksmith_introduction(0) and state.advance_blacksmith_introduction(1)
	if not _check(intro_ready, "open normal Blacksmith service"): return
	var equipment: Array[GearItem] = state.equipped_gear()
	for item: GearItem in equipment:
		var menu: Dictionary = state.blacksmith_quote("forge", item.instance_id, "")
		for target: Dictionary in menu.targets:
			var token: String = target.slot_token
			var quote: Dictionary = state.blacksmith_quote("forge", item.instance_id, token)
			if not quote.ok or quote.fee * 2 > state.gold: continue
			var before: int = state.gold
			var before_item := _item(item)
			if not _check(state.commit_blacksmith("forge", item.instance_id, token, quote.fee,
					state.phase7.revision, state.next_adventure_action_id()), "pay earned gold for legal Forge"): return
			var forged: GearItem = state.blacksmith_owned_item(item.instance_id)
			_record_purchase("forge", state.gold - before, {"before": before_item, "after": _item(forged),
				"preferred_affix": token, "quote_targets": quote.targets})
			return
	series.events.append({"kind": "service_unavailable", "category": "forge",
		"reason": "No owned equipped item had an eligible quote within half the wallet."})


func _sacrifice_for_road() -> void:
	var intro_ready: bool = state.cathedral_intro_beat >= 2
	if not intro_ready:
		intro_ready = state.advance_cathedral_introduction(0) and state.advance_cathedral_introduction(1)
	if not _check(intro_ready, "open normal Cathedral service"): return
	var sacrifice: GearItem
	var weakest := INF
	for item: GearItem in state.inventory:
		var quote: Dictionary = state.cathedral_quote(item.instance_id, 1)
		if not quote.ok or item.tier == GearItem.Tier.LEGENDARY: continue
		var delta := Policy.gear_delta(state, item, policy, primary)
		if delta < weakest:
			weakest = delta
			sacrifice = item
	if sacrifice == null and state.can_add_inventory_item():
		var offer: GearItem
		var best_cost := 60
		for item: GearItem in state.shop_offers:
			if item.is_unidentified: continue
			var cost: int = state.shop_purchase_price_for(item)
			var fee: int = state.CATHEDRAL.price(item.tier, 1)
			if fee <= 0 or cost + fee > state.gold or cost > best_cost or not state.can_store_shop_offer(item): continue
			offer = item
			best_cost = cost
		if offer != null:
			var before: int = state.gold
			if not _check(state.town_shop_transaction("buy", offer.instance_id, state.phase7.revision),
					"buy real sacrificial gear"): return
			_record_purchase("gear", state.gold - before, _item(offer))
			sacrifice = state.blacksmith_owned_item(offer.instance_id)
	if sacrifice == null:
		series.events.append({"kind": "service_unavailable", "category": "cathedral",
			"reason": "No spare eligible item or affordable sacrificial gear in current stock."})
		return
	var quote: Dictionary = state.cathedral_quote(sacrifice.instance_id, 1)
	var before: int = state.gold
	var before_item := _item(sacrifice)
	if not _check(quote.ok and state.commit_cathedral(sacrifice.instance_id, 1, quote.fee,
			state.phase7.revision, state.next_adventure_action_id()), "pay earned gold for one unpreviewed Cathedral ritual"): return
	_record_purchase("cathedral", state.gold - before, {"offering": before_item, "tithe": 1,
		"outcome": state.cathedral_result, "offered_blessing": state.cathedral_pending_blessing.duplicate(true)})
	for gear: GearItem in state.cathedral_pending_gear.duplicate():
		var claim: bool = state.cathedral_claim_error(gear).is_empty()
		if not _check(state.resolve_cathedral_reward(gear.instance_id, claim,
				state.phase7.revision, state.next_adventure_action_id()), "settle actual Cathedral gear"): return
		series.events.append({"kind": "cathedral_gear", "claimed": claim, "item": _item(gear)})
	for potion: Dictionary in state.cathedral_pending_potions.duplicate(true):
		var claim: bool = state.carried_potions.size() < state.potion_capacity()
		if not _check(state.resolve_cathedral_reward(potion.instance_id, claim,
				state.phase7.revision, state.next_adventure_action_id()), "settle actual Cathedral potion"): return
		series.events.append({"kind": "cathedral_potion", "claimed": claim, "potion": potion})
	if not state.cathedral_pending_blessing.is_empty():
		_check(state.resolve_cathedral_reward("blessing", true,
			state.phase7.revision, state.next_adventure_action_id()), "claim actual Cathedral blessing")


func _road(route: String) -> bool:
	if not _check(state.begin_mountain_ascent(), "depart legal Road diagnostic"): return false
	for encounter: String in ROAD_ROUTES[route]:
		if not _check(state.enter_mountain_encounter(encounter, -1, "", true), "enter Road encounter " + encounter): return false
		while state.phase7.mountain.active_encounter == encounter:
			var context: Dictionary = state.mountain_round_context()
			if encounter == "finale" and not _choose_offering(context): return false
			if not _fight_with_retries(true, state.completed_contract_count + 1): return false
			if state.peak_reward_pending():
				if not _claim_peak(): return false
			if not _check(state.advance_mountain_round(), "advance Road encounter " + encounter): return false
			if not state.is_mountain_ascent(): return not state.phase7.first_conquest.is_empty()
	return false


func _choose_offering(context: Dictionary) -> bool:
	var entry: Dictionary = context.entry
	var priorities := ["boiling_pool", "mysterious_berries", "glowing_mushroom", "chilling_kiss",
		"cryptic_poem", "haunting_song", "frozen_vial", "frozen_crown"]
	var mirror: GearItem
	for item: GearItem in state.inventory:
		if item.tier == GearItem.Tier.LEGENDARY:
			mirror = item
			break
	if mirror != null: priorities.push_front("frosted_mirror")
	for offering: String in priorities:
		if offering not in entry.locked_offers: continue
		var id := mirror.instance_id if offering == "frosted_mirror" else ""
		series.events.append({"kind": "finale_offering", "round": entry.round,
			"offered": entry.locked_offers, "chosen": offering, "mirror_item": id})
		return _check(state.choose_mountain_offering(offering, id), "choose visible Finale offering")
	return _check(false, "no playable Finale offering")


func _claim_peak() -> bool:
	if not state.can_add_inventory_item(): _sell_surplus(false)
	var choice: GearItem
	var best := -INF
	for item: GearItem in state.peak_reward_choices():
		var score := Policy.gear_delta(state, item, policy, primary)
		if score > best:
			choice = item
			best = score
	if not _check(choice != null and state.claim_peak_reward(choice), "claim actual earned conquest reward"): return false
	series.events.append({"kind": "conquest_gear", "item": _item(choice)})
	return true


func _snapshot() -> Dictionary:
	var trees: Array[String] = []
	for tree: SubclassTree in state.selected_trees: trees.append(tree.id)
	var inventory: Array[Dictionary] = []
	for item: GearItem in state.inventory: inventory.append(_item(item))
	var stock: Array[Dictionary] = []
	for item: GearItem in state.shop_offers:
		var offered := _item(item)
		offered["price"] = state.shop_purchase_price_for(item)
		stock.append(offered)
	var potion_stock: Array[Dictionary] = []
	for item: Dictionary in state.town_potion_offers:
		var offered := item.duplicate(true)
		offered["price"] = state.potion_purchase_price(item)
		potion_stock.append(offered)
	return {"completed_contracts": state.completed_contract_count, "status": state.phase7.status,
		"cause": state.phase7.cause, "wallet": state.gold, "lives": state.phase7.lives,
		"max_lives": state.phase7.max_lives, "points": state.earned_talent_points,
		"spent_points": state.ranked_build.points_spent() if state.ranked_build != null else 0,
		"ranks": state.ranked_build.rank_map() if state.ranked_build != null else {},
		"trees": trees, "skills": _skill_ids(state.unlocked_skills()), "rotation": _skill_ids(state.rotation),
		"stats": _stats(state.current_player_stats()), "equipped": _equipped(), "inventory": inventory,
		"potions": state.carried_potions.duplicate(true), "potion_stock": potion_stock, "gear_stock": stock,
		"relic_stock": state.town_upgrade_offers.duplicate(true), "blessings": state.cathedral_blessings.duplicate(true),
		"conquest": state.phase7.first_conquest.duplicate(true), "income": series.income.duplicate(),
		"spending": series.spending.duplicate(), "losses": series.losses, "native_seconds": series.native_seconds}


func _equipped() -> Array[Dictionary]:
	var gear: Array[Dictionary] = []
	for item: GearItem in state.equipped_gear(): gear.append(_item(item))
	return gear


func _item(item: GearItem) -> Dictionary:
	if item.is_unidentified:
		return {"id": item.id, "instance_id": item.instance_id, "name": "Unidentified",
			"tier": GearItem.Tier.keys()[item.tier], "slot": GearItem.SlotType.keys()[item.slot],
			"source": GearItem.SourceKind.keys()[item.source_kind], "unidentified": true, "affixes": []}
	var affixes: Array[Dictionary] = []
	for entry: StatModifier in item.affixes:
		if entry != null:
			affixes.append({"stat_id": entry.stat_id, "legacy_stat": entry.stat, "value": entry.value,
				"range": entry.range_id, "original_roll": entry.original_roll, "forge": entry.forge_component,
				"operation": entry.operation, "drawback": entry.is_drawback})
	return {"id": item.id, "instance_id": item.instance_id, "name": item.display_name,
		"tier": GearItem.Tier.keys()[item.tier], "slot": GearItem.SlotType.keys()[item.slot],
		"source": GearItem.SourceKind.keys()[item.source_kind], "context": item.source_context,
		"affixes": affixes, "reward_base_tier": item.reward_base_tier,
		"reward_tier_steps": item.reward_tier_steps, "magic_find_upgrade": item.reward_magic_find_upgraded}


func _stats(stats: PlayerStats) -> Dictionary:
	return {"gold_reward_multiplier": stats.gold_reward_multiplier, "magic_find": stats.magic_find,
		"shop_discount": stats.shop_discount, "weapon_min": stats.weapon_damage_min,
		"weapon_max": stats.weapon_damage_max, "physical_multiplier": stats.physical_damage_multiplier,
		"elemental_multiplier": stats.elemental_damage_multiplier, "poison_tick_damage": stats.poison_damage_per_tick,
		"attack_speed": stats.attack_speed, "crit_chance": stats.crit_chance, "crit_multiplier": stats.crit_multiplier,
		"retrigger_chance": stats.retrigger_chance, "bonus_poison_stacks": stats.bonus_poison_stacks,
		"bonus_base_elemental_damage": stats.bonus_base_elemental_damage,
		"cooldown_reduction": stats.cooldown_reduction, "gold_crit_growth": stats.crit_multiplier_per_current_gold}


func _skill_ids(skills: Array[Skill]) -> Array[String]:
	var ids: Array[String] = []
	for skill: Skill in skills:
		if skill != null: ids.append(skill.id)
	return ids


func _write_json(path: String, value: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		internal_errors += 1
		push_error("Could not write report " + path)
		return
	file.store_string(JSON.stringify(value, "\t") + "\n")
	file.close()
