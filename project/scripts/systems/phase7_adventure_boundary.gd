class_name Phase7AdventureBoundary
extends RefCounted
## Explicit release initialization. Probes never call this mutating boundary.
const MARKER_PATH := "user://phase7_adventure_epoch.json"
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
	if not FileAccess.file_exists(marker_path): return false
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(marker_path))
	return parsed.error == "" and typeof(parsed.data) == TYPE_DICTIONARY and parsed.data == {"phase7_adventure_epoch": 2}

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
	var pending: Array[String] = []
	# Preflight the entire bounded Adventure namespace before any deletion.
	# Missing/corrupt release bookkeeping can never retire valid M4 generations.
	for path in [old_adventure_path, legacy_path, SaveSystem.save_path]:
		for suffix in [".tmp", ".bak", ".recovery", ".recovery.failed", ""]:
			var candidate: String = path + suffix
			# Confirmed New Adventure retains its authority until marker success.
			if candidate == confirmed_replacement_source: continue
			if not FileAccess.file_exists(candidate): continue
			var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(candidate))
			if parsed.error != "" or typeof(parsed.data) != TYPE_DICTIONARY:
				last_error = "Unidentified Adventure preserved: " + candidate
				return false
			var data: Dictionary = parsed.data
			if path == SaveSystem.save_path and data.get("save_version") == SaveSystem.SAVE_VERSION and data.get("ruleset") == SaveSystem.RULESET and SaveSystem._full_data_error(data) == "": continue
			var recognized: bool = _recognizable_pre_m4(data) if path == SaveSystem.save_path else (typeof(data.get("save_version")) == TYPE_INT and data.save_version >= 1 and data.save_version <= 5 and _recognizable_old(data))
			if not recognized:
				last_error = "Unidentified or future Adventure preserved: " + candidate + ". Use confirmed New Adventure to replace it."
				return false
			pending.append(candidate)
	for path in pending:
		var error: int = remove_override.call(path) if remove_override.is_valid() else DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if error != OK:
			last_error = "Old Adventure retirement failed; retry startup."
			return false
	# Repair corrupt/interrupted marker bookkeeping without touching P7 data.
	var marked: bool = marker_write_override.call(marker_path) if marker_write_override.is_valid() else SaveSystem.write_json(marker_path, {"phase7_adventure_epoch": 2})
	if not marked:
		last_error = "Adventure release marker could not be saved; retry startup."
		return false
	if not pending.is_empty(): last_notice = "Pre-M4 Adventures were retired for the M4 release. Practice and settings were preserved."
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
		return SaveSystem._valid_build_shape(data.get("build")) and SaveSystem._valid_run_shapes(normalized)
	if typeof(data.get("selected_trees")) != TYPE_ARRAY or typeof(data.get("selected_talents")) != TYPE_ARRAY: return false
	for entry in data.inventory:
		if not _legacy_gear_shape(entry): return false
	for key in ["equipped_weapon", "equipped_helm", "equipped_armor", "equipped_trinket", "equipped_charm"]:
		if data[key] != null and not _legacy_gear_shape(data[key]): return false
	return true

static func _legacy_gear_shape(value: Variant) -> bool:
	if typeof(value) == TYPE_STRING: return value.begins_with("res://") and value.ends_with(".tres")
	if typeof(value) != TYPE_DICTIONARY or SaveSystem._gear_shape_error(value) != "": return false
	return (typeof(value.get("id")) == TYPE_STRING and value.id != "") or (typeof(value.get("resource_path")) == TYPE_STRING and value.resource_path.begins_with("res://"))

## Recognize the retired envelope without migrating or resolving its content.
static func _recognizable_pre_m4(data: Dictionary) -> bool:
	if typeof(data.get("save_version")) != TYPE_INT or data.save_version != 6 or data.get("ruleset") != "grimstroke.phase7.1": return false
	if Phase7AdventureState.error(data.get("phase7"), true) != "": return false
	if not SaveSystem._valid_build_shape(data.get("build")) or not SaveSystem._valid_run_shapes(data): return false
	if data.has("suspension") and data.suspension != SaveSystem.SUSPENSION: return false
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
	return Phase7AdventureState.item_error(data) == ""
