extends "res://tests/p7_tavern_story_test.gd"

func put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	check(file != null, "open isolated fixture " + path.get_file())
	file.store_string(text)
	file.close()

func no_generations() -> bool:
	for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]:
		if FileAccess.file_exists(SaveSystem.save_path + suffix): return false
	return true

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "explicit suspend profiles isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	var town = await fresh_town(game)
	put(PracticeSaveSystem.save_path, "practice sentinel")
	put(PracticeSaveSystem.core_save_path, "core sentinel")
	check(no_generations() and not SaveSystem.has_save(), "fresh class, subclass and stock do not autosave")
	var revision: int = state.phase7.revision
	state.build_changed.emit()
	check(state.phase7.revision == revision + 1 and no_generations(), "ordinary Town build edits publish revision in memory")
	var started := Time.get_ticks_usec()
	check(state.depart_adventure("tutorial",state.phase7.revision,state.next_adventure_action_id()), "departure commits in memory")
	print("MEMORY_DEPARTURE_USEC=", Time.get_ticks_usec()-started)
	check(state.choose_current_tavern_encounter(), "encounter commits in memory")
	state.rotation.assign(state.unlocked_skills().slice(0,1))
	state.set_locked(true)
	var result := CombatResolver.CombatResult.new()
	result.is_win = true
	result.duration_ms = state.current_target_duration_ms()
	started = Time.get_ticks_usec()
	check(state.commit_fight_result(result, state.current_target_monster()), "fight result commits in memory")
	print("MEMORY_FIGHT_USEC=",Time.get_ticks_usec()-started)
	check(state.claim_current_reward(), "reward wallet and talent budget commit in memory")
	if state.has_pending_reward_choice(): check(state.choose_pending_reward_gear(state.pending_reward_choices[0]), "gear choice commits in memory")
	check(no_generations(), "departure, encounter, result and reward never create disk generations")
	check(state.continue_after_win(), "continue commits in memory")
	var expected_gold: int = state.gold
	var expected_budget: int = state.earned_talent_points
	var run_id: String = state.phase7.run_id
	for fault in ["write", "flush", "replacement"]:
		SaveSystem.write_fault = func(stage): return stage == fault
		var before: int = state.phase7.revision
		check(not SaveSystem.suspend_run(state), "failed explicit snapshot " + fault)
		check(state.phase7.revision == before and state.gold == expected_gold and not SaveSystem.has_save(), "failed snapshot keeps active state and offers no Resume " + fault)
		SaveSystem.write_fault = Callable()
		check(SaveSystem.suspend_run(state), "retry explicit snapshot " + fault + ": " + SaveSystem.last_error)
		var bytes := FileAccess.get_file_as_string(SaveSystem.save_path)
		check(SaveSystem.has_save() and FileAccess.get_file_as_string(SaveSystem.save_path) == bytes, "Title probe is nonconsuming " + fault)
		check(not SaveSystem.suspend_run(state) and not SaveSystem.suspend_run(state) and FileAccess.get_file_as_string(SaveSystem.save_path) == bytes, "duplicate writer preserves parked suspension " + fault)
		var restored = state.get_script().new()
		check(SaveSystem.resume_run_result(restored).status == "loaded", "Resume consumes retried snapshot " + fault)
		check(restored.phase7.run_id == run_id and restored.gold == expected_gold and restored.earned_talent_points == expected_budget and no_generations(), "Resume retains build/rewards and retires files " + fault)
		restored.free()
	# Unknown evidence is never retired by Resume, even beside a valid snapshot.
	for unknown_path in [SaveSystem.save_path + ".recovery", Phase7AdventureBoundary.legacy_path]:
		check(SaveSystem.suspend_run(state), "park snapshot beside unknown evidence")
		var bytes := FileAccess.get_file_as_string(SaveSystem.save_path)
		put(unknown_path, "unknown future evidence")
		var untouched = state.get_script().new()
		var untouched_id: String = untouched.phase7.run_id
		check(SaveSystem.resume_run_result(untouched).status == "failed" and untouched.phase7.run_id == untouched_id, "unknown evidence blocks Resume without publication")
		check(FileAccess.get_file_as_string(unknown_path) == "unknown future evidence" and FileAccess.get_file_as_string(SaveSystem.save_path) == bytes, "unknown evidence and parked authority both preserved")
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(unknown_path)) == OK, "remove isolated unknown fixture")
		check(SaveSystem.resume_run_result(untouched).status == "loaded", "retry after explicit fixture repair consumes snapshot")
		untouched.free()
	# A concurrent foreign generation is never ours to delete on retry.
	for suffix in ["", ".bak"]:
		SaveSystem.write_fault = func(stage):
			if stage == "replacement": put(SaveSystem.save_path+suffix,"foreign evidence")
			return false
		check(not SaveSystem.suspend_run(state), "foreign generation arriving during snapshot blocks replacement")
		SaveSystem.write_fault = Callable()
		check(not SaveSystem.suspend_run(state) and FileAccess.get_file_as_string(SaveSystem.save_path+suffix) == "foreign evidence", "retry removes only own tmp and preserves foreign primary/backup")
		check(SaveSystem.delete_save(), "explicit replacement retires foreign test fixture")
	# Park all recovery generations, then fail each retirement before authority.
	check(SaveSystem.suspend_run(state), "park fixture for retirement failures")
	var parked := FileAccess.get_file_as_string(SaveSystem.save_path)
	for suffix in [".tmp", ".bak", ".recovery", ".recovery.failed"]: put(SaveSystem.save_path + suffix, parked)
	var live = state.get_script().new()
	var live_id: String = live.phase7.run_id
	for suffix in [".tmp", ".bak", ".recovery", ".recovery.failed", ""]:
		SaveSystem.write_fault = func(stage): return stage == "consume:" + SaveSystem.save_path + suffix
		check(SaveSystem.resume_run_result(live).status == "failed", "failed retirement stays retryable " + suffix)
		check(live.phase7.run_id == live_id and FileAccess.get_file_as_string(SaveSystem.save_path) == parked and SaveSystem.has_save(), "failed retirement publishes no live state and retains authority " + suffix)
	SaveSystem.write_fault = Callable()
	check(SaveSystem.resume_run_result(live).status == "loaded" and no_generations(), "successful retirement removes every recovery generation")
	live.free()
	# Backup-only committed snapshots remain retryable until the source is last.
	check(SaveSystem.suspend_run(state), "park backup-only fixture")
	check(DirAccess.rename_absolute(ProjectSettings.globalize_path(SaveSystem.save_path), ProjectSettings.globalize_path(SaveSystem.save_path + ".bak")) == OK, "isolate backup-only authority")
	live = state.get_script().new()
	SaveSystem.write_fault = func(stage): return stage == "consume:" + SaveSystem.save_path + ".bak"
	check(SaveSystem.resume_run_result(live).status == "failed" and SaveSystem.has_save(), "backup-only consume failure retains authority")
	SaveSystem.write_fault = Callable()
	check(SaveSystem.resume_run_result(live).status == "loaded" and no_generations(), "backup-only success cannot resurrect")
	live.free()
	# Explicit replacement retains backup-only authority until all other work succeeds.
	check(SaveSystem.suspend_run(state), "park backup-only replacement fixture")
	var backup_bytes := FileAccess.get_file_as_string(SaveSystem.save_path)
	check(DirAccess.rename_absolute(ProjectSettings.globalize_path(SaveSystem.save_path),ProjectSettings.globalize_path(SaveSystem.save_path+".bak")) == OK, "isolate backup-only replacement authority")
	put(SaveSystem.save_path+".recovery",backup_bytes)
	SaveSystem.write_fault = func(stage): return stage == "delete:"+SaveSystem.save_path+".recovery"
	check(not SaveSystem.delete_save() and FileAccess.get_file_as_string(SaveSystem.save_path+".bak") == backup_bytes and FileAccess.file_exists(SaveSystem.save_path+".recovery"), "companion retirement failure preserves backup-only authority")
	SaveSystem.write_fault = Callable()
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(Phase7AdventureBoundary.marker_path)) == OK, "remove synthetic epoch marker")
	Phase7AdventureBoundary.marker_write_override = func(_path): return false
	check(not SaveSystem.delete_save() and FileAccess.get_file_as_string(SaveSystem.save_path+".bak") == backup_bytes, "boundary failure preserves backup-only authority last")
	Phase7AdventureBoundary.marker_write_override = Callable()
	check(Phase7AdventureBoundary.initialize() and SaveSystem.delete_save(), "retry replacement retires backup only after boundary succeeds")
	# Valid older autosaves and malformed marker values are preserved, never promoted.
	var old := SaveSystem._serialize(state)
	for marker in [null, 1, {}, {"kind": SaveSystem.SUSPENSION}, "future"]:
		var data := old.duplicate(true)
		if marker != null: data["suspension"] = marker
		var bytes := JSON.stringify(data)
		put(SaveSystem.save_path, bytes)
		live = state.get_script().new()
		check(not SaveSystem.has_save() and SaveSystem.resume_run_result(live).status != "loaded" and FileAccess.get_file_as_string(SaveSystem.save_path) == bytes, "old autosave/unsupported marker is preserved without Resume " + str(marker))
		live.free()
		check(SaveSystem.delete_save(), "confirmed replacement retires incompatible suspension")
	for malformed in [null, "broken", [], 123]:
		var data := old.duplicate(true)
		data["suspension"] = SaveSystem.SUSPENSION
		data["phase7"] = malformed
		var bytes := JSON.stringify(data)
		put(SaveSystem.save_path, bytes)
		live = state.get_script().new()
		check(not SaveSystem.has_save() and SaveSystem.resume_run_result(live).status == "failed" and FileAccess.get_file_as_string(SaveSystem.save_path) == bytes, "malformed marked Phase7 state fails safely " + str(malformed))
		live.free()
		check(SaveSystem.delete_save(), "retire malformed fixture")
	SaveSystem.write_fault = func(stage): return stage == "flush"
	check(not SaveSystem.suspend_run(state), "failed snapshot before explicit New Adventure")
	SaveSystem.write_fault = Callable()
	check(SaveSystem.delete_save(), "explicit replacement clears failed snapshot ledger")
	# Keep this run's gameplay fixture but use a separate identity for the
	# replacement snapshot to prove the old failure ledger cannot block it.
	var replacement = state.get_script().new()
	replacement.set_class(state.selected_class)
	replacement.select_tree(state.selected_trees[0])
	check(SaveSystem.suspend_run(replacement), "new run can suspend after failed snapshot and explicit replacement")
	check(SaveSystem.delete_save(), "retire replacement fixture")
	replacement.free()
	# Trusted memory actions still reject malformed allocation/equipment state.
	for invalid in ["budget", "rank", "slot", "roles"]:
		var candidate = SaveSystem.detached_candidate(state)
		match invalid:
			"budget": candidate.earned_talent_points += 1
			"rank": candidate.ranked_build._ranks["unknown.talent"] = 999
			"slot":
				candidate.equipped_helm = candidate.equipped_weapon
				candidate.equipped_weapon = null
			"roles": candidate.selected_trees.clear()
		var before_revision: int = state.phase7.revision
		var before_actions: Array = state.phase7.actions.duplicate()
		check(not SaveSystem.commit_candidate(state,candidate,before_revision,state.next_adventure_action_id()) and state.phase7.revision == before_revision and state.phase7.actions == before_actions and no_generations(), "invalid memory " + invalid + " leaves live state/receipts/disk unchanged")
		candidate.free()
	var lone := Phase7AdventureBoundary.legacy_path+".recovery.failed"
	put(lone,"unidentified companion")
	check(SaveSystem.has_saved_file(), "lone legacy recovery evidence counts as an existing Adventure file")
	game._show_title()
	await screen_settled(game)
	var title = game._current_screen
	title._on_adventure_button_pressed()
	check(title._new_game_confirm_dialog.visible and FileAccess.get_file_as_string(lone) == "unidentified companion", "New Adventure asks before replacing lone unknown companion")
	title._new_game_confirm_dialog.hide()
	check(SaveSystem.delete_save(), "explicit replacement retires lone companion fixture")
	# Exercise actual mounted Save & Quit and its failure/stale callback guards.
	game._show_adventure_destination()
	await screen_settled(game)
	var combat = game._current_screen
	SaveSystem.write_fault = func(stage): return stage == "flush"
	combat._on_save_and_quit_pressed()
	check(game._current_screen == combat and combat._status_label.visible and not SaveSystem.has_save(), "failed mounted Save & Quit keeps retryable gameplay")
	SaveSystem.write_fault = Callable()
	combat._on_save_and_quit_pressed()
	var saved := FileAccess.get_file_as_string(SaveSystem.save_path)
	combat._on_save_and_quit_pressed()
	check(FileAccess.get_file_as_string(SaveSystem.save_path) == saved, "outgoing combat callback cannot recreate or replace suspension")
	await screen_settled(game)
	game._on_continue_pressed()
	await screen_settled(game)
	check(no_generations() and game._current_screen != combat, "mounted Resume consumes before gameplay")
	state.build_changed.emit()
	check(no_generations(), "post-Resume build signals do not recreate suspension")
	check(FileAccess.get_file_as_string(PracticeSaveSystem.save_path) == "practice sentinel" and FileAccess.get_file_as_string(PracticeSaveSystem.core_save_path) == "core sentinel", "Adventure lifecycle preserves independent Practice profiles")
	# A final-life defeat is memory-only and never suspendable.
	state.phase7.lives = 1
	if not state.tavern_map_choice_made: check(state.choose_current_tavern_encounter(), "enter final-life encounter")
	state.rotation.assign(state.unlocked_skills().slice(0,1))
	state.set_locked(true)
	result.is_win = false
	result.duration_ms = state.current_target_duration_ms()
	check(state.commit_fight_result(result,state.current_target_monster()), "commit final-life defeat")
	check(state.phase7.status == "failed" and not SaveSystem.suspend_run(state) and no_generations(), "failed Adventure cannot be suspended")
	game.queue_free()
	await process_frame
	check(no_generations(), "scene teardown never autosaves Adventure")
	print("Explicit suspend: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
