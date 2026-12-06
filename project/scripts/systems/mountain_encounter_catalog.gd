extends RefCounted

const BASE_DURATION_MS := 60000
const BACKGROUNDS := {
	"boarceratops": "mountain_road.jpg", "gormac": "Bridge.jpg",
	"ezmerelda": "magic_forest.jpg", "yeti_chieftain": "mountain_pass.jpg",
	"mysterious_hermit": "shack.jpg", "pumacorn": "tundra.jpg",
	"banshee_harpee": "cliffs.jpg", "finale": "ice_cave.jpg",
}
const LOWER_ENCOUNTERS := {
	"boarceratops": {"display_name": "Boarceratops", "hp": 100000,
		"armor": 600, "block": 60.0, "poison_resistance": 9.0 / 14.0, "absorb": 60.0},
	"gormac": {"display_name": "Gormac", "hp": 150000,
		"armor": 1200, "block": 90.0, "poison_resistance": 0.35, "absorb": 40.0,
		"crit_negation": 0.4, "dodge_chance": 0.15, "interrupt_skip_count": 1, "stun_duration_ms": 750},
	"ezmerelda": {"display_name": "Ezmerelda", "hp": 150000,
		"armor": 100, "block": 20.0, "poison_resistance": 0.8, "absorb": 100.0,
		"dodge_chance": 0.1, "suppress": 1.0, "cleanse_threshold": 10},
	"yeti_chieftain": {"display_name": "Yeti Chieftain", "hp": 150000,
		"armor": 400, "block": 30.0, "poison_resistance": 0.6, "absorb": 30.0,
		"slow": 1.0, "suppress": 1.0},
}
const UPPER_ENCOUNTERS := {
	"mysterious_hermit": {"display_name": "Mysterious Hermit",
		"round_hp": [400000, 600000]},
	"pumacorn": {"display_name": "Pumacorn",
		"round_hp": [120000, 140000]},
	"banshee_harpee": {"display_name": "Banshee Harpee",
		"round_hp": [480000, 540000], "armor": 200, "poison_resistance": 0.5},
}
const WHITE_DRAGON := {"display_name": "White Dragon", "hp": 240000,
	"armor": 800, "poison_resistance": 2.0 / 3.0}
const FINALE_ROUNDS := [
	{"display_name": "Ice Queen", "hp": 192000, "armor": 400, "poison_resistance": 0.6},
	WHITE_DRAGON,
	WHITE_DRAGON,
]


static func is_playable(encounter_id: String) -> bool:
	return encounter_id == "finale" or LOWER_ENCOUNTERS.has(encounter_id) or UPPER_ENCOUNTERS.has(encounter_id)


static func monster(encounter_id: String, round_number: int = 1, signature: Dictionary = {}, finale_entry: Dictionary = {}) -> Monster:
	if round_number < 1: return null
	var profile: Dictionary
	var round_hp: Array
	if encounter_id == "finale":
		if round_number > FINALE_ROUNDS.size(): return null
		profile = FINALE_ROUNDS[round_number - 1]
	else:
		profile = LOWER_ENCOUNTERS.get(encounter_id, UPPER_ENCOUNTERS.get(encounter_id, {}))
		round_hp = profile.get("round_hp", [])
		if profile.is_empty() or round_number > maxi(1, round_hp.size()): return null
	var target := Monster.new()
	target.id = encounter_id
	target.combat_role = "boss"
	for property in profile:
		if property == "round_hp":
			target.hp = round_hp[round_number - 1]
		else:
			target.set(property, profile[property])
	if encounter_id == "finale" and "glowing_mushroom" in finale_entry.get("selected_offerings", []):
		target.hp = roundi(target.hp * 2.5)
		target.armor = roundi(target.armor * 0.75)
		target.poison_resistance *= 0.75
	if encounter_id == "pumacorn":
		if round_number == 1:
			target.dodge_chance = 0.3
		else:
			var dodges: int = signature.get("pumacorn_dodges", 0)
			target.armor = dodges * 20
			target.poison_resistance = minf(0.9, dodges * 0.01)
	return target
