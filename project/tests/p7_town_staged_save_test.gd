extends "res://tests/p7_first_contract_talent_timing_test.gd"
## Eligible production queue: rapid edits, frame gaps, real IO failures and exits.

func prepare(game):
	var state = root.get_node("BuildState")
	await fresh_town(game)
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "prepare final tutorial expedition")
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	state.tavern_map_choice_made = true
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	state.earned_talent_points = 20
	state.ranked_build.set_budget(20)
	check(SaveSystem.save_run(state) and state.complete_expedition_to_town(), "commit final tutorial and first three exact offers")
	game._show_town()
	await ghit_settled(game)
	var town = game._current_screen
	await click(town._ghit_story._proceed_button)
	await click(town._ghit_story._proceed_button)
	await ghit_settled(game)
	await click(game._settings_menu_layer._navigation_buttons["talents"])
	check(town._save_queue._eligible(), "real first-offer build uses staged path")
	var serialized := SaveSystem._serialize(state)
	var normalized: Dictionary = SaveSystem._snapshot_json_value(serialized)
	check(SaveSystem._primitive_cache_value(normalized), "fresh generated route packed previews normalize to owned primitive arrays")
	check(JSON.stringify(serialized, "", true, true) == JSON.stringify(normalized, "", true, true), "packed preview normalization preserves exact JSON meaning")
	return town

func until_phase(queue, wanted: String) -> void:
	for frame in 900:
		if queue._phase == wanted: return
		if queue.status().error != "":
			check(false, "stage advances without error: " + queue.status().error)
			return
		await process_frame
	check(false, "reached requested stage " + wanted)

func snapshot_disk() -> Dictionary:
	return StrictSaveJson.read(FileAccess.get_file_as_string(SaveSystem.save_path)).data

func press_now(button: Button) -> float:
	var start := Time.get_ticks_usec()
	button.pressed.emit()
	return (Time.get_ticks_usec() - start) / 1000.0

func run() -> void:
	check(DisplayServer.get_name() != "headless", "rendered frame and pointer checks enabled")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town = await prepare(game)
	var state = root.get_node("BuildState")
	var exact := JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers))
	var revision: int = state.phase7.revision
	var callbacks: Array[float] = []
	var intervals: Array[float] = []
	var idle_intervals: Array[float] = []
	var idle_previous := Time.get_ticks_usec()
	for frame in 30:
		await process_frame
		var idle_now := Time.get_ticks_usec()
		idle_intervals.append((idle_now - idle_previous) / 1000.0)
		idle_previous = idle_now
	idle_intervals.sort()
	var previous := Time.get_ticks_usec()
	for point in 6: callbacks.append(press_now(buy_button(town)))
	check(state.ranked_build.points_spent() == 6 and town._save_dirty and SaveSystem.town_save_status().pending, "rapid inputs update model immediately and report pending")
	check(town.drawer_editing_locked(), "gear edits remain gated during persistence")
	for frame in 900:
		await process_frame
		var now := Time.get_ticks_usec()
		intervals.append((now - previous) / 1000.0)
		previous = now
		if not SaveSystem.town_save_status().pending: break
	check(not town._save_dirty and town._save_queue.status().error == "", "rapid edit batch is durably committed")
	check(state.phase7.revision == revision + 1 and state.ranked_build.points_spent() == 6, "pre-capture rapid edits coalesce into one revision")
	check(snapshot_disk().build.talent_ranks == state.ranked_build.rank_map(), "committed generation contains latest rapid ranks")
	callbacks.sort()
	intervals.sort()
	print("STAGED_SAVE_TIMING ", JSON.stringify({"callback_max_ms": callbacks.back(), "frame_max_ms": intervals.back(), "frame_p95_ms": intervals[int(intervals.size() * 0.95)], "frames": intervals.size(), "idle_frame_max_ms": idle_intervals.back(), "idle_frame_p95_ms": idle_intervals[int(idle_intervals.size() * 0.95)]}))
	check(callbacks.back() < 100.0, "allocation callbacks remain under 100ms")
	check(intervals.back() < 150.0, "staged save avoids the previous half-second frame stall")
	# Now submit more edits after capture so the queue must preserve the newer
	# live model while publishing only the first snapshot's committed revision.
	revision = state.phase7.revision
	press_now(buy_button(town))
	await until_phase(town._save_queue, "read_wait")
	var captured := JSON.stringify(town._save_queue._data)
	press_now(buy_button(town))
	await process_frame
	var pointer_target := buy_button(town)
	var pointer_position := pointer_target.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pointer_position
	motion.global_position = motion.position
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pointer_position
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	check(state.ranked_build.points_spent() == 9 and SaveSystem.town_save_status().pending, "actual mouse allocation remains reachable during active save")
	check(state.ranked_build.points_spent() == 9 and JSON.stringify(town._save_queue._data) == captured, "later edits do not mutate captured envelope")
	check(not SaveSystem.save_run(state) and not SaveSystem.delete_save() and not SaveSystem.recover_previous_generation(), "direct conflicting persistence entries refuse while staged")
	var probe = state.get_script().new()
	check(SaveSystem.load_run_result(probe).status == "busy", "concurrent load cannot mutate live state")
	probe.free()
	await shot("talent_saving_pending")
	check(town._talents.find_child("TalentSaveStatus", true, false).text == "Saving...", "pending status remains visible over Talents")
	await settle()
	check(state.ranked_build.points_spent() == 9 and state.phase7.revision == revision + 2, "captured and latest queued edits commit without stale model publication")
	check(snapshot_disk().build.talent_ranks == state.ranked_build.rank_map() and JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers)) == exact, "queued commits preserve ranks and exact offers")
	# A real malformed backup fails before any write. Fix its exact bytes and
	# use the actual Retry button while Talents is still covering Town.
	var backup_path := SaveSystem.save_path + ".bak"
	var backup := FileAccess.get_file_as_string(backup_path)
	var file := FileAccess.open(backup_path, FileAccess.WRITE)
	file.store_string('{"save_version":999}')
	file.close()
	press_now(buy_button(town))
	await settle()
	check(town._save_dirty and SaveSystem.town_save_status().error != "", "real IO input failure stays unsaved and retryable")
	await shot("talent_saving_error")
	file = FileAccess.open(backup_path, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	var retry = town._talents.find_child("TalentSaveRetry", true, false)
	check(retry != null and retry.is_visible_in_tree(), "Talents exposes actual retry control")
	await click(retry)
	check(not town._save_dirty and not town._talents.find_child("TalentSaveStatusRow", true, false).visible, "actual retry saves latest ranks and clears status row")
	# Force a known candidate commit refusal via changed expected bytes, then
	# restore the committed bytes and explicitly recover/retry that exact temp.
	var committed := FileAccess.get_file_as_string(SaveSystem.save_path)
	press_now(buy_button(town))
	await until_phase(town._save_queue, "validate_temp")
	file = FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	file.store_string(committed + " ")
	file.close()
	await settle()
	check(town._save_dirty and FileAccess.file_exists(SaveSystem.save_path + ".tmp"), "changed committed bytes refuse rotation and preserve candidate")
	file = FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	file.store_string(committed)
	file.close()
	await click(retry)
	check(not town._save_dirty and not FileAccess.file_exists(SaveSystem.save_path + ".tmp"), "explicit retry recovers only the known exact candidate then saves latest")
	# Save & Quit while a later edit is queued must drain latest, then Resume.
	press_now(buy_button(town))
	await until_phase(town._save_queue, "read_wait")
	press_now(buy_button(town))
	var final_spent: int = state.ranked_build.points_spent()
	game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
	await settle()
	check(game._current_screen != town and SaveSystem.has_save(), "pending Save and Quit drains before title")
	game._on_continue_pressed()
	await screen_settled(game)
	town = game._current_screen
	check(state.ranked_build.points_spent() == final_spent and JSON.stringify(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers)) == exact, "Resume restores latest queued allocation and exact routes")
	# Abandon confirms while work is active; queued work cannot recreate save.
	await click(game._settings_menu_layer._navigation_buttons["talents"])
	press_now(buy_button(town))
	await until_phase(town._save_queue, "read_wait")
	press_now(buy_button(town))
	town._confirm_abandon()
	await settle()
	check(game._current_screen != town and not SaveSystem.has_saved_file(), "Abandon joins active work, discards queue, then deletes every generation")
	await create_timer(0.3).timeout
	check(not SaveSystem.has_saved_file() and not SaveSystem.town_save_status().pending, "discarded queued edits cannot recreate Adventure after exit")
	game.queue_free()
	await process_frame
	print("Phase7 staged Town saves: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
