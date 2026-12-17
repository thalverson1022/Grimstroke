class_name SaveSystem
extends RefCounted
## Phase 7 Adventure envelope; startup retirement is Adventure-only.
## Gameplay transactions are memory-only. Only suspend_run writes an Adventure.
## Gear and generated-contract value encodings retain their inherited policies.

const LEGACY_SAVE_PATH := "user://save.json"
const SAVE_PATH := "user://adventure_p7.json"
const SAVE_VERSION := 10
const RULESET := "grimstroke.phase7.m8"
const M6_SAVE_VERSION := 9
const M6_RULESET := "grimstroke.phase7.m6"
const M5_SAVE_VERSION := 8
const M5_RULESET := "grimstroke.phase7.m5"
const TOWN_UPGRADES = preload("res://scripts/systems/town_upgrade_catalog.gd")
const SUSPENSION := "explicit-save-and-quit-v1"
const T3_STAT_IDS := ["cooldown_reduction", "increased_buff_duration", "crit_applies_penetration", "crit_applies_potency", "inventory_economy_stats"]
const GENERATED_CONTRACT_SAVE_SCHEMA_VERSION := 1
const ContractRouteGeneratorScript := preload("res://scripts/systems/contract_route_generator/contract_route_generator.gd")
const RuntimeMonsterGeneratorScript := preload("res://scripts/systems/runtime_monster_generator/runtime_monster_generator.gd")
const RuntimeArchetypeLibraryLoaderScript := preload("res://scripts/systems/runtime_monster_generator/runtime_archetype_library_loader.gd")
const StatCatalog := preload("res://scripts/systems/stat_catalog.gd")

static var save_path := SAVE_PATH
## Test Mode is memory-only. Guard every Adventure persistence entry point.
static var session_only := false
static var last_generated_load_notices := PackedStringArray()
static var last_gear_load_notices := PackedStringArray()
static var last_route_decode_error := ""
static var _town_save_queue: WeakRef
static var _staged_owner: WeakRef
static var _stage_running := false

static func register_town_save_queue(queue: Node) -> void:
	_town_save_queue = weakref(queue)

static func _staged_blocked() -> bool:
	return _staged_owner != null and is_instance_valid(_staged_owner.get_ref()) and not _stage_running

static func _reserve_staged(owner: Object) -> bool:
	if _staged_owner != null and is_instance_valid(_staged_owner.get_ref()): return false
	_staged_owner = weakref(owner)
	return true

static func _release_staged(owner: Object) -> void:
	if _staged_owner != null and _staged_owner.get_ref() == owner: _staged_owner = null

static func _run_staged(owner: Object, content: BuildContentRegistry, action: Callable) -> Variant:
	assert(_staged_owner != null and _staged_owner.get_ref() == owner and _registry_scope_depth == 0)
	_stage_running = true
	_registry_scope_depth += 1
	_operation_registry = content
	var result: Variant = action.call()
	_end_registry_scope()
	_stage_running = false
	return result

## Presentation adapter for the existing synchronous Town save/retry flow.
static func town_save_status() -> Dictionary:
	var queue = _town_save_queue.get_ref() if _town_save_queue != null else null
	if is_instance_valid(queue): return queue.status()
	var loop := Engine.get_main_loop()
	var game = loop.root.get_node_or_null("GameRoot") if loop is SceneTree else null
	var screen = game.get("_current_screen") if game != null else null
	if not is_instance_valid(screen) or not screen.has_method("_retry_pending_save"):
		return {"pending": false, "dirty": false, "error": ""}
	var dirty: bool = screen.get("_save_dirty")
	return {"pending": false, "dirty": dirty, "error": "Build changes are not saved." if dirty else ""}

static func retry_town_save() -> void:
	var queue = _town_save_queue.get_ref() if _town_save_queue != null else null
	if is_instance_valid(queue):
		queue.retry()
		return
	var loop := Engine.get_main_loop()
	var game = loop.root.get_node_or_null("GameRoot") if loop is SceneTree else null
	var screen = game.get("_current_screen") if game != null else null
	if is_instance_valid(screen) and screen.has_method("_retry_pending_save"): screen._retry_pending_save()


static func has_save() -> bool:
	if _staged_blocked(): return false
	if session_only or not Phase7AdventureBoundary.paths_valid(): return false
	var candidate = load("res://scripts/autoload/build_state.gd").new()
	var outcome := load_run_result(candidate)
	candidate.free()
	return outcome.status == "loaded"

static func has_saved_file() -> bool:
	if _staged_blocked(): return false
	if session_only or not Phase7AdventureBoundary.paths_valid(): return false
	for base in [save_path, Phase7AdventureBoundary.old_adventure_path, Phase7AdventureBoundary.legacy_path]:
		for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]:
			if FileAccess.file_exists(base + suffix): return true
	return false

## Only the already-confirmed New Adventure action calls this. Practice/settings
## and shared epoch markers are never part of this replacement.
static func delete_save() -> bool:
	if _staged_blocked():
		last_error = "Adventure save is in progress."
		return false
	if session_only: return true
	_clear_parsed_json()
	if not Phase7AdventureBoundary.paths_valid():
		last_error = "Invalid Adventure save namespace."
		return false
	# Retain the committed Adventure until every other retirement operation has
	# succeeded. A failed New Adventure must retain the parked suspension.
	var source := save_path if FileAccess.file_exists(save_path) else save_path + ".bak"
	var retired: Array[String] = []
	for base in [save_path, Phase7AdventureBoundary.old_adventure_path, Phase7AdventureBoundary.legacy_path]:
		for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]:
			if base + suffix != source: retired.append(base + suffix)
	for path in retired:
		if FileAccess.file_exists(path) and (_fault("delete:" + path) or DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK):
			last_error = "Could not remove Adventure save; retry New Adventure."
			return false
	if not Phase7AdventureBoundary.initialize(source):
		last_error = Phase7AdventureBoundary.last_error
		return false
	if FileAccess.file_exists(source) and (_fault("delete:" + source) or DirAccess.remove_absolute(ProjectSettings.globalize_path(source)) != OK):
		last_error = "Could not remove Adventure save; retry New Adventure."
		return false
	_failed_suspend = {}
	_failed_commit_files = {}
	return true

## Normal temp-file replacement. This does not claim power-loss durability.
static var registry_override: BuildContentRegistry = null
static var last_load_result: Dictionary = {}
static var last_error := ""
## One synchronous persistence operation uses one packaged content snapshot.
## Rebuilding all ranked trees for each validation/encode step caused save stalls.
## The outer wrapper releases it even on failure; later operations build afresh.
static var _registry_scope_depth := 0
static var _operation_registry: BuildContentRegistry = null
static var _operation_authored_gear_paths: Dictionary = {}
static var _operation_authored_gear_indexed := false
static var _operation_json: Dictionary = {}
static var _operation_generated_contracts: Dictionary = {}
static var _operation_generated_contract_bytes := 0
const GENERATED_DECODE_MAX_ENTRIES := 8
const GENERATED_DECODE_MAX_BYTES := 2000000
## Only pure strict-JSON results survive operations. Resources and validation
## results never enter this bounded cache; every gate still rereads its file.
const PARSED_JSON_MAX_ENTRIES := 3
const PARSED_JSON_MAX_CHARS := 2000000
const PARSED_JSON_MAX_ENTRY_CHARS := 1000000
static var _parsed_json: Dictionary = {}
static var _parsed_json_order: Array[String] = []
static var _parsed_json_chars := 0

static func _clear_parsed_json() -> void:
	_parsed_json.clear()
	_parsed_json_order.clear()
	_parsed_json_chars = 0

static func registry() -> BuildContentRegistry:
	if _staged_blocked(): return BuildContentRegistry.adventure()
	if registry_override != null: return registry_override
	if _registry_scope_depth == 0: return BuildContentRegistry.adventure()
	if _operation_registry == null: _operation_registry = BuildContentRegistry.adventure()
	return _operation_registry

static func _decode_build(value: Variant) -> Dictionary:
	var content := registry()
	if registry_override == null and not write_fault.is_valid() and _registry_scope_depth > 0 and content == _operation_registry:
		return BuildSaveCodec._decode_validated_operation(value, content)
	return BuildSaveCodec.decode(value, content)

static func _end_registry_scope() -> void:
	_registry_scope_depth -= 1
	if _registry_scope_depth == 0:
		_operation_registry = null
		_operation_authored_gear_paths.clear()
		_operation_authored_gear_indexed = false
		_operation_json.clear()
		_operation_generated_contracts.clear()
		_operation_generated_contract_bytes = 0

## Always read the file at the call site. Only exact unchanged text may reuse a
## strict parse inside this synchronous operation. Return detached dictionaries
## so a validator/candidate cannot modify another gate's cached parse.
static func _strict_read(text: String) -> Dictionary:
	if _registry_scope_depth > 0 and _operation_json.has(text): return _operation_json[text].duplicate(true)
	var parsed: Dictionary
	if _parsed_json.has(text):
		_parsed_json_order.erase(text)
		_parsed_json_order.append(text)
		parsed = _parsed_json[text].duplicate(true)
	else:
		parsed = StrictSaveJson.read(text)
		if parsed.error == "" and text.length() <= PARSED_JSON_MAX_ENTRY_CHARS:
			while not _parsed_json_order.is_empty() and (_parsed_json_order.size() >= PARSED_JSON_MAX_ENTRIES or _parsed_json_chars + text.length() > PARSED_JSON_MAX_CHARS):
				var evicted: String = _parsed_json_order.pop_front()
				_parsed_json_chars -= evicted.length()
				_parsed_json.erase(evicted)
			_parsed_json[text] = parsed.duplicate(true)
			_parsed_json_order.append(text)
			_parsed_json_chars += text.length()
	if _registry_scope_depth > 0: _operation_json[text] = parsed.duplicate(true)
	return parsed

static func write_json(path: String, data: Dictionary) -> bool:
	if _staged_blocked(): return false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t", true, true))
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK:
		return false
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	if dir.file_exists(path.get_file()) and dir.remove(path.get_file()) != OK:
		return false
	return dir.rename(path.get_file() + ".tmp", path.get_file()) == OK

## Focused IO fault injection; never enabled in production.
static var write_fault: Callable

static func _fault(stage: String) -> bool:
	return write_fault.is_valid() and bool(write_fault.call(stage))

static func _write_generation(data: Dictionary) -> bool:
	for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]:
		if FileAccess.file_exists(save_path + suffix):
			last_error = "Existing Adventure files were preserved; resume or replace them first."
			return false
	if _fault("write"): return false
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null: return false
	# Saves are machine data. Compact formatting avoids scanning indentation on
	# every strict read; sorted keys and full numeric precision are unchanged.
	var payload := JSON.stringify(data, "", true, true)
	file.store_string(payload)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or _fault("flush"): return false
	var written := FileAccess.get_file_as_string(save_path + ".tmp")
	var parsed := _strict_read(written)
	# JSON intentionally normalizes typed/packed metadata arrays. Verify the
	# exact written payload and fully decode its supported serialized form.
	if written != payload or parsed.error != "" or typeof(parsed.data) != TYPE_DICTIONARY: return false
	var validation := _full_data_error(parsed.data)
	if validation != "":
		last_error = "Temporary Adventure failed validation: " + validation
		return false
	if _fault("replacement"): return false
	for suffix in ["", ".bak", ".recovery", ".recovery.failed"]:
		if FileAccess.file_exists(save_path + suffix):
			last_error = "Adventure namespace changed while saving; existing files were preserved."
			return false
	if FileAccess.get_file_as_string(save_path + ".tmp") != payload: return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".tmp"), ProjectSettings.globalize_path(save_path)) == OK

static func save_run(state) -> bool:
	# Compatibility entry point for ordinary build-change listeners. Never read
	# or write Adventure files here, even when a suspension exists on Title.
	last_error = ""
	if session_only: return true
	var candidate = state.get_script().new()
	copy_state(state, candidate)
	candidate.phase7 = state.phase7.duplicate(true)
	Phase7AdventureState.prepare_items(candidate)
	last_error = _memory_error(candidate)
	if last_error != "":
		candidate.free()
		return false
	candidate.phase7.revision += 1
	state.phase7 = candidate.phase7.duplicate(true)
	for field in Phase7AdventureState.EQUIPMENT:
		_copy_item_identity(candidate.get(field), state.get(field))
	for field in ["inventory", "shop_offers", "pending_reward_choices"]:
		for i in state.get(field).size(): _copy_item_identity(candidate.get(field)[i], state.get(field)[i])
	candidate.free()
	return true

## Trusted in-process actions already own detached Resources and route graphs.
## Validate their mutable invariants without encoding/decoding an entire save.
static func _memory_error(state) -> String:
	var error := Phase7AdventureState.error(state.phase7, false, Phase7AdventureState.SCHEMA, state.adventure_seed)
	if error != "": return error
	var ending: Dictionary = state.phase7.c30_completion
	if not ending.is_empty():
		var rewards: bool = ending.stage == "rewards"
		if state.completed_contract_count != 30 or not state.pending_contract_offers.is_empty() or state.phase7.reserved_offer_id != "":
			return "Invalid C30 completion accounting."
		if rewards and (state.run_phase != state.RunPhase.RESULT or not state._is_terminal_contract_victory_pending() or state.phase7.expedition.get("kind") != "contract"):
			return "Invalid final contract rewards."
		if not rewards and (state.run_phase != state.RunPhase.RUN_ENDED or state.has_pending_reward_choice() or not state.phase7.expedition.is_empty()):
			return "Invalid completed Adventure summary."
	var ownership := {"phase7": state.phase7, "run_phase": state.run_phase}
	var equipment_slots := [GearItem.SlotType.WEAPON, GearItem.SlotType.HELM, GearItem.SlotType.ARMOR, GearItem.SlotType.TRINKET, GearItem.SlotType.CHARM, GearItem.SlotType.LEGS, GearItem.SlotType.HANDS]
	for field in Phase7AdventureState.EQUIPMENT:
		var item: GearItem = state.get(field)
		if item != null and item.slot != equipment_slots[Phase7AdventureState.EQUIPMENT.find(field)]: return "Equipped item has the wrong slot."
		ownership[field] = _gear_entry_to_data(state.get(field))
	for field in ["inventory", "shop_offers", "pending_reward_choices", "cathedral_pending_gear"]:
		ownership[field] = _gear_list_to_data(state.get(field))
	error = Phase7AdventureState.item_error(ownership)
	if error != "": return error
	if not state.is_test_mode:
		for field in ["town_services", "relic_purchase_order", "town_shop_slots", "town_potion_offers", "potion_reroll_count", "carried_potions", "applied_fight_potions", "town_upgrade_offers", "shop_round_index", "shop_reroll_count", "shop_reroll_cost", "shop_reroll_used"]: ownership[field] = state.get(field)
		for field in ["cathedral_pending_potions", "cathedral_pending_blessing", "cathedral_return_position", "cathedral_blessings", "cathedral_result", "cathedral_intro_beat"]:
			ownership[field] = state.get(field)
		error = _town_stock_error(ownership)
		if error != "": return error
	if not state.phase7.mountain.is_empty():
		for field in ["run_outcome", "last_fight_won", "active_contract", "current_route_node", "carried_potions", "applied_fight_potions", "cathedral_pending_potions", "cathedral_blessings", "reward_result_basis"]:
			ownership[field] = state.get(field)
		error = Phase7AdventureState.MOUNTAIN.resources_error(ownership)
		if error != "": return error
	if state.gold < 0: return "Invalid Adventure wallet."
	if state.earned_talent_points < 0 or state.earned_talent_points > BuildProgression.POINT_CAP or state.selected_trees.size() > 2: return "Invalid Adventure build budget or roles."
	if state.ranked_build == null and not state.selected_trees.is_empty(): return "Missing ranked allocation."
	for tree in state.selected_trees:
		if tree == null or state.selected_class == null: return "Missing build class or tree."
		var owned := false
		for allowed in state.selected_class.trees:
			if allowed.id == tree.id: owned = true
		if not owned: return "Tree does not belong to this class."
	if state.ranked_build != null:
		var build: RankedBuild = state.ranked_build
		if build.budget() != state.earned_talent_points or build.trees().size() != state.selected_trees.size(): return "Ranked build budget or roles changed."
		for i in state.selected_trees.size():
			if state.selected_trees[i] == null or build.trees()[i].id != state.selected_trees[i].id: return "Ranked build roles changed."
		error = RankedBuild.validate(build.primary_tree(), build.secondary_tree(), state.earned_talent_points, build.rank_map())
		if error != "": return error
	var stats: PlayerStats = state.current_player_stats()
	return stats.derivation_error

## The sole persistent Adventure snapshot entry point. Its callers are the
## explicit Save & Quit actions; gameplay listeners use save_run above.
static func suspend_run(state) -> bool:
	last_error = ""
	if session_only: return true
	if state.phase7.status != "alive" or state.run_phase == state.RunPhase.RUN_ENDED:
		last_error = "Only an unfinished Adventure can be saved."
		return false
	if _staged_blocked():
		last_error = "Adventure save is in progress."
		return false
	if not _recover_failed_suspend(state): return false
	var before_files := _commit_files()
	_registry_scope_depth += 1
	var result := _save_run(state)
	_end_registry_scope()
	if not result and before_files[""] == null and before_files[".tmp"] == null and before_files[".bak"] == null and before_files[".recovery"] == null and before_files[".recovery.failed"] == null and FileAccess.file_exists(save_path + ".tmp"):
		_failed_suspend = {"run_id": state.phase7.run_id, "files": _commit_files()}
	else:
		_failed_suspend = {}
	return result

static var _failed_suspend: Dictionary = {}

static func _recover_failed_suspend(state) -> bool:
	if _failed_suspend.is_empty(): return true
	if _failed_suspend.run_id != state.phase7.run_id or _failed_suspend.files != _commit_files():
		last_error = "Adventure files changed after the failed Save & Quit; they were preserved."
		return false
	# These exact files were created by our failed attempt. They cannot be a
	# prior playable checkpoint, and removal never changes the active state.
	for suffix in [".tmp"]:
		if FileAccess.file_exists(save_path + suffix) and DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + suffix)) != OK:
			_failed_suspend.files = _commit_files()
			last_error = "Could not clean up the failed Save & Quit; retry."
			return false
	_failed_suspend = {}
	return true

static func _save_run(state) -> bool:
	last_error = ""
	if session_only: return true
	if not Phase7AdventureBoundary.is_ready():
		last_error = "Initialize the Adventure release boundary before saving."
		return false
	# A playable session never overwrites a parked suspension. Resume consumes
	# it first; New Adventure explicitly retires it before starting.
	for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]:
		if FileAccess.file_exists(save_path + suffix):
			last_error = "An existing Adventure suspension must be resumed or replaced first."
			return false
	# Clone before assigning identities, advancing revision or preparing resources.
	var candidate = state.get_script().new()
	copy_state(state, candidate)
	candidate.phase7 = state.phase7.duplicate(true)
	Phase7AdventureState.prepare_items(candidate)
	candidate.phase7.revision += 1
	var data := _serialize(candidate)
	data["suspension"] = SUSPENSION
	var validation := _full_data_error(data)
	if validation == "":
		var stats: PlayerStats = candidate.current_player_stats()
		validation = stats.derivation_error
	if validation != "":
		last_error = validation
		candidate.free()
		return false
	if not _write_generation(data):
		if last_error == "": last_error = "Adventure write failed; previous generation and candidate were preserved."
		candidate.free()
		return false
	state.phase7 = candidate.phase7.duplicate(true)
	# Explicit suspension assigns identity metadata without replacing Resources
	# already bound to buttons, tooltips and reward callbacks.
	for field in Phase7AdventureState.EQUIPMENT:
		_copy_item_identity(candidate.get(field), state.get(field))
	for field in ["inventory", "shop_offers", "pending_reward_choices", "cathedral_pending_gear"]:
		for i in state.get(field).size(): _copy_item_identity(candidate.get(field)[i], state.get(field)[i])
	candidate.free()
	return true

static func _copy_item_identity(source: GearItem, destination: GearItem) -> void:
	if source == null or destination == null or destination.resource_path != "": return
	destination.instance_id = source.instance_id
	destination.next_affix_slot = source.next_affix_slot
	destination.retired_affix_slots = source.retired_affix_slots.duplicate()
	for i in source.affixes.size():
		destination.affixes[i].slot_token = source.affixes[i].slot_token
		destination.affixes[i].original_roll = source.affixes[i].original_roll
		destination.affixes[i].range_id = source.affixes[i].range_id
		destination.affixes[i].range_revision = source.affixes[i].range_revision

## Consumers construct their outcome on this detached snapshot, then submit the
## original revision and unique action ID. Failed commits leave live state alone.
static func detached_candidate(state):
	var candidate = state.get_script().new()
	var memo := {}
	for property in state.get_script().get_script_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			candidate.set(property.name, _clone_value(state.get(property.name), memo))
	if state.ranked_build != null:
		candidate.ranked_build = RankedBuild.new()
		candidate.ranked_build.configure(candidate.selected_trees[0] if candidate.selected_trees.size() > 0 else null, candidate.selected_trees[1] if candidate.selected_trees.size() > 1 else null, state.ranked_build.budget(), state.ranked_build.rank_map())
	# The compact committed reward basis is the resumable result authority.
	# CombatResult timelines are presentation objects, never candidate authority.
	if state.last_combat_result != null and state.phase7.mountain.is_empty():
		candidate.reward_result_basis.merge({"is_valid": state.last_combat_result.is_valid,
			"is_win": state.last_combat_result.is_win, "overkill_damage": state.last_combat_result.overkill_damage}, true)
	candidate.last_combat_result = null
	Phase7AdventureState.prepare_items(candidate)
	return candidate

static func _clone_value(value: Variant, memo: Dictionary) -> Variant:
	if value is Resource:
		# Imported presentation assets are immutable; cloning their image/audio
		# storage is costly and unnecessary for gameplay isolation.
		if value.get_script() == null: return value
		var key: int = value.get_instance_id()
		if memo.has(key): return memo[key]
		var clone: Resource = value.duplicate(false)
		memo[key] = clone
		if _source_path(value) != "": clone.set_meta("save_source_path", _source_path(value))
		for property in value.get_property_list():
			if property.usage & PROPERTY_USAGE_STORAGE and property.name not in ["script", "resource_path"]:
				clone.set(property.name, _clone_value(value.get(property.name), memo))
		return clone
	if value is Array:
		var clone: Array = value.duplicate(false)
		for i in clone.size(): clone[i] = _clone_value(value[i], memo)
		return clone
	if value is Dictionary:
		var clone: Dictionary = {}
		for key in value: clone[key] = _clone_value(value[key], memo)
		return clone
	return value

# Only this process's exact failed transaction may be recovered by Retry.
# Startup/foreign/changed candidates continue through explicit title recovery.
static var _failed_commit_files: Dictionary = {}

static func _commit_files() -> Dictionary:
	var result := {"path": ProjectSettings.globalize_path(save_path)}
	for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]:
		result[suffix] = FileAccess.get_file_as_string(save_path + suffix) if FileAccess.file_exists(save_path + suffix) else null
	return result

static func _recover_failed_commit(state) -> bool:
	if _failed_commit_files.is_empty(): return true
	if not FileAccess.file_exists(save_path + ".tmp") and not FileAccess.file_exists(save_path + ".recovery"):
		_failed_commit_files = {}
		return true
	if _failed_commit_files.run_id != state.phase7.run_id or _failed_commit_files.revision != state.phase7.revision or _failed_commit_files.files != _commit_files():
		last_error = "Adventure files changed after the failed save; explicit recovery is required."
		return false
	# A real flush failure may leave our own partial JSON. Verify the retained
	# committed authority before discarding that exact, known failed candidate.
	var source := save_path if FileAccess.file_exists(save_path) else save_path + ".bak"
	var committed := _strict_read(FileAccess.get_file_as_string(source))
	if committed.error != "" or typeof(committed.data) != TYPE_DICTIONARY or _full_data_error(committed.data) != "" or committed.data.phase7.run_id != state.phase7.run_id or committed.data.phase7.revision != state.phase7.revision:
		last_error = "Committed Adventure changed; explicit recovery is required."
		return false
	if FileAccess.file_exists(save_path + ".tmp"):
		var pending := _strict_read(FileAccess.get_file_as_string(save_path + ".tmp"))
		if pending.error != "" or typeof(pending.data) != TYPE_DICTIONARY or _full_data_error(pending.data) != "":
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + ".tmp")) != OK: return false
	if not recover_previous_generation():
		_failed_commit_files.files = _commit_files()
		return false
	_failed_commit_files = {}
	return true

static func commit_candidate(state, candidate, expected_revision: int, action_id: String, notify_build_change: bool = true) -> bool:
	if _staged_blocked():
		last_error = "Adventure save is in progress."
		return false
	last_error = ""
	if expected_revision != state.phase7.revision or candidate.phase7.revision != expected_revision or candidate.phase7.run_id != state.phase7.run_id or state.phase7.actions.has(action_id) or action_id != "%s/action/%d" % [state.phase7.run_id, state.phase7.next_action]:
		last_error = "Stale or duplicate Adventure action."
		return false
	candidate.phase7.actions.append(action_id)
	candidate.phase7.next_action += 1
	Phase7AdventureState.prepare_items(candidate)
	last_error = _memory_error(candidate)
	if last_error != "":
		candidate.phase7.actions.erase(action_id)
		candidate.phase7.next_action -= 1
		return false
	candidate.phase7.revision += 1
	copy_state(candidate, state)
	if notify_build_change: state.build_changed.emit()
	state.run_state_changed.emit()
	state.lock_changed.emit()
	return true

static func _data_error(data: Dictionary) -> String:
	return _validated_data(data).error

## Share this call's validated build with its dry-run/load consumer.
## The same immutable input formerly decoded and validated the build twice.
static func _validated_data(data: Dictionary, validate_retired: bool = false) -> Dictionary:
	if data.has("suspension") and (typeof(data.suspension) != TYPE_STRING or data.suspension != SUSPENSION): return {"error": "Unsupported Adventure suspension marker."}
	if typeof(data.get("save_version")) != TYPE_INT: return {"error": "Invalid Adventure save version."}
	var m5: bool = data.save_version == M5_SAVE_VERSION and data.get("ruleset") == M5_RULESET
	var m6: bool = data.save_version == M6_SAVE_VERSION and data.get("ruleset") == M6_RULESET
	var current: bool = data.save_version == SAVE_VERSION and data.get("ruleset") == RULESET
	if not current and not (validate_retired and (m5 or m6)):
		return {"error": "Unsupported Adventure envelope or ruleset."}
	var seed: Variant = data.get("adventure_seed", 1)
	if typeof(seed) != TYPE_INT: return {"error": "Invalid Adventure seed."}
	var schema := Phase7AdventureState.M5_SCHEMA if m5 else Phase7AdventureState.SCHEMA
	var error := Phase7AdventureState.error(data.get("phase7"), false, schema, seed)
	if error != "": return {"error": error}
	error = Phase7AdventureState.item_error(data)
	if error != "": return {"error": error}
	if not _valid_run_shapes(data) or not _valid_build_shape(data.get("build")): return {"error": "Invalid Adventure data."}
	var stock_error := _town_stock_error(data)
	if stock_error != "": return {"error": stock_error}
	var offer_notices := PackedStringArray()
	var offers := _pending_contract_offers_from_data(data.get("pending_contract_offers"), offer_notices)
	if not offers.get("ok", false): return {"error": "Invalid exact contract offers: " + last_route_decode_error}
	var ids := {}
	for offer in offers.offers:
		var id := _contract_key(offer)
		if id == "" or ids.has(id): return {"error": "Duplicate contract offer identity."}
		ids[id] = true
	if data.phase7.reserved_offer_id != "" and not ids.has(data.phase7.reserved_offer_id): return {"error": "Reserved offer is not owned."}
	if not data.phase7.expedition.is_empty() and data.phase7.expedition.kind == "contract" and (data.phase7.expedition.offer_id == "" or not ids.has(data.phase7.expedition.offer_id) or data.phase7.expedition.offer_id != data.phase7.reserved_offer_id): return {"error": "Invalid expedition offer reference."}
	if m5:
		var cycle := Phase7AdventureState.ROSTER.from_m5(seed, data.get("defeated_generated_boss_ids", []), offers.offers)
		data = data.duplicate()
		data["save_version"] = SAVE_VERSION
		data["ruleset"] = RULESET
		data["phase7"] = Phase7AdventureState.from_m5(data.phase7, cycle)
	else:
		error = Phase7AdventureState.MOUNTAIN.resources_error(data)
		if error != "": return {"error": error}
		if not data.phase7.c30_completion.is_empty() and (data.get("completed_contract_count") != 30 or data.get("run_phase") != 5):
			return {"error": "Invalid completed C30 checkpoint."}
	var decoded := _decode_build(data.build)
	offers["notices"] = offer_notices
	return {"error": decoded.error, "decoded": decoded, "offer_data": offers, "data": data}

## Full dry-run decoding is also required for backup rotation: an unsupported
## nested route cannot be discarded merely because its envelope is recognized.
static func _full_data_error(data: Dictionary, validate_retired: bool = false) -> String:
	var checked := _validated_data(data, validate_retired)
	var error: String = checked.error
	if error != "": return error
	data = checked.data
	var decoded: Dictionary = checked.decoded
	error = _legacy_build_fields_error(data)
	if error != "": return error
	var candidate = load("res://scripts/autoload/build_state.gd").new()
	var legacy := data.duplicate(true)
	legacy["selected_class"] = null
	legacy["selected_trees"] = []
	legacy["selected_talents"] = []
	legacy["rotation_skill_ids"] = []
	legacy["earned_talent_points"] = decoded.budget
	if not _deserialize(legacy, candidate, checked.offer_data):
		candidate.free()
		return "Unsupported nested Adventure generation."
	BuildSaveCodec.apply(decoded, candidate)
	var stats: PlayerStats = candidate.current_player_stats()
	error = _loaded_checkpoint_error(candidate, decoded, stats)
	candidate.free()
	return error

static func _legacy_build_fields_error(data: Dictionary) -> String:
	for field in ["selected_class", "selected_trees", "selected_talents", "rotation_skill_ids", "earned_talent_points"]:
		if data.has(field): return "Duplicate legacy build fields in version-2 save."
	return ""

static func _loaded_checkpoint_error(candidate, decoded: Dictionary, stats: PlayerStats) -> String:
	if decoded.trees.size() > 1 and candidate.active_contract == null and candidate.completed_contract_count == 0:
		return "Secondary tree is unavailable at this Adventure checkpoint."
	if stats.derivation_error != "": return stats.derivation_error
	if not candidate.secondary_subclass_offer_ids.is_empty():
		var seen: Array[String] = []
		for id in candidate.secondary_subclass_offer_ids:
			if decoded.trees.is_empty() or seen.has(id) or not registry().trees.has(id) or id == decoded.trees[0].id:
				return "Invalid secondary subclass offers."
			seen.append(id)
		if seen.size() != 2: return "Invalid secondary subclass offers."
	return ""

## Compatibility boolean; UI uses the detailed outcome to distinguish reset/failure.
static func load_run(state) -> bool:
	return load_run_result(state).status == "loaded"

static func _outcome(status: String, message: String = "", persisted: bool = false) -> Dictionary:
	last_load_result = {"status": status, "message": message, "persisted": persisted}
	return last_load_result

static func load_run_result(state) -> Dictionary:
	if _staged_blocked(): return {"status": "busy", "message": "Adventure save is in progress.", "persisted": false}
	_registry_scope_depth += 1
	var result := _load_run_result(state)
	_end_registry_scope()
	return result

static func _load_run_result(state) -> Dictionary:
	if session_only:
		return _outcome("failed", "Test Mode does not load Adventure saves.")
	if not Phase7AdventureBoundary.paths_valid():
		return _outcome("failed", "Invalid Adventure save namespace.")
	var source := save_path
	var recovered := false
	if not FileAccess.file_exists(source) and FileAccess.file_exists(source + ".bak"):
		source += ".bak"
		recovered = true
	if not FileAccess.file_exists(source):
		return _outcome("missing", "An uncommitted candidate requires confirmed replacement." if FileAccess.file_exists(save_path + ".tmp") else "")
	var file := FileAccess.open(source, FileAccess.READ)
	if file == null:
		return _outcome("failed", "Could not read Adventure save.")
	var parsed := _strict_read(file.get_as_text())
	file.close()
	if parsed.error != "" or typeof(parsed.data) != TYPE_DICTIONARY:
		return _outcome("failed", "Invalid save JSON: " + parsed.error)
	var data: Dictionary = parsed.data
	if typeof(data.get("suspension")) != TYPE_STRING or data.suspension != SUSPENSION:
		return _outcome("not-suspended", "This older autosave was preserved. Only Save & Quit Adventures can be resumed.")
	var checked := _validated_data(data)
	if checked.error != "": return _outcome("failed", checked.error)
	data = checked.data
	if data.phase7.status != "alive" or data.get("run_phase") == state.RunPhase.RUN_ENDED:
		return _outcome("not-suspended", "Ended Adventures cannot be resumed.")
	var preflight_error := gear_payload_error(data, true)
	if preflight_error != "":
		return _outcome("failed", preflight_error)
	for obsolete_field in ["selected_class", "selected_trees", "selected_talents", "rotation_skill_ids", "earned_talent_points"]:
		if data.has(obsolete_field):
			return _outcome("failed", "Duplicate legacy build fields in version-2 save.")
	var decoded: Dictionary = checked.decoded
	if decoded.error != "":
		return _outcome("failed", decoded.error)
	# Decode all inherited gear/route data on a detached candidate. No failed load
	# can partially change live state, its signals or disk data.
	var candidate = state.get_script().new()
	var legacy := data.duplicate(true)
	legacy["selected_class"] = null
	legacy["selected_trees"] = []
	legacy["selected_talents"] = []
	legacy["rotation_skill_ids"] = []
	legacy["earned_talent_points"] = decoded.budget
	if not _valid_run_shapes(legacy) or not _deserialize(legacy, candidate, checked.offer_data):
		candidate.free()
		return _outcome("failed", "Invalid Adventure run data.")
	if decoded.trees.size() > 1 and candidate.active_contract == null and candidate.completed_contract_count == 0:
		candidate.free()
		return _outcome("failed", "Secondary tree is unavailable at this Adventure checkpoint.")
	BuildSaveCodec.apply(decoded, candidate)
	var candidate_stats: PlayerStats = candidate.current_player_stats()
	if candidate_stats.derivation_error != "":
		candidate.free()
		return _outcome("failed", candidate_stats.derivation_error)
	if candidate.run_phase == candidate.RunPhase.RESULT and candidate.last_fight_won and not candidate.has_c30_completion() and not candidate.has_claimed_current_reward() and candidate.phase7.mountain.is_empty():
		candidate.freeze_fought_rewards(candidate_stats)
	if not candidate.secondary_subclass_offer_ids.is_empty():
		var seen: Array[String] = []
		for id in candidate.secondary_subclass_offer_ids:
			if decoded.trees.is_empty() or seen.has(id) or not registry().trees.has(id) or id == decoded.trees[0].id:
				candidate.free()
				return _outcome("failed", "Invalid secondary subclass offers.")
			seen.append(id)
		if seen.size() != 2:
			candidate.free()
			return _outcome("failed", "Invalid secondary subclass offers.")
	copy_state(candidate, state)
	candidate.free()
	state.build_changed.emit()
	state.run_state_changed.emit()
	state.lock_changed.emit()
	last_load_result = _outcome("loaded", "Recovered previous committed Adventure; an uncommitted candidate was preserved." if recovered else ("An uncommitted Adventure candidate was preserved; resolve recovery before saving." if FileAccess.file_exists(save_path + ".tmp") else ""))
	last_load_result["recovery_required"] = recovered or FileAccess.file_exists(save_path + ".tmp") or FileAccess.file_exists(save_path + ".recovery")
	last_load_result["recovered"] = recovered
	return last_load_result

## Resume is a take operation: decode and normalize privately, retire every
## generation, then publish once. A failed retirement never starts gameplay.
static func resume_run_result(state) -> Dictionary:
	var files := _commit_files()
	var candidate = state.get_script().new()
	var outcome := load_run_result(candidate)
	if outcome.status != "loaded":
		candidate.free()
		return outcome
	if not candidate.prepare_adventure_navigation():
		candidate.free()
		return _outcome("failed", "Could not prepare the suspended Adventure. " + last_error)
	if files != _commit_files():
		candidate.free()
		return _outcome("failed", "Adventure suspension changed during Resume; retry.")
	if not consume_suspension():
		candidate.free()
		return _outcome("failed", last_error)
	copy_state(candidate, state)
	candidate.free()
	state.build_changed.emit()
	state.run_state_changed.emit()
	state.lock_changed.emit()
	return _outcome("loaded")

static func consume_suspension() -> bool:
	last_error = ""
	if session_only or not Phase7AdventureBoundary.paths_valid():
		last_error = "Invalid Adventure suspension namespace."
		return false
	var source := save_path if FileAccess.file_exists(save_path) else save_path + ".bak"
	if not FileAccess.file_exists(source):
		last_error = "The Adventure suspension is no longer available."
		return false
	var paths: Array[String] = []
	for base in [save_path, Phase7AdventureBoundary.old_adventure_path, Phase7AdventureBoundary.legacy_path]:
		for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]:
			if base + suffix != source: paths.append(base + suffix)
	paths.append(source)
	# Preserve unknown, future or unrelated files. A valid parked snapshot never
	# authorizes deletion of somebody else's generation or recovery evidence.
	var authority := _strict_read(FileAccess.get_file_as_string(source))
	if authority.error != "" or typeof(authority.data) != TYPE_DICTIONARY or authority.data.get("suspension") != SUSPENSION or _full_data_error(authority.data) != "":
		last_error = "Invalid Adventure suspension was preserved."
		return false
	for path in paths:
		if not FileAccess.file_exists(path): continue
		var parsed := _strict_read(FileAccess.get_file_as_string(path))
		if parsed.error != "" or typeof(parsed.data) != TYPE_DICTIONARY or parsed.data.get("suspension") != SUSPENSION or _full_data_error(parsed.data) != "" or parsed.data.phase7.run_id != authority.data.phase7.run_id:
			last_error = "Unknown or unrelated Adventure generation preserved; use New Adventure to replace it."
			return false
	for path in paths:
		if not FileAccess.file_exists(path): continue
		if _fault("consume") or _fault("consume:" + path) or DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK:
			last_error = "Could not resume your Adventure. Please try again."
			return false
	_failed_suspend = {}
	_failed_commit_files = {}
	_clear_parsed_json()
	return true

static func copy_state(candidate, state) -> void:
	for property in candidate.get_script().get_script_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			state.set(property.name, candidate.get(property.name))

## The reset branch cannot resolve old IDs against today's registry. It can
## still reject malformed codec primitives before replacing an old file.
static func _valid_build_shape(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	for field in ["build_schema_version", "content_revision", "allocation_mode", "class_id", "primary_tree_id", "secondary_tree_id", "earned_talent_points", "talent_ranks", "rotation_skill_ids"]:
		if not value.has(field):
			return false
	for field in ["build_schema_version", "earned_talent_points"]:
		if typeof(value[field]) != TYPE_INT:
			return false
	if value.build_schema_version != 1:
		return false
	for field in ["content_revision", "allocation_mode"]:
		if typeof(value[field]) != TYPE_STRING:
			return false
	for field in ["class_id", "primary_tree_id", "secondary_tree_id"]:
		if value[field] != null and typeof(value[field]) != TYPE_STRING:
			return false
	if typeof(value.talent_ranks) != TYPE_DICTIONARY or typeof(value.rotation_skill_ids) != TYPE_ARRAY:
		return false
	for id in value.talent_ranks:
		if typeof(id) != TYPE_STRING or typeof(value.talent_ranks[id]) != TYPE_INT:
			return false
	for id in value.rotation_skill_ids:
		if typeof(id) != TYPE_STRING:
			return false
	return true

static func _valid_run_shapes(data: Dictionary, expected_item_schema: int = 0) -> bool:
	if data.has("committed_reward_gold") and (typeof(data.committed_reward_gold) != TYPE_INT or data.committed_reward_gold < 0): return false
	if data.has("introduction_pending") and typeof(data.introduction_pending) != TYPE_BOOL: return false
	if data.has("ghit_introduction_pending") and typeof(data.ghit_introduction_pending) != TYPE_BOOL: return false
	var blacksmith_beat: Variant = data.get("blacksmith_intro_beat", 0)
	if typeof(blacksmith_beat) != TYPE_INT or blacksmith_beat not in [0, 1, 2, 3]: return false
	var cathedral_beat: Variant = data.get("cathedral_intro_beat", 0)
	if typeof(cathedral_beat) != TYPE_INT or cathedral_beat not in [0, 1, 2]: return false
	var alchemist_beat: Variant = data.get("alchemist_intro_beat", 0)
	if typeof(alchemist_beat) != TYPE_INT or alchemist_beat not in [0, 1, 2, 3]: return false
	var shop_beat: Variant = data.get("shop_intro_beat", 0)
	if typeof(shop_beat) != TYPE_INT or shop_beat not in [0, 1, 2]: return false
	var dojo_beat: Variant = data.get("dojo_intro_beat", 0)
	if typeof(dojo_beat) != TYPE_INT or dojo_beat not in [0, 1, 2]: return false
	if gear_payload_error(data, true, expected_item_schema) != "": return false
	if data.has("backpack_positions"):
		if typeof(data.backpack_positions) != TYPE_ARRAY or typeof(data.get("inventory")) != TYPE_ARRAY or data.backpack_positions.size() != data.inventory.size(): return false
		var occupied := {}
		for position in data.backpack_positions:
			if typeof(position) != TYPE_INT or position < 0 or occupied.has(position): return false
			occupied[position] = true
	if data.has("mysterious_coin_unlocked") and typeof(data.mysterious_coin_unlocked) != TYPE_BOOL:
		return false
	if data.get("run_phase", 0) not in [0, 1, 2, 3, 4, 5] or data.get("run_outcome", 0) not in [0, 1, 2, 3, 4, 5, 6]:
		return false
	for field in ["inventory", "claimed_reward_encounter_indices", "shop_offers", "pending_reward_choices", "pending_contract_offers", "claimed_route_reward_ids", "run_encounter_history", "defeated_generated_boss_ids", "secondary_subclass_offer_ids"]:
		if typeof(data.get(field, [])) != TYPE_ARRAY:
			return false
	# These are gear contexts even when an entry contains only a stable ID or
	# resource path. Canonical fixed-resource lookup must not skip shape checks.
	for field in ["inventory", "shop_offers", "pending_reward_choices"]:
		for entry in data.get(field, []):
			if typeof(entry) == TYPE_DICTIONARY and _gear_shape_error(entry, expected_item_schema) != "":
				return false
	for field in ["equipped_weapon", "equipped_helm", "equipped_armor", "equipped_trinket", "equipped_charm", "equipped_legs", "equipped_hands"]:
		if not data.has(field): return false
		var entry: Variant = data.get(field)
		if entry != null and typeof(entry) != TYPE_DICTIONARY: return false
		if typeof(entry) == TYPE_DICTIONARY:
			if _gear_shape_error(entry, expected_item_schema) != "": return false
			var item := _gear_from_entry(entry)
			if item == null or not _is_valid_slot(item.slot): return false
			var expected: int = {"equipped_weapon": 0, "equipped_trinket": 1, "equipped_charm": 2, "equipped_helm": 3, "equipped_armor": 4, "equipped_legs": 5, "equipped_hands": 6}[field]
			if item.slot != expected: return false
	for id in data.get("secondary_subclass_offer_ids", []):
		if typeof(id) != TYPE_STRING:
			return false
	for field in ["claimed_route_reward_ids", "defeated_generated_boss_ids"]:
		for id in data.get(field, []):
			if typeof(id) != TYPE_STRING:
				return false
	for index in data.get("claimed_reward_encounter_indices", []):
		if typeof(index) != TYPE_INT or index < 0:
			return false
	for field in ["encounter_failure_counts", "encounter_retry_counts"]:
		if typeof(data.get(field, {})) != TYPE_DICTIONARY:
			return false
		for count in data.get(field, {}).values():
			if typeof(count) != TYPE_INT or count < 0:
				return false
	if typeof(data.get("highest_run_dps", 0.0)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(data.get("highest_run_dps", 0.0))):
		return false
	if data.has("run_recap_totals"):
		var totals: Variant = data.run_recap_totals
		if not totals is Dictionary or totals.size() != 6: return false
		for field in ["slain", "legendaries", "rerolls", "imbued", "sacrificed"]:
			if typeof(totals.get(field)) != TYPE_INT or totals[field] < 0: return false
		var hit: Variant = totals.get("biggest_hit")
		if typeof(hit) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(hit)) or hit < 0: return false
	for field in ["active_contract", "current_route_node"]:
		if data.get(field) != null and typeof(data[field]) != TYPE_STRING:
			return false
	for offer in data.get("pending_contract_offers", []):
		if typeof(offer) != TYPE_DICTIONARY or typeof(offer.get("kind", "")) != TYPE_STRING:
			return false
		if offer.get("kind") == "authored" and typeof(offer.get("resource_path")) != TYPE_STRING:
			return false
	for row in data.get("run_encounter_history", []):
		if typeof(row) != TYPE_DICTIONARY:
			return false
		for key in ["fight_number", "contract_count", "enemy_hp", "duration_ms"]:
			if row.has(key) and typeof(row[key]) != TYPE_INT:
				return false
		for key in ["contract_name", "enemy_name", "enemy_role", "enemy_color"]:
			if row.has(key) and typeof(row[key]) != TYPE_STRING:
				return false
		for key in ["total_damage", "overkill_damage", "player_dps", "required_dps", "dps_difference"]:
			if row.has(key) and (typeof(row[key]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(row[key]))):
				return false
		if float(row.get("overkill_damage", 0.0)) < 0.0:
			return false
		if row.has("is_win") and typeof(row.is_win) != TYPE_BOOL:
			return false
	for field in ["adventure_seed", "gold", "completed_contract_count", "current_encounter_index", "run_phase", "run_outcome", "shop_round_index", "contract_offer_index", "shop_reroll_count", "shop_reroll_cost"]:
		if typeof(data.get(field, 0)) != TYPE_INT or data.get(field, 0) < 0:
			return false
	for field in ["shop_unlocked", "shop_round_pending", "shop_reroll_used", "last_fight_won", "tavern_map_choice_made",
		"skip_contract_departure_confirmation", "skip_temper_confirmation"]:
		if typeof(data.get(field, false)) != TYPE_BOOL:
			return false
	if data.has("reward_result_basis"):
		var basis = data.reward_result_basis
		if typeof(basis) != TYPE_DICTIONARY or typeof(basis.get("is_valid")) != TYPE_BOOL or typeof(basis.get("is_win")) != TYPE_BOOL:
			return false
		if typeof(basis.get("overkill_damage")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(basis.overkill_damage)) or float(basis.overkill_damage) < 0.0:
			return false
		for field in ["potion_midas", "potion_gambler", "bonus_gear_remaining"]:
			if typeof(basis.get(field, 0)) != TYPE_INT or int(basis.get(field, 0)) not in range(4): return false
		var cathedral_gold: Variant = basis.get("cathedral_gold", 0)
		if typeof(cathedral_gold) != TYPE_INT or cathedral_gold < 0 or (cathedral_gold > 0 and (not basis.is_win or cathedral_gold > data.phase7.next_action)): return false
		var reward_potion_count := int(basis.get("potion_midas", 0)) + int(basis.get("potion_gambler", 0))
		if reward_potion_count > 3 or (reward_potion_count > 0 and not basis.is_win): return false
		if int(basis.get("bonus_gear_remaining", 0)) > mini(int(basis.get("potion_gambler", 0)), data.pending_reward_choices.size()):
			return false
		var fought: Variant = basis.get("fought_rewards", {})
		if typeof(fought) != TYPE_DICTIONARY: return false
		if not fought.is_empty():
			if not basis.is_valid or not basis.is_win or fought.size() != 3: return false
			for field in ["gold", "overkill_gold"]:
				if typeof(fought.get(field)) != TYPE_INT or fought[field] < 0: return false
			var magic_find: Variant = fought.get("magic_find")
			if typeof(magic_find) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(magic_find)) or magic_find < 0: return false
	return true

static func _serialize(state) -> Dictionary:
	var data := _serialize_run_fields(state)
	for field in ["selected_class", "selected_trees", "selected_talents", "rotation_skill_ids", "earned_talent_points"]:
		data.erase(field)
	data["build"] = BuildSaveCodec.encode(state, registry())
	data["ruleset"] = RULESET
	data["phase7"] = state.phase7.duplicate(true)
	if not state.phase7.mountain.is_empty(): data.erase("reward_result_basis")
	data["town_shop_slots"] = state.town_shop_slots.duplicate(true)
	data["town_potion_offers"] = state.town_potion_offers.duplicate(true)
	data["potion_reroll_count"] = state.potion_reroll_count
	data["carried_potions"] = state.carried_potions.duplicate(true)
	data["relic_purchase_order"] = state.relic_purchase_order.duplicate()
	data["applied_fight_potions"] = state.applied_fight_potions.duplicate(true)
	data["town_services"] = state.town_services.duplicate(true)
	data["town_upgrade_offers"] = state.town_upgrade_offers.duplicate(true)
	return data

static func _serialize_run_fields(state) -> Dictionary:
	var active_generated_contract: bool = (
		state.active_contract != null
		and state.active_contract.has_generated_route_state()
	)
	return {
		"save_version": SAVE_VERSION,
		"introduction_pending": state.introduction_pending,
		"ghit_introduction_pending": state.ghit_introduction_pending,
		"dojo_intro_beat": state.dojo_intro_beat,
		"blacksmith_intro_beat": state.blacksmith_intro_beat,
		"skip_contract_departure_confirmation": state.skip_contract_departure_confirmation,
		"skip_temper_confirmation": state.skip_temper_confirmation,
		"cathedral_intro_beat": state.cathedral_intro_beat,
		"cathedral_pending_gear": _gear_list_to_data(state.cathedral_pending_gear),
		"cathedral_pending_potions": state.cathedral_pending_potions.duplicate(true),
		"cathedral_pending_blessing": state.cathedral_pending_blessing.duplicate(true),
		"cathedral_return_position": state.cathedral_return_position,
		"cathedral_blessings": state.cathedral_blessings.duplicate(),
		"cathedral_result": state.cathedral_result,
		"alchemist_intro_beat": state.alchemist_intro_beat,
		"shop_intro_beat": state.shop_intro_beat,
		"selected_class": _resource_path_or_null(state.selected_class),
		"selected_trees": _resource_paths(state.selected_trees),
		"selected_talents": _resource_paths(state.selected_talents),
		"rotation_skill_ids": _skill_ids(state.rotation),
		"adventure_seed": state.adventure_seed,
		"gold": state.gold,
		"earned_talent_points": state.earned_talent_points,
		"committed_reward_gold": state.committed_reward_gold,
		"inventory": _gear_list_to_data(state.inventory),
		"backpack_positions": state.backpack_positions(),
		"claimed_reward_encounter_indices": state.claimed_reward_encounter_indices.duplicate(),
		"shop_unlocked": state.shop_unlocked,
		"shop_round_pending": state.shop_round_pending,
		"shop_reroll_used": state.shop_reroll_used,
		"shop_reroll_count": state.shop_reroll_count,
		"shop_reroll_cost": state.shop_reroll_cost,
		"shop_round_index": state.shop_round_index,
		"shop_offers": _gear_list_to_data(state.shop_offers),
		"pending_reward_choices": _gear_list_to_data(state.pending_reward_choices),
		"equipped_weapon": _gear_entry_to_data(state.equipped_weapon),
		"equipped_helm": _gear_entry_to_data(state.equipped_helm),
		"equipped_armor": _gear_entry_to_data(state.equipped_armor),
		"equipped_trinket": _gear_entry_to_data(state.equipped_trinket),
		"equipped_charm": _gear_entry_to_data(state.equipped_charm),
		"equipped_legs": _gear_entry_to_data(state.equipped_legs),
		"equipped_hands": _gear_entry_to_data(state.equipped_hands),
		"pending_contract_offers": _pending_contract_offers_to_data(state.pending_contract_offers),
		"active_contract": null if active_generated_contract else _resource_path_or_null(state.active_contract),
		"current_route_node": null if active_generated_contract else _resource_path_or_null(state.current_route_node),
		"generated_active_contract": (
			_generated_active_contract_to_data(state.active_contract, state.current_route_node, state.claimed_route_reward_ids)
			if active_generated_contract
			else null
		),
		"claimed_route_reward_ids": state.claimed_route_reward_ids.duplicate(),
		"completed_contract_count": state.completed_contract_count,
		"secondary_subclass_offer_ids": state.secondary_subclass_offer_ids.duplicate(),
		"highest_run_dps": state.highest_run_dps,
		"run_recap_totals": state.run_recap_totals.duplicate(),
		"run_encounter_history": _run_encounter_history_to_data(state.run_encounter_history),
		"contract_offer_index": state.contract_offer_index,
		"defeated_generated_boss_ids": state.defeated_generated_boss_ids.duplicate(),
		"current_encounter_index": state.current_encounter_index,
		"encounter_failure_counts": state.encounter_failure_counts.duplicate(),
		"encounter_retry_counts": state.encounter_retry_counts.duplicate(),
		# A mid-fight save can only happen from a hard crash/quit -- combat
		# resolves synchronously with no persisted tick state, so it's never
		# meaningful to resume mid-FIGHTING. Normalize it back to PLANNING.
		"run_phase": (
			state.RunPhase.PLANNING
			if state.run_phase == state.RunPhase.FIGHTING
			else state.run_phase
		),
		"run_outcome": state.run_outcome,
		"last_fight_won": state.last_fight_won,
		# Carry the original result and the reward receipt through suspension.
		"reward_result_basis": {"is_valid": state.last_combat_result.is_valid if state.last_combat_result != null else bool(state.reward_result_basis.get("is_valid", false)),
			"is_win": state.last_combat_result.is_win if state.last_combat_result != null else bool(state.reward_result_basis.get("is_win", false)),
			"overkill_damage": state.last_combat_result.overkill_damage if state.last_combat_result != null else float(state.reward_result_basis.get("overkill_damage", 0.0)),
			"potion_midas": int(state.reward_result_basis.get("potion_midas", 0)),
			"potion_gambler": int(state.reward_result_basis.get("potion_gambler", 0)),
			"cathedral_gold": int(state.reward_result_basis.get("cathedral_gold", 0)),
			"bonus_gear_remaining": int(state.reward_result_basis.get("bonus_gear_remaining", 0)),
			"fought_rewards": state.reward_result_basis.get("fought_rewards", {}).duplicate(true)},
		"tavern_map_choice_made": state.tavern_map_choice_made,
		# build_locked is intentionally not persisted -- any load should
		# require re-confirming the build lock before fighting again.
	}


static func _deserialize(data: Dictionary, state, validated_offer_data: Dictionary = {}) -> bool:
	last_generated_load_notices = PackedStringArray()
	last_gear_load_notices = PackedStringArray()
	var resolved_class: ClassDef = null
	if data.get("selected_class") != null:
		resolved_class = _load_or_null(data.get("selected_class"))
		if resolved_class == null:
			return false

	var resolved_trees: Array[SubclassTree] = []
	for path in data.get("selected_trees", []):
		var tree: SubclassTree = _load_or_null(path)
		if tree == null:
			return false
		resolved_trees.append(tree)

	var resolved_talents: Array[Talent] = []
	for path in data.get("selected_talents", []):
		var talent: Talent = _load_or_null(path)
		if talent == null:
			return false
		resolved_talents.append(talent)

	var generated_notices := PackedStringArray()
	var generated_active_data: Dictionary = _generated_active_contract_from_data(data.get("generated_active_contract"), generated_notices)
	var resolved_active_contract: ContractDef = null
	var resolved_route_node: ContractRouteNode = null
	var resolved_generated_claimed_ids: Array[String] = []
	if not generated_active_data.is_empty():
		resolved_active_contract = generated_active_data["contract"]
		resolved_route_node = generated_active_data["current_route_node"]
		resolved_generated_claimed_ids = generated_active_data["claimed_route_reward_ids"]
	elif data.get("generated_active_contract") != null:
		return false
	elif data.get("active_contract") != null:
		resolved_active_contract = _load_or_null(data.get("active_contract")) as ContractDef
		if resolved_active_contract == null:
			return false

	if resolved_route_node == null and data.get("current_route_node") != null:
		resolved_route_node = _load_or_null(data.get("current_route_node")) as ContractRouteNode
		if resolved_route_node == null:
			return false

	# The envelope validator has just decoded these exact offers for this call.
	# Keep that local result instead of reconstructing the same route graph a
	# second time. No decoded Resources are cached across persistence calls.
	var pending_contract_result: Dictionary = _pending_contract_offers_from_data(data.get("pending_contract_offers"), generated_notices) if validated_offer_data.is_empty() else validated_offer_data
	if not validated_offer_data.is_empty(): generated_notices.append_array(validated_offer_data.get("notices", PackedStringArray()))
	if not bool(pending_contract_result.get("ok", false)):
		return false
	var resolved_pending_contract_offers: Array[ContractDef] = pending_contract_result.get("offers", [])
	if resolved_active_contract != null and resolved_active_contract.has_generated_route_state() and not resolved_pending_contract_offers.is_empty():
		resolved_pending_contract_offers = _pending_contracts_with_active_instance(
			resolved_pending_contract_offers,
			resolved_active_contract
		)

	state.introduction_pending = data.get("introduction_pending", false)
	state.ghit_introduction_pending = data.get("ghit_introduction_pending", false)
	state.dojo_intro_beat = data.get("dojo_intro_beat", 0)
	state.blacksmith_intro_beat = data.get("blacksmith_intro_beat", 0)
	state.skip_contract_departure_confirmation = data.get("skip_contract_departure_confirmation", false)
	state.skip_temper_confirmation = data.get("skip_temper_confirmation", false)
	state.cathedral_intro_beat = data.get("cathedral_intro_beat", 0)
	state.cathedral_basic_dagger_streak = 0
	state.cathedral_pending_gear = _gear_list_from_save_data(data.get("cathedral_pending_gear", []), "cathedral_pending_gear")
	state.cathedral_pending_potions = data.get("cathedral_pending_potions", []).duplicate(true)
	state.cathedral_pending_blessing = data.get("cathedral_pending_blessing", {}).duplicate(true)
	state.cathedral_return_position = data.get("cathedral_return_position", -1)
	state.cathedral_blessings = preload("res://scripts/systems/cathedral_service.gd").normalize_blessings(data.get("cathedral_blessings", []))
	state.cathedral_result = data.get("cathedral_result", "")
	state.alchemist_intro_beat = data.get("alchemist_intro_beat", 0)
	state.shop_intro_beat = data.get("shop_intro_beat", 0)
	state.phase7 = data.phase7.duplicate(true)
	state.phase7.free_dojo_respec_used = data.phase7.get("free_dojo_respec_used", false)
	if state.phase7.status == "alive":
		var recorded_lives: int = data.get("cathedral_blessings", []).count("life")
		state.phase7.lives = mini(state.phase7.max_lives, state.phase7.lives + recorded_lives)
	if state.phase7.schema == Phase7AdventureState.PRE_RESPEC_SCHEMA:
		state.phase7.paid_respec_count = 0
		state.phase7 = Phase7AdventureState.from_m5(state.phase7, {})
	state.selected_class = resolved_class
	state.selected_trees = resolved_trees
	state.selected_talents = resolved_talents
	state.adventure_seed = int(data.get("adventure_seed", 1))
	state.gold = int(data.get("gold", 0))
	state.earned_talent_points = int(data.get("earned_talent_points", 0))
	state.committed_reward_gold = int(data.get("committed_reward_gold", 0))
	state.inventory = _gear_list_from_save_data(data.get("inventory", []), "inventory")
	state.claimed_reward_encounter_indices = _int_array(data.get("claimed_reward_encounter_indices", []))
	state.shop_unlocked = bool(data.get("shop_unlocked", false))
	state.shop_round_pending = bool(data.get("shop_round_pending", false))
	state.shop_reroll_used = bool(data.get("shop_reroll_used", false))
	state.shop_reroll_count = int(data.get("shop_reroll_count", 1 if state.shop_reroll_used else 0))
	state.shop_reroll_cost = int(data.get(
		"shop_reroll_cost",
		state.SHOP_REROLL_INITIAL_COST + (state.shop_reroll_count * state.SHOP_REROLL_COST_STEP)
	))
	state.shop_round_index = int(data.get("shop_round_index", 0))
	state.shop_offers = _gear_list_from_save_data(data.get("shop_offers", []), "shop_offers")
	state.town_shop_slots = data.get("town_shop_slots", []).duplicate(true)
	if data.has("town_services"):
		state.shop_reroll_cost = TOWN_UPGRADES.reroll_price(data.town_services, state.shop_reroll_count)
	state.town_potion_offers = data.get("town_potion_offers", []).duplicate(true)
	state.potion_reroll_count = data.get("potion_reroll_count", 0)
	state.carried_potions = data.get("carried_potions", []).duplicate(true)
	# Legacy selections did not spend their carried copies. Leave those copies in the belt.
	state.applied_fight_potions = data.get("applied_fight_potions", []).duplicate(true)
	state.town_services = data.town_services.duplicate(true)
	var add_tithe_relic: bool = not state.town_services.levels.has(TOWN_UPGRADES.TITHE_RELIC)
	if add_tithe_relic: state.town_services.levels[TOWN_UPGRADES.TITHE_RELIC] = 0
	if data.has("backpack_positions"):
		var positions: Array = data.backpack_positions
		if positions.size() != state.inventory.size(): return false
		for index in positions.size():
			if positions[index] >= state.backpack_capacity() or state.inventory[index] == null: return false
			state.inventory[index].backpack_position = positions[index]
	state.town_upgrade_offers = data.town_upgrade_offers.duplicate(true)
	state.relic_purchase_order = data.get("relic_purchase_order", TOWN_UPGRADES.legacy_order(state.town_services)).duplicate()
	if not data.has("relic_purchase_order"): TOWN_UPGRADES.retire_potion_offer(state.town_upgrade_offers, state.town_services)
	if add_tithe_relic:
		TOWN_UPGRADES.add_new_relic_to_legacy_stock(state.town_upgrade_offers, state.town_services, data.phase7.run_id, state.shop_round_index)
	state.pending_reward_choices = _gear_list_from_save_data(data.get("pending_reward_choices", []), "pending_reward_choices")
	var resolved_equipped := _equipped_gear_from_save_data(data)
	state.equipped_weapon = resolved_equipped.get(GearItem.SlotType.WEAPON)
	state.equipped_helm = resolved_equipped.get(GearItem.SlotType.HELM)
	state.equipped_armor = resolved_equipped.get(GearItem.SlotType.ARMOR)
	state.equipped_trinket = resolved_equipped.get(GearItem.SlotType.TRINKET)
	state.equipped_charm = resolved_equipped.get(GearItem.SlotType.CHARM)
	state.equipped_legs = resolved_equipped.get(GearItem.SlotType.LEGS)
	state.equipped_hands = resolved_equipped.get(GearItem.SlotType.HANDS)
	state.pending_contract_offers = resolved_pending_contract_offers
	state.active_contract = resolved_active_contract
	state.current_route_node = resolved_route_node
	state.claimed_route_reward_ids = (
		resolved_generated_claimed_ids
		if not generated_active_data.is_empty()
		else _string_array(data.get("claimed_route_reward_ids", []))
	)
	state.completed_contract_count = int(data.get("completed_contract_count", 0))
	state.secondary_subclass_offer_ids.assign(data.get("secondary_subclass_offer_ids", []))
	state.highest_run_dps = maxf(0.0, float(data.get("highest_run_dps", 0.0)))
	state.run_encounter_history = _run_encounter_history_from_data(data.get("run_encounter_history", []))
	state.run_recap_totals = data.run_recap_totals.duplicate() if data.has("run_recap_totals") else _legacy_recap_totals(state)
	state.contract_offer_index = int(data.get("contract_offer_index", 0))
	state.defeated_generated_boss_ids = _unique_string_array(data.get("defeated_generated_boss_ids", []))
	state.current_encounter_index = int(data.get("current_encounter_index", 0))
	state.encounter_failure_counts = _int_dictionary(data.get("encounter_failure_counts", {}))
	state.encounter_retry_counts = _int_dictionary(data.get("encounter_retry_counts", {}))
	var saved_phase := int(data.get("run_phase", state.RunPhase.PLANNING))
	state.run_phase = state.RunPhase.PLANNING if saved_phase == state.RunPhase.FIGHTING else saved_phase
	state.run_outcome = int(data.get("run_outcome", state.RunOutcome.NONE))
	state.last_fight_won = bool(data.get("last_fight_won", false))
	state.last_combat_result = null
	# This basis is reward-only. No combat timeline, duration or DPS is restored.
	state.reward_result_basis = data.get("reward_result_basis", {}).duplicate(true)
	state.tavern_map_choice_made = bool(data.get("tavern_map_choice_made", false))
	state.build_locked = false

	# Rotation depends on unlocked_skills(), which reads selected_class/
	# selected_trees/selected_talents -- resolve it last, now that those are
	# committed.
	var unlocked: Array[Skill] = state.unlocked_skills()
	var resolved_rotation: Array[Skill] = []
	for skill_id in data.get("rotation_skill_ids", []):
		var skill := _find_skill_by_id(unlocked, str(skill_id))
		if skill != null:
			resolved_rotation.append(skill)
	state.rotation = resolved_rotation
	last_generated_load_notices = generated_notices

	state.build_changed.emit()
	state.run_state_changed.emit()
	state.lock_changed.emit()
	return true


static func _gear_entry_to_data(item: GearItem, item_schema: int = 2) -> Variant:
	if item == null:
		return null
	var affixes := []
	for modifier in item.affixes:
		affixes.append({
			"slot_token": modifier.slot_token,
			"original_roll": modifier.original_roll,
			"forge_component": modifier.forge_component,
			"range_id": modifier.range_id,
			"forge_range_id": modifier.forge_range_id,
			"range_revision": modifier.range_revision,
			"stat_id": StatCatalog.canonicalize_stat_id(modifier.stat_id) if modifier.stat_id.strip_edges() != "" else StatCatalog.canonical_id_for_modifier(modifier),
			"stat": modifier.stat,
			"category": modifier.category,
			"operation": modifier.operation,
			"value": modifier.value,
			"is_drawback": modifier.is_drawback,
			"display_label": modifier.display_label,
		})
	var history := {"selected_slot": item.selected_affix_slot, "reroll_count": item.successful_rerolls, "forged_slot": item.forged_affix_slot, "forge_locked": item.forge_locked}
	if item_schema == 2:
		history["next_slot"] = item.next_affix_slot
		history["retired_slots"] = item.retired_affix_slots.duplicate()
	return {
		"item_schema": item_schema,
		"instance_id": item.instance_id,
		"definition_revision": item.definition_revision,
		"definition_path": _source_path(item),
		"legendary_effect_id": item.legendary_effect_id,
		"physical_damage_per_gold": item.physical_damage_per_gold,
		"min_cast_time_proc_chance": item.min_cast_time_proc_chance,
		"item_history": history,
		"id": item.id,
		"display_name": item.display_name,
		"slot": item.slot,
		"tier": item.tier,
		"item_family": item.item_family,
		"class_family": item.class_family,
		"source_kind": item.source_kind,
		"source_context": item.source_context,
		"source_seed": item.source_seed,
		"deterministic_key": item.deterministic_key,
		"generation_value_scale": item.generation_value_scale,
		"generation_contract_depth": item.generation_contract_depth,
		"reward_base_tier": item.reward_base_tier,
		"reward_tier_steps": item.reward_tier_steps.duplicate(),
		"reward_magic_find_upgraded": item.reward_magic_find_upgraded,
		"affixes": affixes,
		"is_unidentified": item.is_unidentified,
	}


static func _gear_list_to_data(items: Array[GearItem], item_schema: int = 2) -> Array:
	var out := []
	for item in items:
		out.append(_gear_entry_to_data(item, item_schema))
	return out


## Envelope validation happens before decoding a detached candidate. Generation
## eligibility is deliberately not a load filter: old rolls keep their values.
static func gear_payload_error(payload: Variant, new_envelope: bool, expected_item_schema: int = 0) -> String:
	if typeof(payload) == TYPE_ARRAY:
		for value in payload:
			var error := gear_payload_error(value, new_envelope, expected_item_schema)
			if error != "":
				return error
	elif typeof(payload) == TYPE_DICTIONARY:
		if payload.has("resource_path") and typeof(payload.resource_path) != TYPE_STRING:
			return "Invalid saved resource path."
		if payload.has("affixes") or payload.has("source_kind") or payload.has("slot") or payload.has("tier"):
			var shape_error := _gear_shape_error(payload, expected_item_schema)
			if shape_error != "":
				return shape_error
		if payload.has("affixes"):
			if typeof(payload.affixes) != TYPE_ARRAY:
				return "Invalid saved gear affix list."
			for raw in payload.affixes:
				if typeof(raw) != TYPE_DICTIONARY:
					if new_envelope:
						return "Invalid saved modifier."
					continue
				for field in ["stat", "category", "operation"]:
					if raw.has(field) and typeof(raw[field]) != TYPE_INT:
						return "Invalid saved modifier integer: " + field
				if raw.has("value") and (typeof(raw.value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(raw.value))):
					return "Invalid saved modifier value."
				if raw.has("is_drawback") and typeof(raw.is_drawback) != TYPE_BOOL:
					return "Invalid saved modifier sign."
				var identity := StatCatalog.canonicalize_stat_id(str(raw.get("stat_id", "")))
				if not new_envelope and identity in T3_STAT_IDS:
					return "New gear stats require the current save version."
				if not new_envelope:
					continue
				if typeof(raw.get("stat_id", "")) != TYPE_STRING:
					return "Invalid saved canonical stat ID."
				if identity != "" and not StatCatalog.has_stat(identity):
					return "Unknown saved canonical stat ID: " + identity
				var legacy: Variant = raw.get("stat", 0)
				if typeof(legacy) != TYPE_INT or (identity == "" and StatCatalog.legacy_stat_id(legacy) == ""):
					return "Invalid legacy stat identity."
				if typeof(raw.get("value")) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(raw.value)):
					return "Invalid saved modifier value."
				if typeof(raw.get("operation", 0)) != TYPE_INT or raw.get("operation", 0) not in [StatModifier.OperationType.ADD, StatModifier.OperationType.MULTIPLY]:
					return "Invalid saved modifier operation."
				if typeof(raw.get("is_drawback", false)) != TYPE_BOOL:
					return "Invalid saved modifier sign."
				if typeof(raw.get("category", StatModifier.StatCategory.COMPATIBILITY)) != TYPE_INT or raw.get("category", StatModifier.StatCategory.COMPATIBILITY) not in StatModifier.StatCategory.values():
					return "Invalid saved modifier category."
				var modifier := StatModifier.new()
				modifier.stat_id = identity
				modifier.stat = legacy
				modifier.category = raw.get("category", StatModifier.StatCategory.COMPATIBILITY)
				modifier.operation = raw.get("operation", 0)
				modifier.value = float(raw.value)
				modifier.is_drawback = raw.get("is_drawback", false)
				var domain_error := StatCatalog.modifier_validation_error(modifier)
				if domain_error != "":
					return domain_error
		for key in payload:
			if key == "affixes":
				continue
			var error := gear_payload_error(payload[key], new_envelope, expected_item_schema)
			if error != "":
				return error
	return ""


## Preserve old enum/drop policies, but never coerce malformed JSON into a slot
## or pass a container to an int/float/String constructor in the gear decoder.
static func _gear_shape_error(entry: Dictionary, expected_item_schema: int = 0) -> String:
	for field in ["instance_id", "definition_path", "legendary_effect_id"]:
		if entry.has(field) and typeof(entry[field]) != TYPE_STRING: return "Invalid saved gear identity."
	if entry.has("item_schema") and (typeof(entry.item_schema) != TYPE_INT or entry.item_schema not in ([expected_item_schema] if expected_item_schema > 0 else [1, 2])): return "Unsupported item schema."
	if entry.has("definition_revision") and (typeof(entry.definition_revision) != TYPE_INT or entry.definition_revision != 1): return "Unsupported item definition."
	for field in ["physical_damage_per_gold", "min_cast_time_proc_chance"]:
		if entry.has(field) and (typeof(entry[field]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(entry[field]))): return "Invalid saved item magnitude."
	if entry.has("item_history"):
		if typeof(entry.item_history) != TYPE_DICTIONARY: return "Invalid item history."
		var history: Dictionary = entry.item_history
		if typeof(history.get("selected_slot")) != TYPE_STRING or typeof(history.get("reroll_count")) != TYPE_INT or typeof(history.get("forged_slot")) != TYPE_STRING or typeof(history.get("forge_locked")) != TYPE_BOOL: return "Invalid item history."
		if entry.get("item_schema") == 2:
			if typeof(history.get("next_slot")) != TYPE_INT or typeof(history.get("retired_slots")) != TYPE_ARRAY: return "Invalid affix identity history."
			for token in history.retired_slots:
				if typeof(token) != TYPE_STRING: return "Invalid retired affix identity."
	for field in ["id", "display_name", "item_family", "source_context", "deterministic_key"]:
		if entry.has(field) and typeof(entry[field]) != TYPE_STRING:
			return "Invalid saved gear text: " + field
	for field in ["slot", "tier", "class_family", "source_kind", "source_seed", "generation_contract_depth", "reward_base_tier"]:
		if entry.has(field) and typeof(entry[field]) != TYPE_INT:
			return "Invalid saved gear integer: " + field
	for field in ["reward_magic_find_upgraded", "is_unidentified"]:
		if entry.has(field) and typeof(entry[field]) != TYPE_BOOL:
			return "Invalid saved gear flag: " + field
	if entry.has("generation_value_scale") and (typeof(entry.generation_value_scale) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(entry.generation_value_scale))):
		return "Invalid saved gear generation scale."
	if entry.has("reward_tier_steps"):
		if typeof(entry.reward_tier_steps) != TYPE_ARRAY:
			return "Invalid saved gear tier steps."
		for tier in entry.reward_tier_steps:
			if typeof(tier) != TYPE_INT:
				return "Invalid saved gear tier step."
	return ""


static func _gear_from_entry(entry) -> GearItem:
	if typeof(entry) != TYPE_DICTIONARY:
		return null
	if entry.has("resource_path"):
		return _load_or_null(entry["resource_path"]) as GearItem
	var item := GearItem.new()
	var definition = _load_or_null(entry.get("definition_path", "")) as GearItem
	if definition == null: definition = _canonical_authored_gear_from_entry(entry)
	if definition != null:
		item = definition.duplicate(true)
		item.set_meta("save_source_path", _source_path(definition))
	item.instance_id = str(entry.get("instance_id", ""))
	item.definition_revision = int(entry.get("definition_revision", 1))
	item.legendary_effect_id = str(entry.get("legendary_effect_id", ""))
	item.physical_damage_per_gold = float(entry.get("physical_damage_per_gold", 0.0))
	item.min_cast_time_proc_chance = float(entry.get("min_cast_time_proc_chance", 0.0))
	var history: Dictionary = entry.get("item_history", {})
	item.selected_affix_slot = history.get("selected_slot", "")
	item.successful_rerolls = history.get("reroll_count", 0)
	item.forged_affix_slot = history.get("forged_slot", "")
	item.forge_locked = history.get("forge_locked", false)
	if entry.get("item_schema") == 2:
		item.next_affix_slot = history.get("next_slot", 0)
		item.retired_affix_slots = _string_array(history.get("retired_slots", []))
	item.id = str(entry.get("id", ""))
	item.display_name = str(entry.get("display_name", ""))
	item.slot = int(entry.get("slot", GearItem.SlotType.WEAPON))
	item.tier = int(entry.get("tier", GearItem.Tier.BASIC))
	item.item_family = str(entry.get("item_family", ""))
	item.class_family = int(entry.get("class_family", GearItem.ClassFamily.ROGUE))
	item.source_kind = int(entry.get("source_kind", GearItem.SourceKind.COMPATIBILITY))
	item.source_context = str(entry.get("source_context", ""))
	item.source_seed = int(entry.get("source_seed", 0))
	item.deterministic_key = str(entry.get("deterministic_key", ""))
	item.generation_value_scale = float(entry.get("generation_value_scale", 1.0))
	item.generation_contract_depth = int(entry.get("generation_contract_depth", 0))
	item.reward_base_tier = int(entry.get("reward_base_tier", -1))
	item.reward_tier_steps = _int_array(entry.get("reward_tier_steps", []))
	item.reward_magic_find_upgraded = bool(entry.get("reward_magic_find_upgraded", false))
	item.is_unidentified = bool(entry.get("is_unidentified", false))
	if item.item_family == "" and item.class_family == GearItem.ClassFamily.ROGUE:
		item.item_family = GearGenerator.rogue_item_family_for_slot(item.slot)
	var affixes: Array[StatModifier] = []
	for affix_data in entry.get("affixes", []):
		if typeof(affix_data) != TYPE_DICTIONARY:
			continue
		var modifier := StatModifier.new()
		for field in ["slot_token", "original_roll", "forge_component", "range_id", "forge_range_id", "range_revision"]:
			if affix_data.has(field): modifier.set(field, affix_data[field])
		modifier.stat_id = StatCatalog.canonicalize_stat_id(str(affix_data.get("stat_id", "")))
		modifier.stat = int(affix_data.get("stat", 0))
		modifier.category = int(affix_data.get("category", StatModifier.StatCategory.COMPATIBILITY))
		modifier.operation = int(affix_data.get("operation", 0))
		modifier.value = float(affix_data.get("value", 0.0))
		modifier.is_drawback = bool(affix_data.get("is_drawback", modifier.value < 0.0))
		modifier.display_label = str(affix_data.get("display_label", ""))
		affixes.append(modifier)
	item.affixes = affixes
	return item


static func _equipped_gear_from_save_data(data: Dictionary) -> Dictionary:
	var equipped := {}
	for slot in GearItem.universal_slot_order():
		equipped[slot] = null
	var field_slots := [
		["equipped_weapon", GearItem.SlotType.WEAPON],
		["equipped_helm", GearItem.SlotType.HELM],
		["equipped_armor", GearItem.SlotType.ARMOR],
		["equipped_charm", GearItem.SlotType.CHARM],
		["equipped_legs", GearItem.SlotType.LEGS],
		["equipped_hands", GearItem.SlotType.HANDS],
		["equipped_trinket", GearItem.SlotType.TRINKET],
	]
	for field in field_slots:
		var key := String(field[0])
		if not data.has(key):
			continue
		var expected_slot: int = field[1]
		var item := _gear_from_save_entry(data.get(key), key)
		if item == null:
			continue
		if not _is_valid_slot(item.slot):
			_record_gear_notice("dropped_invalid_slot:%s:%s" % [key, item.id])
			continue
		if item.slot != expected_slot:
			_record_gear_notice("migrated_equipped_slot:%s:%s:%s->%s" % [
				key,
				item.id,
				GearGenerator.universal_slot_label(expected_slot),
				GearGenerator.universal_slot_label(item.slot),
			])
		if equipped[item.slot] != null:
			_record_gear_notice("dropped_duplicate_equipped:%s:%s" % [key, item.id])
			continue
		equipped[item.slot] = item
	return equipped


static func _gear_from_save_entry(entry, context: String = "gear") -> GearItem:
	if typeof(entry) != TYPE_DICTIONARY:
		return null
	if entry.has("item_schema"):
		return _gear_from_entry(entry)
	var canonical := _canonical_authored_gear_from_entry(entry)
	if canonical != null:
		return canonical
	if _is_obsolete_runtime_gear_entry(entry):
		_record_gear_notice("dropped_obsolete_runtime_gear:%s:%s" % [context, str(entry.get("id", ""))])
		return null
	var item := _gear_from_entry(entry)
	if item == null:
		return null
	if not _is_valid_slot(item.slot):
		_record_gear_notice("dropped_invalid_slot:%s:%s" % [context, item.id])
		return null
	if not _is_valid_tier(item.tier):
		_record_gear_notice("dropped_invalid_tier:%s:%s" % [context, item.id])
		return null
	if not _is_valid_source_kind(item.source_kind):
		_record_gear_notice("dropped_invalid_source_kind:%s:%s" % [context, item.id])
		return null
	if item.source_kind == GearItem.SourceKind.GENERATED and item.deterministic_key == "":
		item.deterministic_key = item.id
	return item


static func _canonical_authored_gear_from_entry(entry: Dictionary) -> GearItem:
	var id := str(entry.get("id", ""))
	if entry.has("resource_path"):
		var loaded := _load_or_null(entry.get("resource_path")) as GearItem
		if loaded != null:
			id = loaded.id
	var path := _canonical_authored_gear_path_for_id(id)
	return _load_or_null(path) if path != "" else null


static func _canonical_authored_gear_path_for_id(id: String) -> String:
	match id:
		"gear.lucky_coin":
			return "res://data/gear/lucky_coin.tres"
		"gear.placeholder_dagger":
			return "res://data/gear/placeholder_dagger.tres"
	# A generated item misses every authored ID. Repeating the full resource
	# scan for each item in every validation stage caused another save stall.
	# Index the exact same ordered roster for this operation only. The caller
	# still resolves the returned path through the usual allowlist/load checks.
	if _registry_scope_depth > 0:
		if not _operation_authored_gear_indexed:
			for path in LegendaryCatalog.all_paths():
				var item: GearItem = load(path)
				if item != null and not _operation_authored_gear_paths.has(item.id):
					_operation_authored_gear_paths[item.id] = path
			_operation_authored_gear_indexed = true
		return _operation_authored_gear_paths.get(id, "")
	for path in LegendaryCatalog.all_paths():
		var item: GearItem = load(path)
		if item != null and item.id == id:
			return path
	return ""


static func _is_obsolete_runtime_gear_entry(entry: Dictionary) -> bool:
	return not entry.has("resource_path") and not entry.has("source_kind")


static func _is_valid_slot(slot: int) -> bool:
	return GearItem.universal_slot_order().has(slot)


static func _is_valid_tier(tier: int) -> bool:
	return GearItem.rarity_order().has(tier)


static func _is_valid_source_kind(source_kind: int) -> bool:
	return source_kind in [
		GearItem.SourceKind.UNKNOWN,
		GearItem.SourceKind.GENERATED,
		GearItem.SourceKind.FIXED,
		GearItem.SourceKind.LEGENDARY,
		GearItem.SourceKind.COMPATIBILITY,
	]


static func _record_gear_notice(notice: String) -> void:
	last_gear_load_notices.append(notice)


## Drops entries that fail to resolve (e.g. a deleted authored .tres) rather
## than failing the whole load -- see the class-level doc comment.
static func _gear_list_from_data(list) -> Array[GearItem]:
	var out: Array[GearItem] = []
	if typeof(list) != TYPE_ARRAY:
		return out
	for entry in list:
		var item := _gear_from_entry(entry)
		if item != null:
			out.append(item)
	return out


static func _gear_list_from_save_data(list, context: String = "gear_list") -> Array[GearItem]:
	var out: Array[GearItem] = []
	if typeof(list) != TYPE_ARRAY:
		return out
	for i in list.size():
		var item := _gear_from_save_entry(list[i], "%s[%d]" % [context, i])
		if item != null:
			out.append(item)
	return out


static func _pending_contract_offers_to_data(offers: Array[ContractDef]) -> Array:
	var out := []
	for contract in offers:
		if contract == null:
			continue
		if contract.has_generated_route_state():
			out.append({
				"kind": "generated",
				"contract": _generated_contract_to_data(contract),
			})
		elif _source_path(contract) != "":
			out.append({
				"kind": "authored",
				"resource_path": _source_path(contract),
			})
	return out


static func _pending_contract_offers_from_data(list, notices: PackedStringArray) -> Dictionary:
	var out: Array[ContractDef] = []
	if list == null:
		return {"ok": true, "offers": out}
	if typeof(list) != TYPE_ARRAY:
		return {"ok": false, "offers": out}
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
			return {"ok": false, "offers": out}
		var kind := String(entry.get("kind", ""))
		if kind == "authored":
			var authored: ContractDef = _load_or_null(entry.get("resource_path")) as ContractDef
			if authored == null:
				return {"ok": false, "offers": out}
			out.append(authored)
		elif kind == "generated":
			var generated := _generated_contract_from_data(entry.get("contract"), notices)
			if generated == null:
				return {"ok": false, "offers": out}
			out.append(generated)
		else:
			return {"ok": false, "offers": out}
	return {"ok": true, "offers": out}


static func _pending_contracts_with_active_instance(offers: Array[ContractDef], active: ContractDef) -> Array[ContractDef]:
	var out: Array[ContractDef] = []
	var replaced := false
	var active_key := _contract_key(active)
	for offer in offers:
		if offer != null and _contract_key(offer) == active_key:
			out.append(active)
			replaced = true
		else:
			out.append(offer)
	if not replaced:
		out.append(active)
	return out


static func _generated_active_contract_to_data(
	contract: ContractDef,
	current_node: ContractRouteNode,
	claimed_ids: Array[String]
) -> Dictionary:
	return {
		"schema_version": GENERATED_CONTRACT_SAVE_SCHEMA_VERSION,
		"contract": _generated_contract_to_data(contract),
		"current_route_node_id": _route_node_save_id(current_node),
		"claimed_route_reward_ids": claimed_ids.duplicate(),
	}


static func _generated_active_contract_from_data(value, notices: PackedStringArray) -> Dictionary:
	if value == null:
		return {}
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	if typeof(value.get("schema_version")) != TYPE_INT or value.schema_version != GENERATED_CONTRACT_SAVE_SCHEMA_VERSION or typeof(value.get("current_route_node_id")) != TYPE_STRING or not _string_list(value.get("claimed_route_reward_ids")):
		return {}
	var contract: ContractDef = _generated_contract_from_data(value.get("contract"), notices)
	if contract == null:
		return {}
	var current_id := String(value.get("current_route_node_id", ""))
	if current_id == "":
		return {}
	var current_node := _find_generated_route_node(contract.offer_node, current_id)
	if current_node == null:
		return {}
	if not _restore_current_generated_combat_node(current_node):
		return {}
	return {
		"contract": contract,
		"current_route_node": current_node,
		"claimed_route_reward_ids": _string_array(value.get("claimed_route_reward_ids", [])),
	}


static func _generated_contract_to_data(contract: ContractDef) -> Dictionary:
	var nodes := _collect_route_nodes(contract.offer_node)
	var node_data := []
	for node in nodes:
		node_data.append(_generated_route_node_to_data(node))
	return {
		"schema_version": GENERATED_CONTRACT_SAVE_SCHEMA_VERSION,
		"id": contract.id,
		"display_name": contract.display_name,
		"target_display_name": contract.target_display_name,
		"offer_text": contract.offer_text,
		"generated_route_state": contract.generated_route_state(),
		"offer_node_id": _route_node_save_id(contract.offer_node),
		"nodes": node_data,
		"versions": {
			"route_generator_version": contract.generator_version,
			"presentation_table_version": contract.biome_table_version,
			"runtime_monster_generator_version": contract.runtime_monster_generator_version,
			"archetype_library_schema": contract.runtime_monster_archetype_library_version,
		},
	}


static func _generated_contract_from_data(value, notices: PackedStringArray) -> ContractDef:
	last_route_decode_error = ""
	var key := PackedByteArray()
	if _registry_scope_depth > 0 and _generated_decode_cacheable(value): key = var_to_bytes(value)
	if not key.is_empty() and _operation_generated_contracts.has(key):
		var cached: Dictionary = _operation_generated_contracts[key]
		notices.append_array(cached.notices)
		return cached.contract.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as ContractDef
	var decoded_notices := PackedStringArray()
	var contract := _decode_generated_contract(value, decoded_notices)
	notices.append_array(decoded_notices)
	if contract != null and not key.is_empty() and _operation_generated_contracts.size() < GENERATED_DECODE_MAX_ENTRIES and _operation_generated_contract_bytes + key.size() <= GENERATED_DECODE_MAX_BYTES:
		# The private template is never returned. Every consumer gets its own
		# internal graph; metadata, rewards and route edges cannot alias it.
		_operation_generated_contracts[key] = {"contract": contract.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL), "notices": decoded_notices.duplicate()}
		_operation_generated_contract_bytes += key.size()
	return contract

static func _generated_decode_cacheable(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY or typeof(value.get("nodes")) != TYPE_ARRAY: return false
	# Authored reward resources must be loaded/checked afresh. The ordinary
	# generated route only contains value rewards and generator counts.
	for node in value.nodes:
		if typeof(node) != TYPE_DICTIONARY: return false
		var reward: Variant = node.get("reward")
		if reward == null: continue
		if typeof(reward) != TYPE_DICTIONARY: return false
		for field in ["fixed_gear_rewards", "gear_choice_rewards", "legendary_choice_pool"]:
			if typeof(reward.get(field)) != TYPE_ARRAY or not reward[field].is_empty(): return false
	return _primitive_cache_value(value)

static func _primitive_cache_value(value: Variant, depth: int = 0) -> bool:
	if depth > 64: return false
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING: return true
		TYPE_ARRAY:
			for item in value:
				if not _primitive_cache_value(item, depth + 1): return false
			return true
		TYPE_DICTIONARY:
			for key in value:
				if typeof(key) != TYPE_STRING or not _primitive_cache_value(value[key], depth + 1): return false
			return true
	return false

## Normalize containers exactly as JSON does while capturing on the main
## thread. Generated previews contain packed tags; converting them to owned
## Arrays avoids both aliasing and an unnecessary synchronous fallback.
static func _snapshot_json_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var output := {}
			for key in value: output[str(key) if typeof(key) == TYPE_STRING_NAME else key] = _snapshot_json_value(value[key])
			return output
		TYPE_ARRAY:
			var output := []
			for item in value: output.append(_snapshot_json_value(item))
			return output
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return Array(value)
		TYPE_STRING_NAME: return str(value)
	return value

static func _decode_generated_contract(value, notices: PackedStringArray) -> ContractDef:
	last_route_decode_error = ""
	if typeof(value) != TYPE_DICTIONARY:
		last_route_decode_error = "contract record type"
		return null
	if typeof(value.get("schema_version")) != TYPE_INT or value.schema_version != GENERATED_CONTRACT_SAVE_SCHEMA_VERSION:
		last_route_decode_error = "contract schema"
		return null
	for key in ["id", "display_name", "target_display_name", "offer_text", "offer_node_id"]:
		if typeof(value.get(key)) != TYPE_STRING:
			last_route_decode_error = "contract text field"
			return null
	if not _record_types(value.get("generated_route_state"), ContractDef.new().generated_route_state()):
		last_route_decode_error = "contract state types"
		return null
	var route_state: Dictionary = value.generated_route_state
	for key in ["allowed_biomes", "generated_modifier_ids", "route_notices"]:
		if not _string_list(route_state[key]):
			last_route_decode_error = "contract state string list"
			return null
	for modifier in route_state.generated_modifiers:
		if typeof(modifier) != TYPE_DICTIONARY:
			last_route_decode_error = "contract modifier type"
			return null
	var node_entries = value.get("nodes", [])
	if typeof(node_entries) != TYPE_ARRAY or node_entries.is_empty():
		last_route_decode_error = "contract node list"
		return null

	var contract := ContractDef.new()
	contract.id = String(value.get("id", ""))
	contract.display_name = String(value.get("display_name", ""))
	contract.target_display_name = String(value.get("target_display_name", ""))
	contract.offer_text = String(value.get("offer_text", ""))
	if typeof(value.get("generated_route_state", {})) != TYPE_DICTIONARY:
		last_route_decode_error = "contract state empty"
		return null
	contract.apply_generated_route_state(value.get("generated_route_state", {}))
	if not contract.has_generated_route_state():
		last_route_decode_error = "contract state empty"
		return null

	var node_by_id := {}
	var pending_edges := {}
	for node_data in node_entries:
		var node := _generated_route_node_from_data(node_data)
		if node == null:
			last_route_decode_error = "node primitive schema"
			return null
		var node_id := _route_node_save_id(node)
		if node_id == "" or node_by_id.has(node_id):
			last_route_decode_error = "duplicate or empty node identity"
			return null
		node_by_id[node_id] = node
		pending_edges[node_id] = _string_array((node_data as Dictionary).get("outgoing_node_ids", []))
		if not _generated_route_node_payload_is_supported(node):
			last_route_decode_error = "node combat payload"
			return null

	for node_id in pending_edges.keys():
		var node: ContractRouteNode = node_by_id[node_id]
		for outgoing_id in pending_edges[node_id]:
			if not node_by_id.has(outgoing_id):
				last_route_decode_error = "unknown outgoing node"
				return null
			node.next_nodes.append(node_by_id[outgoing_id])

	var offer_node_id := String(value.get("offer_node_id", ""))
	if offer_node_id == "" or not node_by_id.has(offer_node_id):
		last_route_decode_error = "missing offer node"
		return null
	contract.offer_node = node_by_id[offer_node_id]
	_append_generated_version_mismatch_notices(contract, notices)
	return contract



static func _generated_route_node_to_data(node: ContractRouteNode) -> Dictionary:
	return {
		"id": node.id,
		"display_name": node.display_name,
		"node_type": node.node_type,
		"duration_ms": node.duration_ms,
		"reward": _reward_to_data(node.reward),
		"difficulty_label": node.difficulty_label,
		"reward_quality_label": node.reward_quality_label,
		"summary_text": node.summary_text,
		"reward_summary": node.reward_summary,
		"before_selection_text": node.before_selection_text,
		"selected_text": node.selected_text,
		"generated_state": node.generated_state(),
		"outgoing_node_ids": Array(node.outgoing_node_ids),
	}


static func _generated_route_node_from_data(value) -> ContractRouteNode:
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var state = value.get("generated_state", {})
	if not _record_types(value, _generated_route_node_to_data(ContractRouteNode.new())) or not _record_types(state, ContractRouteNode.new().generated_state()): return null
	if not _string_list(value.outgoing_node_ids): return null
	for key in ["outgoing_node_ids", "generated_modifier_ids", "generated_modifier_labels", "branch_intent_tags", "generation_notices"]:
		if not _string_list(state[key]): return null
	if value.node_type not in ContractRouteNode.NodeType.values() or value.duration_ms < 0: return null
	if not _reward_shape(value.get("reward")): return null
	if not state.generated_encounter_payload.is_empty() and not _monster_payload_shape(state.generated_encounter_payload): return null
	var node := ContractRouteNode.new()
	node.id = String(value.get("id", ""))
	node.display_name = String(value.get("display_name", ""))
	node.node_type = int(value.get("node_type", ContractRouteNode.NodeType.FIGHT))
	node.duration_ms = int(value.get("duration_ms", 0))
	node.reward = _reward_from_data(value.get("reward"))
	node.difficulty_label = String(value.get("difficulty_label", ""))
	node.reward_quality_label = String(value.get("reward_quality_label", ""))
	node.summary_text = String(value.get("summary_text", ""))
	node.reward_summary = String(value.get("reward_summary", ""))
	node.before_selection_text = String(value.get("before_selection_text", ""))
	node.selected_text = String(value.get("selected_text", ""))
	node.apply_generated_state(state)
	return node


static func _generated_route_node_payload_is_supported(node: ContractRouteNode) -> bool:
	if not (node.node_type in [
		ContractRouteNode.NodeType.FIGHT,
		ContractRouteNode.NodeType.CAPTAIN,
		ContractRouteNode.NodeType.ELITE,
		ContractRouteNode.NodeType.BOSS,
	]):
		return true
	if node.generated_encounter_payload.is_empty():
		return false
	var draft := GeneratedMonsterDraft.from_dictionary(node.generated_encounter_payload)
	return draft != null and draft.hp > 0 and draft.duration_ms > 0


static func _restore_current_generated_combat_node(node: ContractRouteNode) -> bool:
	if not (node.node_type in [
		ContractRouteNode.NodeType.FIGHT,
		ContractRouteNode.NodeType.CAPTAIN,
		ContractRouteNode.NodeType.ELITE,
		ContractRouteNode.NodeType.BOSS,
	]):
		return true
	if node.generated_encounter_payload.is_empty():
		return false
	var draft := GeneratedMonsterDraft.from_dictionary(node.generated_encounter_payload)
	if draft == null or draft.hp <= 0 or draft.duration_ms <= 0:
		return false
	node.monster = draft.to_monster()
	var combat_name := String(node.combat_preview.get("monster_name", ""))
	var route_name := String(node.route_preview.get("monster_name", ""))
	if combat_name != "":
		node.monster.display_name = combat_name
	elif route_name != "":
		node.monster.display_name = route_name
	node.duration_ms = draft.duration_ms
	return true


static func _append_generated_version_mismatch_notices(contract: ContractDef, notices: PackedStringArray) -> void:
	_record_generated_mismatch(
		contract,
		notices,
		"route_generator_version",
		contract.generator_version,
		ContractRouteGeneratorScript.GENERATOR_VERSION
	)
	_record_generated_mismatch(
		contract,
		notices,
		"presentation_table_version",
		contract.biome_table_version,
		ContractRouteGeneratorScript.PRESENTATION_TABLE_VERSION
	)
	_record_generated_mismatch(
		contract,
		notices,
		"runtime_monster_generator_version",
		contract.runtime_monster_generator_version,
		RuntimeMonsterGeneratorScript.GENERATOR_VERSION
	)
	_record_generated_mismatch(
		contract,
		notices,
		"archetype_library_schema",
		contract.runtime_monster_archetype_library_version,
		RuntimeArchetypeLibraryLoaderScript.EXPECTED_SCHEMA
	)


static func _record_generated_mismatch(
	contract: ContractDef,
	notices: PackedStringArray,
	field: String,
	saved: String,
	current: String
) -> void:
	if saved == "" or saved == current:
		return
	var notice := "generated_save_supported_mismatch:%s:%s->%s" % [field, saved, current]
	notices.append(notice)
	contract.route_notices.append(notice)


static func _reward_to_data(reward: EncounterReward) -> Variant:
	if reward == null:
		return null
	return {
		"gold_amount": reward.gold_amount,
		"talent_points": reward.talent_points,
		"fixed_gear_rewards": _gear_list_to_data(reward.fixed_gear_rewards),
		"gear_choice_rewards": _gear_list_to_data(reward.gear_choice_rewards),
		"unlocks_shop": reward.unlocks_shop,
		"generated_gear_choice_count": reward.generated_gear_choice_count,
		"generated_gear_tier": reward.generated_gear_tier,
		"generated_gear_slots": reward.generated_gear_slots.duplicate(),
		"legendary_choice_pool": _gear_list_to_data(reward.legendary_choice_pool),
		"legendary_choice_count": reward.legendary_choice_count,
	}


static func _reward_from_data(value) -> EncounterReward:
	if value == null:
		return null
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var reward := EncounterReward.new()
	reward.gold_amount = int(value.get("gold_amount", 0))
	reward.talent_points = int(value.get("talent_points", 0))
	reward.fixed_gear_rewards = _gear_list_from_data(value.get("fixed_gear_rewards", []))
	reward.gear_choice_rewards = _gear_list_from_data(value.get("gear_choice_rewards", []))
	reward.unlocks_shop = bool(value.get("unlocks_shop", false))
	reward.generated_gear_choice_count = int(value.get("generated_gear_choice_count", 0))
	reward.generated_gear_tier = int(value.get("generated_gear_tier", GearItem.Tier.BASIC))
	reward.generated_gear_slots = _int_array(value.get("generated_gear_slots", []))
	reward.legendary_choice_pool = _gear_list_from_data(value.get("legendary_choice_pool", []))
	reward.legendary_choice_count = int(value.get("legendary_choice_count", 0))
	return reward


static func _collect_route_nodes(root_node: ContractRouteNode) -> Array[ContractRouteNode]:
	var out: Array[ContractRouteNode] = []
	var visited := {}
	_collect_route_nodes_recursive(root_node, visited, out)
	return out


static func _collect_route_nodes_recursive(
	node: ContractRouteNode,
	visited: Dictionary,
	out: Array[ContractRouteNode]
) -> void:
	var node_id := _route_node_save_id(node)
	if node == null or node_id == "" or visited.has(node_id):
		return
	visited[node_id] = true
	out.append(node)
	for next_node in node.next_nodes:
		_collect_route_nodes_recursive(next_node, visited, out)


static func _find_generated_route_node(root_node: ContractRouteNode, node_id: String) -> ContractRouteNode:
	for node in _collect_route_nodes(root_node):
		if _route_node_save_id(node) == node_id:
			return node
	return null


static func _route_node_save_id(node: ContractRouteNode) -> String:
	if node == null:
		return ""
	if node.generated_node_id != "":
		return node.generated_node_id
	return node.id


static func _contract_key(contract: ContractDef) -> String:
	if contract == null:
		return ""
	if contract.id != "":
		return contract.id
	if contract.generated_route_id != "":
		return contract.generated_route_id
	return "%s:%s" % [contract.display_name, contract.source_seed]


static func _source_path(resource: Resource) -> String:
	return str(resource.get_meta("save_source_path", resource.resource_path))

static func _resource_path_or_null(resource: Resource) -> Variant:
	return _source_path(resource) if resource != null else null


static func _resource_paths(resources: Array) -> Array:
	var out := []
	for resource in resources:
		out.append(_source_path(resource))
	return out


static func _skill_ids(skills: Array[Skill]) -> Array:
	var out := []
	for skill in skills:
		out.append(skill.id)
	return out


static func _find_skill_by_id(skills: Array[Skill], skill_id: String) -> Skill:
	for skill in skills:
		if skill != null and skill.id == skill_id:
			return skill
	return null


## JSON has no int/float distinction -- Godot's JSON parser always produces
## float values for numbers, so failure counts must be explicitly re-cast to
## int on load or they'd silently become floats (harmless where callers
## already wrap reads in int(), but not a faithful restore of the field).
static func _int_dictionary(dict) -> Dictionary:
	var out := {}
	if typeof(dict) != TYPE_DICTIONARY:
		return out
	for key in dict.keys():
		out[str(key)] = int(dict[key])
	return out


static func _int_array(list) -> Array[int]:
	var out: Array[int] = []
	if typeof(list) != TYPE_ARRAY:
		return out
	for value in list:
		out.append(int(value))
	return out


static func _string_array(list) -> Array[String]:
	var out: Array[String] = []
	if typeof(list) != TYPE_ARRAY:
		return out
	for value in list:
		out.append(str(value))
	return out


static func _unique_string_array(list) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	if typeof(list) != TYPE_ARRAY:
		return out
	for value in list:
		var text := str(value)
		if text == "" or seen.has(text):
			continue
		seen[text] = true
		out.append(text)
	return out


static func _legacy_recap_totals(state) -> Dictionary:
	var totals: Dictionary = state.RECAP_TOTALS.duplicate()
	totals.rerolls = state.shop_reroll_count
	var pending := {}
	for row: Dictionary in state.run_encounter_history:
		if not row.is_win: continue
		if row.contract_name == "Mountain Road":
			match row.enemy_name:
				"Ice Queen": continue
				"White Dragon", "Mysterious Hermit", "Pumacorn", "Banshee Harpee":
					pending[row.enemy_name] = not pending.get(row.enemy_name, false)
					if pending[row.enemy_name]: continue
		totals.slain += 1
	return totals


static func _run_encounter_history_to_data(history: Array) -> Array:
	var out := []
	for value in history:
		if value is Dictionary:
			out.append((value as Dictionary).duplicate(true))
	return out


static func _run_encounter_history_from_data(list) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(list) != TYPE_ARRAY:
		return out
	for value in list:
		if not value is Dictionary:
			continue
		var row: Dictionary = value
		var entry := {
			"fight_number": int(row.get("fight_number", out.size() + 1)),
			"contract_count": int(row.get("contract_count", 0)),
			"contract_name": String(row.get("contract_name", "")),
			"enemy_name": String(row.get("enemy_name", "")),
			"enemy_role": String(row.get("enemy_role", "")),
			"enemy_color": String(row.get("enemy_color", UIColors.TEXT_NORMAL.to_html(false))),
			"enemy_hp": int(row.get("enemy_hp", 0)),
			"duration_ms": int(row.get("duration_ms", 0)),
			"total_damage": maxf(0.0, float(row.get("total_damage", 0.0))),
			"player_dps": maxf(0.0, float(row.get("player_dps", 0.0))),
			"required_dps": maxf(0.0, float(row.get("required_dps", 0.0))),
			"dps_difference": float(row.get("dps_difference", 0.0)),
			"is_win": bool(row.get("is_win", false)),
		}
		if row.has("overkill_damage"):
			entry["overkill_damage"] = float(row.overkill_damage)
		out.append(entry)
	return out


static func _load_or_null(path):
	if typeof(path) != TYPE_STRING or path == "":
		return null
	if not BuildContentRegistry.current().allowed_paths.has(path) and not LegendaryCatalog.all_paths().has(path):
		return null
	if not ResourceLoader.exists(path):
		return null
	return load(path)


## Explicit resolution of an interrupted write: keep the last committed state,
## discard only its orphan candidate. No supported candidate is auto-promoted.
static func recover_previous_generation() -> bool:
	if _staged_blocked():
		last_error = "Adventure save is in progress."
		return false
	last_error = ""
	if session_only or not Phase7AdventureBoundary.is_ready(): return false
	var source := save_path if FileAccess.file_exists(save_path) else save_path + ".bak"
	if not FileAccess.file_exists(source): return false
	if FileAccess.file_exists(save_path + ".tmp"):
		var pending := _strict_read(FileAccess.get_file_as_string(save_path + ".tmp"))
		if pending.error != "" or typeof(pending.data) != TYPE_DICTIONARY or _full_data_error(pending.data) != "":
			last_error = "Unknown or unsupported temporary Adventure preserved; use confirmed New Adventure to replace it."
			return false
		var committed := _strict_read(FileAccess.get_file_as_string(source))
		if committed.error != "" or typeof(committed.data) != TYPE_DICTIONARY or _full_data_error(committed.data) != "" or pending.data.phase7.run_id != committed.data.phase7.run_id or pending.data.phase7.revision != committed.data.phase7.revision + 1:
			last_error = "Ambiguous Adventure generations preserved."
			return false
	var candidate = load("res://scripts/autoload/build_state.gd").new()
	var outcome := load_run_result(candidate)
	candidate.free()
	if outcome.status != "loaded" or _fault("recovery"): return false
	if source.ends_with(".bak"):
		# Copy before rename, retaining the backup even if restoration fails.
		var recovery_path := save_path + ".recovery"
		if FileAccess.file_exists(recovery_path) and FileAccess.get_file_as_string(recovery_path) != FileAccess.get_file_as_string(source):
			var evidence_path := save_path + ".recovery.failed"
			if FileAccess.file_exists(evidence_path) or DirAccess.rename_absolute(ProjectSettings.globalize_path(recovery_path), ProjectSettings.globalize_path(evidence_path)) != OK:
				last_error = "Recovery staging evidence was preserved; its archive cannot be overwritten."
				return false
		if not FileAccess.file_exists(recovery_path) and DirAccess.copy_absolute(ProjectSettings.globalize_path(source), ProjectSettings.globalize_path(recovery_path)) != OK: return false
		var parsed := _strict_read(FileAccess.get_file_as_string(recovery_path))
		if parsed.error != "" or typeof(parsed.data) != TYPE_DICTIONARY or _full_data_error(parsed.data) != "" or FileAccess.get_file_as_string(recovery_path) != FileAccess.get_file_as_string(source) or _fault("recovery_replacement"): return false
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(recovery_path), ProjectSettings.globalize_path(save_path)) != OK: return false
	if FileAccess.file_exists(save_path + ".tmp"):
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path + ".tmp")) != OK: return false
	return true


static func _string_list(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY: return false
	for item in value:
		if typeof(item) != TYPE_STRING: return false
	return true

## Schema-local primitive preflight; empty dictionaries carry materialized
## metadata, while declared records reject unknown fields and wrong types.
static func _record_types(value: Variant, template: Dictionary) -> bool:
	if typeof(value) != TYPE_DICTIONARY or value.size() != template.size(): return false
	for key in template:
		if not value.has(key): return false
		var expected: Variant = template[key]
		var actual: Variant = value[key]
		if expected == null:
			if actual != null and typeof(actual) != TYPE_DICTIONARY: return false
		elif typeof(expected) == TYPE_FLOAT:
			if typeof(actual) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(actual)): return false
		elif typeof(actual) != typeof(expected): return false
		elif expected is Dictionary and not expected.is_empty() and not _record_types(actual, expected): return false
	return true

static func _reward_shape(value: Variant) -> bool:
	if value == null: return true
	if not _record_types(value, _reward_to_data(EncounterReward.new())): return false
	for key in ["gold_amount", "talent_points", "generated_gear_choice_count", "legendary_choice_count"]:
		if value[key] < 0: return false
	for slot in value.generated_gear_slots:
		if typeof(slot) != TYPE_INT or not _is_valid_slot(slot): return false
	return true

static func _monster_payload_shape(value: Dictionary) -> bool:
	# The contract generator extends the reusable monster draft with these
	# materialized route/variant fields. Validate and retain those extensions.
	var core := value.duplicate(true)
	var extensions := {"route_pressure_scale": {}, "route_pressure_axes": {}, "branch_intent": "", "branch_intent_tags": [], "elite_variant_model_version": "", "elite_variant_id": "", "elite_variant_label": "", "elite_variant_pressure_axis": "", "boss_variant_model_version": "", "boss_variant_id": "", "boss_variant_label": "", "boss_variant_pressure_axis": "", "route_modifier_ids": [], "node_modifier_ids": [], "modifier_model_version": ""}
	for key in extensions:
		if not core.has(key): continue
		if typeof(core[key]) != typeof(extensions[key]): return false
		if extensions[key] is Array and not _string_list(core[key]): return false
		core.erase(key)
	if not _record_types(core, GeneratedMonsterDraft.new().to_dictionary()): return false
	if not value.source_input.is_empty() and not _record_types(value.source_input, RuntimeGenerationInput.new().to_dictionary()): return false
	if not _string_list(value.archetype_ids) or not _string_list(value.tags): return false
	for key in value.defense_overrides:
		if key not in GeneratedMonsterDraft.MONSTER_DEFENSE_FIELDS or typeof(value.defense_overrides[key]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value.defense_overrides[key])): return false
	for notice in value.notices:
		if not _record_types(notice, RuntimeMonsterNotice.new().to_dictionary()): return false
	return true


static func _town_stock_error(data: Dictionary) -> String:
	var services: Variant = data.get("town_services")
	var error := TOWN_UPGRADES.state_error(services)
	if error != "": return error
	for field in ["shop_round_index", "shop_reroll_count", "shop_reroll_cost"]:
		if typeof(data.get(field)) != TYPE_INT or data[field] < 0 or data[field] > 2147483647: return "Invalid stock counter."
	if typeof(data.get("shop_reroll_used")) != TYPE_BOOL or data.shop_reroll_used != (data.shop_reroll_count > 0): return "Invalid reroll receipt."
	var fee: int = data.shop_reroll_cost
	if fee != TOWN_UPGRADES.reroll_price(services, data.shop_reroll_count) and fee != TOWN_UPGRADES.legacy_reroll_price(services, data.shop_reroll_count):
		return "Invalid next reroll fee."
	var run_id: String = data.phase7.run_id
	var cycle: int = data.shop_round_index
	var potion_rerolls: Variant = data.get("potion_reroll_count", 0)
	if typeof(potion_rerolls) != TYPE_INT or potion_rerolls < 0 or potion_rerolls > 2147483647 or (not services.initialized and potion_rerolls != 0):
		return "Invalid potion reroll counter."
	error = preload("res://scripts/systems/potion_catalog.gd").stock_error(data.get("town_potion_offers"), run_id, cycle,
		TOWN_UPGRADES.potion_count(services) if services.initialized else 0, potion_rerolls)
	if error != "": return error
	error = TOWN_UPGRADES.stock_error(data.get("town_upgrade_offers"), run_id, cycle, services, not data.has("relic_purchase_order"))
	if error != "": return error
	if data.has("relic_purchase_order"):
		error = TOWN_UPGRADES.order_error(data.relic_purchase_order, services)
		if error != "": return error
	var gear_ids := {}
	for field in Phase7AdventureState.EQUIPMENT:
		if data.get(field) != null: gear_ids[data[field].instance_id] = true
	for field in ["inventory", "shop_offers", "pending_reward_choices", "cathedral_pending_gear"]:
		for item in data.get(field, []): gear_ids[item.instance_id] = true
	# Legacy snapshots can omit both lists. Used copies are distinct from the
	# carried belt and only exist within an entered, unresolved encounter.
	var carried: Variant = data.get("carried_potions", [])
	var applied: Variant = data.get("applied_fight_potions", [])
	if typeof(carried) != TYPE_ARRAY or typeof(applied) != TYPE_ARRAY: return "Invalid potion records."
	if not applied.is_empty() and (data.get("run_phase", 0) != 0 or data.phase7.status != "alive" or data.phase7.expedition.get("entered_encounter", "") == ""):
		return "Applied potions require an entered encounter."
	var pending: Variant = data.get("cathedral_pending_potions", [])
	if typeof(pending) != TYPE_ARRAY or pending.size() > 2: return "Invalid Cathedral potion rewards."
	var pending_gear: Array = data.get("cathedral_pending_gear", [])
	var blessing: Variant = data.get("cathedral_pending_blessing", {})
	if typeof(blessing) != TYPE_DICTIONARY: return "Invalid pending blessing."
	var position: Variant = data.get("cathedral_return_position", -1)
	if typeof(position) != TYPE_INT or position < -2 or position >= TOWN_UPGRADES.backpack_capacity(services) or (position != -1 and pending_gear.size() != 1):
		return "Invalid Cathedral return location."
	var pending_kinds := int(not pending.is_empty()) + int(not pending_gear.is_empty()) + int(not blessing.is_empty())
	if pending_kinds > 1: return "Cathedral rewards must come from one ritual."
	if pending_kinds > 0 and (data.phase7.location != "town" or data.phase7.status != "alive" or data.get("cathedral_intro_beat", 0) != 2):
		return "Pending Cathedral rewards require an open altar in town."
	var result: Variant = data.get("cathedral_result", "")
	if typeof(result) != TYPE_STRING or result.length() > 512: return "Invalid Cathedral result."
	var blessings: Variant = data.get("cathedral_blessings", [])
	if typeof(blessings) != TYPE_ARRAY: return "Invalid Cathedral blessings."
	error = preload("res://scripts/systems/cathedral_service.gd").blessing_error(blessings + ([blessing] if not blessing.is_empty() else []))
	if error != "": return error
	var capacity := TOWN_UPGRADES.potion_capacity(services)
	if carried.size() + applied.size() > capacity: return "Invalid Potion Belt capacity."
	error = preload("res://scripts/systems/potion_catalog.gd").owned_error(carried + applied + pending, data.phase7, capacity + pending.size(), gear_ids)
	if error != "": return error
	return _town_shop_slots_error(data)

static func _town_shop_slots_error(data: Dictionary) -> String:
	var slots: Variant = data.get("town_shop_slots")
	var count: int = TOWN_UPGRADES.gear_count(data.town_services) if data.town_services.initialized else 0
	if typeof(slots) != TYPE_ARRAY or slots.size() != count: return "Invalid town stock slots."
	var seen := {}
	var unsold := {}
	for index in slots.size():
		var slot: Variant = slots[index]
		if typeof(slot) != TYPE_DICTIONARY or slot.size() != 4 or typeof(slot.get("instance_id")) != TYPE_STRING or typeof(slot.get("name")) != TYPE_STRING or typeof(slot.get("sold")) != TYPE_BOOL: return "Invalid town stock slot."
		if slot.get("offer_id") != "%s/gear/%d/%d/%d" % [data.phase7.run_id, data.shop_round_index, data.shop_reroll_count, index]: return "Invalid gear offer identity."
		var prefix: String = data.phase7.run_id + "/instance/"
		var suffix: String = slot.instance_id.trim_prefix(prefix)
		if seen.has(slot.instance_id) or not slot.instance_id.begins_with(prefix) or not suffix.is_valid_int() or suffix != str(int(suffix)) or int(suffix) < 1 or int(suffix) >= data.phase7.next_instance: return "Invalid town stock identity."
		seen[slot.instance_id] = true
		if not slot.sold: unsold[slot.instance_id] = true
	for item in data.get("shop_offers", []):
		if typeof(item) != TYPE_DICTIONARY or not unsold.has(item.get("instance_id")): return "Town stock ownership mismatch."
		unsold.erase(item.instance_id)
	if not unsold.is_empty(): return "Missing unsold town stock."
	return ""
