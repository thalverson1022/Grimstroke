extends RefCounted
## Run-owned relic allowances, presentation and stock selection.
const TITHE_RELIC := "tithe_discount"
const LIMITS := {"backpack": 1, "potion_belt": 2, "gear_offers": 2, "potion_offers": 0, "purchase_discount": 2, "reroll_discount": 2, "maximum_lives": 2, "restore_life": 4, TITHE_RELIC: 2}

static func fresh() -> Dictionary:
	var levels := {}
	for id in LIMITS: levels[id] = 0
	return {"schema": 1, "initialized": false, "levels": levels}

static func state_error(value: Variant) -> String:
	if typeof(value) != TYPE_DICTIONARY or value.size() != 3 or typeof(value.get("schema")) != TYPE_INT or value.schema != 1 or typeof(value.get("initialized")) != TYPE_BOOL or typeof(value.get("levels")) != TYPE_DICTIONARY: return "Invalid town upgrade state."
	var limits := _limits_for(value)
	if value.levels.size() != limits.size(): return "Unknown upgrade catalog."
	for id in limits:
		if typeof(value.levels.get(id)) != TYPE_INT or value.levels[id] < 0 or value.levels[id] > limits[id]: return "Invalid upgrade allowance: " + id
		if not value.initialized and value.levels[id] != 0: return "Uninitialized upgrades."
	return ""

static func _limits_for(state: Dictionary) -> Dictionary:
	var limits := LIMITS.duplicate()
	if not state.levels.has(TITHE_RELIC): limits.erase(TITHE_RELIC)
	return limits

static func gear_count(state: Dictionary) -> int: return 3 + 3 * int(state.levels.gear_offers)
static func potion_count(state: Dictionary) -> int: return 3
static func backpack_capacity(state: Dictionary) -> int: return 3 + 3 * int(state.levels.backpack)
static func potion_capacity(state: Dictionary) -> int: return 1 + int(state.levels.potion_belt)
static func purchase_discount(state: Dictionary) -> float: return 0.05 * int(state.levels.purchase_discount)
static func reroll_price(state: Dictionary, count: int) -> int:
	var extra := int(state.levels.gear_offers) * 3 * count
	# Gear reroll fees are stored in the Adventure's signed 32-bit stock counters.
	return mini(2147483647, _discounted_reroll(state, 5 + 5 * count + _repeated_roll_surcharge(count) + extra))

static func potion_reroll_price(state: Dictionary, count: int) -> int:
	return _discounted_reroll(state, 25 + 20 * count + _repeated_roll_surcharge(count))

@warning_ignore("integer_division")
static func _repeated_roll_surcharge(count: int) -> int:
	return (count * (count - 1) / 2) * 3

static func _discounted_reroll(state: Dictionary, fee: int) -> int:
	return maxi(1, int(floor(fee * (1.0 - 0.1 * state.levels.reroll_discount))))

static func legacy_reroll_price(state: Dictionary, count: int) -> int:
	return maxi(1, int(floor((5.0 + 5.0 * count) * (1.0 - 0.1 * state.levels.reroll_discount))))

static func generate(seed_value: int, cycle: int, run_id: String, state: Dictionary) -> Array:
	var eligible: Array = []
	for id in LIMITS:
		if state.levels[id] < LIMITS[id]: eligible.append(id)
	var rng := RunRng.rng_for_context(seed_value, "town_upgrade_stock", [cycle])
	var offers: Array = []
	while offers.size() < 3 and not eligible.is_empty():
		var index := rng.randi_range(0, eligible.size() - 1)
		var id: String = eligible.pop_at(index)
		offers.append({"offer_id": "%s/upgrade/%d/%d" % [run_id, cycle, offers.size()], "id": id, "level": int(state.levels[id]) + 1, "sold": false})
	return offers

static func stock_error(value: Variant, run_id: String, cycle: int, state: Dictionary, legacy: bool = false) -> String:
	var limits := _limits_for(state)
	if legacy: limits.potion_offers = 2
	if typeof(value) != TYPE_ARRAY or value.size() > 3: return "Invalid upgrade stock count."
	var seen := {}
	for index in value.size():
		var offer: Variant = value[index]
		if typeof(offer) != TYPE_DICTIONARY or offer.size() != 4 or typeof(offer.get("id")) != TYPE_STRING or not limits.has(offer.id) or typeof(offer.get("level")) != TYPE_INT or typeof(offer.get("sold")) != TYPE_BOOL: return "Invalid upgrade offer."
		if offer.get("offer_id") != "%s/upgrade/%d/%d" % [run_id, cycle, index] or seen.has(offer.id): return "Invalid upgrade offer identity."
		seen[offer.id] = true
		if offer.level < 1 or offer.level > limits[offer.id] or offer.level != int(state.levels[offer.id]) + (0 if offer.sold else 1): return "Invalid upgrade offer level."
	if state.initialized:
		var available: int = value.size()
		for id in limits:
			if not seen.has(id) and state.levels[id] < limits[id]: available += 1
		if value.size() != mini(3, available): return "Missing eligible upgrade offers."
	elif not value.is_empty(): return "Uninitialized upgrade stock."
	return ""

# The retired potion_offers zero stays in the state shape for existing M4 saves.
const RELICS := {
	"backpack": [["Bag of Holding", "bag_of_holding", "+3 Backpack slots"]],
	"potion_belt": [["Demonhide Sash", "demonhide_sash", "Potion Belt: 2 slots"], ["Belt of the Giants", "belt_of_the_giants", "Potion Belt: 3 slots"]],
	"gear_offers": [["Silver Guild Coin", "silver_guild_coin", "Shop stock: 6 gear offers"], ["Golden Guild Coin", "golden_guild_coin", "Shop stock: 9 gear offers"]],
	"purchase_discount": [["Sneezing Power", "sneezing_power", "Gear and potion discount: 5%"], ["Hypnotic Dust", "hypnotic_dust", "Gear and potion discount: 10%"]],
	"reroll_discount": [["Burnt Sage", "burnt_sage", "Gear and potion reroll discount: 10%"], ["Mandrake Root", "mandrake_root", "Gear and potion reroll discount: 20%"]],
	"maximum_lives": [["Eagle Feather", "eagle_feather", "+1 maximum life and +1 current life"]],
	"restore_life": [["Blood Ruby", "blood_ruby", "Restore 1 missing life"]],
	TITHE_RELIC: [["The Seraphimiun", "the_seraphimiun", "Tithing cost is halved"], ["The Necronomicon", "the_necronomicon", "Tithing cost is quartered"]]
}
# Rank-one relic prices.
const BASE_PRICES := {"backpack": 150, "potion_belt": 85, "gear_offers": 110, "purchase_discount": 100, "reroll_discount": 100, "maximum_lives": 110, "restore_life": 60, TITHE_RELIC: 110}

static func presentation(id: String, level: int) -> Array:
	return RELICS[id][mini(maxi(0, level - 1), RELICS[id].size() - 1)]

static func icon_path(id: String, level: int) -> String:
	return "res://assets/ui/relics/%s.png" % presentation(id, level)[1]

static var _source_textures: Dictionary = {}

static func icon_texture(id: String, level: int) -> Texture2D:
	var path := icon_path(id, level)
	# A game launch can happen before the editor scans newly copied PNGs.
	# Use the imported texture in normal builds, including exported packs.
	var metadata := ConfigFile.new()
	if metadata.load(path + ".import") == OK:
		var imported_path: String = metadata.get_value("remap", "path", "")
		if not imported_path.is_empty() and FileAccess.file_exists(imported_path):
			return load(path) as Texture2D
	if FileAccess.file_exists(path):
		if not _source_textures.has(path):
			var source := Image.load_from_file(path)
			if source != null and not source.is_empty():
				_source_textures[path] = ImageTexture.create_from_image(source)
		return _source_textures.get(path)
	# Some export formats remap textures without exposing the import sidecar.
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null

static func price(id: String, level: int) -> int:
	return BASE_PRICES[id] * (1 if id == "restore_life" else level)

static func legacy_order(state: Dictionary) -> Array:
	var result: Array = []
	for id in RELICS:
		if state.levels.get(id, 0) > 0: result.append(id)
	return result

static func order_error(order: Variant, state: Dictionary) -> String:
	if typeof(order) != TYPE_ARRAY: return "Invalid relic purchase order."
	var seen := {}
	for id in order:
		if typeof(id) != TYPE_STRING or not RELICS.has(id) or seen.has(id) or state.levels.get(id, 0) == 0: return "Invalid owned relic."
		seen[id] = true
	for id in RELICS:
		if state.levels.get(id, 0) > 0 and not seen.has(id): return "Missing owned relic."
	return ""

static func add_new_relic_to_legacy_stock(offers: Array, state: Dictionary, run_id: String, cycle: int) -> void:
	if state.initialized and offers.size() < 3 and not offers.any(func(offer): return offer.id == TITHE_RELIC):
		offers.append({"offer_id": "%s/upgrade/%d/%d" % [run_id, cycle, offers.size()], "id": TITHE_RELIC, "level": 1, "sold": false})

static func retire_potion_offer(offers: Array, state: Dictionary) -> void:
	var used := {}
	for offer in offers: used[offer.id] = true
	for offer in offers.duplicate():
		if offer.id != "potion_offers": continue
		var replacement := ""
		for id in RELICS:
			if not used.has(id) and state.levels[id] < LIMITS[id]:
				replacement = id
				break
		if replacement == "":
			offers.erase(offer)
			continue
		offer.id = replacement
		offer.level = int(state.levels[replacement]) + 1
		offer.sold = false
		used[replacement] = true
	# Only a removed retired slot can shift indices in an exhausted legacy pool.
	for index in offers.size():
		var identity: String = offers[index].offer_id
		offers[index].offer_id = identity.substr(0, identity.rfind("/") + 1) + str(index)
