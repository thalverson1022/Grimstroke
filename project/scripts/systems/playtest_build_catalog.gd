extends RefCounted
## The same packaged loadouts used by the M8 balance probes.

const DIRECTORY := "res://data/playtest/"
const ItemState = preload("res://scripts/systems/item_modification_state.gd")
const BRACKETS := {"early": "Early", "middle": "Middle", "late": "Late", "ultra_late": "Ultra Late"}
const PRIMARIES := {"assassin": "Assassin", "bladedancer": "Bladedancer", "shadow": "Shadow", "thief": "Thief"}


static func fixture_path(bracket: String, primary: String) -> String:
	if not BRACKETS.has(bracket) or not PRIMARIES.has(primary): return ""
	return DIRECTORY + bracket + "_" + primary + ".json"


static func build_label(bracket: String, primary: String) -> String:
	var path := fixture_path(bracket, primary)
	if path.is_empty() or not FileAccess.file_exists(path): return ""
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(path))
	if not parsed.error.is_empty() or not parsed.data is Dictionary or not parsed.data.get("build") is Dictionary:
		return ""
	var build: Dictionary = parsed.data.build
	var secondary: String = PRIMARIES.get(str(build.get("secondary_tree_id", "")).trim_prefix("tree."), "")
	var label: String = PRIMARIES[primary]
	if not secondary.is_empty(): label += " / " + secondary
	return "%s · %d points" % [label, int(build.get("earned_talent_points", 0))]


static func start(state, bracket: String, primary: String, seed: int) -> String:
	var path := fixture_path(bracket, primary)
	if path.is_empty() or not FileAccess.file_exists(path): return "The selected test build is unavailable."
	var practice := TrainingRoomState.new()
	practice.content_registry = BuildContentRegistry.test_mode()
	if not practice.content_registry.error.is_empty():
		return "Test Mode could not load its build data. " + practice.content_registry.error
	var loaded := PracticeSaveSystem._apply_setup_text(practice, FileAccess.get_file_as_string(path))
	if loaded.status != "loaded" or practice.ranked_build == null or practice.selected_trees[0].id != "tree." + primary:
		return "The selected test build could not be loaded."
	var registry := BuildContentRegistry.adventure()
	var build := BuildSaveCodec.encode(practice, practice.content_registry)
	# Both registries contain the same live Rogue builds and have distinct save revisions.
	build.content_revision = registry.revision
	var decoded := BuildSaveCodec.decode(build, registry)
	if not decoded.error.is_empty(): return decoded.error

	var candidate = state.get_script().new()
	candidate.set_adventure_seed(seed)
	candidate.gold = practice.configured_gold
	for field in Phase7AdventureState.EQUIPMENT:
		candidate.set(field, _new_owned_item(practice.get(field), candidate.phase7))
	for item in practice.carried_items:
		candidate.inventory.append(_new_owned_item(item, candidate.phase7))
	BuildSaveCodec.apply(decoded, candidate)
	if not candidate.rotation_changes.removed.is_empty() or not candidate.rotation_changes.overflow.is_empty():
		candidate.free()
		return "The saved test macro could not be restored."
	candidate.phase7.tutorial_completed = true
	candidate.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	for index in RunFlow.tavern_encounter_count():
		candidate.claimed_reward_encounter_indices.append(index)
	if not candidate.start_generated_contract_loop_offer():
		candidate.free()
		return "The test contract board could not be generated."
	candidate.active_contract = null
	candidate.current_route_node = null
	if not candidate.initialize_town_shop():
		var error := SaveSystem.last_error
		candidate.free()
		return "Test Mode could not open Ponesville. " + error

	SaveSystem.session_only = true
	SaveSystem.copy_state(candidate, state)
	candidate.free()
	state.build_changed.emit()
	state.run_state_changed.emit()
	return ""


static func _new_owned_item(source: GearItem, adventure: Dictionary) -> GearItem:
	if source == null: return null
	var item := source.duplicate(true) as GearItem
	item.instance_id = Phase7AdventureState.allocate(adventure, "instance")
	item.next_affix_slot = 0
	var tokens := {}
	for modifier in item.affixes:
		var token := ItemState.allocate_slot(item)
		if modifier.slot_token.is_empty():
			modifier.original_roll = modifier.value - modifier.forge_component
			ItemState.Catalog.initialize_original_range(item, modifier)
		else:
			tokens[modifier.slot_token] = token
		modifier.slot_token = token
	for index in item.retired_affix_slots.size():
		var old := item.retired_affix_slots[index]
		var token := ItemState.allocate_slot(item)
		tokens[old] = token
		item.retired_affix_slots[index] = token
	item.selected_affix_slot = tokens.get(item.selected_affix_slot, item.selected_affix_slot)
	item.forged_affix_slot = tokens.get(item.forged_affix_slot, item.forged_affix_slot)
	var path := SaveSystem._source_path(source)
	if not path.is_empty(): item.set_meta("save_source_path", path)
	return item
