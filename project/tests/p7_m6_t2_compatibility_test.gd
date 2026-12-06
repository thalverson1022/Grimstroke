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

func assert_m5_payload_preserved(before: Dictionary, state) -> void:
	var after := SaveSystem._serialize(state)
	for field in ["gold", "build", "inventory", "equipped_weapon", "pending_contract_offers", "generated_active_contract", "claimed_route_reward_ids", "carried_potions", "applied_fight_potions", "town_services", "town_potion_offers", "town_upgrade_offers", "shop_offers", "cathedral_blessings", "cathedral_result", "pending_reward_choices"]:
		check(snapshot_equal(canonical_snapshot(before.get(field)), canonical_snapshot(after.get(field))), "M5 exact payload preserved: " + field + " " + first_difference(canonical_snapshot(before.get(field)), canonical_snapshot(after.get(field))))
	for field in ["run_id", "reserved_offer_id", "expedition", "result", "lives", "max_lives", "actions"]:
		check(snapshot_equal(before.phase7[field], state.phase7[field]), "M5 checkpoint preserved: " + field)
	check(state.phase7.schema == 3 and state.phase7.mountain.is_empty(), "M5 conversion adds no invented ascent")

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	var state = fresh_mountain_fixture(true)
	var old := m5_snapshot(state)
	var old_bytes := JSON.stringify(old, "", true, true)
	put(SaveSystem.save_path, old_bytes)
	for suffix in GENERATIONS: put(SaveSystem.save_path + suffix, old_bytes)
	# Startup repair must accept supported M5 before it attempts retirement.
	put(Phase7AdventureBoundary.marker_path, "damaged bookkeeping")
	Phase7AdventureBoundary.marker_write_override = func(_path): return false
	check(not Phase7AdventureBoundary.initialize(), "marker failure remains retryable around M5")
	for suffix in [""] + GENERATIONS:
		check(FileAccess.get_file_as_string(SaveSystem.save_path + suffix) == old_bytes, "M5 generation preserved during marker failure " + suffix)
	Phase7AdventureBoundary.marker_write_override = Callable()
	check(Phase7AdventureBoundary.initialize(), "repair marker without M5 retirement")
	check(SaveSystem.has_save() and FileAccess.get_file_as_string(SaveSystem.save_path) == old_bytes, "M5 probe is read-only and resumable")
	var target = state.get_script().new()
	var target_id: String = target.phase7.run_id
	for suffix in GENERATIONS + [""]:
		SaveSystem.write_fault = func(stage): return stage == "consume:" + SaveSystem.save_path + suffix
		check(SaveSystem.resume_run_result(target).status == "failed", "M5 consumption failure: " + suffix)
		check(target.phase7.run_id == target_id and FileAccess.get_file_as_string(SaveSystem.save_path) == old_bytes, "failed compatible Resume does not publish or lose authority")
	SaveSystem.write_fault = Callable()
	check(SaveSystem.resume_run_result(target).status == "loaded", "M5 consuming Resume succeeds: " + SaveSystem.last_error)
	assert_m5_payload_preserved(old, target)
	check(no_generations() and not SaveSystem.has_save(), "compatible Resume cannot resurrect a suspension")
	check(SaveSystem.suspend_run(target), "next explicit save writes M6")
	var current_bytes := FileAccess.get_file_as_string(SaveSystem.save_path)
	var current: Dictionary = StrictSaveJson.read(current_bytes).data
	check(current.save_version == 9 and current.ruleset == "grimstroke.phase7.m6" and current.phase7.schema == 3, "new M6 envelope/version")
	# A same-run older companion is supported; foreign/future evidence is not.
	put(SaveSystem.save_path + ".bak", old_bytes)
	check(SaveSystem.resume_run_result(target).status == "loaded" and no_generations(), "mixed supported owned M5/M6 generations consume together")
	for corruption in ["unknown_state", "future", "wrong_type", "illegal_mountain", "missing_field", "ended"]:
		var broken := old.duplicate(true)
		match corruption:
			"unknown_state": broken.phase7.mountain = {}
			"future": broken.save_version = 99
			"wrong_type": broken.phase7.lives = "3"
			"illegal_mountain":
				broken.phase7.expedition = Phase7AdventureState.expedition_record(broken.phase7.run_id + "/expedition/1", "mountain", "")
				broken.phase7.next_expedition = 2
				broken.phase7.location = "expedition"
			"missing_field": broken.phase7.erase("paid_respec_count")
			"ended":
				broken.phase7.status = "completed"
				broken.phase7.location = "ended"
				broken.run_phase = state.RunPhase.RUN_ENDED
		var text := JSON.stringify(broken)
		put(SaveSystem.save_path, text)
		var before := SaveSystem._serialize(target)
		check(SaveSystem.resume_run_result(target).status != "loaded", "reject invalid/ended M5: " + corruption)
		check(snapshot_equal(before, SaveSystem._serialize(target)) and FileAccess.get_file_as_string(SaveSystem.save_path) == text, "invalid M5 leaves live state and evidence unchanged")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path))
	# Unrecognized companions block consumption of an otherwise valid M5 authority.
	put(SaveSystem.save_path, old_bytes)
	put(SaveSystem.save_path + ".recovery", '{"save_version":99}')
	check(SaveSystem.resume_run_result(target).status == "failed" and FileAccess.get_file_as_string(SaveSystem.save_path) == old_bytes, "future recovery blocks M5 consumption without deleting authority")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path + ".recovery"))
	check(SaveSystem.resume_run_result(target).status == "loaded", "compatible retry after removing synthetic future fixture")
	# Backup-only M5 authority uses the same compatible validator and is consumed last.
	put(SaveSystem.save_path + ".bak", old_bytes)
	SaveSystem.write_fault = func(stage): return stage == "consume:" + SaveSystem.save_path + ".bak"
	check(SaveSystem.resume_run_result(target).status == "failed" and FileAccess.file_exists(SaveSystem.save_path + ".bak"), "backup-only M5 remains retryable")
	SaveSystem.write_fault = Callable()
	check(SaveSystem.resume_run_result(target).status == "loaded" and no_generations(), "backup-only M5 consumption succeeds")
	# Active contract and failed-result M5 states keep their exact graph/receipts.
	state = fresh_mountain_fixture(true)
	var offer: ContractDef = state.pending_contract_offers[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer), offer.offer_node.next_nodes[0].id, state.phase7.revision, state.next_adventure_action_id()), "enter M5 contract fixture")
	for stage in ["entered", "failed_result"]:
		if stage == "failed_result":
			state.set_locked(true)
			check(state.commit_fight_result(mountain_result(false, 5), state.current_target_monster()), "record surviving M5 failed result")
		var payload := m5_snapshot(state)
		put(SaveSystem.save_path, JSON.stringify(payload, "", true, true))
		check(SaveSystem.resume_run_result(target).status == "loaded", "M5 stage resumes: " + stage + ": " + SaveSystem.last_error)
		assert_m5_payload_preserved(payload, target)
		check(no_generations(), "M5 stage consumed: " + stage)
	target.free()
	check_sentinels()
	print("M6 T2 compatibility: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
