class_name ItemModificationCatalog
extends RefCounted
## Legal component ranges for Adventure gear. A range's upper endpoint is
## always the best roll, including the least harmful roll of a drawback.

const REVISION := 1
const BASELINE_ID := "baseline"
const CONVERTED_ORIGINAL := "converted_roll:"
const CONVERTED_FORGE := "converted_forge:"
const DOUBLED_FORGE := "doubled_"
const BASIC := StatModifier.StatCategory.BASIC
const RARE := StatModifier.StatCategory.RARE
const SPECIAL := StatModifier.StatCategory.SPECIAL
const DRAWBACK := StatModifier.StatCategory.DRAWBACK

## Tuning data in raw stat units. Damage has additional slot-specific bounds.
const FORGE_MAGNITUDES := {
	StatCatalog.PERCENT_PHYSICAL_DAMAGE: [0.05, 0.10],
	StatCatalog.PERCENT_ELEMENTAL_DAMAGE: [0.05, 0.10],
	StatCatalog.INCREASED_ATTACK_SPEED: [0.02, 0.05],
	StatCatalog.CRIT_CHANCE: [0.01, 0.02],
	StatCatalog.CRIT_DAMAGE: [0.10, 0.20],
	StatCatalog.INCREASED_ALL_STACKS: [1.0, 1.0],
	StatCatalog.SHRED_VALUE: [1.0, 2.0],
	StatCatalog.INCREASED_GOLD: [0.05, 0.10],
	StatCatalog.SHOP_DISCOUNT: [0.02, 0.05],
	StatCatalog.INCREASED_MAGIC_FIND: [0.02, 0.05],
	StatCatalog.CHANCE_TO_SHRED: [0.01, 0.02],
	StatCatalog.CHANCE_TO_DECAY: [0.01, 0.02],
	StatCatalog.CHANCE_FOR_RETRIGGER: [0.01, 0.02],
	StatCatalog.CRIT_APPLIES_ELEMENT: [0.02, 0.04],
	StatCatalog.CRIT_APPLIES_PENETRATION: [0.02, 0.04],
	StatCatalog.CRIT_APPLIES_POTENCY: [0.02, 0.04],
	StatCatalog.COOLDOWN_REDUCTION: [0.01, 0.02],
	StatCatalog.INCREASED_BUFF_DURATION: [0.02, 0.05],
}

## Catalog normal affixes outside the procedural slot/category range table.
const AUTHORED_FORGE_EXCEPTIONS := {
	GearItem.SlotType.WEAPON: {
		BASIC: [StatCatalog.CRIT_CHANCE, StatCatalog.INCREASED_ATTACK_SPEED,
			StatCatalog.INCREASED_ALL_STACKS, StatCatalog.SHRED_VALUE],
		RARE: [StatCatalog.CRIT_APPLIES_ELEMENT],
	},
	GearItem.SlotType.HELM: {
		RARE: [StatCatalog.CHANCE_FOR_RETRIGGER, StatCatalog.INCREASED_BUFF_DURATION],
	},
	GearItem.SlotType.TRINKET: {RARE: [StatCatalog.COOLDOWN_REDUCTION]},
	GearItem.SlotType.CHARM: {BASIC: [StatCatalog.BASE_DAMAGE]},
	GearItem.SlotType.LEGS: {BASIC: [StatCatalog.SHOP_DISCOUNT]},
	GearItem.SlotType.HANDS: {
		BASIC: [StatCatalog.INCREASED_ATTACK_SPEED, StatCatalog.COOLDOWN_REDUCTION,
			StatCatalog.INCREASED_BUFF_DURATION],
	},
}

## Tutorial rewards use generated item IDs with fixed, primary-specific rolls.
const TUTORIAL_RANGES := {
	"reward_choice:tutorial:2": {
		"slot": GearItem.SlotType.HELM,
		"rolls": {StatCatalog.PERCENT_ELEMENTAL_DAMAGE: 0.30,
			StatCatalog.PERCENT_PHYSICAL_DAMAGE: 0.23, StatCatalog.INCREASED_ALL_STACKS: 2.0,
			StatCatalog.CRIT_CHANCE: 0.04},
	},
	"reward_choice:tutorial:3": {
		"slot": GearItem.SlotType.ARMOR,
		"rolls": {StatCatalog.INCREASED_ALL_STACKS: 2.0,
			StatCatalog.PERCENT_ELEMENTAL_DAMAGE: 0.35, StatCatalog.CRIT_CHANCE: 0.03,
			StatCatalog.INCREASED_GOLD: 0.25},
	},
}

static var _authored_definitions: Dictionary = {}


static func initialize_original_range(item: GearItem, modifier: StatModifier) -> void:
	if modifier.range_id != BASELINE_ID:
		return
	var range := _authored_original_range(item, modifier)
	var fixed_tutorial := item.tier == GearItem.Tier.BASIC and TUTORIAL_RANGES.has(item.source_context)
	if range.is_empty() and not fixed_tutorial:
		range = generated_original_range(item, modifier)
	if not range.is_empty():
		modifier.range_revision = REVISION
		modifier.range_id = range.id


static func original_range(item: GearItem, modifier: StatModifier) -> Dictionary:
	if modifier.range_revision != REVISION:
		return {}
	var range: Dictionary
	if modifier.range_id.begins_with("authored:") or modifier.range_id.begins_with("tutorial:"):
		range = _authored_original_range(item, modifier)
	else:
		range = generated_original_range(item, modifier, modifier.range_id.begins_with(CONVERTED_ORIGINAL))
	return range if range.get("id", "") == modifier.range_id else {}


## Computes the range to install after a procedural roll or Chaos conversion.
## The generation tables and scaling formula below are the revision 1 source.
## Preserve these bounds if generation tuning moves to a new revision.
static func generated_original_range(item: GearItem, modifier: StatModifier, sign_converted: bool = false) -> Dictionary:
	if item.source_kind != GearItem.SourceKind.GENERATED and not _is_lucky_coin(item):
		return {}
	if item.tier not in [GearItem.Tier.BASIC, GearItem.Tier.MASTER, GearItem.Tier.EPIC,
			GearItem.Tier.CURSED, GearItem.Tier.CHAOS, GearItem.Tier.UNIQUE]:
		return {}
	if not is_finite(item.generation_value_scale) or item.generation_value_scale <= 0.0:
		return {}
	if modifier.operation != StatModifier.OperationType.ADD:
		return {}
	var stat_id := StatCatalog.canonicalize_stat_id(modifier.stat_id)
	if not StatCatalog.has_stat(stat_id) or modifier.stat != GearGenerator._legacy_stat_for_stat_id(stat_id):
		return {}
	var category := _range_category(item, modifier, sign_converted)
	var prefix := CONVERTED_ORIGINAL if sign_converted else "roll:"
	var id := "%s%d:%s" % [prefix, item.tier, _key(item.slot, category, stat_id)]
	if category == SPECIAL and item.tier == GearItem.Tier.UNIQUE and StatCatalog.is_binary(stat_id):
		if StatCatalog.is_stat_valid_for_slot(item.slot, StatCatalog.CATEGORY_SPECIAL, stat_id):
			return _range(id, GearGenerator.PLACEHOLDER_BINARY_VALUE, GearGenerator.PLACEHOLDER_BINARY_VALUE, 0.0)
		return {}
	var drawback := category == DRAWBACK
	if category not in [BASIC, RARE, DRAWBACK] or (drawback and not StatCatalog.is_drawback_allowed(stat_id)):
		return {}
	if category == RARE and item.tier in [GearItem.Tier.BASIC, GearItem.Tier.MASTER]:
		return {}
	var raw := _procedural_bounds(item.slot, category, stat_id)
	var step := _step(stat_id)
	if raw.is_empty() or step <= 0.0:
		return {}
	var first := _scaled_endpoint(item, stat_id, float(raw[0]), drawback)
	var last := _scaled_endpoint(item, stat_id, float(raw[1]), drawback)
	if not is_finite(first) or not is_finite(last):
		return {}
	if sign_converted:
		first = -first
		last = -last
	return _range(id, minf(first, last), maxf(first, last), step)


static func forge_range(item: GearItem, modifier: StatModifier) -> Dictionary:
	if modifier.range_revision != REVISION or modifier.forge_range_id.is_empty():
		return {}
	var sign_converted := modifier.range_id.begins_with(CONVERTED_ORIGINAL)
	var range := forge_range_for(item, modifier, sign_converted, modifier.forge_range_id.begins_with(DOUBLED_FORGE))
	return range if range.get("id", "") == modifier.forge_range_id else {}


## Provides bonus bounds for eligible stat identities. The Blacksmith must
## separately require a beneficial preferred target and enforce the forge lock.
static func forge_range_for(item: GearItem, modifier: StatModifier, sign_converted: bool = false, doubled_bonus: bool = false) -> Dictionary:
	if item.tier == GearItem.Tier.CRUDE or modifier.operation != StatModifier.OperationType.ADD:
		return {}
	sign_converted = sign_converted or modifier.range_id.begins_with(CONVERTED_ORIGINAL)
	var category := _range_category(item, modifier, sign_converted)
	var drawback := category == DRAWBACK
	if category not in [BASIC, RARE, DRAWBACK] or (drawback and item.tier != GearItem.Tier.CHAOS):
		return {}
	var stat_id := StatCatalog.canonical_id_for_modifier(modifier)
	if drawback and not StatCatalog.is_drawback_allowed(stat_id):
		return {}
	var slot := item.slot
	if _procedural_bounds(slot, category, stat_id).is_empty():
		var exceptions: Dictionary = AUTHORED_FORGE_EXCEPTIONS.get(slot, {})
		if stat_id not in exceptions.get(category, []) or _authored_original_range(item, modifier).is_empty():
			return {}
	var magnitude: Array = FORGE_MAGNITUDES.get(stat_id, [])
	match stat_id:
		StatCatalog.BASE_DAMAGE:
			magnitude = [1.0, 3.0] if slot == GearItem.SlotType.TRINKET else [1.0, 2.0]
		StatCatalog.BASE_ELEMENTAL_DAMAGE:
			magnitude = [1.0, 3.0] if slot in [GearItem.SlotType.HELM, GearItem.SlotType.TRINKET, GearItem.SlotType.CHARM] else [1.0, 2.0]
		StatCatalog.INCREASED_GOLD:
			if category == RARE:
				magnitude = [0.10, 0.20]
	if magnitude.is_empty():
		return {}
	var prefix := CONVERTED_FORGE if sign_converted else "forge:"
	var id := prefix + _key(slot, BASIC if drawback else category, stat_id)
	if drawback and not sign_converted:
		return _range("negative_" + id, -float(magnitude[1]), -float(magnitude[0]), _step(stat_id))
	if doubled_bonus:
		return _range(DOUBLED_FORGE + id, 2.0 * float(magnitude[0]), 2.0 * float(magnitude[1]), _step(stat_id))
	return _range(id, float(magnitude[0]), float(magnitude[1]), _step(stat_id))


static func contains(range: Dictionary, value: float) -> bool:
	if range.is_empty() or not is_finite(value):
		return false
	# A saved value and its authored source have the same double precision.
	# Use only a small tolerance for discrete decimal arithmetic.
	var step: float = range.step
	if step == 0.0:
		return absf(value - float(range.min)) <= 1e-14 * maxf(1.0, absf(float(range.min)))
	const EPSILON := 0.000000001
	if value < float(range.min) - EPSILON or value > float(range.max) + EPSILON:
		return false
	var rounded := roundf(value) if step == 1.0 else roundf(value * 100.0) / 100.0
	return absf(value - rounded) <= EPSILON


static func _authored_original_range(item: GearItem, modifier: StatModifier) -> Dictionary:
	var stat_id := StatCatalog.canonical_id_for_modifier(modifier)
	var key := _key(item.slot, modifier.category, stat_id)
	if TUTORIAL_RANGES.has(item.source_context):
		var spec: Dictionary = TUTORIAL_RANGES[item.source_context]
		if item.source_kind == GearItem.SourceKind.GENERATED and item.slot == spec.slot \
				and item.tier == GearItem.Tier.BASIC and modifier.category == BASIC \
				and modifier.operation == StatModifier.OperationType.ADD and not modifier.is_drawback \
				and spec.rolls.has(stat_id) \
				and _canonical_projection_matches(modifier, stat_id):
			var value: float = spec.rolls[stat_id]
			return _range("tutorial:%s:%s" % [item.source_context, key], value, value, 0.0)
		return {}
	if item.definition_revision != 1 or item.source_kind == GearItem.SourceKind.GENERATED:
		return {}
	var definition := _authored_definition(item.id)
	if definition == null or item.slot != definition.slot or item.tier != definition.tier \
			or item.source_kind != definition.source_kind or item.legendary_effect_id != definition.legendary_effect_id:
		return {}
	for authored in definition.affixes:
		if modifier.category == authored.category and modifier.operation == authored.operation \
				and modifier.is_drawback == authored.is_drawback and modifier.stat == authored.stat \
				and stat_id == StatCatalog.canonical_id_for_modifier(authored) \
				and StatCatalog.canonicalize_stat_id(modifier.stat_id) in ["", stat_id] \
				and (authored.stat_id.is_empty() or not modifier.stat_id.strip_edges().is_empty()):
			return _range("authored:%s:%s" % [item.id, key], authored.value, authored.value, 0.0)
	return {}


static func _authored_definition(id: String) -> GearItem:
	if _authored_definitions.is_empty():
		var definitions := LegendaryCatalog.all_items()
		definitions.append(load("res://data/gear/crude_dagger.tres") as GearItem)
		definitions.append(load("res://data/gear/lucky_coin.tres") as GearItem)
		definitions.append(load("res://data/gear/placeholder_dagger.tres") as GearItem)
		for definition in definitions:
			if definition != null:
				_authored_definitions[definition.id] = definition
	return _authored_definitions.get(id) as GearItem


static func _is_lucky_coin(item: GearItem) -> bool:
	return item.id == "gear.lucky_coin" and item.source_kind == GearItem.SourceKind.FIXED \
		and item.slot == GearItem.SlotType.TRINKET \
		and item.tier in [GearItem.Tier.BASIC, GearItem.Tier.MASTER, GearItem.Tier.EPIC]


static func _canonical_projection_matches(modifier: StatModifier, stat_id: String) -> bool:
	return StatCatalog.canonicalize_stat_id(modifier.stat_id) == stat_id \
		and modifier.stat == GearGenerator._legacy_stat_for_stat_id(stat_id)


static func _range_category(item: GearItem, modifier: StatModifier, sign_converted: bool) -> int:
	var is_drawback_slot := modifier.category == DRAWBACK and modifier.is_drawback
	if sign_converted:
		# The new ID preserves the earlier drawback even after marking the slot beneficial.
		if item.tier == GearItem.Tier.CHAOS and (is_drawback_slot or (modifier.category == BASIC and not modifier.is_drawback)):
			return DRAWBACK
		return -1
	if modifier.is_drawback or modifier.category == DRAWBACK:
		return DRAWBACK if is_drawback_slot and item.tier in [GearItem.Tier.CURSED, GearItem.Tier.CHAOS] else -1
	return modifier.category


static func _procedural_bounds(slot: int, category: int, stat_id: String) -> Array:
	# These authored category-specific tables enumerate revision 1 range keys.
	# An affix's current selection weight is unrelated to saved range validity.
	var category_key := StatCatalog.CATEGORY_RARE if category == RARE else StatCatalog.CATEGORY_BASIC
	var slots: Dictionary = StatCatalog.CATEGORY_SLOT_VALUE_RANGES[category_key]
	var slot_ranges: Dictionary = slots.get(slot, {})
	return slot_ranges.get(stat_id, [])


static func _scaled_endpoint(item: GearItem, stat_id: String, value: float, is_drawback: bool) -> float:
	value *= GearGenerator._rarity_value_multiplier(item.tier, is_drawback)
	value *= item.generation_value_scale
	value *= GearGenerator._contract_depth_value_scale(item.generation_contract_depth)
	return GearGenerator._round_value_for_stat_id(stat_id, value, is_drawback)


static func _step(stat_id: String) -> float:
	match StatCatalog.value_kind_for(stat_id):
		StatCatalog.VALUE_PERCENT, StatCatalog.VALUE_CHANCE:
			return 0.01
		StatCatalog.VALUE_FLAT, StatCatalog.VALUE_STACKS:
			return 1.0
	return 0.0


static func _key(slot: int, category: int, stat_id: String) -> String:
	return "%d:%d:%s" % [slot, category, stat_id]


static func _range(id: String, minimum: float, maximum: float, step: float) -> Dictionary:
	return {"id": id, "min": minimum, "max": maximum, "step": step}
