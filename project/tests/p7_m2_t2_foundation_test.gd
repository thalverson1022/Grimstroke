extends SceneTree
var failed := false
var checks := 0
var signal_count := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print("CHECK ", checks, ": ", label)
	if not ok:
		failed = true
		push_error("FAILED: " + label)
func put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
func remove(path: String) -> void:
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
func old_fixture(version: int) -> String:
	var state = root.get_node("BuildState")
	var data := SaveSystem._serialize(state)
	data.erase("phase7")
	data.erase("ruleset")
	data.save_version = version
	return JSON.stringify(data)
## Godot JSON numeric parsing can move a double by about one ULP. Keep all
## structure, order, IDs, booleans and integer values exact; tolerate only this
## observed floating representation error, never a regenerated payload.
func snapshot_equal(left: Variant, right: Variant) -> bool:
	if typeof(left) != typeof(right): return false
	if left is Dictionary:
		if left.size() != right.size(): return false
		for key in left:
			if not right.has(key) or not snapshot_equal(left[key], right[key]): return false
		return true
	if left is Array:
		if left.size() != right.size(): return false
		for i in left.size():
			if not snapshot_equal(left[i], right[i]): return false
		return true
	if typeof(left) == TYPE_FLOAT:
		return is_finite(left) and is_finite(right) and absf(left - right) <= 1e-14 * maxf(1.0, absf(left))
	return left == right

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "all paths explicitly isolated")
	if failed:
		quit(1)
		return
	var state = root.get_node("BuildState")
	state.reset()
	var practice := PracticeSaveSystem.save_path
	var core := PracticeSaveSystem.core_save_path
	var shared := SevenSlotSaveBoundary.marker_path
	var settings := SaveSystem.save_path.get_base_dir().path_join("settings.cfg")
	for path in [practice, core, shared, settings]: put(path, "preserve-" + path.get_file())
	var old := Phase7AdventureBoundary.old_adventure_path
	var legacy := Phase7AdventureBoundary.legacy_path
	var marker := Phase7AdventureBoundary.marker_path
	put(old, old_fixture(5))
	put(legacy, old_fixture(4))
	check(not SaveSystem.has_save() and SaveSystem.has_saved_file(), "read-only probes identify replacement without loading old runs")
	check(FileAccess.file_exists(old) and FileAccess.file_exists(legacy) and not FileAccess.file_exists(marker), "probes leave release files unchanged")
	put(legacy, '{"save_version":999}')
	check(not Phase7AdventureBoundary.initialize() and FileAccess.file_exists(old), "future old path blocks entire reset preflight")
	put(legacy, '{"save_version":5,"save_version":4}')
	check(not Phase7AdventureBoundary.initialize() and FileAccess.file_exists(old), "duplicate JSON keys protected")
	put(legacy, '{"save_version":5}')
	check(not Phase7AdventureBoundary.initialize() and FileAccess.file_exists(old), "version scalar alone does not authorize retirement")
	var practice_state := TrainingRoomState.new()
	check(PracticeSaveSystem.load_setup(practice_state).status == "failed" and FileAccess.get_file_as_string(practice) == "preserve-" + practice.get_file(), "Practice probe with missing shared marker preserves malformed setup")
	check(not PracticeSaveSystem.save_setup(practice_state) and FileAccess.get_file_as_string(core) == "preserve-" + core.get_file(), "Practice save with missing shared marker does not retire either profile")
	put(legacy, old_fixture(4))
	Phase7AdventureBoundary.remove_override = func(path): return ERR_FILE_CANT_WRITE if path == legacy else DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(not Phase7AdventureBoundary.initialize() and not FileAccess.file_exists(old) and FileAccess.file_exists(legacy) and not FileAccess.file_exists(marker), "partial cleanup remains retryable")
	Phase7AdventureBoundary.remove_override = Callable()
	Phase7AdventureBoundary.marker_write_override = func(_path): return false
	check(not Phase7AdventureBoundary.initialize() and not FileAccess.file_exists(marker), "failed marker does not claim completion")
	check(not SaveSystem.save_run(state), "new run blocked until durable release marker")
	Phase7AdventureBoundary.marker_write_override = Callable()
	check(Phase7AdventureBoundary.initialize() and Phase7AdventureBoundary.initialize(), "release reset completes idempotently")
	for path in [practice, core, shared, settings]: check(FileAccess.get_file_as_string(path) == "preserve-" + path.get_file(), "unrelated file unchanged: " + path.get_file())
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.phase7.lives == 3 and state.phase7.max_lives == 3 and state.gold == 0, "fresh global state starts once")
	check(SaveSystem.save_run(state), "fresh Phase7 save: " + SaveSystem.last_error)
	var weapon_before: GearItem = state.equipped_weapon
	check(SaveSystem.save_run(state) and state.equipped_weapon == weapon_before, "ordinary save preserves UI-bound gear object identity")
	var first_id: String = state.equipped_weapon.instance_id
	var first_run: String = state.phase7.run_id
	check(first_id != "" and state.phase7.revision == 2, "committed item and run identities")
	remove(marker)
	put(marker, "broken-marker")
	check(Phase7AdventureBoundary.initialize() and SaveSystem.has_save(), "corrupt reset marker repairs without deleting valid P7")
	check(state.phase7.run_id == first_run, "marker repair retains run")
	state.build_changed.connect(func(): signal_count += 1)
	state.run_state_changed.connect(func(): signal_count += 1)
	var candidate = SaveSystem.detached_candidate(state)
	var action: String = state.next_adventure_action_id()
	var revision: int = state.phase7.revision
	candidate.gold += 12
	check(SaveSystem.commit_candidate(state, candidate, revision, action), "detached transaction persists")
	check(state.gold == 12 and state.phase7.revision == revision + 1, "transaction publishes only committed state")
	var same_session := CombatResolver.CombatResult.new()
	same_session.is_valid = true
	same_session.is_win = true
	same_session.overkill_damage = 432.0
	state.last_combat_result = same_session
	var basis_candidate = SaveSystem.detached_candidate(state)
	check(basis_candidate.last_combat_result == null and basis_candidate.reward_result_basis.overkill_damage == 432.0, "detached result preserves compact overkill basis without shared timeline")
	check(SaveSystem.commit_candidate(state, basis_candidate, state.phase7.revision, state.next_adventure_action_id()), "same-session victory basis survives unrelated detached commit")
	basis_candidate.free()
	var basis_loaded = state.get_script().new()
	check(SaveSystem.load_run_result(basis_loaded).status == "loaded" and basis_loaded.reward_result_basis.overkill_damage == 432.0 and basis_loaded.reward_result_basis.is_win, "same-session victory overkill survives reload")
	basis_loaded.free()
	var published_signals := signal_count
	check(not SaveSystem.commit_candidate(state, candidate, revision, action) and state.gold == 12 and signal_count == published_signals, "duplicate submission has no mutation/signals")
	candidate.free()
	var invalid = SaveSystem.detached_candidate(state)
	invalid.phase7.expedition = {"schema":999}
	check(not SaveSystem.commit_candidate(state, invalid, state.phase7.revision, state.next_adventure_action_id()) and state.phase7.expedition.is_empty() and signal_count == published_signals, "unknown nested schema leaves live state untouched")
	invalid.free()
	invalid = SaveSystem.detached_candidate(state)
	var original_budget: int = state.ranked_build.budget()
	invalid.ranked_build.set_budget(original_budget + 1)
	invalid.phase7.location = "ended"
	check(not SaveSystem.commit_candidate(state, invalid, state.phase7.revision, state.next_adventure_action_id()) and state.ranked_build.budget() == original_budget and signal_count == published_signals, "failed ranked-build candidate is detached")
	invalid.free()
	var route := ContractRouteNode.new()
	route.id = "synthetic-route"
	route.monster = Monster.new()
	route.monster.hp = 777
	var contract := ContractDef.new()
	contract.id = "synthetic-contract"
	contract.offer_node = route
	state.active_contract = contract
	state.current_route_node = route
	invalid = SaveSystem.detached_candidate(state)
	invalid.current_route_node.monster.hp = 1
	check(invalid.active_contract.offer_node == invalid.current_route_node and state.current_route_node.monster.hp == 777, "detached route preserves aliases within candidate and isolates live monster")
	invalid.free()
	state.active_contract = null
	state.current_route_node = null
	for stage in ["write", "flush", "backup", "replacement", "recovery", "recovery_replacement"]:
		var before_gold: int = state.gold
		var before_revision: int = state.phase7.revision
		candidate = SaveSystem.detached_candidate(state)
		candidate.gold += 100
		SaveSystem.write_fault = func(step): return step == ("replacement" if stage in ["recovery", "recovery_replacement"] else stage)
		check(not SaveSystem.commit_candidate(state, candidate, before_revision, state.next_adventure_action_id()), "injected failure: " + stage)
		check(state.gold == before_gold and state.phase7.revision == before_revision and signal_count == published_signals, "failed commit preserves live aggregate/signals: " + stage)
		candidate.free()
		var restored = state.get_script().new()
		check(SaveSystem.load_run_result(restored).status == "loaded" and restored.gold == before_gold, "previous committed generation remains loadable: " + stage)
		restored.free()
		if stage in ["recovery", "recovery_replacement"]:
			SaveSystem.write_fault = func(step): return step == stage
			check(not SaveSystem.recover_previous_generation() and FileAccess.file_exists(SaveSystem.save_path + ".tmp"), "recovery failure retains evidence")
		SaveSystem.write_fault = Callable()
		if stage == "recovery_replacement": put(SaveSystem.save_path + ".recovery", "{truncated-recovery")
		check(SaveSystem.recover_previous_generation(), "explicit keep-committed recovery: " + stage)
		if stage == "recovery_replacement":
			check(FileAccess.get_file_as_string(SaveSystem.save_path + ".recovery.failed") == "{truncated-recovery" and SaveSystem.save_run(state), "truncated recovery stage archives without losing backup and resumed run saves")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "tutorial expedition commits through foundation API")
	check(state.adventure_resume_destination() == "expedition", "resume derives expedition destination")
	var loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "loaded" and loaded.phase7 == state.phase7 and loaded.equipped_weapon.instance_id == first_id and not loaded.build_locked, "roundtrip preserves aggregate/identity and requires build reconfirmation")
	loaded.free()
	var supported_backup := FileAccess.get_file_as_string(SaveSystem.save_path + ".bak")
	put(SaveSystem.save_path + ".bak", '{"save_version":999}')
	check(not SaveSystem.save_run(state) and FileAccess.get_file_as_string(SaveSystem.save_path + ".bak") == '{"save_version":999}', "future backup protected against rotation")
	put(SaveSystem.save_path + ".bak", supported_backup)
	# Mutable authored gear must retain exact components instead of canonical reset.
	candidate = SaveSystem.detached_candidate(state)
	var authored := load("res://data/gear/lucky_coin.tres").duplicate(true) as GearItem
	var modifier := StatModifier.new()
	modifier.stat_id = "physical_damage"
	modifier.value = 7.0
	authored.affixes = [modifier]
	candidate.inventory.append(authored)
	candidate.inventory.append(authored.duplicate(true))
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "distinct copies of one definition can commit")
	candidate.free()
	loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "loaded" and loaded.inventory.size() == 2, "modified authored items restore")
	if loaded.inventory.size() == 2:
		check(loaded.inventory[0].instance_id != loaded.inventory[1].instance_id and loaded.inventory[0].affixes[0].value == 7.0, "definition identity does not collapse instances or modifications")
	loaded.free()
	candidate = SaveSystem.detached_candidate(state)
	var legendary := load(LegendaryCatalog.all_paths()[0]).duplicate(true) as GearItem
	var effect_id: String = legendary.legendary_effect_id
	legendary.affixes = []
	var changed := StatModifier.new()
	changed.stat_id = "physical_damage"
	changed.value = 9.0
	changed.original_roll = 7.0
	changed.forge_component = 2.0
	legendary.affixes.append(changed)
	candidate.inventory.append(legendary)
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "modified Legendary commits as an owned instance")
	candidate.free()
	loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "loaded" and loaded.inventory[2].affixes[0].value == 9.0 and loaded.inventory[2].affixes[0].forge_component == 2.0 and loaded.inventory[2].legendary_effect_id == effect_id, "Legendary roundtrip preserves modified components and authored effect")
	loaded.free()
	# Authored contract paths survive detached graph cloning without cache takeover.
	candidate = SaveSystem.detached_candidate(state)
	var authored_contract := load("res://data/contracts/the_gilded_serpent.tres") as ContractDef
	candidate.pending_contract_offers.clear()
	candidate.pending_contract_offers.append(authored_contract)
	candidate.active_contract = authored_contract
	candidate.current_route_node = authored_contract.offer_node
	var authored_snapshot = SaveSystem.detached_candidate(candidate)
	check(SaveSystem._serialize(authored_snapshot).pending_contract_offers.size() == 1 and SaveSystem._serialize(authored_snapshot).active_contract == authored_contract.resource_path, "detached authored graph retains source identity")
	authored_snapshot.free()
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "authored active contract detached commit")
	candidate.free()
	loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "loaded" and loaded.pending_contract_offers.size() == 1 and loaded.active_contract.id == authored_contract.id and loaded.current_route_node.id == authored_contract.offer_node.id, "authored pending and active route roundtrip")
	loaded.free()
	var json: String = FileAccess.get_file_as_string(SaveSystem.save_path)
	var data: Dictionary = StrictSaveJson.read(json).data
	var malformed := data.duplicate(true)
	malformed.equipped_weapon.physical_damage_per_gold = {}
	put(SaveSystem.save_path, JSON.stringify(malformed))
	loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "failed", "malformed new item magnitude rejects cleanly")
	loaded.free()
	malformed = data.duplicate(true)
	malformed.equipped_weapon.item_history = []
	put(SaveSystem.save_path, JSON.stringify(malformed))
	loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "failed", "malformed item history rejects cleanly")
	loaded.free()
	data.inventory[1].instance_id = data.inventory[0].instance_id
	put(SaveSystem.save_path, JSON.stringify(data))
	loaded = state.get_script().new()
	var untouched: String = loaded.phase7.run_id
	check(SaveSystem.load_run_result(loaded).status == "failed" and loaded.phase7.run_id == untouched, "duplicate ownership rejected without partial load")
	loaded.free()
	put(SaveSystem.save_path, json)
	var bad_counter := StrictSaveJson.read(json).data as Dictionary
	bad_counter.phase7.next_instance = 1
	put(SaveSystem.save_path, JSON.stringify(bad_counter))
	loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "failed", "counter rollback rejected before identity collision")
	loaded.free()
	put(SaveSystem.save_path, json)
	# Acquiring one cached fixed reward in successive runs must never mutate it.
	var catalog := load("res://data/gear/lucky_coin.tres") as GearItem
	var catalog_modifier_token := catalog.affixes[0].slot_token if not catalog.affixes.is_empty() else ""
	var ids: Array[String] = []
	for i in 2:
		check(SaveSystem.delete_save(), "explicit synthetic fresh run replacement")
		state.reset()
		state.set_class(registry.classes["class.rogue"])
		state.select_tree(registry.trees["tree.bladedancer"])
		check(state.grant_gear(catalog) and SaveSystem.save_run(state), "fixed reward can be saved in fresh run")
		ids.append(state.inventory[0].instance_id)
	check(ids[0] != ids[1] and catalog.instance_id == "" and (catalog.affixes.is_empty() or catalog.affixes[0].slot_token == catalog_modifier_token), "catalog cache remains pristine across run identities")
	candidate = SaveSystem.detached_candidate(state)
	candidate.phase7.tutorial_completed = true
	candidate.phase7.offer_set_id = candidate.phase7.run_id + "/offer-set/1"
	check(candidate.start_generated_contract_loop_offer({}, 3) and candidate.pending_contract_offers.size() == 3, "materialized generator supplies three real offers")
	candidate.active_contract = null
	candidate.current_route_node = null
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "three exact offers commit without active expedition: " + SaveSystem.last_error)
	candidate.free()
	if state.pending_contract_offers.size() == 3:
		var offer_a: String = state.contract_offer_key(state.pending_contract_offers[0])
		var offer_b: String = state.contract_offer_key(state.pending_contract_offers[1])
		var exact_offers := JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers), "", true, true)
		check(state.reserve_adventure_offer(offer_a, state.phase7.revision, state.next_adventure_action_id()), "reserve first offer without departure")
		check(state.reserve_adventure_offer(offer_b, state.phase7.revision, state.next_adventure_action_id()) and state.active_contract == null and state.phase7.expedition.is_empty(), "switch reservation while remaining in town")
		check(JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers), "", true, true) == exact_offers, "reservation leaves all exact unused snapshots untouched")
		loaded = state.get_script().new()
		var reservation_load := SaveSystem.load_run_result(loaded)
		var loaded_offers := JSON.stringify(SaveSystem._pending_contract_offers_to_data(loaded.pending_contract_offers), "", true, true)
		put(SaveSystem.save_path.get_base_dir().path_join("reservation_before.json"), exact_offers)
		put(SaveSystem.save_path.get_base_dir().path_join("reservation_after.json"), loaded_offers)
		SaveSystem.write_json(SaveSystem.save_path.get_base_dir().path_join("reservation_load_debug.json"), reservation_load)
		check(reservation_load.status == "loaded", "reservation load status: " + str(reservation_load))
		check(loaded.phase7.reserved_offer_id == offer_b, "reserved identity survives reload")
		check(loaded.phase7.expedition.is_empty(), "reservation remains separate from active expedition after reload")
		check(snapshot_equal(StrictSaveJson.read(loaded_offers).data, StrictSaveJson.read(exact_offers).data), "materialized snapshots preserve exact structure and values within JSON float precision")
		loaded.free()
		check(state.depart_adventure("contract", state.phase7.revision, state.next_adventure_action_id()) and state.phase7.expedition.offer_id == offer_b and state.active_contract.id == offer_b and state.pending_contract_offers.size() == 3, "departure binds only reserved offer and retains unused offers")
		loaded = state.get_script().new()
		check(SaveSystem.load_run_result(loaded).status == "loaded" and loaded.phase7.expedition == state.phase7.expedition and loaded.active_contract.id == offer_b and loaded.pending_contract_offers.size() == 3, "active generated expedition roundtrips with retained offers")
		loaded.free()
	for path in [practice, core, shared, settings]: check(FileAccess.get_file_as_string(path) == "preserve-" + path.get_file(), "mode isolation after transactions: " + path.get_file())
	print("Phase7 M2 T2 foundation: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
