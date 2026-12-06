class_name ItemModificationState
extends RefCounted
## Item-schema validation shared by live candidates and untrusted snapshots.
const Catalog = preload("res://scripts/systems/item_modification_catalog.gd")
const ITEM_SCHEMA := 2
const MAX_SLOT_COUNTER := 2147483647

static func allocate_slot(item: GearItem) -> String:
	if item.instance_id == "" or item.next_affix_slot < 0 or item.next_affix_slot >= MAX_SLOT_COUNTER:
		return ""
	var token := item.instance_id + "/affix/" + str(item.next_affix_slot)
	item.next_affix_slot += 1
	return token

## Call on a detached item only; retaining the token prevents a new reroll target.
static func retire_slot(item: GearItem, token: String) -> bool:
	if token == item.forged_affix_slot or item.retired_affix_slots.has(token): return false
	for index in item.affixes.size():
		if item.affixes[index].slot_token == token:
			item.affixes.remove_at(index)
			item.retired_affix_slots.append(token)
			return true
	return false

static func token_valid(token: String, item_id: String, next_slot: int) -> bool:
	if not token.begins_with(item_id + "/affix/"): return false
	var suffix := token.trim_prefix(item_id + "/affix/")
	return suffix.is_valid_int() and suffix == str(int(suffix)) and int(suffix) >= 0 and int(suffix) < next_slot

static func entry_error(entry: Dictionary) -> String:
	if typeof(entry.get("item_schema")) != TYPE_INT or entry.item_schema != ITEM_SCHEMA or typeof(entry.get("definition_revision")) != TYPE_INT or entry.definition_revision != 1:
		return "Unsupported item schema."
	for field in ["id", "instance_id", "source_context", "legendary_effect_id"]:
		if typeof(entry.get(field)) != TYPE_STRING: return "Invalid item identity."
	# Legacy Resource shortcuts must never replace a validated mutable instance.
	if entry.has("resource_path") or typeof(entry.get("definition_path")) != TYPE_STRING: return "Invalid item definition reference."
	var definition: GearItem = Catalog._authored_definition(entry.id)
	if entry.definition_path != "" and (definition == null or entry.definition_path != definition.resource_path): return "Item definition path does not match its identity."
	if definition != null and (entry.get("source_kind") != definition.source_kind or entry.get("slot") != definition.slot): return "Authored item identity does not match its definition."
	if entry.legendary_effect_id != (definition.legendary_effect_id if definition != null else ""): return "Item signature does not match its definition."
	for field in ["physical_damage_per_gold", "min_cast_time_proc_chance"]:
		if not _finite(entry.get(field)) or float(entry[field]) != (float(definition.get(field)) if definition != null else 0.0): return "Item effect payload does not match its definition."
	for field in ["slot", "tier", "source_kind", "generation_contract_depth"]:
		if typeof(entry.get(field)) != TYPE_INT: return "Invalid item range context."
	if entry.slot not in GearItem.SlotType.values() or entry.tier not in GearItem.Tier.values() or entry.source_kind not in GearItem.SourceKind.values(): return "Unknown item category."
	if entry.source_kind != GearItem.SourceKind.GENERATED and definition == null: return "Unknown authored item definition."
	if not _finite(entry.get("generation_value_scale")) or entry.generation_value_scale <= 0.0 or entry.generation_contract_depth < 0: return "Invalid original roll scale."
	if typeof(entry.get("item_history")) != TYPE_DICTIONARY: return "Invalid item history."
	var history: Dictionary = entry.item_history
	if history.size() != 6: return "Unknown item history schema."
	for field in ["selected_slot", "forged_slot"]:
		if typeof(history.get(field)) != TYPE_STRING: return "Invalid modification slot."
	if typeof(history.get("reroll_count")) != TYPE_INT or history.reroll_count < 0 or history.reroll_count > MAX_SLOT_COUNTER: return "Invalid reroll count."
	if (history.reroll_count == 0) != (history.selected_slot == ""): return "Reroll slot and count disagree."
	if typeof(history.get("forge_locked")) != TYPE_BOOL or history.forge_locked != (history.forged_slot != ""): return "Forge slot and lock disagree."
	if typeof(history.get("next_slot")) != TYPE_INT or history.next_slot < 0 or history.next_slot > MAX_SLOT_COUNTER: return "Invalid affix allocation counter."
	if typeof(history.get("retired_slots")) != TYPE_ARRAY: return "Invalid retired affix slots."
	var seen := {}
	for token in history.retired_slots:
		if typeof(token) != TYPE_STRING or not token_valid(token, entry.instance_id, history.next_slot) or seen.has(token): return "Invalid retired affix identity."
		seen[token] = true
	if typeof(entry.get("affixes")) != TYPE_ARRAY: return "Invalid affix list."
	var item := GearItem.new()
	for field in ["id", "instance_id", "slot", "tier", "source_kind", "source_context", "generation_value_scale", "generation_contract_depth", "legendary_effect_id"]:
		item.set(field, entry[field])
	var active := {}
	var stat_ids := {}
	var categories := {}
	var authored_keys: Array[String] = []
	var forged_count := 0
	for affix in entry.affixes:
		if typeof(affix) != TYPE_DICTIONARY: return "Invalid affix record."
		if typeof(affix.get("slot_token")) != TYPE_STRING or not token_valid(affix.slot_token, entry.instance_id, history.next_slot) or seen.has(affix.slot_token): return "Invalid or reused affix slot identity."
		seen[affix.slot_token] = true
		active[affix.slot_token] = true
		for field in ["value", "original_roll", "forge_component"]:
			if not _finite(affix.get(field)): return "Invalid affix component."
		var total := float(affix.original_roll) + float(affix.forge_component)
		if not is_finite(total) or absf(total - float(affix.value)) > 0.000001: return "Affix total disagrees with its components."
		for field in ["stat_id", "range_id", "forge_range_id", "display_label"]:
			if typeof(affix.get(field)) != TYPE_STRING: return "Invalid affix range identity."
		if affix.stat_id == "" or StatCatalog.canonicalize_stat_id(affix.stat_id) != affix.stat_id or not StatCatalog.has_stat(affix.stat_id): return "Invalid canonical affix identity."
		if entry.tier != GearItem.Tier.CHAOS and stat_ids.has(affix.stat_id): return "Duplicate item stat identity."
		stat_ids[affix.stat_id] = true
		for field in ["stat", "category", "operation", "range_revision"]:
			if typeof(affix.get(field)) != TYPE_INT: return "Invalid affix category."
		if affix.range_revision != 1 or affix.category not in StatModifier.StatCategory.values() or affix.operation not in StatModifier.OperationType.values() or typeof(affix.get("is_drawback")) != TYPE_BOOL: return "Unsupported affix range schema."
		if history.selected_slot == affix.slot_token and affix.category not in [StatModifier.StatCategory.BASIC, StatModifier.StatCategory.RARE, StatModifier.StatCategory.DRAWBACK]: return "Ineligible reroll slot category."
		categories[affix.category] = int(categories.get(affix.category, 0)) + 1
		authored_keys.append("%s:%d:%d" % [affix.stat_id, affix.category, affix.operation])
		var modifier := StatModifier.new()
		for field in ["stat_id", "stat", "category", "operation", "range_revision", "range_id", "forge_range_id", "is_drawback", "original_roll", "forge_component", "value", "slot_token"]:
			modifier.set(field, affix[field])
		var original: Dictionary = Catalog.original_range(item, modifier)
		if original.is_empty() or not Catalog.contains(original, modifier.original_roll): return "Unsupported original roll provenance or value."
		if item.tier == GearItem.Tier.BASIC and (Catalog.TUTORIAL_RANGES.has(item.source_context) or Catalog._is_lucky_coin(item)) and modifier.range_id.begins_with("roll:") and (history.selected_slot != modifier.slot_token or history.reroll_count == 0): return "Fixed item procedural roll has no reroll history."
		if modifier.forge_component == 0.0:
			if modifier.forge_range_id != "" or history.forged_slot == modifier.slot_token: return "Empty forge component has forge history."
		else:
			var forged: Dictionary = Catalog.forge_range(item, modifier)
			if not history.forge_locked or history.forged_slot != modifier.slot_token or forged.is_empty() or not Catalog.contains(forged, modifier.forge_component): return "Invalid forged component or history."
			forged_count += 1
		item.affixes.append(modifier)
	if not history.retired_slots.is_empty() and (entry.tier != GearItem.Tier.CURSED or history.retired_slots.size() != 1): return "Unsupported removed affix history."
	if definition != null and entry.tier == GearItem.Tier.LEGENDARY:
		var expected_keys: Array[String] = []
		for modifier in definition.affixes:
			expected_keys.append("%s:%d:%d" % [StatCatalog.canonical_id_for_modifier(modifier), modifier.category, modifier.operation])
		authored_keys.sort()
		expected_keys.sort()
		if authored_keys != expected_keys: return "Legendary affix definition changed."
	elif entry.tier == GearItem.Tier.CRUDE:
		if not entry.affixes.is_empty() or not history.retired_slots.is_empty(): return "Crude item has no modifiable affixes."
	else:
		var expected_categories := {}
		var plan := GearGenerator.rarity_roll_plan(entry.tier)
		if not plan.ok: return "Unsupported item layout."
		if entry.tier == GearItem.Tier.CHAOS:
			if entry.affixes.size() != GearGenerator.CHAOS_ROLL_COUNT: return "Invalid Chaos affix count."
		else:
			for roll in plan.rolls:
				var category: int = GearGenerator._modifier_category_for(roll.category, roll.is_drawback)
				if category == StatModifier.StatCategory.DRAWBACK and not history.retired_slots.is_empty(): continue
				expected_categories[category] = int(expected_categories.get(category, 0)) + 1
			if categories != expected_categories: return "Item affix categories do not match its rarity."
	if seen.size() != history.next_slot: return "Missing affix identity history."
	if history.selected_slot != "" and not seen.has(history.selected_slot): return "Reroll slot is neither active nor retired."
	if history.forge_locked and (forged_count != 1 or not active.has(history.forged_slot)): return "Forged slot is missing."
	if not history.forge_locked and forged_count != 0: return "Unlocked item has a forge bonus."
	if history.reroll_count > 0 and entry.tier in [GearItem.Tier.CRUDE, GearItem.Tier.CHAOS, GearItem.Tier.LEGENDARY]: return "This rarity cannot have Blacksmith rerolls."
	return ""

static func _finite(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value))
