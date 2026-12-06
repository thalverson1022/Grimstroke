extends "res://tests/p7_m6_t2_fixture.gd"

# Separate engine processes exercise a real failed lower-mountain attempt,
# consuming Resume, paid withdrawal, and the preserved reserved contract.
func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	var state = root.get_node("BuildState")
	var phase := OS.get_environment("GRIMSTROKE_SUSPEND_PHASE")
	var expected_path := SaveSystem.save_path.get_base_dir().path_join("expected.json")
	match phase:
		"lower_park":
			seed_sentinels()
			state = fresh_mountain_fixture(true)
			var original := preserved(state)
			check(state.begin_mountain_ascent(), "depart with reserved contract")
			check(state.enter_mountain_encounter("boarceratops", state.phase7.revision, state.next_adventure_action_id(), true), "enter authored lower boss")
			state.set_locked(true)
			var context: Dictionary = state.mountain_round_context()
			var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
			check(result != null and result.is_valid and not result.is_win, "starting build actually loses authored DPS check")
			check(state.commit_mountain_round_result(result, {}, context.revision, context.action_id), "commit real failed attempt")
			check(state.phase7.lives == 2 and state.run_phase == state.RunPhase.RESULT, "failure loses one life")
			check(snapshot_equal(original, preserved(state)), "failure preserves reserved board and stock")
			SaveSystem.write_fault = func(stage): return stage == "write"
			check(not SaveSystem.suspend_run(state), "failed explicit write keeps result active")
			SaveSystem.write_fault = Callable()
			check(state.phase7.lives == 2 and not SaveSystem.has_save(), "failed write neither refunds nor publishes")
			check(SaveSystem.suspend_run(state), "park resolved lower-mountain loss")
			put(expected_path, JSON.stringify({"mountain": state.phase7.mountain, "preserved": original, "gold": state.gold}))
		"lower_resume":
			var expected: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(expected_path)).data
			check(SaveSystem.resume_run_result(state).status == "loaded", "fresh process consumes failed-round suspension")
			check(snapshot_equal(canonical_snapshot(state.phase7.mountain), expected.mountain) and state.gold == expected.gold, "exact actual-combat result survives Resume")
			check(state.current_target_monster() != null and state.current_target_monster().hp == 100000, "Resume restores authored target")
			check(state.retry_mountain_round() and state.phase7.lives == 2, "retry restores preparation without another life charge")
			check(state.flee_mountain_encounter() and state.phase7.lives == 1, "withdrawal pays one life")
			check(SaveSystem.suspend_run(state), "park paid withdrawal coverage")
		"lower_exit":
			var expected: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(expected_path)).data
			check(SaveSystem.resume_run_result(state).status == "loaded", "fresh process restores paid withdrawal")
			check(state.phase7.expedition.withdrawal_covered and state.phase7.lives == 1, "paid coverage survives process restart")
			check(state.abandon_mountain_ascent() and state.phase7.lives == 1, "covered town exit charges no second life")
			check(not state.is_mountain_ascent() and state.phase7.location == "town", "abandonment clears ascent")
			check(snapshot_equal(canonical_snapshot(preserved(state)), expected.preserved), "exact reserved board and stocks survive actual lower-mountain journey")
			check(no_generations(), "consumed suspension cannot resurrect abandoned ascent")
		_: check(false, "known lower-mountain process phase")
	check_sentinels()
	print("M6 T3 process ", phase, ": ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

func preserved(state) -> Dictionary:
	var data := SaveSystem._serialize(state)
	return canonical_snapshot({"offers": data.get("pending_contract_offers"), "reservation": state.phase7.reserved_offer_id,
		"shop": data["shop_offers"], "potions": data["town_potion_offers"], "town_shop_slots": data["town_shop_slots"], "completed": state.completed_contract_count})
