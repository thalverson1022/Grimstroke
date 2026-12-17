extends RefCounted
## Fixed pilot policies. Each chooses among resources visible before an attempt.

const PRIMARY_ATTACKS := {
	"assassin": ["venom_jab", "poison_strike", "quick_cut", "stab"],
	"bladedancer": ["rending_slash", "quick_cut", "parry_strike", "stab"],
	"shadow": ["beguiling_strike", "death_strike", "quick_cut", "stab"],
	"thief": ["quick_cut", "big_score", "stab"],
}
const PRIORITY := {
	"assassin": ["hastened_poison", "precision", "poison_strike", "critical_poison",
		"toxic_tradeoff", "accelerant", "resonance", "echoing_toxin", "bypass", "quick_hands"],
	"bladedancer": ["opportunity", "fancy_footwork", "rending_slash", "wet_stone",
		"precision_attacks", "double_dip", "weapon_master", "sharpened_edge", "weakness"],
	"shadow": ["coated_weapons", "blind_spot", "snake_oil", "death_pact",
		"death_from_the_shadows", "umbral_pressure", "death_blade", "dusk_strike", "shadow_mastery"],
	"thief": ["sticky_fingers", "silvered_edge", "gilded_blade", "finders_keepers",
		"load_dice", "fast_hands", "fill_your_pockets", "charisma", "bribery"],
}
const RANK_WEIGHT := {
	GearItem.Tier.CRUDE: 0, GearItem.Tier.BASIC: 1, GearItem.Tier.MASTER: 2,
	GearItem.Tier.CURSED: 3, GearItem.Tier.EPIC: 4, GearItem.Tier.CHAOS: 4,
	GearItem.Tier.UNIQUE: 5, GearItem.Tier.LEGENDARY: 6,
}


static func choose_secondary(state, primary: String) -> SubclassTree:
	var preference: Array = {
		"assassin": ["shadow", "bladedancer"], "bladedancer": ["shadow", "assassin"],
		"shadow": ["assassin", "bladedancer"], "thief": ["bladedancer", "assassin", "shadow"],
	}[primary]
	var visible: Array[SubclassTree] = state.secondary_subclass_choices()
	for id: String in preference:
		for tree: SubclassTree in visible:
			if tree.id == "tree." + id: return tree
	return null


static func allocate(state, policy: String) -> Array[String]:
	var purchases: Array[String] = []
	while state.ranked_build.unspent_points() > 0:
		var choices: Array[Dictionary] = []
		for tree: SubclassTree in state.selected_trees:
			var priorities: Array = PRIORITY[tree.id.get_slice(".", 1)]
			var points: int = state.ranked_build.tree_points(tree)
			var primary: bool = tree == state.selected_trees[0]
			for talent: Talent in tree.talents:
				var rank: int = state.ranked_build.rank_of(talent.id)
				if rank >= talent.max_ranks or points < talent.required_tree_points: continue
				var priority := priorities.find(talent.id.get_slice(".", talent.id.get_slice_count(".") - 1))
				if priority < 0: priority = priorities.size()
				var score := 0.0
				if policy == "ordinary":
					# Spread ranks across visible talents, leaning toward the primary.
					score = talent.required_tree_points * 0.35 - rank * 9.0 + (5.0 if primary else 0.0)
				else:
					score = talent.required_tree_points * 1.5 - priority * 3.0 - rank
					if primary and points < (25 if policy == "optimized" else 20): score += 40.0
					elif not primary and points < 12: score += 30.0
				choices.append({"talent": talent, "score": score})
		choices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a.score == b.score: return a.talent.id < b.talent.id
			return a.score > b.score)
		var bought := false
		for choice: Dictionary in choices:
			var talent: Talent = choice.talent
			if not state.select_talent(talent): continue
			purchases.append(talent.id)
			bought = true
			break
		if not bought: break
	return purchases


static func gear_delta(state, item: GearItem, policy: String, primary: String) -> float:
	if item == null or item.is_unidentified: return -INF
	var old: GearItem = state.equipped_item_for_slot(item.slot)
	if old == item: return 0.0
	var current: PlayerStats = state.current_player_stats()
	var candidate := _stats_with_item(state, item)
	if candidate == null: return -INF
	var delta := _power(candidate, primary) - _power(current, primary)
	if policy == "ordinary":
		delta += float(RANK_WEIGHT[item.tier] - (RANK_WEIGHT[old.tier] if old != null else 0)) * 0.10
	var effects := item.triggered_skill_effects.size() + item.unlocked_skills.size()
	if old != null:
		effects -= old.triggered_skill_effects.size() + old.unlocked_skills.size()
	delta += effects * 0.08
	if delta >= 0.0 and old == null: delta += 0.05
	return delta


static func economic_delta(state, item: GearItem) -> float:
	var current: PlayerStats = state.current_player_stats()
	var candidate := _stats_with_item(state, item)
	if candidate == null: return -INF
	return candidate.gold_reward_multiplier - current.gold_reward_multiplier \
		+ candidate.magic_find - current.magic_find + candidate.shop_discount - current.shop_discount


static func _stats_with_item(state, item: GearItem) -> PlayerStats:
	if item == null or item.is_unidentified: return null
	var equipped: Array[GearItem] = state.equipped_gear()
	var backpack: Array[GearItem] = state.inventory.duplicate()
	var old: GearItem = state.equipped_item_for_slot(item.slot)
	equipped.erase(old)
	equipped.append(item)
	backpack.erase(item)
	if old != null: backpack.append(old)
	var outcome := BuildResolver.resolve_ranked_build(state.selected_class, state.ranked_build,
		equipped, state.gold, backpack, state.CATHEDRAL.inherited_items(state.cathedral_blessings),
		state.cathedral_blessings, state.finale_effect_context())
	if outcome.get("error", "") != "": return null
	return outcome.stats


static func _power(stats: PlayerStats, primary: String) -> float:
	var weapon := (stats.weapon_damage_min + stats.weapon_damage_max) * 0.5
	var crit := 1.0 + clampf(stats.crit_chance, 0.0, 1.0) * (stats.crit_multiplier - 1.0)
	var physical := maxf(1.0, (weapon + stats.bonus_physical_damage) * stats.physical_damage_multiplier * crit)
	var poison := maxf(1.0, stats.poison_damage_per_tick * (1.0 + stats.bonus_poison_stacks * 0.08))
	var poison_weight: float = {"assassin": 0.80, "shadow": 0.53, "bladedancer": 0.12, "thief": 0.10}[primary]
	var economy_weight := 0.38 if primary == "thief" else 0.10
	return log(physical) * (1.0 - poison_weight) + log(poison) * poison_weight \
		+ log(maxf(0.15, 1.0 + stats.attack_speed)) + 0.22 * stats.retrigger_chance \
		+ 0.15 * stats.min_cast_time_proc_chance + 0.10 * stats.cooldown_reduction \
		+ 0.01 * stats.bonus_armor_reduction + 0.03 * stats.bonus_shred_stacks \
		+ economy_weight * (stats.gold_reward_multiplier + stats.magic_find + stats.shop_discount)


static func choose_offer(state, policy: String) -> ContractDef:
	var offers: Array[ContractDef] = state.pending_contract_offers
	if offers.is_empty(): return null
	if policy == "ordinary": return offers[0]
	var best: ContractDef = offers[0]
	var best_score := INF
	for offer: ContractDef in offers:
		if offer.offer_node == null: continue
		var node := choose_route(offer.offer_node.next_nodes, policy)
		if node == null: continue
		var score := _route_pressure(node)
		if score < best_score:
			best = offer
			best_score = score
	return best


static func choose_route(nodes: Array[ContractRouteNode], policy: String, pressure: String = "") -> ContractRouteNode:
	if nodes.is_empty(): return null
	if policy == "ordinary" and pressure.is_empty(): return nodes[0]
	var choice := nodes[0]
	for node: ContractRouteNode in nodes:
		if pressure == "high":
			if _route_pressure(node) > _route_pressure(choice): choice = node
		elif _route_pressure(node) < _route_pressure(choice): choice = node
	return choice


static func _route_pressure(node: ContractRouteNode) -> float:
	var role_score: float = {
		ContractRouteNode.NodeType.CAPTAIN: 2.0, ContractRouteNode.NodeType.ELITE: 3.0,
		ContractRouteNode.NodeType.BOSS: 4.0,
	}.get(node.node_type, 1.0)
	var tags: Variant = node.route_preview.get("archetype_tags", [])
	var visible_tag_count: int = tags.size() if tags is Array or tags is PackedStringArray else 0
	return role_score + visible_tag_count * 0.25


static func potion_priority(potion: Dictionary, primary: String, road: bool) -> float:
	var priorities := {
		"death_potion": 9.0, "chrono_potion": 7.0, "shatter_bomb": 5.0,
		"smoke_bomb": 5.0, "potion_of_speed": 6.0, "liquid_luck": 4.0,
		"weapon_master": 6.0, "poison_master": 3.0, "poison_potion": 2.0,
		"holy_water": 4.0, "fallen_angel": 4.0, "everlasting_death": 8.0,
		"gamblers_brew": 3.0, "touch_of_midas": 3.0,
	}
	var value: float = priorities.get(potion.id, 1.0)
	if primary in ["assassin", "shadow"] and potion.id in ["poison_master", "holy_water", "poison_potion"]:
		value += 2.0
	if road and potion.id in ["chrono_potion", "death_potion", "fallen_angel", "holy_water"]:
		value += 1.0
	return value


static func rotation(state, primary: String, policy: String, retries: int) -> Array[Skill]:
	var skills := {}
	for skill: Skill in state.unlocked_skills():
		skills[skill.id] = skill
	var preferred: Array = PRIMARY_ATTACKS[primary]
	var core := _skills(skills, preferred)
	if core.is_empty(): return core
	var macro: Array[Skill] = [core[0]]
	match primary:
		"assassin":
			if skills.has("skill.poison_strike"): macro.assign(_skills(skills, ["venom_jab", "poison_strike"]))
		"bladedancer":
			if skills.has("skill.rending_slash"): macro.assign(_skills(skills, ["rending_slash", "quick_cut"]))
		"shadow":
			if skills.has("skill.death_strike"): macro.assign(_skills(skills, ["beguiling_strike", "death_strike"]))
		"thief":
			if skills.has("skill.big_score"): macro.assign(_skills(skills, ["big_score", "quick_cut", "quick_cut"]))
			elif skills.has("skill.pick_pocket"): macro.assign(_skills(skills, ["pick_pocket", "quick_cut", "quick_cut"]))
	if policy == "ordinary" and retries == 0: return macro
	return _calibrate_rotation(state, primary, skills, macro, retries)


static func _skills(unlocked: Dictionary, ids: Array) -> Array[Skill]:
	var result: Array[Skill] = []
	for id: String in ids:
		if unlocked.has("skill." + id): result.append(unlocked["skill." + id])
	return result


## Model-based calibration on a synthetic target, outside the actual Dojo transaction.
## Real attempt RNG and outcomes never enter the search.
static func _calibrate_rotation(state, primary: String, unlocked: Dictionary,
		macro: Array[Skill], retries: int) -> Array[Skill]:
	var patterns: Array = [
		["stab"], ["heavy_slash"], ["quick_cut"], ["venom_jab"], ["poison_strike"],
		["rending_slash"], ["beguiling_strike"], ["death_strike"],
		["quick_cut", "rending_slash", "quick_cut"], ["blinding_powder", "venom_jab", "poison_strike"],
		["venom_jab", "death_strike"], ["beguiling_strike", "beguiling_strike", "death_strike"],
		["quick_cut", "pick_pocket", "big_score"], ["quick_cut", "big_score"],
		["venom_jab", "poison_vile"], ["beguiling_strike", "beguiling_presence", "death_strike"],
	]
	var known: Monster = state.current_target_monster()
	var dummy := Monster.new()
	dummy.id = "training_dummy"
	dummy.display_name = "Independent training target"
	dummy.hp = 1000000
	dummy.armor = known.armor
	dummy.poison_resistance = _display_percentage(known.poison_resistance)
	dummy.block = float("%.1f" % known.block)
	dummy.absorb = float("%.1f" % known.absorb)
	dummy.cleanse_threshold = known.cleanse_threshold
	dummy.slow = _display_percentage(known.slow)
	dummy.suppress = _display_percentage(known.suppress)
	dummy.crit_negation = _display_percentage(known.crit_negation)
	dummy.dodge_chance = _display_percentage(known.dodge_chance)
	dummy.stun_duration_ms = roundi(float("%.1f" % (known.stun_duration_ms / 1000.0)) * 1000.0)
	dummy.interrupt_skip_count = known.interrupt_skip_count
	var stats: PlayerStats = state.current_player_stats()
	var active_skills: Array[Skill] = state.unlocked_skills()
	var window := int("%.0f" % (state.current_target_duration_ms() / 1000.0)) * 1000
	var scored: Array[Dictionary] = []
	var seen := {}
	var rotations: Array = [macro]
	for pattern: Array in patterns:
		rotations.append(_skills(unlocked, pattern))
	# Compare each visible active skill, then ordered pairs among four core attacks.
	# Tavern has few enough choices to cover every active pair.
	var pair_pool: Array[Skill] = []
	if state.is_tavern_planning():
		for skill: Skill in unlocked.values():
			if skill.id != "skill.hold": pair_pool.append(skill)
	else:
		pair_pool = _skills(unlocked, PRIMARY_ATTACKS[primary])
		if pair_pool.size() > 4: pair_pool = pair_pool.slice(0, 4)
	for skill: Skill in unlocked.values():
		if skill.id == "skill.hold": continue
		var single: Array[Skill] = [skill]
		rotations.append(single)
	for first: Skill in pair_pool:
		for second: Skill in pair_pool:
			if first == second: continue
			var pair: Array[Skill] = [first, second]
			rotations.append(pair)
	for candidate: Array[Skill] in rotations:
		if candidate.is_empty(): continue
		var ids := PackedStringArray()
		for skill: Skill in candidate: ids.append(skill.id)
		var key := ",".join(ids)
		if key in seen: continue
		seen[key] = true
		var active := BuildResolver.resolve_rotation(candidate, active_skills)
		var result := CombatResolver.resolve(active, stats, dummy, window, 271828)
		if not result.is_valid: continue
		var score := result.total_health_loss()
		if primary == "thief": score += minf(score * 0.05, result.gold_stolen * 1.5)
		scored.append({"rotation": candidate, "score": score, "key": key})
	if scored.is_empty(): return macro
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.score == b.score: return a.key < b.key
		return a.score > b.score)
	if retries > 0 and scored.size() > 1 and scored[0].rotation == state.rotation \
			and scored[1].score >= scored[0].score * 0.85:
		return scored[1].rotation
	return scored[0].rotation


static func _display_percentage(value: float) -> float:
	return float("%.0f" % (value * 100.0)) / 100.0
