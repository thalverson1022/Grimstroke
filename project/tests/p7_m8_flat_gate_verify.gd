extends "res://tests/p7_m8_contract_flat_counterplay.gd"
## Test proposed ranges using exact earned equipment and actionable town stock.

const JourneyPolicy = preload("res://tests/p7_m8_journey_policy.gd")
const RANGES := {
	"c10": {"elite_block": [80, 120], "boss_block": [100, 150], "elite_absorb": [90, 130], "boss_absorb": [110, 160]},
	"c15_18": {"elite_block": [130, 190], "boss_block": [170, 230], "elite_absorb": [140, 210], "boss_absorb": [180, 260]},
	"c25_30": {"elite_block": [200, 275], "boss_block": [250, 325], "elite_absorb": [220, 290], "boss_absorb": [275, 375]},
}
const ECONOMY_POTIONS := ["shatter_bomb", "smoke_bomb", "potion_of_speed", "death_potion", "chrono_potion",
	"blood_vile", "vile_of_ichor", "poison_potion", "liquid_luck", "holy_water"]


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var band := OS.get_environment("M8_CONTRACT_BAND")
	var source := OS.get_environment("M8_FLAT_SOURCE")
	var plan_path := OS.get_environment("M8_CONTRACT_COUNTERPLAY_PLAN")
	if not _require(RANGES.has(band) and source.begins_with("res://reports/") and plan_path.begins_with("res://reports/"),
			"Use isolated earned and encounter inputs"): return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var plan_file := StrictSaveJson.read(FileAccess.get_file_as_string(plan_path))
	if not _require(parsed.error.is_empty() and plan_file.error.is_empty(), "Read exact earned data and encounter plan"): return
	var original_hash := FileAccess.get_sha256(source)
	parsed.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage earned save in isolation"): return
	save.store_string(JSON.stringify(parsed.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(), "Open earned town checkpoint"): return
	var points: int = state.earned_talent_points
	var allocated := JourneyPolicy.allocate(state, "optimized")
	if not _require((band != "c10" or (points == 33 and state.completed_contract_count == 9))
			and state.ranked_build.points_spent() == points and state.carried_potions.size() <= state.potion_capacity()
			and not state.selected_trees.any(func(tree: SubclassTree) -> bool: return tree.id == "tree.thief"),
			"Validate the earned allocation and non-Thief trees"): return
	var replacement := OS.get_environment("M8_FLAT_REPLACE_FROM_STOCK")
	var replacement_proof := {}
	if not replacement.is_empty():
		replacement_proof = _equip_stock_replacement(state, replacement)
		if not _require(not replacement_proof.is_empty(), "Buy and equip the non-premium replacement"): return
		for item: GearItem in state.equipped_gear():
			if not _require(item.tier not in [GearItem.Tier.LEGENDARY, GearItem.Tier.UNIQUE], "Verify all baseline gear is non-premium"): return
	var snapshot := SaveSystem._serialize(state)
	var primary: String = state.selected_trees[0].id.get_slice(".", 1)
	var macro_key := ("middle" if band == "c10" else "late") + "_" + primary
	var plan: Dictionary = plan_file.data
	var base := _setup(state, {})
	var alternatives := _available_preparations(state)
	var rows := {}
	var bosses_only := OS.get_environment("M8_FLAT_BOSSES_ONLY") == "1"
	for chosen: Dictionary in plan.bands[band].cases:
		if bosses_only and chosen.role != "boss": continue
		if not _require(state.completed_contract_count < chosen.level, "Equipment earned before selected fight"): return
		rows[chosen.id] = _verify_room(chosen, RANGES[band][chosen.id], base, alternatives, plan.macros[macro_key])
		if not _require(not rows[chosen.id].is_empty(), "Complete verified " + chosen.id): return
		print(band, " ", primary, " verified ", chosen.id)
	if not _require(SaveSystem._serialize(state) == snapshot and FileAccess.get_sha256(source) == original_hash,
			"All counterplay branches preserve the earned source"): return
	var out := FileAccess.open(output.path_join("gate.json"), FileAccess.WRITE)
	if not _require(out != null, "Write range evidence"): return
	out.store_string(JSON.stringify({"source_sha256": original_hash, "band": band, "primary": primary,
		"secondary": state.selected_trees[1].id, "points": points, "completed": state.completed_contract_count,
		"newly_allocated_earned_points": allocated, "bosses_only": bosses_only,
		"baseline_replacement": replacement_proof,
		"gold": state.gold, "gear": base.gear, "seeds": EVALUATION, "calibration": CALIBRATION,
		"preparations": alternatives.map(func(option: Dictionary) -> Dictionary: return option.proof), "cases": rows}, "\t") + "\n")
	out.close()
	print("PASS: range endpoints and earned counterplay verified")
	quit()


func _equip_stock_replacement(state, instance_id: String) -> Dictionary:
	for offer: GearItem in state.shop_offers.duplicate():
		if offer.instance_id != instance_id or offer.tier in [GearItem.Tier.LEGENDARY, GearItem.Tier.UNIQUE]: continue
		var before: int = state.gold
		var sale_credit := 0
		if not state.can_store_shop_offer(offer) and not state.inventory.is_empty():
			var carried: GearItem = state.inventory[0]
			if state.town_shop_transaction("sell", carried.instance_id, state.phase7.revision):
				sale_credit = state.gold - before
		var price: int = state.shop_purchase_price_for(offer)
		if not state.town_shop_transaction("buy", offer.instance_id, state.phase7.revision): return {}
		for item: GearItem in state.inventory:
			if item.instance_id == instance_id and state.equip_from_inventory(item):
				return {"id": instance_id, "name": item.display_name, "tier": GearItem.Tier.keys()[item.tier],
					"cost": price, "sale_credit": sale_credit, "initial_gold": before}
	return {}


func _setup(state, proof: Dictionary, potions: Array = []) -> Dictionary:
	var gear: Array = []
	for item: GearItem in state.equipped_gear():
		gear.append({"name": item.display_name, "tier": GearItem.Tier.keys()[item.tier], "id": item.instance_id})
	return {"stats": state.current_player_stats(), "skills": state.unlocked_skills(), "bar": state.rotation.duplicate(),
		"gear": gear, "proof": proof, "potions": potions}


func _available_preparations(state, include_gear: bool = true) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for potion: Dictionary in state.carried_potions:
		if potion.id in ECONOMY_POTIONS and potion.rarity != "Legendary":
			options.append(_setup(state, {"kind": "potion", "source": "carried", "id": potion.id,
				"instance_id": potion.instance_id, "rarity": potion.rarity, "cost": 0}, [potion]))
	for offer: Dictionary in state.town_potion_offers:
		if offer.sold or offer.id not in ECONOMY_POTIONS or offer.rarity == "Legendary": continue
		var branch = SaveSystem.detached_candidate(state)
		var credit := 0
		if branch.carried_potions.size() >= branch.potion_capacity():
			var old: Dictionary = branch.carried_potions[0]
			if branch.town_potion_transaction("sell", old.instance_id, branch.phase7.revision):
				credit = branch.potion_sell_value(old)
		var price: int = branch.potion_purchase_price(offer)
		if branch.town_potion_transaction("buy", offer.offer_id, branch.phase7.revision):
			var item: Dictionary = branch.carried_potions.back()
			options.append(_setup(branch, {"kind": "potion", "source": "stock", "id": item.id, "rarity": item.rarity,
				"offer_id": offer.offer_id, "cost": price, "sale_credit": credit}, [item]))
		branch.free()
	if not include_gear: return options
	for item: GearItem in state.inventory:
		_add_gear(state, item, false, options)
	for item: GearItem in state.shop_offers:
		_add_gear(state, item, true, options)
	return options


func _add_gear(state, item: GearItem, stock: bool, options: Array[Dictionary]) -> void:
	if item.is_unidentified or item.tier in [GearItem.Tier.LEGENDARY, GearItem.Tier.UNIQUE]: return
	var branch = SaveSystem.detached_candidate(state)
	var cost: int = branch.shop_purchase_price_for(item) if stock else 0
	var purchased: bool = not stock or branch.town_shop_transaction("buy", item.instance_id, branch.phase7.revision)
	if purchased:
		for acquired: GearItem in branch.inventory:
			if acquired.instance_id == item.instance_id and branch.equip_from_inventory(acquired):
				options.append(_setup(branch, {"kind": "gear", "source": "stock" if stock else "carried", "id": item.instance_id,
					"name": item.display_name, "tier": GearItem.Tier.keys()[item.tier], "cost": cost}))
				break
	branch.free()


func _verify_room(chosen: Dictionary, endpoints: Array, base: Dictionary, alternatives: Array[Dictionary], prior: Array) -> Dictionary:
	var draft := GeneratedMonsterDraft.from_dictionary(chosen.payload)
	var foe := draft.to_monster()
	var axis: String = chosen.axis
	if foe.hp != chosen.hp or foe.block != chosen.block or foe.absorb != chosen.absorb: return {}
	var library: Array[Array] = [base.bar]
	var prior_bar := _from_ids(prior, base.skills)
	if not prior_bar.is_empty(): library.append(prior_bar)
	for skill: Skill in base.skills:
		if skill.id not in SEARCH_SKILLS: continue
		if skill.category == Skill.Category.ATTACK: library.append([skill] as Array[Skill])
		if not prior_bar.is_empty():
			var changed := prior_bar.duplicate()
			changed[-1] = skill
			library.append(changed)
	var fixed := _choose(library, base.stats, foe, draft.duration_ms)
	var stages := {}
	var live := _measure(fixed, base.stats, foe, draft.duration_ms, [])
	if live.size() != EVALUATION.size(): return {}
	for value: int in endpoints:
		var altered := foe.duplicate() as Monster
		altered.set(axis, value)
		var macro := _choose(library, base.stats, altered, draft.duration_ms)
		var untouched := _measure(fixed, base.stats, altered, draft.duration_ms, [])
		var adjusted := untouched if macro == fixed else _measure(macro, base.stats, altered, draft.duration_ms, [])
		if untouched.size() != EVALUATION.size() or adjusted.size() != EVALUATION.size(): return {}
		var prep := _choose_preparation(alternatives, macro, altered, draft.duration_ms)
		var usual := {"fixed": untouched, "macro": adjusted}
		for kind: String in prep:
			var option: Dictionary = prep[kind]
			var trials := _measure(option.macro, option.stats, altered, draft.duration_ms, option.potions)
			if trials.size() != EVALUATION.size(): return {}
			usual[kind] = trials
		stages[str(value)] = {"trials": usual, "macro": _skill_names(macro),
			"preparation": prep.values().map(func(option: Dictionary) -> Dictionary: return option.proof)}
	return {"level": chosen.level, "role": chosen.role, "axis": axis, "name": chosen.name,
		"hp": foe.hp, "live_block": foe.block, "live_absorb": foe.absorb, "live": live,
		"fixed_macro": _skill_names(fixed), "stages": stages}


func _choose_preparation(options: Array[Dictionary], bar: Array[Skill], foe: Monster, window: int) -> Dictionary:
	var best := {}
	for option: Dictionary in options:
		if not option.stats.derivation_error.is_empty(): continue
		var legal := _from_ids(_skill_ids(bar), option.skills)
		if legal.size() != bar.size(): continue
		var scores := 0.0
		for combat_seed: int in CALIBRATION:
			var result := CombatResolver.resolve_with_potions(legal, option.stats, foe, window, combat_seed, false, option.potions)
			assert(result.is_valid, "Invalid preparation resolve")
			scores += result.total_health_loss()
		var key: String = option.proof.kind
		if not best.has(key) or scores > best[key].score:
			best[key] = option.duplicate()
			best[key].merge({"score": scores, "macro": legal})
	return best
