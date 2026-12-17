extends RefCounted
## Approved M5 ritual tables and detached item transformations.
const Tier = GearItem.Tier
const LUCKY_COIN_ID := "gear.lucky_coin"
const BANDIT_BLADE := preload("res://data/gear/bandit_blade.tres")
const SIGNET_OF_THE_OLD_KINGS := preload("res://data/gear/signet_of_the_old_kings.tres")
const Ranges = preload("res://scripts/systems/item_modification_catalog.gd")
const ItemState = preload("res://scripts/systems/item_modification_state.gd")
const Potions = preload("res://scripts/systems/potion_catalog.gd")
const TITHE_BASE := {Tier.BASIC: 35, Tier.MASTER: 55, Tier.EPIC: 75, Tier.UNIQUE: 95,
	Tier.CURSED: 75, Tier.CHAOS: 95, Tier.LEGENDARY: 120}
const TITHE_MULTIPLIERS := [1, 2, 4]
const BLOCKS := [Tier.BASIC, Tier.MASTER, Tier.EPIC, Tier.UNIQUE, Tier.CURSED, Tier.CHAOS, Tier.LEGENDARY]
# Basis points keep every approved boundary exact.
const BLOCK_WEIGHTS := {
	Tier.BASIC: [8500, 1200, 200, 40, 30, 20, 10],
	Tier.MASTER: [2000, 6000, 1500, 200, 150, 100, 50],
	Tier.EPIC: [800, 1700, 5000, 1500, 500, 400, 100],
	Tier.UNIQUE: [300, 700, 1500, 5500, 1000, 700, 300],
	Tier.CURSED: [800, 1200, 2000, 500, 4500, 800, 200],
	Tier.CHAOS: [300, 700, 1500, 1000, 1500, 4500, 500],
	Tier.LEGENDARY: [200, 300, 1000, 1500, 1000, 1000, 5000],
}
const GROUP_WEIGHTS := [[30, 40, 30], [20, 35, 45], [10, 30, 60]]
const OUTCOMES := {
	Tier.BASIC: [["damage_3"], ["upgrade_master"]],
	Tier.MASTER: [["gear_basic", "damage_5"], ["upgrade_epic"]],
	Tier.EPIC: [["gear_epic_lower", "gear_cursed", "potion"], ["maximize", "damage_10"]],
	Tier.UNIQUE: [["gear_unique_lower", "gear_demonic", "potion"], ["maximize", "special",
		"unique_damage", "unique_crit", "unique_speed", "unique_find", "unique_discount"]],
	Tier.CURSED: [["gear_angelic", "potion"], ["purify", "defense_5", "crit_2"]],
	Tier.CHAOS: [["gear_cursed", "gear_angelic", "potion"], ["positive", "defense_5", "crit_2"]],
	Tier.LEGENDARY: [["gear_legendary_lower", "two_potions", "life"], [
		"legendary_damage", "legendary_crit", "legendary_speed", "legendary_find", "legendary_discount",
		"attack_poison", "poison_cap", "retrigger", "inherit", "defense_10", "crit_5",
		"poison_rate", "time", "victory_gold"]],
}
const GEAR_POOLS := {
	"gear_basic": [Tier.BASIC], "gear_cursed": [Tier.CURSED],
	"gear_epic_lower": [Tier.BASIC, Tier.MASTER],
	"gear_unique_lower": [Tier.BASIC, Tier.MASTER, Tier.EPIC],
	"gear_legendary_lower": [Tier.BASIC, Tier.MASTER, Tier.EPIC, Tier.UNIQUE, Tier.CURSED, Tier.CHAOS],
	"gear_angelic": [Tier.BASIC, Tier.MASTER, Tier.EPIC, Tier.UNIQUE],
	"gear_demonic": [Tier.CURSED, Tier.CHAOS],
}
const BLESSING_NAMES := {
	"damage_3": "Base Damage (3 attempts)", "damage_5": "Base Damage (5 attempts)",
	"damage_10": "Base Damage (10 attempts)", "unique_damage": "Base Damage",
	"unique_crit": "Critical Chance", "unique_speed": "Attack Speed", "unique_find": "Magic Find",
	"unique_discount": "Shop Discount", "legendary_damage": "Greater Base Damage",
	"legendary_crit": "Greater Critical Chance", "legendary_speed": "Greater Attack Speed",
	"legendary_find": "Greater Magic Find", "legendary_discount": "Greater Shop Discount",
	"attack_poison": "Poison on Hit", "poison_cap": "Poison Capacity", "retrigger": "Extra Retriggers",
	"defense_5": "Defense Suppression (5 attempts)", "defense_10": "Defense and Cleanse Suppression (10 attempts)",
	"crit_2": "Critical Damage (2 attempts)", "crit_5": "Greater Critical Damage (5 attempts)",
	"poison_rate": "Faster Poison (5 attempts)", "time": "Extra Time (5 attempts)",
	"victory_gold": "Victory Gold (5 attempts)", "life": "Restore One Life",
}


static func price(tier: int, level: int, discount_rank: int = 0) -> int:
	if not TITHE_BASE.has(tier) or level < 0 or level >= TITHE_MULTIPLIERS.size(): return 0
	return (int(TITHE_BASE[tier]) * TITHE_MULTIPLIERS[level]) >> discount_rank


static func qualifies_for_signet(item: GearItem, level: int) -> bool:
	if item.tier != Tier.CHAOS or item.slot != GearItem.SlotType.CHARM or level != TITHE_MULTIPLIERS.size() - 1:
		return false
	return not item.affixes.is_empty() and item.affixes.all(func(affix: StatModifier) -> bool:
		return affix.original_roll < 0.0)


static func bucket(weights: Array, ticket: int) -> int:
	for index in weights.size():
		if ticket < weights[index]: return index
		ticket -= weights[index]
	return -1


static func draw(tier: int, level: int, rng: RandomNumberGenerator) -> String:
	return draw_result(tier, level, rng).id


static func draw_result(tier: int, level: int, rng: RandomNumberGenerator) -> Dictionary:
	var block: int = BLOCKS[bucket(BLOCK_WEIGHTS[tier], rng.randi_range(0, 9999))]
	var group := bucket(GROUP_WEIGHTS[level], rng.randi_range(0, 99))
	if group == 0: return {"block": block, "id": "dud"}
	var options: Array = OUTCOMES[block][group - 1]
	return {"block": block, "id": options[rng.randi_range(0, options.size() - 1)]}


static func resolve(state, item: GearItem, outcome: String, rng: RandomNumberGenerator) -> Dictionary:
	if GEAR_POOLS.has(outcome):
		var pool: Array = GEAR_POOLS[outcome]
		var tier: int = pool[rng.randi_range(0, pool.size() - 1)]
		var gear := GearGenerator.generate(tier, GearGenerator.ALL_SLOTS[rng.randi_range(0, GearGenerator.ALL_SLOTS.size() - 1)], rng)
		return {"kind": "gear", "gear": gear}
	if outcome in ["potion", "two_potions"]:
		var potions: Array = []
		for index in (2 if outcome == "two_potions" else 1):
			potions.append(_potion(rng))
		return {"kind": "potions", "potions": potions}
	if outcome == "inherit":
		if item.tier != Tier.LEGENDARY or item.legendary_effect_id.is_empty(): return {"kind": "dud"}
		outcome = "inherit:" + item.legendary_effect_id
		if has_blessing(state.cathedral_blessings, outcome): return {"kind": "dud"}
		return {"kind": "blessing", "id": outcome, "name": item.display_name + " inheritance"}
	if BLESSING_NAMES.has(outcome):
		if outcome == "retrigger" and has_blessing(state.cathedral_blessings, outcome): return {"kind": "dud"}
		if outcome == "life" and state.phase7.lives >= state.phase7.max_lives:
			return {"kind": "dud"}
		return {"kind": "blessing", "id": outcome, "name": BLESSING_NAMES[outcome]}
	var returned := item.duplicate(false) as GearItem
	var affixes: Array[StatModifier] = []
	for modifier in item.affixes:
		affixes.append(modifier.duplicate() as StatModifier)
	returned.affixes = affixes
	if transform(returned, outcome, rng):
		return {"kind": "returned", "gear": returned}
	return {"kind": "dud"}


static func _potion(rng: RandomNumberGenerator) -> Dictionary:
	var rarity: String = Potions.RARITIES[bucket([50, 30, 15, 5], rng.randi_range(0, 99))]
	var types: Array[String] = []
	for id: String in Potions.ENTRIES:
		if rarity in Potions.ENTRIES[id].rarities: types.append(id)
	return {"id": types[rng.randi_range(0, types.size() - 1)], "rarity": rarity}


static func transform(item: GearItem, outcome: String, rng: RandomNumberGenerator) -> bool:
	match outcome:
		"upgrade_master", "upgrade_epic":
			return _upgrade(item, Tier.MASTER if outcome == "upgrade_master" else Tier.EPIC, rng)
		"maximize":
			if item.affixes.is_empty(): return false
			for modifier in item.affixes:
				modifier.original_roll = Ranges.original_range(item, modifier).max
				if modifier.forge_component != 0.0:
					modifier.forge_component = Ranges.forge_range(item, modifier).max
				modifier.value = modifier.original_roll + modifier.forge_component
			return true
		"purify":
			if item.tier != Tier.CURSED: return false
			for modifier in item.affixes:
				if modifier.is_drawback: return ItemState.retire_slot(item, modifier.slot_token)
		"positive":
			if item.tier != Tier.CHAOS: return false
			var changed := false
			for modifier in item.affixes:
				if modifier.original_roll >= 0.0 and modifier.forge_component >= 0.0: continue
				modifier.original_roll = absf(modifier.original_roll)
				modifier.forge_component = absf(modifier.forge_component)
				modifier.category = Ranges.BASIC
				modifier.is_drawback = false
				modifier.range_id = Ranges.generated_original_range(item, modifier, true).id
				if modifier.forge_component != 0.0:
					modifier.forge_range_id = Ranges.forge_range_for(item, modifier, true).id
				modifier.value = modifier.original_roll + modifier.forge_component
				changed = true
			return changed
		"special":
			if item.tier != Tier.UNIQUE: return false
			for index in item.affixes.size():
				var modifier := item.affixes[index]
				if modifier.category != Ranges.SPECIAL: continue
				var spec := GearGenerator._roll_spec(StatCatalog.CATEGORY_SPECIAL)
				var pool := GearGenerator._pool_for_roll_spec(item.slot, spec)
				var id := GearGenerator._pick_stat_id_from_pool(pool, {}, rng)
				var rolled := GearGenerator._make_modifier_from_stat_id(id, spec.category, false,
					item.tier, item.slot, rng, item.generation_value_scale, item.generation_contract_depth)
				if not rolled.ok: return false
				var replacement: StatModifier = rolled.modifier
				replacement.slot_token = modifier.slot_token
				item.affixes[index] = replacement
				_initialize_roll(item, replacement)
				return true
	return false


static func _upgrade(item: GearItem, target: int, rng: RandomNumberGenerator) -> bool:
	var eligible := [Tier.CRUDE, Tier.BASIC] if target == Tier.MASTER else [Tier.CRUDE, Tier.BASIC, Tier.MASTER]
	if item.tier not in eligible: return false
	var generated: GearItem = GearGenerator.generate_from_request({
		"tier": target, "slot": item.slot, "rng": rng, "value_scale": item.generation_value_scale,
		"contract_depth": item.generation_contract_depth,
	}).get("item")
	if generated == null: return false
	item.tier = target
	for index in generated.affixes.size():
		var modifier := generated.affixes[index]
		modifier.slot_token = item.affixes[index].slot_token if index < item.affixes.size() else ItemState.allocate_slot(item)
		_initialize_roll(item, modifier)
		if modifier.slot_token == item.forged_affix_slot:
			var doubled_bonus := item.affixes[index].forge_range_id.begins_with(Ranges.DOUBLED_FORGE)
			var bounds := Ranges.forge_range_for(item, modifier, false, doubled_bonus)
			if bounds.is_empty(): return false
			var units := 1 if bounds.step == 1.0 else 100
			modifier.forge_component = float(rng.randi_range(roundi(bounds.min * units), roundi(bounds.max * units))) / units
			modifier.forge_range_id = bounds.id
			modifier.value += modifier.forge_component
	item.affixes = generated.affixes
	if not Ranges._is_lucky_coin(item): item.display_name = generated.display_name
	return true


static func _initialize_roll(item: GearItem, modifier: StatModifier) -> void:
	modifier.original_roll = modifier.value
	modifier.range_revision = Ranges.REVISION
	modifier.range_id = Ranges.generated_original_range(item, modifier).id


static func blessing_error(value: Variant) -> String:
	if typeof(value) != TYPE_ARRAY: return "Invalid Cathedral blessings."
	var unique := {}
	var legendary_effects := {}
	for entry in value:
		var id: Variant = entry
		if entry is Dictionary:
			id = entry.get("id")
			if typeof(id) != TYPE_STRING: return "Invalid Cathedral blessing identity."
			var attempts: Variant = entry.get("attempts")
			var block: Variant = entry.get("block")
			if entry.size() != 3 or typeof(attempts) != TYPE_INT or typeof(block) != TYPE_INT or block not in BLOCKS:
				return "Invalid Cathedral blessing record."
			var duration := duration_for(id)
			if (duration > 0 and (attempts < 1 or attempts > duration)) or (duration == 0 and attempts != 0):
				return "Invalid Cathedral blessing duration."
			if not outcome_in_block(id, block): return "Invalid Cathedral blessing pool."
		if typeof(id) != TYPE_STRING: return "Invalid Cathedral blessing identity."
		if id.begins_with("inherit:"):
			if legendary_effects.is_empty():
				for gear in LegendaryCatalog.all_items():
					legendary_effects["inherit:" + gear.legendary_effect_id] = true
			if not legendary_effects.has(id): return "Unknown inherited effect."
		elif not BLESSING_NAMES.has(id):
			return "Unknown Cathedral blessing."
		if id == "retrigger" or id.begins_with("inherit:"):
			if unique.has(id): return "Duplicate unique Cathedral blessing."
			unique[id] = true
	return ""


const DURATIONS := {"damage_3": 3, "damage_5": 5, "damage_10": 10, "crit_2": 2, "crit_5": 5,
	"defense_5": 5, "defense_10": 10, "poison_rate": 5, "time": 5, "victory_gold": 5}
const STAT_BONUSES := {
	"damage_3": {"bonus_physical_damage": 1.0, "bonus_base_elemental_damage": 1.0},
	"damage_5": {"bonus_physical_damage": 3.0, "bonus_base_elemental_damage": 3.0},
	"damage_10": {"bonus_physical_damage": 5.0, "bonus_base_elemental_damage": 5.0},
	"unique_damage": {"bonus_physical_damage": 3.0, "bonus_base_elemental_damage": 3.0},
	"legendary_damage": {"bonus_physical_damage": 6.0, "bonus_base_elemental_damage": 6.0},
	"unique_crit": {"crit_chance": 0.05}, "legendary_crit": {"crit_chance": 0.10},
	"unique_speed": {"attack_speed": 0.10}, "legendary_speed": {"attack_speed": 0.20},
	"unique_find": {"magic_find": 0.10}, "legendary_find": {"magic_find": 0.20},
	"unique_discount": {"shop_discount": 0.05}, "legendary_discount": {"shop_discount": 0.10},
	"crit_2": {"crit_multiplier": 1.0}, "crit_5": {"crit_multiplier": 2.0},
	"attack_poison": {"cathedral_poison_on_hit": 1}, "poison_cap": {"poison_stack_cap": 10},
}


static func duration_for(id: String) -> int:
	return DURATIONS.get(id, 0)


static func outcome_in_block(id: String, block: int) -> bool:
	var outcome := "inherit" if id.begins_with("inherit:") else id
	return OUTCOMES.has(block) and (outcome in OUTCOMES[block][0] or outcome in OUTCOMES[block][1])


static func blessing_record(id: String, block: int) -> Dictionary:
	return {"id": id, "block": block, "attempts": duration_for(id)}


static func normalize_blessings(entries: Array) -> Array:
	var records: Array = []
	for entry in entries:
		if entry is Dictionary:
			records.append(entry.duplicate(true))
		else:
			if entry == "life": continue
			for block: int in BLOCKS:
				if not outcome_in_block(entry, block): continue
				records.append(blessing_record(entry, block))
				break
	return records


static func has_blessing(entries: Array, id: String) -> bool:
	for entry in entries:
		if (entry.id if entry is Dictionary else entry) == id: return true
	return false


static func count(entries: Array, id: String) -> int:
	var total := 0
	for entry in entries:
		if entry.id == id: total += 1
	return total


static func after_attempt(entries: Array) -> Array:
	var remaining: Array = []
	for entry: Dictionary in entries:
		if entry.attempts == 1: continue
		if entry.attempts > 1: entry.attempts -= 1
		remaining.append(entry)
	return remaining


static func apply_stats(stats: PlayerStats, entries: Array) -> void:
	for entry: Dictionary in entries:
		var bonuses: Dictionary = STAT_BONUSES.get(entry.id, {})
		for field in bonuses:
			stats.set(field, stats.get(field) + bonuses[field])
		if entry.id in ["defense_5", "defense_10"]:
			stats.cathedral_defense_suppression = true
			if entry.id == "defense_10": stats.cathedral_cleanse_suppression = true
	stats.crit_chance = maxf(0.0, stats.crit_chance) if stats.legendary_signet else clampf(stats.crit_chance, 0.0, 1.0)
	stats.poison_tick_interval_multiplier /= 1 + count(entries, "poison_rate")
	stats.cathedral_extra_retrigger = has_blessing(entries, "retrigger")
	stats.cathedral_fight_time_ms = 10000 * count(entries, "time")


static func blessing_family(record: Dictionary) -> String:
	var id: String = record.id
	if record.block in [Tier.CURSED, Tier.CHAOS] or id in ["crit_5", "defense_10"]: return "demonic"
	if record.block == Tier.LEGENDARY and not id.begins_with("legendary_"): return "legendary"
	return "angelic"


const STAT_TOOLTIP_LINES := {
	"bonus_physical_damage": "+%d Base Physical Damage",
	"bonus_base_elemental_damage": "+%d Base Elemental Damage",
	"crit_chance": "+%d%% Critical Chance",
	"attack_speed": "+%d%% Attack Speed",
	"magic_find": "+%d%% Magic Find",
	"shop_discount": "+%d%% Shop Discount",
	"crit_multiplier": "+%d%% Critical Damage",
	"cathedral_poison_on_hit": "+%d Poison Stack on Connected Attacks",
	"poison_stack_cap": "+%d Maximum Poison Stacks",
}
const PERCENT_STATS := ["crit_chance", "attack_speed", "magic_find", "shop_discount", "crit_multiplier"]


static func description(record: Dictionary) -> String:
	var id: String = record.id
	if id.begins_with("inherit:"):
		var inherited := inherited_item(id)
		if inherited != null: return LegendaryCatalog.effect_text(inherited)
	var heading := "%s Blessing" % blessing_family(record).capitalize()
	if record.attempts > 0: heading += " x %d" % record.attempts
	var lines := PackedStringArray([heading])
	var bonuses: Dictionary = STAT_BONUSES.get(id, {})
	for field in bonuses:
		var amount: float = bonuses[field]
		if field in PERCENT_STATS: amount *= 100.0
		lines.append(STAT_TOOLTIP_LINES[field] % roundi(amount))
	match id:
		"defense_5", "defense_10":
			lines.append_array(["Suppress Enemy Block", "Suppress Enemy Dodge", "Suppress Enemy Absorb"])
			if id == "defense_10": lines.append("Suppress Enemy Cleanse")
		"poison_rate": lines.append("+100% Poison Tick Rate")
		"time": lines.append("+10 Seconds per Fight")
		"victory_gold": lines.append("+100% Encounter Victory Gold")
		"life": lines.append("Restore 1 Missing Life")
		"retrigger":
			lines.append("+1 Repeat on Each Skill's First Retrigger per Cast Chain")
			lines.append("+1 Repeat on the First Poison Retrigger per Tick Chain")
	return "\n".join(lines)


static func inherited_item(id: String) -> GearItem:
	if not id.begins_with("inherit:"): return null
	for gear in LegendaryCatalog.all_items():
		if id == "inherit:" + gear.legendary_effect_id: return gear
	return null


static func inherited_items(entries: Array) -> Array[GearItem]:
	var items: Array[GearItem] = []
	for entry in entries:
		if not entry.id.begins_with("inherit:"): continue
		var gear := inherited_item(entry.id)
		if gear != null: items.append(gear)
	return items
