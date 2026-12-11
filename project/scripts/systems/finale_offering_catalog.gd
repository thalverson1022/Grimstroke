extends RefCounted
## Player-facing rules for the locked finale offerings.

const MOUNTAIN = preload("res://scripts/systems/mountain_adventure_state.gd")
const KISS := "chilling_kiss"
const POOL := "boiling_pool"
const BERRIES := "mysterious_berries"
const MIRROR := MOUNTAIN.MIRROR
const POEM := "cryptic_poem"
const SONG := "haunting_song"
const CARD_ART_PATH := "res://assets/combat_ui_icons/offerings/offering_card_art.png"
const CARD_ART_COLUMNS := 3
const CARD_ART_ORDER := [MOUNTAIN.VIAL, "glowing_mushroom", KISS, POOL, BERRIES, MIRROR, POEM, MOUNTAIN.CROWN, SONG]
static var _icon_cache: Dictionary = {}
static var _card_art_cache: Dictionary = {}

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

const CHOICE_LABELS := {
	MOUNTAIN.VIAL: "Drink the Frozen Vial",
	"glowing_mushroom": "Eat the Glowing Mushroom",
	KISS: "Receive a Chilling Kiss",
	POOL: "Dip your weapon in the Boiling Pool",
	BERRIES: "Eat the Mysterious Berries",
	MIRROR: "Gaze into the Frosted Mirror",
	POEM: "Read the Cryptic Poem",
	MOUNTAIN.CROWN: "Put on the Frozen Crown",
	SONG: "Sing the Haunting Song",
}

const HOVER_EFFECTS := {
	"glowing_mushroom": "Consuming the mushroom decreases the enemy’s armor and resistance by 25% and raises its maximum health to 250% of normal.",
	KISS: "Receiving the kiss grants the enemy regeneration. After 0.5 sec without taking damage, the enemy heals for 3% of its maximum health per second.",
	MIRROR: "Gazing into the frosted mirror causes a Legendary item of your choice to lose its Legendary effect.",
	BERRIES: "Consuming the berries fixes your attack speed bonus at 0%.",
	POEM: "Reading the poem halves the stacks you gain or apply.",
	SONG: "Singing the song locks skills with cooldowns after use for the rest of the round.",
	MOUNTAIN.CROWN: "After each damaging critical hit, the enemy gains +1 Block and +1 Absorb.",
	MOUNTAIN.VIAL: "Each damaging physical retrigger or Poison tick grants 0.1% damage reduction against its own damage type.",
	POOL: "Submerging your weapon disables its stat bonuses. Its native damage and Legendary effect stay active.",
}


static func offering_name(offering_id: String) -> String:
	return NAMES.get(offering_id, "")

static func offering_art(offering_id: String) -> Texture2D:
	if _card_art_cache.is_empty():
		_load_card_art()
	var art: Texture2D = _card_art_cache.get(offering_id)
	return art if art != null else offering_icon(offering_id)


static func _load_card_art() -> void:
	# Use the source PNG in a project checkout before any editor import has run.
	var sheet := Image.new()
	if FileAccess.file_exists(CARD_ART_PATH):
		sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(CARD_ART_PATH))
	if sheet.is_empty() and ResourceLoader.exists(CARD_ART_PATH):
		var imported := load(CARD_ART_PATH) as Texture2D
		if imported != null: sheet = imported.get_image()
	if sheet == null or sheet.is_empty(): return
	@warning_ignore("integer_division")
	var cell := sheet.get_size() / CARD_ART_COLUMNS
	for index in CARD_ART_ORDER.size():
		@warning_ignore("integer_division")
		var position := Vector2i(index % CARD_ART_COLUMNS, index / CARD_ART_COLUMNS) * cell
		_card_art_cache[CARD_ART_ORDER[index]] = ImageTexture.create_from_image(sheet.get_region(Rect2i(position, cell)))


static func offering_icon(offering_id: String) -> Texture2D:
	if _icon_cache.has(offering_id):
		return _icon_cache[offering_id]
	var filename := "glowing_berries" if offering_id == BERRIES else offering_id
	var path := "res://assets/combat_ui_icons/offerings/%s.png" % filename
	var texture: Texture2D
	if FileAccess.file_exists(path):
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null and not image.is_empty():
			texture = ImageTexture.create_from_image(image)
	elif ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	if texture != null:
		_icon_cache[offering_id] = texture
	return texture
