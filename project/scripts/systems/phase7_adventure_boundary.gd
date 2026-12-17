class_name Phase7AdventureBoundary
extends RefCounted
## Explicit release initialization. Probes never call this mutating boundary.
const MARKER_PATH := "user://phase7_adventure_epoch.json"
const RELEASE_EPOCH := 4
const RETIRED_ITEM_SCHEMA := 1
const ITEM_LISTS := ["inventory", "shop_offers", "pending_reward_choices"]
static var marker_path := MARKER_PATH
static var old_adventure_path := "user://adventure_p6_m6.json"
static var legacy_path := "user://save.json"
static var remove_override: Callable
static var marker_write_override: Callable
static var last_error := ""
static var last_notice := ""

static func paths_valid() -> bool:
	var paths := [SaveSystem.save_path, old_adventure_path, legacy_path, marker_path, PracticeSaveSystem.save_path, PracticeSaveSystem.core_save_path, SevenSlotSaveBoundary.marker_path]
	var seen := {}
	var directory := ProjectSettings.globalize_path(SaveSystem.save_path.get_base_dir()).simplify_path().to_lower()
	for path in paths:
		var absolute := ProjectSettings.globalize_path(path).simplify_path().to_lower()
		if absolute.get_base_dir() != directory or seen.has(absolute) or absolute.ends_with(".tmp") or absolute.ends_with(".bak") or absolute.ends_with(".recovery") or absolute.ends_with(".recovery.failed"):
			return false
		seen[absolute] = true
	return true

static func is_ready() -> bool:
	if not paths_valid(): return false
	return _marker_epoch(marker_path) == RELEASE_EPOCH


static func _marker_epoch(path: String) -> int:
	if not FileAccess.file_exists(path): return 0
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(path))
	if parsed.error != "" or typeof(parsed.data) != TYPE_DICTIONARY or parsed.data.size() != 1: return 0
	var epoch: Variant = parsed.data.get("phase7_adventure_epoch")
	return epoch if typeof(epoch) == TYPE_INT else 0

static func initialize(confirmed_replacement_source: String = "") -> bool:
	last_error = ""
	last_notice = ""
	if SaveSystem.session_only: return true
	if not paths_valid():
		last_error = "Adventure paths must be distinct in the configured game namespace."
		return false
	if confirmed_replacement_source not in ["", SaveSystem.save_path, SaveSystem.save_path + ".bak"]:
		last_error = "Invalid confirmed replacement source."
		return false
	if is_ready(): return true
	if _marker_epoch(marker_path) > RELEASE_EPOCH or _marker_epoch(marker_path + ".tmp") > RELEASE_EPOCH:
		last_error = "Future Adventure release marker was preserved."
		return false
	var pending: Array[String] = []
	# Preflight the entire bounded Adventure namespace before any deletion.
	# Missing or damaged release bookkeeping cannot retire compatible generations.
	for path in [old_adventure_path, legacy_path, SaveSystem.save_path]:
		for suffix in [".tmp", ".bak", ".recovery", ".recovery.failed", ""]:
			var candidate: String = path + suffix
			if not FileAccess.file_exists(candidate): continue
			# New Adventure retains the authoritative generation until the marker
			# succeeds, except for a recognized save due for release retirement.
			var confirmed := candidate == confirmed_replacement_source
			var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(candidate))
			if parsed.error != "" or typeof(parsed.data) != TYPE_DICTIONARY:
				if confirmed: continue
				last_error = "Unidentified Adventure preserved: " + candidate
				return false
			var data: Dictionary = parsed.data
			if path == SaveSystem.save_path and SaveSystem._full_data_error(data) == "": continue
			var recognizable_legacy: bool = typeof(data.get("save_version")) == TYPE_INT and data.save_version >= 1 and data.save_version <= 5
			var recognized: bool
			if path == SaveSystem.save_path:
				var recognizable_envelope: bool = data.get("ruleset") in [SaveSystem.M5_RULESET, SaveSystem.M6_RULESET]
				recognized = (recognizable_envelope and SaveSystem._full_data_error(data, true) == "") or _recognizable_pre_m5(data)
			else:
				recognized = recognizable_legacy and _recognizable_old(data)
			if not recognized:
				if confirmed: continue
				last_error = "Unidentified or future Adventure preserved: " + candidate + ". Use confirmed New Adventure to replace it."
				return false
			pending.append(candidate)
	for path in pending:
		var error: int = remove_override.call(path) if remove_override.is_valid() else DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if error != OK:
			last_error = "Old Adventure retirement failed; retry startup."
			return false
	# Repair corrupt/interrupted marker bookkeeping without touching P7 data.
	var marked: bool = marker_write_override.call(marker_path) if marker_write_override.is_valid() else SaveSystem.write_json(marker_path, {"phase7_adventure_epoch": RELEASE_EPOCH})
	if not marked:
		last_error = "Adventure release marker could not be saved; retry startup."
		return false
	if not pending.is_empty(): last_notice = "Older Adventures were retired for the M8 release. Practice and settings were preserved."
	return true


static func _recognizable_old(data: Dictionary) -> bool:
	# A version scalar alone is not proof that this is a disposable Adventure.
	for key in ["gold", "run_phase", "inventory", "equipped_weapon", "equipped_helm", "equipped_armor", "equipped_trinket", "equipped_charm"]:
		if not data.has(key): return false
	if typeof(data.gold) != TYPE_INT or data.gold < 0 or typeof(data.run_phase) != TYPE_INT or data.run_phase not in [0,1,2,3,4,5] or typeof(data.inventory) != TYPE_ARRAY: return false
	for key in ["equipped_weapon", "equipped_helm", "equipped_armor", "equipped_trinket", "equipped_charm"]:
		if data[key] != null and typeof(data[key]) not in [TYPE_DICTIONARY, TYPE_STRING]: return false
	if data.save_version >= 2:
		var normalized := data.duplicate(true)
		if data.save_version < 5:
			for key in ["equipped_legs", "equipped_hands"]:
				if not normalized.has(key): normalized[key] = null
		return SaveSystem._valid_build_shape(data.get("build")) and SaveSystem._valid_run_shapes(normalized, RETIRED_ITEM_SCHEMA)
	if typeof(data.get("selected_trees")) != TYPE_ARRAY or typeof(data.get("selected_talents")) != TYPE_ARRAY: return false
	for entry in data.inventory:
		if not _legacy_gear_shape(entry): return false
	for key in ["equipped_weapon", "equipped_helm", "equipped_armor", "equipped_trinket", "equipped_charm"]:
		if data[key] != null and not _legacy_gear_shape(data[key]): return false
	return true

static func _legacy_gear_shape(value: Variant) -> bool:
	if typeof(value) == TYPE_STRING: return value.begins_with("res://") and value.ends_with(".tres")
	if typeof(value) != TYPE_DICTIONARY or SaveSystem._gear_shape_error(value, RETIRED_ITEM_SCHEMA) != "": return false
	return (typeof(value.get("id")) == TYPE_STRING and value.id != "") or (typeof(value.get("resource_path")) == TYPE_STRING and value.resource_path.begins_with("res://"))

## Recognize the retired envelopes without importing their state into a run.
static func _recognizable_pre_m5(data: Dictionary) -> bool:
	if typeof(data.get("save_version")) != TYPE_INT: return false
	var m4: bool = data.save_version == 7 and data.get("ruleset") == "grimstroke.phase7.m4"
	var pre_m4: bool = data.save_version == 6 and data.get("ruleset") == "grimstroke.phase7.1"
	if not m4 and not pre_m4: return false
	if Phase7AdventureState.error(data.get("phase7"), pre_m4, Phase7AdventureState.M5_SCHEMA) != "": return false
	if not _retired_items_valid(data): return false
	if not SaveSystem._valid_build_shape(data.get("build")) or not SaveSystem._valid_run_shapes(data, RETIRED_ITEM_SCHEMA): return false
	if data.has("suspension") and data.suspension != SaveSystem.SUSPENSION: return false
	if m4:
		if not data.has("gold") or not data.has("run_phase") or not data.has("pending_contract_offers"): return false
		if SaveSystem._legacy_build_fields_error(data) != "" or SaveSystem._town_stock_error(data) != "": return false
		return SaveSystem._decode_build(data.build).error == "" and _m4_contracts_valid(data)
	return _pre_m4_stock_valid(data)


static func _pre_m4_stock_valid(data: Dictionary) -> bool:
	var slots: Variant = data.get("town_shop_slots", [])
	if typeof(slots) != TYPE_ARRAY or slots.size() > 6: return false
	for slot in slots:
		if typeof(slot) != TYPE_DICTIONARY or slot.size() != 3 or typeof(slot.get("instance_id")) != TYPE_STRING or typeof(slot.get("name")) != TYPE_STRING or typeof(slot.get("sold")) != TYPE_BOOL: return false
	var potions: Variant = data.get("town_potion_offers", [])
	if typeof(potions) != TYPE_ARRAY or potions.size() not in [0, 3]: return false
	for index in potions.size():
		var offer: Variant = potions[index]
		if typeof(offer) != TYPE_DICTIONARY or offer.size() != 3 or typeof(offer.get("id")) != TYPE_STRING or typeof(offer.get("rarity")) != TYPE_STRING: return false
		if offer.get("offer_id") != "%s/potion/%d/%d" % [data.phase7.run_id, data.get("shop_round_index", 0), index]: return false
		var catalog = preload("res://scripts/systems/potion_catalog.gd")
		if not catalog.ENTRIES.has(offer.id) or offer.rarity not in catalog.ENTRIES[offer.id].rarities: return false
	return true


static func _m4_contracts_valid(data: Dictionary) -> bool:
	var notices := PackedStringArray()
	var offers := SaveSystem._pending_contract_offers_from_data(data.get("pending_contract_offers"), notices)
	if not offers.ok: return false
	var ids := {}
	for offer in offers.offers:
		var id := SaveSystem._contract_key(offer)
		if id == "" or ids.has(id): return false
		ids[id] = true
	var phase: Dictionary = data.phase7
	if phase.reserved_offer_id != "" and not ids.has(phase.reserved_offer_id): return false
	if phase.expedition.get("kind") == "contract" and (phase.reserved_offer_id == "" or phase.expedition.offer_id != phase.reserved_offer_id): return false
	if data.get("generated_active_contract") != null:
		if data.get("active_contract") != null or data.get("current_route_node") != null: return false
		return not SaveSystem._generated_active_contract_from_data(data.generated_active_contract, notices).is_empty()
	if data.get("active_contract") != null and not (SaveSystem._load_or_null(data.active_contract) is ContractDef): return false
	return data.get("current_route_node") == null or SaveSystem._load_or_null(data.current_route_node) is ContractRouteNode


## Schema 1 stored finite components and owned slot tokens. Its ranges and
## histories predate the semantic rules for Blacksmith/Cathedral items.
static func _retired_items_valid(data: Dictionary) -> bool:
	var seen := {}
	var entries: Array = []
	for field in Phase7AdventureState.EQUIPMENT:
		if data.get(field) != null: entries.append(data[field])
	for field in ITEM_LISTS:
		if typeof(data.get(field)) != TYPE_ARRAY: return false
		entries.append_array(data[field])
	var prefix: String = data.phase7.run_id + "/instance/"
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("instance_id")) != TYPE_STRING: return false
		var instance: String = entry.instance_id
		if seen.has(instance) or not instance.begins_with(prefix) or not _counter_in_range(instance.trim_prefix(prefix), 1, data.phase7.next_instance): return false
		seen[instance] = true
		if typeof(entry.get("item_schema")) != TYPE_INT or entry.item_schema != RETIRED_ITEM_SCHEMA or typeof(entry.get("definition_revision")) != TYPE_INT or entry.definition_revision != 1: return false
		var history: Variant = entry.get("item_history")
		if typeof(history) != TYPE_DICTIONARY or history.size() != 4 or typeof(history.get("reroll_count")) != TYPE_INT or history.reroll_count < 0 or typeof(history.get("forge_locked")) != TYPE_BOOL: return false
		for field in ["selected_slot", "forged_slot"]:
			if typeof(history.get(field)) != TYPE_STRING or (history[field] != "" and not _retired_slot_valid(history[field], instance)): return false
		if typeof(entry.get("affixes")) != TYPE_ARRAY: return false
		var tokens := {}
		for affix in entry.affixes:
			if typeof(affix) != TYPE_DICTIONARY or typeof(affix.get("slot_token")) != TYPE_STRING or tokens.has(affix.slot_token) or not _retired_slot_valid(affix.slot_token, instance): return false
			tokens[affix.slot_token] = true
			for field in ["original_roll", "forge_component"]:
				if typeof(affix.get(field)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(affix[field])): return false
			if typeof(affix.get("range_revision")) != TYPE_INT or affix.range_revision != 1 or typeof(affix.get("range_id")) != TYPE_STRING or typeof(affix.get("forge_range_id")) != TYPE_STRING: return false
	return true


static func _retired_slot_valid(token: String, instance: String) -> bool:
	var prefix := instance + "/affix/"
	var suffix := token.trim_prefix(prefix)
	return token.begins_with(prefix) and suffix.is_valid_int() and suffix == str(suffix.to_int()) and suffix.to_int() >= 0


static func _counter_in_range(suffix: String, lower: int, upper: int) -> bool:
	if not suffix.is_valid_int(): return false
	var count := suffix.to_int()
	return suffix == str(count) and count >= lower and count < upper
