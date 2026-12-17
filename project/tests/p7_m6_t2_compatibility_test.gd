extends "res://tests/p7_m6_t2_fixture.gd"

const M6_FIELDS := ["mountain", "roster_cycle", "first_conquest", "latest_conquest", "c30_completion", "next_ascent"]
const GENERATIONS := [".tmp", ".bak", ".recovery", ".recovery.failed"]

func m5_snapshot(state) -> Dictionary:
	var data := SaveSystem._serialize(state)
	data.save_version = 8
	data.ruleset = "grimstroke.phase7.m5"
	data.suspension = SaveSystem.SUSPENSION
	data.phase7.schema = 2
	for field in M6_FIELDS: data.phase7.erase(field)
	return data

func m6_snapshot(state) -> Dictionary:
	var data := SaveSystem._serialize(state)
	data.save_version = 9
	data.ruleset = "grimstroke.phase7.m6"
	data.suspension = SaveSystem.SUSPENSION
	return data


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	var state = fresh_mountain_fixture(true)
	var before: Dictionary = canonical_snapshot(SaveSystem._serialize(state))
	var path := SaveSystem.save_path
	var marker := Phase7AdventureBoundary.marker_path
	var prior_marker := JSON.stringify({"phase7_adventure_epoch": 3})
	var old := m6_snapshot(state)
	var old_bytes := JSON.stringify(old, "", true, true)
	var older := m5_snapshot(state)
	var older_bytes := JSON.stringify(older, "", true, true)
	check(SaveSystem._full_data_error(old, true) == "" and SaveSystem._full_data_error(older, true) == "",
		"recognize complete prior release envelopes for retirement")
	check(SaveSystem._full_data_error(old) != "" and SaveSystem._full_data_error(older) != "",
		"ordinary M8 validation rejects retired envelopes")

	put(marker, prior_marker)
	put(path, old_bytes)
	put(path + ".bak", older_bytes)
	for suffix in [".tmp", ".recovery", ".recovery.failed"]:
		put(path + suffix, old_bytes)
	check(SaveSystem.has_saved_file() and not SaveSystem.has_save(), "pre-M8 save is visible to replacement but unavailable for Resume")
	check(SaveSystem.resume_run_result(state).status != "loaded"
		and snapshot_equal(before, canonical_snapshot(SaveSystem._serialize(state))), "preflight publishes no old progress")
	check(FileAccess.get_file_as_string(path) == old_bytes and FileAccess.get_file_as_string(marker) == prior_marker,
		"Resume probe keeps the legacy files and epoch")

	var future := old.duplicate(true)
	future.save_version = 99
	var malformed := old.duplicate(true)
	malformed.phase7.lives = "3"
	var unknown := old.duplicate(true)
	unknown.ruleset = "unknown.adventure"
	for text in [JSON.stringify(future), JSON.stringify(malformed), JSON.stringify(unknown), "not JSON"]:
		put(path + ".recovery", text)
		check(not Phase7AdventureBoundary.initialize(), "uncertain recovery evidence blocks automatic retirement")
		check(FileAccess.get_file_as_string(path + ".recovery") == text
			and FileAccess.get_file_as_string(path) == old_bytes and FileAccess.get_file_as_string(path + ".bak") == older_bytes,
			"preflight preserves every generation when one is unrecognized")

	put(path + ".recovery", old_bytes)
	Phase7AdventureBoundary.remove_override = func(candidate):
		return ERR_FILE_CANT_WRITE if candidate == path + ".bak" else DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
	check(not Phase7AdventureBoundary.initialize() and not FileAccess.file_exists(path + ".tmp")
		and FileAccess.get_file_as_string(path + ".bak") == older_bytes and FileAccess.get_file_as_string(path) == old_bytes,
		"interrupted retirement keeps the remaining backup and primary")
	check(FileAccess.get_file_as_string(marker) == prior_marker and not Phase7AdventureBoundary.is_ready(),
		"incomplete retirement leaves the old epoch")
	Phase7AdventureBoundary.remove_override = Callable()
	Phase7AdventureBoundary.marker_write_override = func(_path): return false
	check(not Phase7AdventureBoundary.initialize() and no_generations() and not Phase7AdventureBoundary.is_ready(),
		"marker commit failure after file retirement remains retryable")
	check(not SaveSystem.suspend_run(state), "incomplete release bookkeeping blocks Save & Quit")
	Phase7AdventureBoundary.marker_write_override = Callable()
	check(Phase7AdventureBoundary.initialize() and Phase7AdventureBoundary.is_ready() and no_generations(),
		"startup retry completes the one-time boundary")
	check(StrictSaveJson.read(FileAccess.get_file_as_string(marker)).data == {"phase7_adventure_epoch": 4},
		"writes the M8 epoch")
	check(snapshot_equal(before, canonical_snapshot(SaveSystem._serialize(state))), "retirement never imports old progress")

	check(SaveSystem.suspend_run(state), "new M8 Adventure can Save & Quit")
	var current_bytes := FileAccess.get_file_as_string(path)
	var current: Dictionary = StrictSaveJson.read(current_bytes).data
	check(current.save_version == 10 and current.ruleset == "grimstroke.phase7.m8"
		and current.suspension == SaveSystem.SUSPENSION, "new writer emits the M8 suspension")
	check(Phase7AdventureBoundary.initialize() and FileAccess.get_file_as_string(path) == current_bytes,
		"repeat startup preserves the new suspension")
	for suffix in GENERATIONS: put(path + suffix, current_bytes)
	put(marker, prior_marker)
	check(Phase7AdventureBoundary.initialize() and Phase7AdventureBoundary.is_ready(),
		"missing upgrade marker can be repaired around M8 candidates")
	for suffix in [""] + GENERATIONS:
		check(FileAccess.get_file_as_string(path + suffix) == current_bytes, "preserve valid M8 generation " + suffix)
	for suffix in GENERATIONS + [""]:
		for companion in GENERATIONS: put(path + companion, current_bytes)
		SaveSystem.write_fault = func(stage): return stage == "consume:" + path + suffix
		check(SaveSystem.resume_run_result(state).status == "failed" and FileAccess.get_file_as_string(path) == current_bytes,
			"failed consumption preserves the authoritative snapshot " + suffix)
		SaveSystem.write_fault = Callable()
	check(SaveSystem.resume_run_result(state).status == "loaded" and no_generations(),
		"successful retry consumes the M8 suspension and its owned recovery copies")
	var restored_town: Dictionary = canonical_snapshot(SaveSystem._serialize(state))
	for field in ["gold", "build", "inventory", "equipped_weapon", "pending_contract_offers", "town_shop_slots",
			"town_potion_offers", "town_upgrade_offers", "carried_potions", "cathedral_blessings"]:
		check(snapshot_equal(before[field], restored_town[field]), "exact M8 town field: " + field)
	check(before.phase7.lives == restored_town.phase7.lives and before.phase7.reserved_offer_id == restored_town.phase7.reserved_offer_id,
		"M8 town Resume retains lives and reservation")
	var selected: ContractDef = state.pending_contract_offers[1]
	check(state.accept_adventure_offer(state.contract_offer_key(selected), selected.offer_node.next_nodes[0].id,
		state.phase7.revision, state.next_adventure_action_id()), "enter the exact reserved contract")
	check(SaveSystem.suspend_run(state), "suspend the active contract")
	var entered: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(path)).data
	check(SaveSystem.resume_run_result(state).status == "loaded", "resume active contract through the new envelope")
	var resumed: Dictionary = canonical_snapshot(SaveSystem._serialize(state))
	for field in ["active_contract", "generated_active_contract", "current_route_node", "pending_contract_offers", "phase7"]:
		check(snapshot_equal(entered[field], resumed[field]),
			"exact active contract checkpoint: " + field + " " + first_difference(entered[field], resumed[field]))
	check(no_generations(), "active contract Resume consumes the suspension")

	# Exercise the production startup hook, separate from the direct boundary faults above.
	put(path + ".bak", old_bytes)
	put(marker, prior_marker)
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var resume: Button = game._current_screen.find_child("ResumeAdventureButton", true, false)
	check(Phase7AdventureBoundary.is_ready() and no_generations() and resume != null and resume.disabled,
		"normal game startup retires a backup-only pre-M8 suspension before Title")
	check(Phase7AdventureBoundary.last_notice.contains("M8 release"), "normal startup exposes the release retirement notice")
	game.queue_free()
	await process_frame
	check_sentinels()
	print("M8 release retirement and Resume: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
