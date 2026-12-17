class_name Phase7AdventureState
extends RefCounted
## Versioned foundation only. Service catalogs, withdrawal rules and presenters
## are added by their owning milestones, without inventing placeholder rewards.
const ItemState = preload("res://scripts/systems/item_modification_state.gd")
const MOUNTAIN = preload("res://scripts/systems/mountain_adventure_state.gd")
const ROSTER = preload("res://scripts/systems/contract_roster_state.gd")
const SCHEMA := 3
const M5_SCHEMA := 2
const PRE_RESPEC_SCHEMA := 1
const EQUIPMENT := ["equipped_weapon", "equipped_helm", "equipped_armor", "equipped_trinket", "equipped_charm", "equipped_legs", "equipped_hands"]
const M6_FIELDS := {"next_ascent": 1, "mountain": {}, "roster_cycle": {}, "first_conquest": {}, "latest_conquest": {}, "c30_completion": {}}

static func fresh() -> Dictionary:
	var record := {"schema": SCHEMA, "run_id": "run-" + Crypto.new().generate_random_bytes(16).hex_encode(), "revision": 0, "next_instance": 1, "next_action": 1, "next_expedition": 1,
		"location": "town", "status": "alive", "cause": "", "lives": 3, "max_lives": 3, "tutorial_completed": false,
		"offer_set_id": "", "reserved_offer_id": "", "expedition": {}, "result": {}, "actions": [],
		"paid_respec_count": 0, "free_dojo_respec_used": false}
	record.merge(M6_FIELDS.duplicate(true))
	return record

static func from_m5(value: Dictionary, roster_cycle: Dictionary) -> Dictionary:
	var upgraded := value.duplicate(true)
	upgraded.schema = SCHEMA
	upgraded.merge(M6_FIELDS.duplicate(true))
	upgraded.roster_cycle = roster_cycle
	return upgraded

static func allocate(record: Dictionary, kind: String) -> String:
	var field := "next_" + kind
	var id := "%s/%s/%d" % [record.run_id, kind, record[field]]
	record[field] += 1
	return id

static func error(value: Variant, allow_pre_respec: bool = false, expected_schema: int = SCHEMA, adventure_seed: int = 1) -> String:
	if typeof(value) != TYPE_DICTIONARY: return "Missing Phase 7 state."
	if typeof(value.get("schema")) != TYPE_INT: return "Invalid Phase 7 state schema."
	var pre_respec: bool = allow_pre_respec and value.schema == PRE_RESPEC_SCHEMA
	if value.schema != expected_schema and not pre_respec: return "Unsupported Phase 7 state schema."
	var expected := fresh()
	if value.schema != SCHEMA:
		for key in M6_FIELDS: expected.erase(key)
	if not value.has("free_dojo_respec_used"): expected.erase("free_dojo_respec_used")
	if pre_respec: expected.erase("paid_respec_count")
	if value.size() != expected.size(): return "Unknown Phase 7 state schema."
	for key in expected:
		if not value.has(key) or typeof(value[key]) != typeof(expected[key]): return "Invalid Phase 7 field: " + key
	if not value.run_id.begins_with("run-") or value.run_id.length() != 36 or not value.run_id.substr(4).is_valid_hex_number(false): return "Invalid run identity."
	for field in ["revision", "next_instance", "next_action", "next_expedition"]:
		if value[field] < (0 if field == "revision" else 1) or value[field] > 2147483647: return "Invalid identity counter."
	if not pre_respec and (value.paid_respec_count < 0 or value.paid_respec_count >= value.next_action or (value.paid_respec_count > 0 and not value.tutorial_completed)):
		return "Invalid paid respec count."
	if value.get("free_dojo_respec_used", false) and (not value.tutorial_completed
			or value.get("paid_respec_count", 0) + 1 >= value.next_action):
		return "Invalid free Dojo respec use."
	if value.max_lives < 3 or value.max_lives > 5 or value.lives < 0 or value.lives > value.max_lives: return "Invalid global lives."
	if value.status not in ["alive", "failed", "completed"] or value.location not in ["town", "expedition", "result", "ended"]: return "Invalid Adventure state."
	if value.lives == 0 and value.status != "failed": return "Zero lives requires a failed run."
	if value.status != "alive" and value.location != "ended": return "Ended run requires its summary."
	var seen := {}
	for id in value.actions:
		if typeof(id) != TYPE_STRING or not id.begins_with(value.run_id + "/action/") or seen.has(id): return "Invalid action receipt."
		var suffix: String = id.trim_prefix(value.run_id + "/action/")
		if not suffix.is_valid_int() or suffix != str(int(suffix)) or int(suffix) < 1 or int(suffix) >= value.next_action: return "Invalid action counter reference."
		seen[id] = true
	if not value.expedition.is_empty():
		var expedition: Dictionary = value.expedition
		var template := expedition_record(value.run_id + "/expedition/1", "tutorial", "")
		if expedition.size() != template.size(): return "Unknown expedition schema."
		for key in template:
			if not expedition.has(key) or typeof(expedition[key]) != typeof(template[key]): return "Invalid expedition field."
		if not expedition.id.begins_with(value.run_id + "/expedition/") or expedition.kind not in ["tutorial", "contract", "mountain"] or expedition.route_version != 1 or expedition.attempt_sequence < 0 or expedition.round < 0: return "Invalid expedition identity."
		var suffix: String = expedition.id.trim_prefix(value.run_id + "/expedition/")
		if not suffix.is_valid_int() or suffix != str(int(suffix)) or int(suffix) < 1 or int(suffix) >= value.next_expedition: return "Invalid expedition counter reference."
		if expedition.kind != "contract" and expedition.offer_id != "": return "Unexpected expedition offer reference."
		for id in expedition.cleared_nodes:
			if typeof(id) != TYPE_STRING: return "Invalid cleared node."
		for key in expedition.branches:
			if typeof(key) != TYPE_STRING or typeof(expedition.branches[key]) != TYPE_STRING: return "Invalid branch commitment."
	if value.status == "alive" and value.location == "ended": return "Alive run cannot have ended location."
	if value.location == "town" and not value.expedition.is_empty(): return "Town cannot own an active expedition."
	if value.location == "result" and value.result.is_empty(): return "Missing result record."
	if value.location == "expedition" and value.expedition.is_empty(): return "Missing active expedition."
	if not value.result.is_empty() and (value.schema != SCHEMA or value.mountain.is_empty()):
		var result: Dictionary = value.result
		if result.size() != 4 or typeof(result.get("schema")) != TYPE_INT or result.schema != 1 or typeof(result.get("attempt_id")) != TYPE_STRING or typeof(result.get("outcome")) != TYPE_STRING or typeof(result.get("summary")) != TYPE_STRING: return "Unknown result schema."
		if not result.attempt_id.begins_with(value.run_id + "/") or result.outcome not in ["win", "loss"]: return "Invalid result identity."
	if value.schema != SCHEMA:
		return "Unsupported pre-M6 Mountain expedition." if value.expedition.get("kind", "") == "mountain" else ""
	if value.next_ascent < 1 or value.next_ascent > 2147483647: return "Invalid ascent counter."
	var mountain_error := MOUNTAIN.conquest_error(value)
	if mountain_error != "": return mountain_error
	mountain_error = MOUNTAIN.checkpoint_error(value, adventure_seed)
	if mountain_error != "": return mountain_error
	var ending_error := _c30_error(value)
	if ending_error != "": return ending_error
	return ROSTER.error(value.roster_cycle)

static func _c30_error(phase: Dictionary) -> String:
	var ending: Dictionary = phase.c30_completion
	if ending.is_empty(): return ""
	if ending.size() != 4 or typeof(ending.get("schema")) != TYPE_INT or ending.schema != 1 or typeof(ending.get("attempt_id")) != TYPE_STRING or ending.attempt_id != phase.result.get("attempt_id", ""):
		return "Invalid C30 completion identity."
	if typeof(ending.get("stage")) != TYPE_STRING or ending.stage not in ["rewards", "summary"] or not ending.get("final_build") is Dictionary:
		return "Invalid C30 completion stage."
	if phase.status != "completed" or phase.result.get("outcome") != "win" or not phase.mountain.is_empty() or ending.final_build.is_empty() != (ending.stage == "rewards"):
		return "Invalid C30 completion checkpoint."
	return ""

static func expedition_record(id: String, kind: String, offer_id: String) -> Dictionary:
	return {"id": id, "kind": kind, "offer_id": offer_id, "route_version": 1, "cleared_nodes": [], "branches": {}, "last_cleared_node": "", "entered_encounter": "", "attempt_sequence": 0, "withdrawal_covered": false, "round": 0}

## Assign only on a detached candidate; every location gets a distinct instance.
static func prepare_items(state) -> void:
	for field in EQUIPMENT:
		state.set(field, _identify(state.get(field), state.phase7))
	for field in ["inventory", "shop_offers", "pending_reward_choices", "cathedral_pending_gear"]:
		var identified: Array[GearItem] = []
		for item in state.get(field): identified.append(_identify(item, state.phase7))
		state.set(field, identified)

static func _identify(item: GearItem, record: Dictionary) -> GearItem:
	if item == null: return null
	var detached := item.duplicate(true) as GearItem
	if detached.instance_id == "": detached.instance_id = allocate(record, "instance")
	for i in detached.affixes.size():
		var modifier := detached.affixes[i]
		if modifier.slot_token == "":
			modifier.slot_token = ItemState.allocate_slot(detached)
			modifier.original_roll = modifier.value - modifier.forge_component
			ItemState.Catalog.initialize_original_range(detached, modifier)
	return detached

static func item_error(data: Dictionary) -> String:
	var seen := {}
	var entries: Array = []
	for field in EQUIPMENT:
		if data.get(field) != null: entries.append(data[field])
	for field in ["inventory", "shop_offers", "pending_reward_choices"]:
		if typeof(data.get(field)) != TYPE_ARRAY: return "Invalid item ownership list."
		entries.append_array(data[field])
	var cathedral_gear: Variant = data.get("cathedral_pending_gear", [])
	if typeof(cathedral_gear) != TYPE_ARRAY or cathedral_gear.size() > 1: return "Invalid Cathedral gear rewards."
	entries.append_array(cathedral_gear)
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("instance_id")) != TYPE_STRING or not entry.instance_id.begins_with(data.phase7.run_id + "/instance/") or seen.has(entry.instance_id): return "Invalid or duplicate item ownership."
		var suffix: String = entry.instance_id.trim_prefix(data.phase7.run_id + "/instance/")
		if not suffix.is_valid_int() or suffix != str(int(suffix)) or int(suffix) < 1 or int(suffix) >= data.phase7.next_instance: return "Invalid item counter reference."
		seen[entry.instance_id] = true
		var item_error := ItemState.entry_error(entry)
		if item_error != "": return item_error
	return ""
