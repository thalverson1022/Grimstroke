extends RefCounted
## Player-facing rules for the locked finale offerings.

const MOUNTAIN = preload("res://scripts/systems/mountain_adventure_state.gd")
const KISS := "chilling_kiss"
const POOL := "boiling_pool"
const BERRIES := "mysterious_berries"
const MIRROR := MOUNTAIN.MIRROR
const POEM := "cryptic_poem"
const SONG := "haunting_song"

const NAMES := {
	MOUNTAIN.VIAL: "Frozen Vial",
	"glowing_mushroom": "Glowing Mushroom",
	KISS: "Chilling Kiss",
	POOL: "Boiling Pool",
	BERRIES: "Mysterious Berries",
	MIRROR: "Frosted Mirror",
	POEM: "Cryptic Poem",
	MOUNTAIN.CROWN: "Frozen Crown",
	SONG: "Haunting Song",
}

const RULES := {
	MOUNTAIN.VIAL: "Each damaging retrigger of an originally physical skill adds 0.1 percentage points of physical damage reduction. Each damaging Poison tick adds 0.1 percentage points of elemental damage reduction. Both counters carry forward. Reduction applies to later damage after mitigation, based on original damage type. At 100%, that damage type deals zero and stops adding stacks.",
	"glowing_mushroom": "Each form starts at 2.5× its normal maximum HP and 75% of its normal armor and resistance. Apply these multipliers once per form before defense debuffs. Block and absorb keep their normal starting values.",
	KISS: "After 0.5 seconds without taking positive damage, the enemy regenerates 3% of its modified maximum HP per second. Any positive damage restarts the delay. Healing stops at full HP or defeat.",
	POOL: "Disable all weapon affixes, including Basic, Rare, Unique, negative stats and attached forge bonuses. Native weapon damage and the Legendary effect stay active. The same rule applies to replacement weapons.",
	BERRIES: "Set final increased attack speed to exactly 0%, including bonuses, penalties and the speed input for Poison cadence. Slow, independent tick-rate changes, Fancy Footwork, Bejeweled, cooldown reduction and retriggers still work.",
	MIRROR: "Suppress one owned Legendary item's entire Legendary effect, including granted skills, skill changes, triggers and drawbacks. Keep the item, its stats and native damage. Replacement gear, Cathedral bonuses and other independent sources still work. Choose from equipped and backpack items.",
	POEM: "After ordinary bonuses, halve player-generated status and buff stack applications and finite stack caps, rounding up. Uncapped effects stay uncapped. Consumption costs, one-use charges and finale counters stay unchanged.",
	MOUNTAIN.CROWN: "After each damaging critical event, including retriggers and Poison ticks, the enemy gains +1 block and +1 absorb. Gains carry forward and continue accumulating under suppression. Add gains to base defenses before percentage reductions, suppression and flat reductions.",
	SONG: "A skill with a native cooldown locks for the round when it starts a cooldown. Skills with zero native cooldown and free retriggers still work. Cooldown recovery and sequence changes cannot clear the lock. Each skill's use resets next round.",
}


static func offering_name(offering_id: String) -> String:
	return NAMES.get(offering_id, "")
