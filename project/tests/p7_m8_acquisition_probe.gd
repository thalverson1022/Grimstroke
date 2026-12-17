extends SceneTree
## Frozen rules probe. Controlled stats and progression counters never enter a save.

const GAME_STATE = preload("res://scripts/autoload/build_state.gd")
const POTIONS = preload("res://scripts/systems/potion_catalog.gd")
const UPGRADES = preload("res://scripts/systems/town_upgrade_catalog.gd")
const BLACKSMITH = preload("res://scripts/systems/blacksmith_service.gd")
const CATHEDRAL = preload("res://scripts/systems/cathedral_service.gd")
const RANGES = preload("res://scripts/systems/item_modification_catalog.gd")
const STAT = preload("res://scripts/systems/stat_catalog.gd")
const ROUTE_VIEW = preload("res://scripts/ui/contract_route_view.gd")
const DEPTHS := [1, 5, 8, 10, 13, 15, 18, 25, 30]
const MAGIC_FIND := [0.0, 0.5, 1.0, 2.0]
const ROLES := ["normal", "captain", "elite", "boss"]
const ROUTE_SEEDS := [701301, 701611, 701719]
const ROLL_SEED := 707501
const QUALITY_SEED := 709601
const DEFAULT_SAMPLES := 6000
const QUALITY_SETS := 24
const QUALITY_DEPTHS := [1, 10, 18, 30]
const REPORT := "p7_m8_acquisition.json"
const FIT_STATS := {
	"physical": [STAT.BASE_DAMAGE, STAT.PERCENT_PHYSICAL_DAMAGE, STAT.CRIT_CHANCE, STAT.CRIT_DAMAGE, STAT.INCREASED_ATTACK_SPEED],
	"elemental": [STAT.BASE_ELEMENTAL_DAMAGE, STAT.PERCENT_ELEMENTAL_DAMAGE, STAT.INCREASED_ELEMENTAL_STACKS, STAT.INCREASED_ALL_STACKS, STAT.INCREASED_ATTACK_SPEED],
	"economy": [STAT.INCREASED_GOLD, STAT.INCREASED_MAGIC_FIND, STAT.SHOP_DISCOUNT, STAT.INVENTORY_ECONOMY_STATS],
}

class ControlledState extends "res://scripts/autoload/build_state.gd":
	var inputs := PlayerStats.new()

	func current_player_stats() -> PlayerStats:
		return inputs

var state := ControlledState.new()
var failed := false
var checks := 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed = true
		push_error("M8 acquisition: " + label)


func run() -> void:
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var localdata := OS.get_environment("LOCALAPPDATA").replace("\\", "/").simplify_path()
	var project_dir := ProjectSettings.globalize_path("res://").replace("\\", "/").simplify_path().trim_suffix("/")
	var output_dir := ProjectSettings.globalize_path(SaveSystem.save_path).replace("\\", "/").simplify_path().get_base_dir()
	check(actual.to_lower() == (appdata + "/Grimstroke").to_lower() and appdata != localdata
		and appdata.get_base_dir() == localdata.get_base_dir()
		and appdata.get_base_dir().get_base_dir() == project_dir.get_base_dir()
		and SaveSystem.save_path != SaveSystem.SAVE_PATH
		and Phase7AdventureBoundary.paths_valid()
		and output_dir.begins_with(project_dir + "/reports/"), "disposable project with redirected roots")
	if failed:
		state.free()
		quit(1)
		return
	var began := Time.get_ticks_msec()
	var requested := OS.get_environment("M8_SAMPLES")
	var samples := DEFAULT_SAMPLES if requested.is_empty() else maxi(6, requested.to_int())
	SaveSystem.session_only = true
	state.phase7.tutorial_completed = true
	var depths := []
	for depth: int in DEPTHS:
		state.completed_contract_count = depth - 1
		var routes := route_nodes(depth)
		var row := {
			"contract_number": depth, "completed_contract_count_input": depth - 1,
			"effective_gear_depth": state._reward_upgrade_contract_depth(depth),
			"generated_role_declarations": describe_roles(routes), "magic_find_cells": [],
		}
		for magic_find: float in MAGIC_FIND:
			state.inputs.magic_find = magic_find
			var role_cells := {}
			for role: String in ROLES:
				role_cells[role] = reward_cell(depth, magic_find, routes[role], samples)
			row.magic_find_cells.append({
				"magic_find": magic_find,
				"upgrade_basis_points_basic_master_branch_legendary": upgrade_chances(depth, magic_find),
				"shop_gear": shop_cell(depth, magic_find, samples),
				"generated_contract_rewards": role_cells,
			})
		depths.append(row)
		print("M8 acquisition C", depth, " complete")
	var potions := []
	for magic_find: float in MAGIC_FIND:
		potions.append(potion_cell(magic_find, samples))
	var report := {
		"schema": 1, "engine": Engine.get_version_info().string,
		"controlled_probe": true, "seed_base": ROLL_SEED, "quality_seed_base": QUALITY_SEED,
		"route_seeds": ROUTE_SEEDS, "requested_offers_per_cell": samples, "quality_sets_per_cell": QUALITY_SETS,
		"method": {
			"gear_depth": "C-number is next contract number. The controlled completed-contract counter is C minus 1. Production clamps effective gear depth at 12.",
			"shop": "Large draws call original base-tier and upgrade methods on paired seed streams before duplicate-signature retries, owned Legendary filtering, and item generation. Full-item validation calls the complete three-offer Shop generator with empty inventory and no town relics. Both start post-Tavern.",
			"reward": "Three production medium-route seeds per depth. Roles are a round-robin mixture of the generated nodes for that role; this is coverage of eligible choices, independent of player route policy. Each generated reward makes two offers with one ordinary pick. Gambler's Brew adds a separately seeded extra pick and is excluded from these draws.",
			"non_generated_rewards": "Tavern and the Mountain's authored/fixed rewards are outside the sampled role mixture. The authored The Gilded Serpent Knives reward declares two eligible Legendary choices. Peak reward locks up to three unowned eligible Legendaries and grants at most one selection; an exhausted eligible pool can be empty.",
			"quality": "Full item samples at C1, C10, C18, C30 with MF 0 or 2. Fit means a positive affix in the listed diagnostic stat set; 1+ and 2+ count neither negative affixes nor item interactions/powers. Per-tier roll-position summaries normalize only supported positive affixes to their own production ranges. These are acquisition diagnostics.",
			"uncertainty": "Wilson nominal 95% intervals are over independent seeded batches with at least one hit. Item counts within each batch are descriptive. Analytical values propagate exact stage probabilities without duplicate-signature retries, authored pools or ownership constraints.",
			"volume_model": "Independent identical-probability ticket illustration, P(at least one) = 1 - (1 - p)^N. Three, six and nine offers show pure volume; extra rerolls add full stocks. Actual Shop inventory filtering, retries, prices and player decisions can alter realized acquisition.",
			"timing": "Native probe wall-clock milliseconds only; no player time measured.",
		},
		"fit_stat_sets": FIT_STATS, "depths": depths, "potion_stock": potions,
		"economy": economy(),
		"checks": checks, "passed": not failed, "native_probe_elapsed_ms": Time.get_ticks_msec() - began,
	}
	state.free()
	var output_path := output_dir.path_join(REPORT)
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	if file == null:
		push_error("M8 acquisition could not write " + output_path)
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("M8_ACQUISITION_REPORT=", output_path, " checks=", checks, " passed=", not failed)
	if not failed:
		print("PASS: frozen acquisition and economy controls")
	quit(1 if failed else 0)


func route_nodes(depth: int) -> Dictionary:
	var roles := {}
	for role: String in ROLES:
		roles[role] = []
	for route_seed: int in ROUTE_SEEDS:
		var contract := ContractRouteGenerator.generate(route_seed, {"completed_contract_count": depth - 1, "route_difficulty": "medium"})
		var frontier: Array[ContractRouteNode] = [contract.offer_node]
		var seen := {}
		while not frontier.is_empty():
			var node: ContractRouteNode = frontier.pop_front()
			if seen.has(node.id):
				continue
			seen[node.id] = true
			frontier.append_array(node.next_nodes)
			if node.reward != null:
				roles[ContractRouteGenerator._reward_role(node)].append({"contract": contract, "node": node})
	for role: String in ROLES:
		check(not roles[role].is_empty(), "C%d contains sampled %s nodes" % [depth, role])
	return roles


func describe_roles(roles: Dictionary) -> Dictionary:
	var result := {}
	for role: String in ROLES:
		var nodes := []
		for entry: Dictionary in roles[role]:
			var node: ContractRouteNode = entry.node
			var reward := node.reward
			var map_color: Color = ROUTE_VIEW.ROLE_COLORS[node.node_type]
			nodes.append({
				"route_seed": entry.contract.source_seed, "node_id": node.id,
				"route_depth": node.depth, "lane": node.lane, "branch_intent": node.branch_intent,
				"map_color": map_color.to_html(false),
				"encounter_difficulty": ContractRouteGenerator._encounter_difficulty_id(entry.contract, node),
				"base_gear_tier": tier_name(reward.generated_gear_tier), "generated_choices": reward.generated_gear_choice_count,
				"eligible_slots": reward.generated_gear_slots, "authored_legendary_choices": reward.legendary_choice_count,
				"base_gold": reward.gold_amount, "talent_points": reward.talent_points,
			})
		result[role] = nodes
	return result


func tier_name(tier: int) -> String:
	return GearGenerator.tier_name(tier)


func tier_counts() -> Dictionary:
	var counts := {}
	for tier: int in GearItem.rarity_order():
		counts[tier_name(tier)] = 0
	return counts


func upgrade_chances(depth: int, magic_find: float) -> Array[float]:
	var chances: Array[float] = []
	for bp: int in [GAME_STATE.REWARD_UPGRADE_BASIC_TO_MASTER_BP, GAME_STATE.REWARD_UPGRADE_MASTER_SPLIT_BP, GAME_STATE.REWARD_UPGRADE_BRANCH_BP, GAME_STATE.REWARD_UPGRADE_LEGENDARY_BP]:
		chances.append(state._scaled_reward_upgrade_chance_bp(bp, depth, magic_find))
	return chances


func add_exact_rarity(probabilities: Dictionary, tier: int, weight: float, upgrade_bp: Array[float]) -> void:
	var next_tiers := {
		GearItem.Tier.BASIC: [0, GearItem.Tier.MASTER],
		GearItem.Tier.MASTER: [1, GearItem.Tier.EPIC, GearItem.Tier.CURSED],
		GearItem.Tier.EPIC: [2, GearItem.Tier.UNIQUE],
		GearItem.Tier.CURSED: [2, GearItem.Tier.CHAOS],
		GearItem.Tier.CHAOS: [3, GearItem.Tier.LEGENDARY],
		GearItem.Tier.UNIQUE: [3, GearItem.Tier.LEGENDARY],
	}
	if not next_tiers.has(tier):
		probabilities[tier_name(tier)] += weight
		return
	var options: Array = next_tiers[tier]
	var upgraded := weight * upgrade_bp[options[0]] / GAME_STATE.REWARD_UPGRADE_BP_DENOMINATOR
	probabilities[tier_name(tier)] += weight - upgraded
	for index in range(1, options.size()):
		add_exact_rarity(probabilities, options[index], upgraded / (options.size() - 1), upgrade_bp)


func count_values(counts: Dictionary) -> int:
	var sum := 0
	for count: int in counts.values():
		sum += count
	return sum


func tally_batch(aggregate: Dictionary, batches_hit: Dictionary, tiers: Array[String]) -> void:
	var hit := {}
	for tier: String in tiers:
		aggregate[tier] += 1
		hit[tier] = true
	for tier: String in hit:
		batches_hit[tier] += 1


func summarize_counts(counts: Dictionary, hits: Dictionary, batches: int) -> Dictionary:
	var intervals := {}
	for tier: String in counts:
		intervals[tier] = wilson(int(hits[tier]), batches)
	return {"offers": count_values(counts), "counts": counts, "sets": batches, "sets_with_tier": hits, "sets_with_tier_wilson95": intervals}


func wilson(hits: int, total: int) -> Array[float]:
	var p := float(hits) / total
	var z := 1.95996398454005
	var adjusted_total := 1.0 + z * z / total
	var center := (p + z * z / (2.0 * total)) / adjusted_total
	var radius := z * sqrt((p * (1.0 - p) + z * z / (4.0 * total)) / total) / adjusted_total
	return [maxf(0.0, center - radius), minf(1.0, center + radius)]


func shop_ticket_batch(depth: int, magic_find: float, index: int) -> Array[String]:
	state.adventure_seed = ROLL_SEED + index
	var rng := RunRng.rng_for_context(state.adventure_seed, RunRng.CONTEXT_SHOP_OFFER, ["probe_base", state._reward_upgrade_contract_depth(depth)])
	var tiers: Array[String] = []
	for slot in 3:
		var base := state._shop_tier_for_current_phase(rng, depth)
		var key := RunRng.id_for_context("gear.generated.shop", state.adventure_seed, RunRng.CONTEXT_SHOP_OFFER, ["probe_base", slot, state._reward_upgrade_contract_depth(depth)])
		var story := state._shop_tier_upgrade_story(base, key, 0, depth, magic_find)
		tiers.append(tier_name(story.final_tier))
	return tiers


func shop_cell(depth: int, magic_find: float, samples: int) -> Dictionary:
	var counts := tier_counts()
	var hits := tier_counts()
	var batches := ceili(samples / 3.0)
	for index in batches:
		var draw := shop_ticket_batch(depth, magic_find, index)
		if index == 0:
			check(draw == shop_ticket_batch(depth, magic_find, index), "Shop ticket repeatability")
		tally_batch(counts, hits, draw)
	check(count_values(counts) == batches * 3, "Shop ticket counts")
	var result := summarize_counts(counts, hits, batches)
	var weights := state._shop_rarity_weights_for_depth(depth)
	var exact := tier_counts()
	var labeled_weights := {}
	var upgrade_bp := upgrade_chances(depth, magic_find)
	for tier: int in weights:
		labeled_weights[tier_name(tier)] = weights[tier]
		add_exact_rarity(exact, tier, float(weights[tier]) / count_values(weights), upgrade_bp)
	check_probability_sum(exact, "Shop exact ticket mass")
	result["base_weights"] = labeled_weights
	result["exact_ticket_probability"] = exact
	var exposure := {}
	for tier: int in [GearItem.Tier.UNIQUE, GearItem.Tier.LEGENDARY]:
		var name := tier_name(tier)
		exposure[name] = {}
		for size: int in [3, 6, 9]:
			for stocks: int in [1, 2, 3]:
				exposure[name]["%d_slots_%d_stocks" % [size, stocks]] = 1.0 - pow(1.0 - float(exact[name]), size * stocks)
	result["pure_volume_probability"] = exposure
	if wants_items(depth, magic_find):
		result["full_generator"] = full_items([], QUALITY_SETS)
	return result


func reward_cell(depth: int, magic_find: float, nodes: Array, samples: int) -> Dictionary:
	if nodes.is_empty():
		return {"unavailable": true}
	var counts := tier_counts()
	var hits := tier_counts()
	var exact := tier_counts()
	var batches := ceili(samples / 2.0)
	for index in batches:
		var node: ContractRouteNode = nodes[index % nodes.size()].node
		var draw := reward_ticket_batch(depth, magic_find, index, node)
		if index == 0:
			check(draw == reward_ticket_batch(depth, magic_find, index, node), "reward ticket repeatability")
		tally_batch(counts, hits, draw)
	var upgrade_bp := upgrade_chances(depth, magic_find)
	var unique_set_probability := 0.0
	for entry: Dictionary in nodes:
		var reward: EncounterReward = entry.node.reward
		var node_exact := tier_counts()
		add_exact_rarity(node_exact, reward.generated_gear_tier, 1.0, upgrade_bp)
		for tier: String in exact:
			exact[tier] += node_exact[tier] / nodes.size()
		unique_set_probability += (1.0 - pow(1.0 - node_exact[tier_name(GearItem.Tier.UNIQUE)], reward.generated_gear_choice_count)) / nodes.size()
	check_probability_sum(exact, "reward exact ticket mass")
	check(count_values(counts) == batches * 2, "generated contract reward ticket counts")
	var result := summarize_counts(counts, hits, batches)
	result["exact_ticket_probability"] = exact
	result["exact_set_unique_probability"] = unique_set_probability
	if wants_items(depth, magic_find):
		result["full_generator"] = full_items(nodes, QUALITY_SETS)
	return result


func reward_ticket_batch(depth: int, magic_find: float, index: int, node: ContractRouteNode) -> Array[String]:
	state.adventure_seed = ROLL_SEED + index
	var reward := node.reward
	var tiers: Array[String] = []
	for choice in reward.generated_gear_choice_count:
		var story := state._reward_tier_upgrade_story(reward.generated_gear_tier, "route:" + node.id, choice, depth, magic_find)
		tiers.append(tier_name(story.final_tier))
	return tiers


func check_probability_sum(probabilities: Dictionary, label: String) -> void:
	var sum := 0.0
	for probability: float in probabilities.values():
		sum += probability
	check(is_equal_approx(sum, 1.0), label)


func wants_items(depth: int, magic_find: float) -> bool:
	return depth in QUALITY_DEPTHS and magic_find in [0.0, 2.0]


func item_batch(nodes: Array, index: int) -> Array[GearItem]:
	state.adventure_seed = QUALITY_SEED + index
	if nodes.is_empty():
		return state._generate_tavern_shop_offers(1, 0)
	var entry: Dictionary = nodes[index % nodes.size()]
	if not enter_controlled_reward(entry):
		return []
	var goods := state._gear_choices_for_reward(state.current_route_node.reward)
	state.active_contract = null
	state.current_route_node = null
	return goods


func enter_controlled_reward(entry: Dictionary) -> bool:
	state.active_contract = entry.contract
	state.current_route_node = entry.node
	var prepared := state._prepare_contract_route_node_for_combat(state.current_route_node)
	var route_context := "route:" + state.current_route_node.id
	var is_active := prepared and state.is_contract_fight_active() and state._current_reward_context_key() == route_context
	check(is_active, "materialized encounter context " + route_context)
	return is_active


func item_fingerprint(items: Array[GearItem]) -> Array:
	var signatures := []
	for item: GearItem in items:
		signatures.append([item.id, item.tier, item.slot, state._shop_offer_signature(item), item.reward_tier_steps])
	return signatures


func full_items(nodes: Array, batches: int) -> Dictionary:
	var began := Time.get_ticks_msec()
	var counts := tier_counts()
	var hits := tier_counts()
	var quality := {}
	for index in batches:
		var goods := item_batch(nodes, index)
		if index == 0:
			check(item_fingerprint(goods) == item_fingerprint(item_batch(nodes, index)), "full item repeatability")
		var tiers: Array[String] = []
		for item: GearItem in goods:
			var name := tier_name(item.tier)
			tiers.append(name)
			if not quality.has(name):
				quality[name] = {
					"slots": {}, "affix_count_histogram": {}, "positive_affixes_by_stat": {},
					"range_position_buckets": [0, 0, 0, 0, 0], "range_position_sum": 0.0,
					"supported_positive_affixes": 0, "unsupported_positive_affixes": 0,
					"beneficial_fit_1plus": {"physical": 0, "elemental": 0, "economy": 0},
					"beneficial_fit_2plus": {"physical": 0, "elemental": 0, "economy": 0},
					"unidentified": 0, "drawbacks": 0,
				}
			tally_quality(quality[name], item)
		tally_batch(counts, hits, tiers)
	check(count_values(counts) == batches * (3 if nodes.is_empty() else 2), "full item counts")
	for cell: Dictionary in quality.values():
		if int(cell.supported_positive_affixes) > 0:
			cell["range_position_mean"] = cell.range_position_sum / cell.supported_positive_affixes
	var result := summarize_counts(counts, hits, batches)
	result["quality_by_tier"] = quality
	result["native_generation_ms"] = Time.get_ticks_msec() - began
	return result


func tally_quality(quality: Dictionary, item: GearItem) -> void:
	var slot := String(GearItem.SlotType.keys()[item.slot])
	var count_key := str(item.affixes.size())
	quality.slots[slot] = int(quality.slots.get(slot, 0)) + 1
	quality.affix_count_histogram[count_key] = int(quality.affix_count_histogram.get(count_key, 0)) + 1
	quality.unidentified += int(item.is_unidentified)
	var fit_counts := {"physical": 0, "elemental": 0, "economy": 0}
	for affix: StatModifier in item.affixes:
		if affix.is_drawback:
			quality.drawbacks += 1
		if affix.is_drawback or affix.value <= 0.0:
			continue
		var stat_id := STAT.canonical_id_for_modifier(affix)
		if not quality.positive_affixes_by_stat.has(stat_id):
			quality.positive_affixes_by_stat[stat_id] = {"min": affix.value, "max": affix.value, "sum": 0.0, "n": 0}
		var stat: Dictionary = quality.positive_affixes_by_stat[stat_id]
		stat.min = minf(stat.min, affix.value)
		stat.max = maxf(stat.max, affix.value)
		stat.sum += affix.value
		stat.n += 1
		for fit: String in FIT_STATS:
			if stat_id in FIT_STATS[fit]:
				fit_counts[fit] += 1
		var bounds := RANGES.original_range(item, affix)
		if bounds.is_empty() or is_equal_approx(bounds.min, bounds.max):
			quality.unsupported_positive_affixes += 1
			continue
		var position := clampf((affix.original_roll - float(bounds.min)) / (float(bounds.max) - float(bounds.min)), 0.0, 1.0)
		quality.range_position_sum += position
		quality.range_position_buckets[mini(4, int(position * 5))] += 1
		quality.supported_positive_affixes += 1
	for fit: String in fit_counts:
		quality.beneficial_fit_1plus[fit] += int(fit_counts[fit] >= 1)
		quality.beneficial_fit_2plus[fit] += int(fit_counts[fit] >= 2)


func potion_cell(magic_find: float, samples: int) -> Dictionary:
	var counts := {"Basic": 0, "Master": 0, "Epic": 0, "Legendary": 0}
	var hits := counts.duplicate()
	var batches := ceili(samples / 3.0)
	for index in batches:
		var stock := POTIONS.generate(ROLL_SEED + index, 1, "m8-control", 3, [], 0, magic_find)
		if index == 0:
			check(stock == POTIONS.generate(ROLL_SEED + index, 1, "m8-control", 3, [], 0, magic_find), "potion stock repeatability")
		var tiers: Array[String] = []
		for offer: Dictionary in stock:
			tiers.append(offer.rarity)
		tally_batch(counts, hits, tiers)
	check(count_values(counts) == batches * 3, "potion stock counts")
	var exact := {"Basic": 0, "Master": 0, "Epic": 0, "Legendary": 0}
	for ticket in range(1, 10001):
		exact[POTIONS._rarity_for_ticket(ticket, magic_find)] += 1
	var result := summarize_counts(counts, hits, batches)
	result["magic_find"] = magic_find
	result["exact_ticket_counts_out_of_10000"] = exact
	return result


func economy() -> Dictionary:
	var gear := []
	var potions := []
	var relic_prices := {}
	var rerolls := []
	var respec := []
	var discount_levels := [0.0, 0.25, 0.5, 0.75, 0.95]
	for tier: int in GearItem.rarity_order():
		var item := GearItem.new()
		item.tier = tier
		var base := GearGenerator.price_for_tier(item.tier)
		var sell := state.sell_value_for(item)
		var pricing := []
		for discount: float in discount_levels:
			state.inputs.shop_discount = discount
			var buy := state.shop_purchase_price_for(item)
			pricing.append({"discount": discount, "buy": buy, "sell": sell, "sell_minus_buy": sell - buy})
		var blacksmith_rerolls := []
		var offerings := []
		for use in 3:
			blacksmith_rerolls.append(BLACKSMITH.reroll_fee(tier, use))
			offerings.append(CATHEDRAL.price(tier, use))
		gear.append({"tier": tier_name(tier), "base_price": base, "shop_purchasable_tier": base > 0,
			"discounted_quotes": pricing if base > 0 else [],
			"blacksmith_reroll_fees": blacksmith_rerolls, "imbue_fee": BLACKSMITH.FORGE_FEES.get(tier, 0),
			"cathedral_tithes": offerings})
	for rarity: String in POTIONS.BASE_PRICES:
		var potion := {"rarity": rarity}
		var pricing := []
		for discount: float in discount_levels:
			state.inputs.shop_discount = discount
			var buy := state.potion_purchase_price(potion)
			var sell := state.potion_sell_value(potion)
			pricing.append({"discount": discount, "buy": buy, "sell": sell, "sell_minus_buy": sell - buy})
		potions.append({"rarity": rarity, "base_price": POTIONS.base_price(potion), "discounted_quotes": pricing})
	for id: String in UPGRADES.RELICS:
		var fees := []
		for level in range(1, int(UPGRADES.LIMITS[id]) + 1):
			fees.append(UPGRADES.price(id, level))
		relic_prices[id] = fees
	for level in 3:
		var service := UPGRADES.fresh()
		service.levels.reroll_discount = level
		for count in range(6):
			state.shop_reroll_cost = UPGRADES.reroll_price(service, count)
			rerolls.append({"gear_reroll_discount_relic_level": level, "prior_gear_rerolls": count,
				"gear": state.shop_reroll_cost, "potion": state.potion_reroll_price()})
	for count in 6:
		state.phase7.paid_respec_count = count
		respec.append(state.dojo_respec_fee())
	return {
		"gear_quotes_purchases_resale": gear, "potion_quotes_purchases_resale": potions,
		"discount_controls": "Synthetic effective shop discounts on quote functions with zero relic bonus; these results measure per-offer margins with finite stock and do not establish legal attainability or repeatable profit.",
		"relic_fees": relic_prices, "shop_reroll_prices": rerolls, "dojo_paid_respec_fee_by_prior_respecs": respec,
		"dojo_wallet_income_source": "BuildState.resolve_dojo_training commits result.gold_stolen directly to the Adventure wallet without consuming a blessing charge. This is current frozen source behavior; the later approved income removal is outside this probe.",
		"theft_source": "CombatGold.theft computes max(0, floor(raw theft * theft multiplier)); the contained reward controls separately measure encounter Gold Find multipliers.",
		"gold_reward_controls": gold_controls(), "reward_table": ContractRouteGenerator.REWARD_TABLE,
	}


func gold_controls() -> Array:
	var rows := []
	var nodes: Array = route_nodes(10).boss
	if nodes.is_empty():
		return rows
	state.run_phase = GAME_STATE.RunPhase.RESULT
	state.last_fight_won = true
	if not enter_controlled_reward(nodes[0]):
		return rows
	var declared_gold := state.current_route_node.reward.gold_amount
	var active_reward := state.current_reward()
	check(active_reward != null and active_reward.gold_amount == declared_gold, "C10 boss reward declaration matches active reward")
	var result := CombatResolver.CombatResult.new()
	result.is_win = true
	state.last_combat_result = result
	for gf: float in [0.0, 0.5, 1.0, 2.0]:
		state.inputs.gold_reward_multiplier = 1.0 + gf
		for damage: float in [0.0, 99.0, 100.0, 199.0, 200.0, 500.0, 1000.0]:
			result.overkill_damage = damage
			for greaves: bool in [false, true]:
				state.inputs.legendary_golden_greeves = greaves
				var overkill := state.current_overkill_gold()
				check(state.current_base_reward_gold() == declared_gold + overkill, "C10 boss base reward includes live overkill")
				for midas: int in [0, 1]:
					for blessings: int in [0, 1]:
						state.reward_result_basis = {"potion_midas": midas, "cathedral_gold": blessings}
						rows.append({"controlled_gold_find": gf, "gold_reward_multiplier": state.inputs.gold_reward_multiplier,
							"c10_boss_base_gold": declared_gold,
							"overkill_damage": damage, "golden_greeves": greaves,
							"overkill_component_before_reward_multiplier": overkill,
							"midas_copies": midas, "gold_blessing_count": blessings,
							"production_modified_reward": state.current_modified_reward_gold()})
	return rows
