extends RefCounted
## Quotes are read-only. Apply an outcome only to a detached owned item.

const Ranges = preload("res://scripts/systems/item_modification_catalog.gd")
const REROLL := "reroll"
const FORGE := "forge"
const PREFERRED_PERCENT := 80
const MAX_FEE := 9223372036854775807
const REROLL_FEES := {
	GearItem.Tier.BASIC: 35,
	GearItem.Tier.MASTER: 55,
	GearItem.Tier.EPIC: 75,
	GearItem.Tier.CURSED: 75,
	GearItem.Tier.UNIQUE: 110,
}
const FORGE_FEES := {
	GearItem.Tier.BASIC: 90,
	GearItem.Tier.MASTER: 130,
	GearItem.Tier.EPIC: 170,
	GearItem.Tier.CURSED: 170,
	GearItem.Tier.CHAOS: 220,
	GearItem.Tier.UNIQUE: 265,
	GearItem.Tier.LEGENDARY: 350,
}


static func blocked(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "fee": 0, "targets": []}


## Returns zero for an unsupported or unrepresentable price.
static func reroll_fee(tier: int, reroll_count: int) -> int:
	var fee: int = REROLL_FEES.get(tier, 0)
	if fee == 0 or reroll_count < 0 or reroll_count >= 64:
		return 0
	if reroll_count == 0:
		return fee >> 1
	var shift := reroll_count - 1
	if fee > (MAX_FEE >> shift):
		return 0
	return fee << shift


static func quote(item: GearItem, action: String, slot_token: String, gold: int) -> Dictionary:
	if action not in [REROLL, FORGE]:
		return blocked("Unknown Blacksmith action.")
	if item == null:
		return blocked("Choose an equipped or carried item.")
	if item.forge_locked:
		return blocked("This item is permanently locked after imbuing.")
	var fee: int
	var targets: Array[Dictionary]
	if action == REROLL:
		if not REROLL_FEES.has(item.tier):
			return blocked("This rarity cannot be rerolled.")
		fee = reroll_fee(item.tier, item.successful_rerolls)
		targets = _reroll_targets(item, slot_token)
	else:
		if not FORGE_FEES.has(item.tier):
			return blocked("This rarity cannot be forged.")
		fee = FORGE_FEES[item.tier]
		targets = _forge_targets(item, slot_token)
	var result := {"ok": false, "reason": "", "fee": fee, "targets": targets}
	var chosen := false
	for target in targets:
		if target.slot_token == slot_token and target.probability > 0.0:
			chosen = true
			break
	if fee == 0:
		result.reason = "The next reroll fee is too large."
	elif targets.is_empty():
		result.reason = "This item has no eligible stat slots."
	elif slot_token == "":
		result.reason = "Choose a stat slot."
	elif not chosen:
		result.reason = "That stat slot is unavailable for this action."
	elif gold < fee:
		result.reason = "You need more gold for this action."
	else:
		result.ok = true
	return result


static func _reroll_targets(item: GearItem, slot_token: String) -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for modifier in item.affixes:
		if modifier.slot_token.is_empty() or (item.selected_affix_slot != "" and modifier.slot_token != item.selected_affix_slot):
			continue
		var spec := _reroll_spec(item, modifier)
		if spec.is_empty():
			continue
		var pool := GearGenerator._pool_for_roll_spec(item.slot, spec)
		if GearGenerator._eligible_stat_ids_from_pool(pool, _other_stat_ids(item, modifier)).is_empty():
			continue
		var target := {"slot_token": modifier.slot_token, "probability": 0.0, "harmful": modifier.is_drawback}
		if modifier.slot_token == slot_token:
			target.probability = 1.0
			return [target]
		targets.append(target)
	return targets


static func _reroll_spec(item: GearItem, modifier: StatModifier) -> Dictionary:
	if modifier.operation != StatModifier.OperationType.ADD or Ranges.original_range(item, modifier).is_empty():
		return {}
	if item.tier == GearItem.Tier.CURSED and modifier.category == Ranges.DRAWBACK and modifier.is_drawback:
		return GearGenerator._roll_spec(StatCatalog.CATEGORY_BASIC, true)
	if not modifier.is_drawback:
		match modifier.category:
			Ranges.BASIC:
				return GearGenerator._roll_spec(StatCatalog.CATEGORY_BASIC)
			Ranges.RARE:
				return GearGenerator._roll_spec(StatCatalog.CATEGORY_RARE)
	return {}


static func _other_stat_ids(item: GearItem, selected: StatModifier) -> Dictionary:
	var used := {}
	for modifier in item.affixes:
		if modifier != selected:
			used[StatCatalog.canonical_id_for_modifier(modifier)] = true
	return used


static func _forge_targets(item: GearItem, slot_token: String) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var preferred: Dictionary = {}
	for modifier in item.affixes:
		if modifier.slot_token.is_empty() or Ranges.original_range(item, modifier).is_empty():
			continue
		var bounds := Ranges.forge_range_for(item, modifier)
		if bounds.is_empty():
			continue
		var harmful: bool = bounds.max < 0.0
		if not harmful and modifier.original_roll <= 0.0:
			continue
		var target := {"slot_token": modifier.slot_token, "probability": 0.0, "harmful": harmful}
		candidates.append(target)
		if not harmful and modifier.slot_token == slot_token:
			preferred = target
	if preferred.is_empty():
		var choices: Array[Dictionary] = []
		for target in candidates:
			if not target.harmful:
				choices.append(target)
		return choices
	if candidates.size() == 1:
		preferred.probability = 1.0
	else:
		var preferred_odds := PREFERRED_PERCENT / 100.0
		for target in candidates:
			target.probability = preferred_odds if target == preferred else (1.0 - preferred_odds) / (candidates.size() - 1)
	return candidates


static func apply(item: GearItem, action: String, slot_token: String, offer: Dictionary, adventure_seed: int) -> bool:
	# Within a run an item is identified by its allocation number. The random
	# run ID identifies save ownership and must not change a seeded outcome.
	var instance_number := item.instance_id.get_slice("/", 2)
	var rng := RunRng.rng_for_context(adventure_seed, "blacksmith_" + action, [instance_number, item.successful_rerolls])
	if action == REROLL:
		return _apply_reroll(item, slot_token, rng)
	return _apply_forge(item, slot_token, offer.targets, rng)


static func _apply_reroll(item: GearItem, slot_token: String, rng: RandomNumberGenerator) -> bool:
	for index in item.affixes.size():
		var current := item.affixes[index]
		if current.slot_token != slot_token:
			continue
		var spec := _reroll_spec(item, current)
		if spec.is_empty():
			return false
		var pool := GearGenerator._pool_for_roll_spec(item.slot, spec)
		var stat_id := GearGenerator._pick_stat_id_from_pool(pool, _other_stat_ids(item, current), rng)
		if stat_id == "":
			return false
		var roll := GearGenerator._make_modifier_from_stat_id(stat_id, spec.category, spec.is_drawback,
			item.tier, item.slot, rng, item.generation_value_scale, item.generation_contract_depth)
		if not roll.ok:
			return false
		var replacement: StatModifier = roll.modifier
		var bounds := Ranges.generated_original_range(item, replacement)
		if not Ranges.contains(bounds, replacement.value):
			return false
		replacement.slot_token = current.slot_token
		replacement.original_roll = replacement.value
		replacement.range_id = bounds.id
		replacement.range_revision = Ranges.REVISION
		item.affixes[index] = replacement
		item.selected_affix_slot = slot_token
		item.successful_rerolls += 1
		return true
	return false


static func _apply_forge(item: GearItem, slot_token: String, targets: Array, rng: RandomNumberGenerator) -> bool:
	var result_token := slot_token
	if targets.size() > 1 and rng.randi_range(1, 100) > PREFERRED_PERCENT:
		var alternatives: Array[String] = []
		for target in targets:
			if target.slot_token != slot_token:
				alternatives.append(target.slot_token)
		result_token = alternatives[rng.randi_range(0, alternatives.size() - 1)]
	for modifier in item.affixes:
		if modifier.slot_token != result_token:
			continue
		var bounds := Ranges.forge_range_for(item, modifier, false, true)
		if bounds.is_empty():
			return false
		var units := 1 if bounds.step == 1.0 else 100
		modifier.forge_component = float(rng.randi_range(roundi(bounds.min * units), roundi(bounds.max * units))) / units
		modifier.value = modifier.original_roll + modifier.forge_component
		modifier.forge_range_id = bounds.id
		item.forged_affix_slot = result_token
		item.forge_locked = true
		return true
	return false
