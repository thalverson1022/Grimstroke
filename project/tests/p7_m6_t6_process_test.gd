extends "res://tests/p7_m6_t6_lifecycle_test.gd"

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	var state = root.get_node("BuildState")
	var phase := OS.get_environment("GRIMSTROKE_SUSPEND_PHASE")
	match phase:
		"effects_park":
			seed_sentinels()
			state = prepare_finale(["frosted_mirror"], true)
			var sequence: Array[Skill] = [STAB, HOLD]
			state.set_rotation(sequence)
			check(state.choose_mountain_offering("frosted_mirror", state.equipped_weapon.instance_id), "commit Mirror before fresh-process suspension")
			check(SaveSystem.suspend_run(state), "park active Mirror suppression")
		"effects_consume_failure":
			var before := FileAccess.get_file_as_string(SaveSystem.save_path)
			var run_id: String = state.phase7.run_id
			SaveSystem.write_fault = func(stage): return stage == "consume:" + SaveSystem.save_path
			check(SaveSystem.resume_run_result(state).status == "failed", "failed consumption does not publish suppressed build")
			SaveSystem.write_fault = Callable()
			check(state.phase7.run_id == run_id and FileAccess.get_file_as_string(SaveSystem.save_path) == before, "failed consumption preserves exact suspension")
		"effects_resume":
			check(SaveSystem.resume_run_result(state).status == "loaded" and no_generations(), "consume Mirror in fresh engine")
			check(not state.current_player_stats().special_effects.legendary.get("nightkiss", false), "fresh Resume reconstructs suppression")
			check(not skill_ids(state).any(func(id): return id.contains("exsanguinate")), "fresh Resume omits sole-source skill")
			check(state.flee_mountain_encounter() and state.phase7.lives == 2, "flee spends one life")
			check(SaveSystem.suspend_run(state), "park fled active suppression")
		"effects_cleanup":
			check(SaveSystem.resume_run_result(state).status == "loaded", "consume fled finale in fresh engine")
			check(not state.current_player_stats().special_effects.legendary.get("nightkiss", false), "map Resume cannot clear Mirror")
			check(state.abandon_mountain_ascent() and state.phase7.lives == 2, "covered abandonment costs no extra life")
			check(state.current_player_stats().special_effects.legendary.get("nightkiss", false), "cleanup restores Legendary in fresh session")
			check(skill_ids(state).any(func(id): return id.contains("exsanguinate")) and state.rotation.size() == 2, "cleanup restores skill without reinserting it")
			check(no_generations(), "consumed finale cannot be resumed again")
		_: check(false, "known T6 process phase")
	check_sentinels()
	print("M6 T6 process ", phase, ": ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
