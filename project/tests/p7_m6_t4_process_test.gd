extends "res://tests/p7_m6_t2_fixture.gd"

# Real Hermit results across fresh processes; earlier route victories are fixture setup.
func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	var state = root.get_node("BuildState")
	var phase := OS.get_environment("GRIMSTROKE_SUSPEND_PHASE")
	var expected_path := SaveSystem.save_path.get_base_dir().path_join("expected.json")
	match phase:
		"upper_park":
			seed_sentinels()
			state = fresh_mountain_fixture(true)
			var preserved := stock_and_contract(state)
			reach_upper_fork(state)
			check(state.enter_mountain_encounter("mysterious_hermit", state.phase7.revision, state.next_adventure_action_id(), true), "enter playable Hermit")
			state.selected_class = state.selected_class.duplicate(true)
			state.selected_class.base_stats.physical_damage_multiplier = 50000.0
			var rotation: Array[Skill] = [load("res://data/skills/stab.tres") as Skill]
			state.set_rotation(rotation)
			state.set_locked(true)
			var context: Dictionary = state.mountain_round_context()
			var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
			check(result.is_valid and result.is_win and not result.mountain_signature.get("hermit_learning", {}).is_empty(), "real Hermit victory records completed source learning")
			check(state.current_target_monster().hp == 199750 and result.nominal_duration_ms == 62000, "Adventure uses the authored first-round HP and timer")
			check(state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id), "commit real round-one signature")
			check(state.advance_mountain_round() and checkpoint(state).round == 2, "advance to second-round preparation")
			var entry: Dictionary = checkpoint(state).entry_signature.duplicate(true)
			# Reconstruct the normal registered class after the controlled win.
			state.selected_class = BuildContentRegistry.adventure().classes["class.rogue"]
			state.set_rotation(rotation)
			state.set_locked(true)
			context = state.mountain_round_context()
			result = state.resolve_mountain_round(context)
			check(result.is_valid and not result.is_win and result.duration_ms == 62000, "unboosted build loses after the full second-round timer")
			check(state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id), "commit failed round without growing frozen learning")
			check(state.phase7.lives == 2 and snapshot_equal(checkpoint(state).entry_signature, entry), "loss preserves entry and spends exactly one life")
			check(SaveSystem.suspend_run(state), "park actual Hermit round-two loss")
			put(expected_path, JSON.stringify({"mountain": state.phase7.mountain, "entry": entry, "preserved": preserved, "gold": state.gold}))
		"upper_consume_failure":
			var before := FileAccess.get_file_as_string(SaveSystem.save_path)
			var run_id: String = state.phase7.run_id
			SaveSystem.write_fault = func(stage): return stage == "consume:" + SaveSystem.save_path
			check(SaveSystem.resume_run_result(state).status == "failed", "failed consumption cannot publish upper checkpoint")
			SaveSystem.write_fault = Callable()
			check(state.phase7.run_id == run_id and FileAccess.get_file_as_string(SaveSystem.save_path) == before, "failed consumption preserves exact suspended authority")
		"upper_resume":
			var expected: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(expected_path)).data
			check(SaveSystem.resume_run_result(state).status == "loaded", "fresh process consumes actual round-two result")
			check(snapshot_equal(canonical_snapshot(state.phase7.mountain), expected.mountain) and state.gold == expected.gold, "exact learned state and resource ledger survive process boundary")
			check(state.current_target_monster().hp == 199750 and checkpoint(state).round == 2 and state.current_target_duration_ms() == 62000, "Resume restores authored second-round HP and timer")
			check(state.retry_mountain_round() and state.phase7.lives == 2, "retry preparation adds no life charge")
			check(snapshot_equal(canonical_snapshot(checkpoint(state).entry_signature), expected.entry), "retry uses original frozen learning")
			check(state.flee_mountain_encounter() and state.phase7.lives == 1, "withdrawal preserves failed round checkpoint for one life")
			check(SaveSystem.suspend_run(state), "park fled round-two checkpoint")
		"upper_exit":
			var expected: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(expected_path)).data
			check(SaveSystem.resume_run_result(state).status == "loaded", "fresh process restores upper withdrawal")
			check(checkpoint(state, "mysterious_hermit").round == 2 and snapshot_equal(canonical_snapshot(checkpoint(state, "mysterious_hermit").entry_signature), expected.entry), "fled round retains original learned state")
			check(state.phase7.expedition.withdrawal_covered and state.abandon_mountain_ascent() and state.phase7.lives == 1, "covered exit resets upper ascent without double payment")
			check(not state.is_mountain_ascent() and state.can_visit_town(), "abandonment clears boss state")
			check(snapshot_equal(stock_and_contract(state), expected.preserved), "stock and reserved board preserved across upper route")
			check(no_generations(), "consumed upper suspension cannot resurrect abandoned ascent")
		_: check(false, "known upper-mountain process phase")
	check_sentinels()
	print("M6 T4 process ", phase, ": ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

func stock_and_contract(state) -> Dictionary:
	var data := SaveSystem._serialize(state)
	return canonical_snapshot({"offers": data.pending_contract_offers, "reservation": state.phase7.reserved_offer_id,
		"shop": data.shop_offers, "potions": data.town_potion_offers, "upgrades": data.town_upgrade_offers,
		"completed": state.completed_contract_count})
