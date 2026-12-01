extends RefCounted
## Shared player-facing limits for the manually configured dummy.
const MIN_SECONDS := 1
const MAX_SECONDS := 120
const DEFAULT_HEALTH := 100
const MAX_HEALTH := 1000000
const DEFENSES := {
	"armor": ["Armor", 999, 1, true],
	"block": ["Block", 100, 1, false],
	"dodge_chance": ["Dodge %", 100, 1, true],
	"crit_negation": ["Crit Negate %", 100, 1, true],
	"poison_resistance": ["Resist %", 100, 1, true],
	"absorb": ["Absorb", 100, 1, false],
	"suppress": ["Suppress %", 100, 1, true],
	"slow": ["Slow %", 100, 1, true],
	"cleanse_threshold": ["Cleanse", 20, 1, true],
	"stun_duration_ms": ["Stun ms", 5000, 50, true],
	"interrupt_skip_count": ["Interrupt", 5, 1, true],
}
const PERCENT_FIELDS := ["poison_resistance", "dodge_chance", "crit_negation", "suppress", "slow"]

static func make_dummy(defenses: Dictionary) -> Monster:
	var dummy := Monster.new()
	dummy.display_name = "Training Dummy"
	var health: Variant = defenses.get("hp", DEFAULT_HEALTH)
	if typeof(health) != TYPE_INT or health < 1 or health > MAX_HEALTH: return null
	dummy.hp = health
	for field in defenses:
		if field == "hp": continue
		if not DEFENSES.has(field): return null
		var value: Variant = defenses[field]
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
			return null
		var limits: Array = DEFENSES[field]
		var cap: float = 1.0 if field in PERCENT_FIELDS else float(limits[1])
		if value < 0 or value > cap: return null
		if limits[3] and field not in PERCENT_FIELDS:
			if value != int(value) or int(value) % int(limits[2]) != 0: return null
			dummy.set(field, int(value))
		else:
			dummy.set(field, float(value))
	return dummy
