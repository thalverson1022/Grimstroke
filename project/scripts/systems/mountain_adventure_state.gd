extends RefCounted
## Authored Mountain Road checkpoint validation and deterministic round identities.

const RNG = preload("res://scripts/systems/run_rng.gd")
const POTIONS = preload("res://scripts/systems/potion_catalog.gd")
const CATHEDRAL = preload("res://scripts/systems/cathedral_service.gd")
const UPGRADES = preload("res://scripts/systems/town_upgrade_catalog.gd")
const ROUTE_VERSION := 1
const FINALE := "finale"
const MIRROR := "frosted_mirror"
const VIAL := "frozen_vial"
const CROWN := "frozen_crown"
const OFFERINGS := [VIAL, "glowing_mushroom", "chilling_kiss", "boiling_pool",
	"mysterious_berries", MIRROR, "cryptic_poem", CROWN, "haunting_song"]
const NEXT := {"": ["boarceratops"], "boarceratops": ["gormac", "ezmerelda"],
	"gormac": ["yeti_chieftain"], "ezmerelda": ["yeti_chieftain"],
	"yeti_chieftain": ["mysterious_hermit", "pumacorn"], "mysterious_hermit": [FINALE],
	"pumacorn": ["banshee_harpee"], "banshee_harpee": [FINALE], FINALE: []}
const ROUNDS := {"boarceratops": 1, "gormac": 1, "ezmerelda": 1, "yeti_chieftain": 1,
	"mysterious_hermit": 2, "pumacorn": 2, "banshee_harpee": 2, FINALE: 3}
const BRANCH_POINTS := ["boarceratops", "yeti_chieftain"]
static var _skills: Dictionary = {}

static func fresh(ascent_id: String, lives: int, summit_playtest: bool = false) -> Dictionary:
	var mountain := {"ascent_id": ascent_id, "route_version": ROUTE_VERSION, "cleared_nodes": [],
		"active_encounter": "", "checkpoints": {}, "fled_encounters": [], "receipts": [], "retired_mirror_id": "",
		"departure_lives": lives, "withdrawals": 0, "withdrawal_receipts": []}
	if summit_playtest: mountain["summit_playtest"] = true
	return mountain


static func round_entry(round_number: int = 1) -> Dictionary:
	return {"round": round_number, "entry_signature": {}, "locked_offers": [], "selected_offerings": [],
		"mirror_instance_id": "", "mirror_eligible_at_reveal": false, "result": {}}

static func conquest_record(ascent_id: String, level: int, route: Array, offerings: Array, lives: int) -> Dictionary:
	return {"ascent_id": ascent_id, "route_version": ROUTE_VERSION, "contract_level": level,
		"route": route.duplicate(), "offerings": offerings.duplicate(), "lives": lives}

static func receipt(attempt_id: String, encounter: String, entry: Dictionary, seed: int, won: bool,
		signature: Dictionary, theft: int, potions: Array, blessings: Array, metrics: Dictionary) -> Dictionary:
	var snapshot := entry.duplicate(true)
	snapshot.erase("result")
	return {"schema": 1, "attempt_id": attempt_id, "encounter": encounter, "entry": snapshot, "seed": seed,
		"summary": "%s round %d" % [encounter, entry.round],
		"outcome": "win" if won else "loss", "signature": signature.duplicate(true), "stolen_gold": theft,
		"potions": potions.duplicate(true), "blessing_charges": blessings.duplicate(true),
		"life_cost": 0 if won else 1, "metrics": metrics.duplicate()}

static func withdrawal_receipt(encounter: String, round_number: int, after_attempt: int, potions: Array) -> Dictionary:
	return {"encounter": encounter, "round": round_number, "after_attempt": after_attempt, "potions": potions.duplicate(true)}

static func metrics_valid(metrics: Dictionary) -> bool:
	if not _counter_valid(metrics.get("duration_ms")) or metrics.size() not in [4, 5]: return false
	if metrics.size() == 5 and not metrics.has("enemy_healing"): return false
	for field in ["total_damage", "total_health_removed", "dps"]:
		var value: Variant = metrics.get(field)
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(value)) or value < 0: return false
	var healing: Variant = metrics.get("enemy_healing", 0.0)
	if typeof(healing) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(healing)) or healing < 0: return false
	if healing > metrics.total_damage + metrics.total_health_removed: return false
	return true

static func reachable(cleared: Array, summit_playtest: bool = false) -> Array:
	if summit_playtest and cleared.is_empty(): return [FINALE]
	return NEXT.get("" if cleared.is_empty() else cleared.back(), [])

static func offers(seed: int, ascent_id: String, entry: Dictionary) -> Array:
	var available := OFFERINGS.duplicate()
	for index in mini(entry.round - 1, entry.selected_offerings.size()):
		available.erase(entry.selected_offerings[index])
	if not entry.mirror_eligible_at_reveal: available.erase(MIRROR)
	var rng := RNG.rng_for_context(seed, "mountain.offers", [ascent_id, entry.round])
	var first: String = available.pop_at(rng.randi_range(0, available.size() - 1))
	return [first, available[rng.randi_range(0, available.size() - 1)]]

static func attempt_seed(seed: int, ascent_id: String, encounter: String, round_number: int, attempt_number: int) -> int:
	return RNG.seed_for_context(seed, "mountain.attempt", [ascent_id, encounter, round_number, attempt_number])

static func charged_blessings(entries: Array) -> Array:
	var charged: Array = []
	for entry in entries:
		if entry is Dictionary and entry.get("attempts", 0) > 0: charged.append(entry.duplicate(true))
	return charged

static func instance_valid(id: String, phase: Dictionary) -> bool:
	return _identity_index(id, phase.run_id + "/instance/", phase.next_instance) > 0

static func _identity_index(id: String, prefix: String, limit: int) -> int:
	var suffix := id.trim_prefix(prefix)
	if not id.begins_with(prefix) or not suffix.is_valid_int(): return 0
	var index := int(suffix)
	return index if suffix == str(index) and index > 0 and index < limit else 0

static func _record(value: Variant, template: Dictionary) -> bool:
	if not value is Dictionary or value.size() != template.size(): return false
	for key in template:
		if typeof(value.get(key)) != typeof(template[key]): return false
	return true

static func _same_payload(left: Variant, right: Variant) -> bool:
	if typeof(left) != typeof(right): return false
	if left is Dictionary:
		if left.size() != right.size(): return false
		for key in left:
			if not right.has(key) or not _same_payload(left[key], right[key]): return false
		return true
	if left is Array:
		if left.size() != right.size(): return false
		for index in left.size():
			if not _same_payload(left[index], right[index]): return false
		return true
	return left == right

static func _valid_route(route: Array) -> bool:
	var path: Array = []
	for encounter in route:
		if not encounter is String or encounter not in reachable(path): return false
		path.append(encounter)
	return true

static func _valid_choices(choices: Array) -> bool:
	var seen := {}
	for choice in choices:
		if not choice is String or choice not in OFFERINGS or seen.has(choice): return false
		seen[choice] = true
	return true

static func _counter_valid(value: Variant, minimum: int = 0, maximum: int = 2147483647) -> bool:
	return typeof(value) == TYPE_INT and value >= minimum and value <= maximum

static func _counts_valid(value: Variant, require_native_cooldown: bool) -> bool:
	if not value is Dictionary: return false
	for source in value:
		if not source is String or not _counter_valid(value[source], 1): return false
		if not require_native_cooldown and source == "poison": continue
		var skill := authored_skill(source)
		if skill == null or (require_native_cooldown and skill.cooldown_ms <= 0): return false
	return true

static func authored_skill(id: String) -> Skill:
	_index_skills()
	return _skills.get(id)

static func _index_skills() -> void:
	if not _skills.is_empty(): return
	var content := BuildContentRegistry.adventure()
	var skills: Array[Skill] = []
	for class_def: ClassDef in content.classes.values():
		skills.append_array(class_def.base_skills)
	for tree: SubclassTree in content.trees.values():
		skills.append_array(tree.unlocked_skills)
		for unlock in tree.automatic_unlocks: skills.append(unlock.skill)
		for talent in tree.talents:
			skills.append_array(talent.unlocked_skills)
			for trigger in talent.triggered_skill_effects: skills.append(trigger.skill)
			for rank in talent.ranks:
				for trigger in rank.triggered_skill_effects: skills.append(trigger.skill)
	for item in LegendaryCatalog.all_items():
		skills.append_array(item.unlocked_skills)
		for trigger in item.triggered_skill_effects: skills.append(trigger.skill)
	for skill in skills:
		if skill != null and (not _skills.has(skill.id) or skill.cooldown_ms > _skills[skill.id].cooldown_ms):
			_skills[skill.id] = skill

static func signature_valid(signature: Dictionary, encounter: String, selected: Array) -> bool:
	for key in signature:
		match key:
			"hermit_learning":
				if encounter != "mysterious_hermit" or not _counts_valid(signature[key], false): return false
			"pumacorn_dodges":
				if encounter != "pumacorn" or not _counter_valid(signature[key]): return false
			"harpee_curses":
				if encounter != "banshee_harpee" or not _counts_valid(signature[key], true): return false
			"vial_physical", "vial_elemental":
				if encounter != FINALE or VIAL not in selected or not _counter_valid(signature[key]): return false
			"crown":
				if encounter != FINALE or CROWN not in selected or not _counter_valid(signature[key]): return false
			_: return false
	return true

static func result_signature_valid(signature: Dictionary, encounter: String, entry: Dictionary) -> bool:
	if not signature_valid(signature, encounter, entry.selected_offerings): return false
	var incoming: Dictionary = entry.entry_signature
	if entry.round > 1 and encounter in ["mysterious_hermit", "pumacorn"]:
		return signature == incoming
	for key in incoming:
		if incoming[key] is Dictionary:
			var outgoing: Dictionary = signature.get(key, {})
			for source in incoming[key]:
				if outgoing.get(source, 0) < incoming[key][source]: return false
		elif signature.get(key, 0) < incoming[key]:
			return false
	return true

static func _entry_error(entry: Variant, encounter: String, phase: Dictionary, seed: int, ascent_id: String) -> String:
	var template := round_entry()
	template.erase("result")
	if not _record(entry, template): return "Invalid mountain round entry."
	if entry.round < 1 or entry.round > ROUNDS[encounter]: return "Invalid mountain round number."
	if (entry.round == 1 and not entry.entry_signature.is_empty()) or not signature_valid(entry.entry_signature, encounter, entry.selected_offerings):
		return "Invalid mountain incoming signature."
	if encounter != FINALE:
		if not entry.locked_offers.is_empty() or not entry.selected_offerings.is_empty() or entry.mirror_instance_id != "" or entry.mirror_eligible_at_reveal:
			return "Finale choices belong to the finale."
		return ""
	if not _valid_choices(entry.selected_offerings) or entry.selected_offerings.size() not in [entry.round - 1, entry.round]:
		return "Invalid selected finale choices."
	var standard_pair := offers(seed, ascent_id, entry)
	# Accept the pair already committed by older summit saves.
	var legacy_pair := standard_pair.duplicate()
	if phase.mountain.get("summit_playtest", false) and entry.round == 1 and entry.mirror_eligible_at_reveal and MIRROR not in legacy_pair:
		legacy_pair[1] = MIRROR
	if entry.locked_offers != standard_pair and entry.locked_offers != legacy_pair:
		return "Invalid locked finale offers."
	if entry.selected_offerings.size() == entry.round and entry.selected_offerings.back() not in entry.locked_offers:
		return "Selected finale choice is absent from the locked pair."
	if MIRROR in entry.selected_offerings:
		if not instance_valid(entry.mirror_instance_id, phase): return "Invalid Frosted Mirror item identity."
	elif entry.mirror_instance_id != "":
		return "Unexpected Frosted Mirror item identity."
	return ""

static func _progression_error(entry: Dictionary, previous: Dictionary, encounter: String) -> String:
	if previous.is_empty():
		return "" if entry.round == 1 else "Mountain round has no previous victory."
	if previous.outcome == "loss":
		return "" if entry == previous.entry else "A failed mountain round changed its entry."
	if entry.round != previous.entry.round + 1 or entry.entry_signature != previous.signature:
		return "Mountain round skipped or lost its carried signature."
	if encounter == FINALE:
		if entry.selected_offerings.slice(0, entry.round - 1) != previous.entry.selected_offerings:
			return "Previously committed finale offerings changed."
		if previous.entry.mirror_instance_id != "" and entry.mirror_instance_id != previous.entry.mirror_instance_id:
			return "Previously committed Frosted Mirror identity changed."
	return ""

static func is_final_victory(result: Dictionary) -> bool:
	return result.get("encounter", "") == FINALE and result.get("outcome", "") == "win" \
		and result.get("entry", {}).get("round", 0) == ROUNDS[FINALE]


static func conquest_error(phase: Dictionary) -> String:
	for record in [phase.first_conquest, phase.latest_conquest]:
		if record.is_empty(): continue
		if not _record(record, conquest_record("", 1, [], [], 1)): return "Invalid mountain conquest record."
		if _identity_index(record.ascent_id, phase.run_id + "/ascent/", phase.next_ascent) == 0 or record.route_version != ROUTE_VERSION:
			return "Invalid mountain conquest identity."
		if not _valid_route(record.route) or record.route.is_empty() or record.route.back() != FINALE:
			return "Invalid mountain conquest route."
		if record.offerings.size() != 3 or not _valid_choices(record.offerings):
			return "Invalid mountain conquest offerings."
		if record.contract_level < 1 or record.contract_level > 30 or record.lives < 1 or record.lives > phase.max_lives:
			return "Invalid mountain conquest accounting."
	if phase.first_conquest.is_empty() != phase.latest_conquest.is_empty(): return "Inconsistent mountain conquest history."
	if phase.latest_conquest.is_empty(): return ""
	var first := _identity_index(phase.first_conquest.ascent_id, phase.run_id + "/ascent/", phase.next_ascent)
	var latest := _identity_index(phase.latest_conquest.ascent_id, phase.run_id + "/ascent/", phase.next_ascent)
	if first > latest or phase.first_conquest.contract_level > phase.latest_conquest.contract_level or (first == latest and phase.first_conquest != phase.latest_conquest):
		return "Inconsistent mountain conquest ordering."
	return ""

static func _withdrawals_error(rows: Array, reachable_nodes: Array, latest: Dictionary, phase: Dictionary, used_potions: Dictionary) -> String:
	for row in rows:
		if row.encounter not in reachable_nodes: return "Unreachable mountain withdrawal receipt."
		var previous: Dictionary = latest.get(row.encounter, {})
		var round_number: int = 1 if previous.is_empty() else previous.entry.round + int(previous.outcome == "win")
		if row.round != round_number or row.round > ROUNDS[row.encounter]: return "Invalid mountain withdrawal round."
		if not _record_spent_potions(row.potions, phase, used_potions): return "Invalid mountain withdrawal potions."
	return ""

static func _record_spent_potions(potions: Array, phase: Dictionary, used: Dictionary) -> bool:
	if POTIONS.owned_error(potions, phase, 3, used) != "": return false
	for potion in potions: used[potion.instance_id] = true
	return true

static func checkpoint_error(phase: Dictionary, seed: int) -> String:
	var mountain: Dictionary = phase.mountain
	var expedition: Dictionary = phase.expedition
	if mountain.is_empty():
		return "Mountain expedition is missing its ascent." if expedition.get("kind", "") == "mountain" else ""
	var summit_playtest: bool = mountain.get("summit_playtest", false) == true
	var template := fresh("", 1, summit_playtest)
	if mountain.has("peak_reward"): template["peak_reward"] = {}
	if not _record(mountain, template) or expedition.get("kind", "") != "mountain":
		return "Invalid mountain ascent record."
	if mountain.has("peak_reward"):
		var reward: Dictionary = mountain.peak_reward
		if not is_final_victory(phase.result) or not _record(reward, {"paths": [], "claimed": ""}):
			return "Invalid Peak Deeps reward checkpoint."
		var paths := LegendaryCatalog.all_paths()
		if reward.paths.size() > 3 or (reward.claimed != "" and reward.claimed not in reward.paths):
			return "Invalid Peak Deeps reward selection."
		var seen := {}
		for path in reward.paths:
			if path not in paths or seen.has(path): return "Invalid Peak Deeps reward item."
			seen[path] = true
	if mountain.ascent_id != "%s/ascent/%d" % [phase.run_id, phase.next_ascent - 1] or phase.next_ascent < 2 or mountain.route_version != ROUTE_VERSION:
		return "Invalid mountain ascent identity."
	if expedition.route_version != mountain.route_version or expedition.cleared_nodes != mountain.cleared_nodes or expedition.entered_encounter != mountain.active_encounter:
		return "Inconsistent mountain expedition checkpoint."
	if not _valid_route(mountain.cleared_nodes) or FINALE in mountain.cleared_nodes: return "Invalid mountain route progress."
	var cleared: Array = mountain.cleared_nodes
	if summit_playtest and not cleared.is_empty(): return "Invalid summit playtest route."
	var current_fork := reachable(cleared, summit_playtest)
	var branches := {}
	for index in cleared.size() - 1:
		if cleared[index] in BRANCH_POINTS: branches[cleared[index]] = cleared[index + 1]
	if expedition.branches != branches or expedition.last_cleared_node != ("" if cleared.is_empty() else cleared.back()):
		return "Invalid mountain branch commitment."
	if mountain.departure_lives < 1 or mountain.departure_lives > phase.max_lives or mountain.withdrawals != mountain.withdrawal_receipts.size():
		return "Invalid mountain life ledger."
	var active: String = mountain.active_encounter
	if active != "" and (active not in current_fork or not mountain.checkpoints.has(active)):
		return "Unreachable active mountain encounter."
	if expedition.attempt_sequence != mountain.receipts.size(): return "Invalid mountain attempt counter."
	var checkpoints: Dictionary = mountain.checkpoints
	var withdrawals_by_attempt := {}
	var previous_withdrawal_attempt := 0
	var expected_fled := {}
	for row in mountain.withdrawal_receipts:
		if not _record(row, withdrawal_receipt("", 0, 0, [])) or row.after_attempt < previous_withdrawal_attempt or row.after_attempt > expedition.attempt_sequence:
			return "Invalid mountain withdrawal receipt."
		previous_withdrawal_attempt = row.after_attempt
		if not withdrawals_by_attempt.has(row.after_attempt): withdrawals_by_attempt[row.after_attempt] = []
		withdrawals_by_attempt[row.after_attempt].append(row)
		if row.encounter in current_fork: expected_fled[row.encounter] = true
	if expedition.withdrawal_covered != withdrawals_by_attempt.has(expedition.attempt_sequence) or (expedition.withdrawal_covered and not phase.result.is_empty()):
		return "Invalid paid mountain withdrawal coverage."
	var fled := {}
	for encounter in mountain.fled_encounters:
		if not encounter is String or not checkpoints.has(encounter) or fled.has(encounter):
			return "Invalid fled mountain encounter identity."
		fled[encounter] = true
	if fled != expected_fled: return "Missing mountain withdrawal checkpoint or receipt."
	var won_path: Array = []
	var latest := {}
	var spent_lives: int = mountain.withdrawals
	var mirror_ids := {}
	var spent_potions := {}
	var remaining_charges: Array = []
	var previous_encounter := ""
	for index in mountain.receipts.size():
		var row: Variant = mountain.receipts[index]
		if not _record(row, receipt("", "", round_entry(), 0, false, {}, 0, [], [], {})) or row.schema != 1:
			return "Invalid mountain round receipt."
		var encounter: String = row.encounter
		var reachable_nodes := reachable(won_path, summit_playtest)
		if encounter not in reachable_nodes: return "Unreachable mountain receipt."
		var retreats: Array = withdrawals_by_attempt.get(index, [])
		var error := _withdrawals_error(retreats, reachable_nodes, latest, phase, spent_potions)
		if error != "": return error
		if previous_encounter != encounter and previous_encounter in reachable_nodes and not retreats.any(func(retreat: Dictionary) -> bool: return retreat.encounter == previous_encounter):
			return "Mountain branch switched without withdrawal."
		error = _entry_error(row.entry, encounter, phase, seed, mountain.ascent_id)
		if error != "": return error
		error = _progression_error(row.entry, latest.get(encounter, {}), encounter)
		if error != "": return error
		if encounter == FINALE and row.entry.selected_offerings.size() != row.entry.round: return "Mountain attempt is missing its finale choice."
		if row.attempt_id != "%s/attempt/%d" % [expedition.id, index + 1] or row.seed != attempt_seed(seed, mountain.ascent_id, encounter, row.entry.round, index + 1):
			return "Invalid mountain attempt identity."
		if row.summary != "%s round %d" % [encounter, row.entry.round]: return "Invalid mountain round summary."
		if row.outcome not in ["win", "loss"] or row.life_cost != (1 if row.outcome == "loss" else 0) or not _counter_valid(row.stolen_gold):
			return "Invalid mountain attempt accounting."
		if not metrics_valid(row.metrics): return "Invalid mountain round metrics."
		if not result_signature_valid(row.signature, encounter, row.entry): return "Invalid mountain result signature."
		if not _record_spent_potions(row.potions, phase, spent_potions): return "Invalid mountain potion receipt."
		if CATHEDRAL.blessing_error(row.blessing_charges) != "" or charged_blessings(row.blessing_charges) != row.blessing_charges:
			return "Invalid mountain blessing receipt."
		if index > 0 and row.blessing_charges != remaining_charges: return "Inconsistent mountain blessing charges."
		remaining_charges = CATHEDRAL.after_attempt(row.blessing_charges.duplicate(true))
		if row.entry.mirror_instance_id != "": mirror_ids[row.entry.mirror_instance_id] = true
		if row.outcome == "win" and row.entry.round == ROUNDS[encounter]: won_path.append(encounter)
		latest[encounter] = row
		previous_encounter = encounter
		spent_lives += row.life_cost
		if spent_lives > mountain.departure_lives: return "Invalid mountain life receipt."
	if mountain.departure_lives - spent_lives != phase.lives: return "Inconsistent mountain lives."
	var final_retreats: Array = withdrawals_by_attempt.get(expedition.attempt_sequence, [])
	var final_fork := reachable(won_path, summit_playtest)
	var retreat_error := _withdrawals_error(final_retreats, final_fork, latest, phase, spent_potions)
	if retreat_error != "": return retreat_error
	if previous_encounter in final_fork and active != previous_encounter and not final_retreats.any(func(retreat: Dictionary) -> bool: return retreat.encounter == previous_encounter):
		return "Mountain encounter left without withdrawal."
	if won_path != cleared:
		if active == "" or won_path != cleared + [active]: return "Mountain route advanced without a victory."
	for encounter in checkpoints:
		if not encounter is String or encounter not in current_fork: return "Unreachable mountain checkpoint."
		if encounter != active and not fled.has(encounter): return "Unentered mountain checkpoint."
		var entry: Variant = checkpoints[encounter]
		if not _record(entry, round_entry()): return "Invalid mountain checkpoint."
		var snapshot: Dictionary = entry.duplicate(true)
		snapshot.erase("result")
		var error := _entry_error(snapshot, encounter, phase, seed, mountain.ascent_id)
		if error != "": return error
		var last: Dictionary = latest.get(encounter, {})
		if not entry.result.is_empty():
			if encounter != active or not _same_payload(entry.result, last) or not _same_payload(snapshot, last.get("entry")):
				return "Mountain result does not match its attempt receipt."
		else:
			error = _progression_error(snapshot, last, encounter)
			if error != "": return error
		if entry.mirror_instance_id != "": mirror_ids[entry.mirror_instance_id] = true
	# Any current-fork receipt requires its checkpoint unless completion closed the fork.
	for encounter in current_fork:
		if latest.has(encounter) and not checkpoints.has(encounter): return "Missing fled mountain checkpoint."
	if mirror_ids.size() > 1 or (mountain.retired_mirror_id != "" and not mirror_ids.has(mountain.retired_mirror_id)):
		return "Inconsistent Frosted Mirror identity."
	var current: Dictionary = checkpoints.get(active, {})
	if expedition.round != current.get("round", 0): return "Invalid active mountain round."
	if not _same_payload(phase.result, current.get("result", {})): return "Invalid active mountain result."
	var conquest: Dictionary = phase.latest_conquest
	if conquest.get("ascent_id", "") == mountain.ascent_id:
		if phase.status != "alive" or not is_final_victory(phase.result):
			return "Conquest requires a settled final victory."
		if conquest.route != cleared + [FINALE] or conquest.offerings != current.selected_offerings or conquest.lives != phase.lives:
			return "Conquest does not match its final victory."
	var location := "ended" if phase.status == "failed" else ("expedition" if phase.result.is_empty() else "result")
	if (phase.status != "alive" and phase.status != "failed") or phase.location != location or (phase.status == "failed" and phase.lives != 0):
		return "Invalid mountain suspension location."
	return ""

static func resources_error(data: Dictionary) -> String:
	var mountain: Dictionary = data.phase7.mountain
	if mountain.is_empty(): return ""
	var mirror_id: String = mountain.checkpoints.get(FINALE, {}).get("mirror_instance_id", "")
	var gear: Array = data.get("inventory", []).duplicate()
	for field in ["equipped_weapon", "equipped_helm", "equipped_armor", "equipped_trinket", "equipped_charm", "equipped_legs", "equipped_hands"]:
		if data.get(field) != null: gear.append(data[field])
	var owned := {}
	for item in gear: owned[item.instance_id] = item
	var live_ids := owned.duplicate()
	for field in ["shop_offers", "pending_reward_choices", "cathedral_pending_gear", "carried_potions", "applied_fight_potions", "cathedral_pending_potions"]:
		for entry in data.get(field, []): live_ids[entry.instance_id] = true
	if mirror_id != "":
		if mirror_id == mountain.retired_mirror_id:
			if live_ids.has(mirror_id): return "Retired Frosted Mirror identity still owns an item."
		elif not owned.has(mirror_id) or owned[mirror_id].get("tier") != GearItem.Tier.LEGENDARY:
			return "Frosted Mirror target is not an owned Legendary item."
	var spent_count := 0
	for row in mountain.receipts + mountain.withdrawal_receipts:
		for potion in row.potions:
			if live_ids.has(potion.instance_id) or potion.instance_id == mirror_id:
				return "Spent mountain potion has a conflicting identity."
			spent_count += 1
	var held_count: int = data.get("carried_potions", []).size() + data.get("applied_fight_potions", []).size()
	if held_count + spent_count > UPGRADES.potion_capacity(data.get("town_services", UPGRADES.fresh())):
		return "Mountain potion usage exceeds the departure belt capacity."
	var blessings: Array = data.get("cathedral_blessings", [])
	for blessing in blessings:
		if not blessing is Dictionary: return "Mountain ascent requires materialized blessing records."
	if not mountain.receipts.is_empty():
		var last: Dictionary = mountain.receipts.back()
		if CATHEDRAL.after_attempt(last.blessing_charges.duplicate(true)) != charged_blessings(blessings):
			return "Mountain receipt does not match remaining blessing charges."
	var expected_phase := 5 if data.phase7.status == "failed" else (2 if not data.phase7.result.is_empty() else (4 if mountain.active_encounter == "" else 0))
	var expected_outcome := 3 if data.phase7.status == "failed" else (0 if data.phase7.result.is_empty() else (1 if data.phase7.result.outcome == "win" else 2))
	if data.get("run_phase") != expected_phase or data.get("run_outcome", 0) != expected_outcome or data.get("last_fight_won", false) != (expected_outcome == 1):
		return "Inconsistent mountain run phase."
	if data.get("active_contract") != null or data.get("current_route_node") != null or data.get("generated_active_contract") != null:
		return "Mountain ascent cannot own an active contract."
	if not data.get("pending_reward_choices", []).is_empty() or not data.get("reward_result_basis", {}).is_empty():
		return "Mountain ascent cannot own contract or tutorial rewards."
	var active_entry: Dictionary = mountain.checkpoints.get(mountain.active_encounter, {})
	if not data.get("applied_fight_potions", []).is_empty() and (expected_phase != 0 or active_entry.is_empty() or (mountain.active_encounter == FINALE and active_entry.selected_offerings.size() != active_entry.round)):
		return "Mountain potions require a ready round."
	return ""
