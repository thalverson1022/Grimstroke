extends "res://tests/p7_m6_t2_fixture.gd"

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	var state = root.get_node("BuildState")
	var phase := OS.get_environment("GRIMSTROKE_SUSPEND_PHASE")
	var expected_path := SaveSystem.save_path.get_base_dir().path_join("expected.json")
	match phase:
		"mountain_park":
			seed_sentinels()
			state = fresh_mountain_fixture(true)
			reach_upper_fork(state)
			check(state.enter_mountain_encounter("mysterious_hermit"), "process enters Hermit")
			var signature := {"hermit_learning": {state.rotation[0].id: 81, "poison": 120}}
			check(settle_mountain(state, mountain_result(true, 47), signature) and state.advance_mountain_round(), "process carries successful learning")
			check(state.flee_mountain_encounter(), "process preserves fled second-round checkpoint")
			check(SaveSystem.suspend_run(state), "process parks exact mountain snapshot")
			put(expected_path, JSON.stringify({"mountain": state.phase7.mountain, "gold": state.gold, "lives": state.phase7.lives, "run_id": state.phase7.run_id, "reservation": state.phase7.reserved_offer_id}))
		"mountain_consume_failure":
			var before: String = state.phase7.run_id
			check(SaveSystem.has_save(), "fresh process recognizes M6 mountain suspension")
			SaveSystem.write_fault = func(stage): return stage == "consume:" + SaveSystem.save_path
			check(SaveSystem.resume_run_result(state).status == "failed", "fresh process consume failure stays retryable")
			SaveSystem.write_fault = Callable()
			check(state.phase7.run_id == before and SaveSystem.has_save(), "consume failure publishes no active mountain")
		"mountain_resume":
			var expected: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(expected_path)).data
			check(SaveSystem.resume_run_result(state).status == "loaded", "fresh process consumes mountain suspension")
			check(snapshot_equal(canonical_snapshot(expected.mountain), canonical_snapshot(state.phase7.mountain)) and expected.gold == state.gold and expected.lives == state.phase7.lives and expected.run_id == state.phase7.run_id and expected.reservation == state.phase7.reserved_offer_id, "fresh process preserves exact fled round and ledger")
			check(state.enter_mountain_encounter("mysterious_hermit") and checkpoint(state).round == 2, "resumed ascent re-enters original round")
			check(no_generations(), "resumed gameplay leaves no checkpoint")
		"mountain_reopen":
			check(not SaveSystem.has_save() and no_generations(), "native process exit after Resume cannot resurrect mountain")
		_: check(false, "known process phase required")
	check_sentinels()
	print("M6 T2 process ", phase, ": ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
