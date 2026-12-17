extends RefCounted
## Approved types, provisional M4 trading prices, and exact stock/ownership records.
const BASE_PRICES := {"Basic": 20, "Master": 40, "Epic": 90, "Legendary": 190}
const ENTRIES := {
	"death_potion": {"name": "Death Potion", "rarities": ["Basic", "Master", "Epic", "Legendary"]},
	"poison_potion": {"name": "Poison Potion", "rarities": ["Basic"]},
	"potion_of_speed": {"name": "Potion of Speed", "rarities": ["Master"]},
	"liquid_luck": {"name": "Liquid Luck", "rarities": ["Master"]},
	"weapon_master": {"name": "Potion of the Weapon Master", "rarities": ["Legendary"]},
	"poison_master": {"name": "Potion of the Poison Master", "rarities": ["Legendary"]},
	"everlasting_death": {"name": "Vile of Everlasting Death", "rarities": ["Legendary"]},
	"blood_vile": {"name": "Blood Vile", "rarities": ["Basic"]},
	"vile_of_ichor": {"name": "Vile of Ichor", "rarities": ["Basic"]},
	"shatter_bomb": {"name": "Shatter Bomb", "rarities": ["Basic", "Master", "Epic", "Legendary"]},
	"smoke_bomb": {"name": "Smoke Bomb", "rarities": ["Basic", "Master", "Epic", "Legendary"]},
	"holy_water": {"name": "Holy Water", "rarities": ["Epic"]},
	"fallen_angel": {"name": "Tears of the Fallen Angel", "rarities": ["Legendary"]},
	"chrono_potion": {"name": "Chrono Potion", "rarities": ["Basic", "Master", "Epic", "Legendary"]},
	"gamblers_brew": {"name": "Gambler’s Brew", "rarities": ["Master"]},
	"touch_of_midas": {"name": "Touch of Midas", "rarities": ["Master"]},
}

static func _offer_id(run_id: String, cycle: int, rerolls: int, index: int) -> String:
	if rerolls == 0: return "%s/potion/%d/%d" % [run_id, cycle, index]
	return "%s/potion/%d/reroll/%d/%d" % [run_id, cycle, rerolls, index]


static func generate(adventure_seed: int, cycle: int, run_id: String, count: int = 3, existing: Array = [], rerolls: int = 0, magic_find: float = 0.0) -> Array:
	var parts := [cycle, existing.size()]
	if rerolls > 0: parts.append(rerolls)
	var rng := RunRng.rng_for_context(adventure_seed, "town_potion_stock", parts)
	var offers: Array = existing.duplicate(true)
	var used: Array[String] = []
	for offer in existing: used.append(offer.id)
	for index in range(existing.size(), count):
		var roll := rng.randi_range(0, 99)
		var rarity := rarity_for_roll(roll)
		if magic_find > 0.0:
			var precision := RunRng.rng_for_context(adventure_seed, "town_potion_rarity", [cycle, rerolls, index, existing.size()])
			var ticket := (99 - roll) * 100 + precision.randi_range(1, 100)
			rarity = _rarity_for_ticket(ticket, magic_find)
		var eligible: Array = []
		for id in ENTRIES:
			if rarity in ENTRIES[id].rarities and id not in used: eligible.append(id)
		var id: String = eligible[rng.randi_range(0, eligible.size() - 1)]
		used.append(id)
		offers.append({"offer_id": _offer_id(run_id, cycle, rerolls, index), "id": id, "rarity": rarity, "sold": false})
	return offers

static func rarity_for_roll(roll: int) -> String:
	return "Basic" if roll < 50 else ("Master" if roll < 80 else ("Epic" if roll < 95 else "Legendary"))

## Scale the cumulative upgrade chances, keeping the no-Magic-Find weights.
static func _rarity_for_ticket(ticket: int, magic_find: float) -> String:
	var bonus := maxf(0.0, magic_find)
	var multiplier := 1.0 + bonus / (1.0 + 0.5 * bonus)
	if ticket <= 500.0 * multiplier: return "Legendary"
	if ticket <= 2000.0 * multiplier: return "Epic"
	if ticket <= 5000.0 * multiplier: return "Master"
	return "Basic"


static func stock_error(value: Variant, run_id: String, cycle: int, count: int = 3, rerolls: int = 0) -> String:
	if typeof(value) != TYPE_ARRAY or value.size() != count: return "Invalid potion stock count."
	var seen := {}
	for index in value.size():
		var offer: Variant = value[index]
		if typeof(offer) != TYPE_DICTIONARY or offer.size() != 4 or typeof(offer.get("sold")) != TYPE_BOOL: return "Invalid potion offer."
		for key in ["offer_id", "id", "rarity"]:
			if typeof(offer.get(key)) != TYPE_STRING: return "Invalid potion offer field."
		if offer.offer_id != _offer_id(run_id, cycle, rerolls, index): return "Invalid potion offer identity."
		if not ENTRIES.has(offer.id) or offer.rarity not in ENTRIES[offer.id].rarities or seen.has(offer.id): return "Invalid or duplicate potion type or rarity."
		seen[offer.id] = true
	return ""

## Preserve the first occurrence of each type and all slot identities/rarities.
## Reserve every unaffected type before repairing, so a replacement cannot
## displace a later valid offer. Validation intentionally accepts old duplicates.
static func repair_duplicates(offers: Array, adventure_seed: int, cycle: int) -> Array:
	var repaired: Array = offers.duplicate(true)
	var used: Array[String] = []
	var duplicates: Array[int] = []
	for index in offers.size():
		var id: String = offers[index].id
		if id in used: duplicates.append(index)
		else: used.append(id)
	var rng := RunRng.rng_for_context(adventure_seed, "town_potion_stock_repair", [cycle])
	for index in duplicates:
		var eligible: Array[String] = []
		for id in ENTRIES:
			if id not in used and repaired[index].rarity in ENTRIES[id].rarities: eligible.append(id)
		if eligible.is_empty(): return offers.duplicate(true)
		var id: String = eligible[rng.randi_range(0, eligible.size() - 1)]
		repaired[index].id = id
		used.append(id)
	return repaired

static func base_price(potion: Dictionary) -> int:
	return int(BASE_PRICES.get(potion.get("rarity", ""), 0))

const RARITIES := ["Basic", "Master", "Epic", "Legendary"]
const DEATH_HEALTH := [250, 1000, 5000, 25000]
const DEFENSE_REDUCTION := [10, 25, 60, 150]
const CHRONO_SECONDS := [3, 5, 8, 12]

static func attempt_effects(potions: Array) -> Dictionary:
	var effects := {"health": 0, "poison": 0, "shred": 0, "decay": 0, "speed": 0.0,
		"crit": 0.0, "physical": 1, "elemental": 1, "preserve_poison": false,
		"block": 0, "absorb": 0, "holy": false, "tears_ms": 0, "extra_ms": 0,
		"gambler": 0, "midas": 0}
	for potion in potions:
		var rank := RARITIES.find(potion.rarity)
		match potion.id:
			"death_potion": effects.health += DEATH_HEALTH[rank]
			"poison_potion": effects.poison += 20
			"potion_of_speed": effects.speed += 1.0
			"liquid_luck": effects.crit += 0.5
			"weapon_master": effects.physical += 1
			"poison_master": effects.elemental += 1
			"everlasting_death": effects.preserve_poison = true
			"blood_vile": effects.shred += 100
			"vile_of_ichor": effects.decay += 100
			"shatter_bomb": effects.block += DEFENSE_REDUCTION[rank]
			"smoke_bomb": effects.absorb += DEFENSE_REDUCTION[rank]
			"holy_water": effects.holy = true
			"fallen_angel": effects.tears_ms += 10000
			"chrono_potion": effects.extra_ms += 1000 * CHRONO_SECONDS[rank]
			"gamblers_brew": effects.gambler += 1
			"touch_of_midas": effects.midas += 1
	return effects

static func description(id: String, rarity: String) -> String:
	var rank: int = RARITIES.find(rarity)
	if rank < 0: return ""
	match id:
		"death_potion": return "Remove %d enemy health" % DEATH_HEALTH[rank]
		"poison_potion": return "Apply 20 Poison stacks"
		"potion_of_speed": return "+100% increased attack speed"
		"liquid_luck": return "+50% crit damage"
		"weapon_master": return "Double physical damage"
		"poison_master": return "Double elemental damage"
		"everlasting_death": return "Poison stacks are not consumed"
		"blood_vile": return "Apply 100 Shred"
		"vile_of_ichor": return "Apply 100 Decay"
		"shatter_bomb": return "Reduce Block by %d" % DEFENSE_REDUCTION[rank]
		"smoke_bomb": return "Reduce Absorb by %d" % DEFENSE_REDUCTION[rank]
		"holy_water": return "Prevent enemy Stun, Cleanse, and Interrupt"
		"fallen_angel": return "Suppress all defense for 10 seconds"
		"chrono_potion": return "Add %d seconds to the fight timer" % CHRONO_SECONDS[rank]
		"gamblers_brew": return "Gain +1 gear reward"
		"touch_of_midas": return "Double Gold reward"
	return ""

static func owned_error(value: Variant, phase: Dictionary, capacity: int, gear_ids: Dictionary) -> String:
	if typeof(value) != TYPE_ARRAY or value.size() > capacity: return "Invalid Potion Belt capacity."
	var seen := gear_ids.duplicate()
	for potion in value:
		if typeof(potion) != TYPE_DICTIONARY or potion.size() != 3 or typeof(potion.get("instance_id")) != TYPE_STRING or typeof(potion.get("id")) != TYPE_STRING or typeof(potion.get("rarity")) != TYPE_STRING: return "Invalid carried potion."
		if not ENTRIES.has(potion.id) or potion.rarity not in ENTRIES[potion.id].rarities: return "Invalid carried potion type or rarity."
		var prefix: String = phase.run_id + "/instance/"
		var suffix: String = potion.instance_id.trim_prefix(prefix)
		if not potion.instance_id.begins_with(prefix) or not suffix.is_valid_int() or suffix != str(int(suffix)) or int(suffix) < 1 or int(suffix) >= phase.next_instance or seen.has(potion.instance_id): return "Invalid or duplicate potion ownership."
		seen[potion.instance_id] = true
	return ""
