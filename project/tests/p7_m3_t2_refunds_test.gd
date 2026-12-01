extends "res://tests/p7_nov23_ui_followup_test.gd"

func no_files() -> bool:
	for suffix in ["", ".tmp", ".bak", ".recovery", ".recovery.failed"]:
		if FileAccess.file_exists(SaveSystem.save_path + suffix): return false
	return true

func ranks_fixture(state) -> String:
	state.earned_talent_points = 6
	state.ranked_build.set_budget(6)
	var chosen := ""
	for talent in state.ranked_build.primary_tree().talents:
		if talent.required_tree_points == 0 and talent.prerequisite_ids.is_empty() and talent.max_ranks >= 3:
			chosen = talent.id
			break
	check(chosen != "", "real root rank fixture")
	check(state.ranked_build.configure(state.ranked_build.primary_tree(), null, 6, {chosen:3}), "three confirmed ranks")
	state._finish_rank_edit(true)
	state.rotation.assign(state.unlocked_skills())
	return chosen

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated profiles")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		var original_gold: int = state.gold
		var id := ranks_fixture(state)
		var original: Dictionary = state.ranked_build.rank_map()
		var sequence: Array = state.rotation.map(func(skill): return skill.id)
		var weapon: String = state.equipped_weapon.instance_id
		var phase: Dictionary = state.phase7.duplicate(true)
		var overlay = town._talents
		var star = game._settings_menu_layer._navigation_buttons["talents"]
		await point_click(star)
		check(not overlay.draft_changed() and overlay.draft_floor(id) == 0, "baseline retained separately from zero tutorial floor")
		var view = overlay._talent_panel._ranked_view
		check(view.reason(RankedBuild._talent(state.ranked_build.primary_tree(),id),"refund") == "", "confirmed tutorial refund enabled")
		var tile: Control = view.actions["buy:" + id]
		var position := tile.get_global_rect().get_center()
		for pressed in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = position
			event.global_position = position
			event.button_index = MOUSE_BUTTON_RIGHT
			event.pressed = pressed
			root.push_input(event,true)
			await process_frame
		await settle()
		check(overlay.draft_state.ranked_build.rank_of(id) == 2, "actual right click refunds confirmed tutorial rank")
		check(state.ranked_build.rank_map() == original and overlay.draft_changed(), "refund stays detached")
		check(overlay.edit_draft("buy",id) and not overlay.draft_changed(), "refund/rebuy restores unchanged baseline")
		overlay.request_close()
		await settle()
		check(not overlay.visible and state.rotation.map(func(skill): return skill.id) == sequence, "unchanged close preserves sequence")
		await point_click(star)
		check(overlay.edit_draft("refund",id), "refund for confirmation")
		game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
		await settle()
		check(overlay._confirm != null and game._current_screen == town and no_files(), "Save Quit waits on draft confirmation")
		check(overlay._confirm.dialog_text.contains("free until") and overlay._confirm.dialog_text.contains("sequence"), "tutorial copy and locked sequence warning")
		await shot("tutorial_refund_confirmation_" + str(dimensions.x))
		await dialog_click(overlay._confirm, overlay._confirm.get_cancel_button())
		await settle()
		check(overlay.visible and overlay.draft_changed() and game._current_screen == town, "No retains refund and cancels alternate exit")
		await shot("tutorial_refund_draft_" + str(dimensions.x))
		overlay.request_close()
		await settle()
		var revision: int = state.phase7.revision
		town._transaction_busy = true
		overlay._confirm.confirmed.emit()
		check(overlay.visible and overlay.draft_changed() and state.ranked_build.rank_map() == original and state.phase7.revision == revision, "rejected candidate preserves retryable refund")
		town._transaction_busy = false
		SaveSystem.write_fault = func(_stage): return true
		await dialog_click(overlay._confirm, overlay._confirm.get_ok_button())
		await settle()
		SaveSystem.write_fault = Callable()
		check(not overlay.visible and state.ranked_build.rank_of(id) == 2 and state.phase7.revision == revision + 1, "Yes commits once in memory despite disk fault")
		check(state.rotation.size() < sequence.size() and state.rotation.map(func(skill): return skill.id) == sequence.filter(func(value): return state.unlocked_skills().any(func(skill): return skill.id == value)), "only newly locked skills removed in original order")
		check(state.gold == original_gold and state.earned_talent_points == 6 and state.equipped_weapon.instance_id == weapon and state.selected_trees.size() == 1 and no_files(), "refund preserves wallet budget equipment subclass without autosave")
		check(state.phase7.keys() == phase.keys(), "refund introduces no paid-respec state")
		check(SaveSystem.suspend_run(state), "explicit suspension retains tutorial refund")
		check(SaveSystem.resume_run_result(state).status == "loaded" and state.ranked_build.rank_of(id) == 2 and no_files(), "Resume consumes suspension and retains refund")
		await point_click(star)
		check(overlay.reset_tree_draft(state.ranked_build.primary_tree().id), "tutorial whole tree reset")
		check(overlay.draft_state.ranked_build.points_spent() == 0 and state.ranked_build.points_spent() == 2, "reset is detached")
		# Simulate tutorial handoff while a draft is open: a stale confirmation must not refund.
		state.phase7.tutorial_completed = true
		overlay.request_close()
		await settle()
		overlay._confirm.confirmed.emit()
		check(overlay.visible and state.ranked_build.rank_of(id) == 2 and overlay._stale_draft, "completion boundary rejects stale tutorial draft")
		overlay._confirm.canceled.emit()
		await settle()
		check(not overlay.draft_changed() and not overlay.edit_draft("refund",id), "No rebases post-tutorial confirmed floor")
		check(not state.can_respec() and not state.refund_all_talents() and not state.refund_tree_talents(state.selected_trees[0].id), "lower-level post-tutorial refunds rejected")
		check(overlay.edit_draft("buy",id) and overlay.edit_draft("refund",id), "post-tutorial new allocations still reversible")
		check(overlay.edit_draft("buy",id), "post-tutorial added rank")
		overlay.request_close()
		await settle()
		check(overlay._confirm.dialog_text.contains("The Dojo"), "post-tutorial confirmation keeps Dojo policy")
		await shot("post_tutorial_confirmation_" + str(dimensions.x))
		overlay._confirm.canceled.emit()
		overlay.reset_tree_draft(state.selected_trees[0].id)
		overlay.request_close()
		await settle()
		state.phase7.tutorial_completed = false
		await point_click(star)
		state.run_phase = state.RunPhase.FIGHTING
		check(not overlay.edit_draft("refund",id) and not state.can_respec(), "fight locks refunds")
		state.run_phase = state.RunPhase.PLANNING
		state.phase7.status = "failed"
		check(not overlay.edit_draft("refund",id) and not state.can_respec(), "ended status locks refunds")
		state.phase7.status = "alive"
		overlay.request_close()
		await settle()
	# A full tutorial reset commits only on Yes; repeated Yes cannot mutate twice.
	var town = game._current_screen
	var overlay = town._talents
	overlay.show_overlay()
	await settle()
	check(overlay.reset_tree_draft(state.selected_trees[0].id), "reset all confirmed tutorial points")
	overlay.request_close()
	await settle()
	var retained_sequence: Array = state.rotation.map(func(skill): return skill.id)
	var dialog = overlay._confirm
	var revision: int = state.phase7.revision
	dialog.confirmed.emit()
	overlay._confirm_draft()
	await settle()
	check(state.ranked_build.points_spent() == 0 and state.ranked_build.unspent_points() == 6 and state.phase7.revision == revision + 1, "full reset and duplicate Yes commit exactly once")
	check(state.rotation.map(func(skill): return skill.id) == retained_sequence.filter(func(value): return state.unlocked_skills().any(func(skill): return skill.id == value)), "full reset preserves base skills without silently filling sequence")
	var practice_path := PracticeSaveSystem.core_save_path
	check(not FileAccess.file_exists(practice_path), "Adventure refunds do not create Practice profile")
	# Normal model prerequisites remain enforced under tutorial eligibility.
	var model := RankedBuild.new()
	var primary = state.ranked_build.primary_tree()
	var dependency_ranks := {"talent.bladedancer.wet_stone":5, "talent.bladedancer.weakness":5, "talent.bladedancer.rending_slash":1, "talent.bladedancer.opportunity":1}
	check(model.configure(primary,null,45,dependency_ranks), "real prerequisite fixture")
	check(not model.refund("talent.bladedancer.rending_slash",true) and model.rank_map()==dependency_ranks, "prerequisite prevents invalid refund")
	var tier_ranks := {"talent.bladedancer.wet_stone":5, "talent.bladedancer.precision_attacks":1}
	check(model.configure(primary,null,6,tier_ranks), "real tutorial tier fixture")
	check(not model.refund("talent.bladedancer.wet_stone",true) and model.rank_map()==tier_ranks, "lower tier support prevents invalid refund")
	var practice := TrainingRoomState.new()
	practice.configure_ranked_build(primary)
	check(practice.ranked_build.buy(primary.talents[0].id) and practice.refund_all_talents(), "Practice remains independently refundable")
	practice = null
	check(no_files(), "all ordinary edits leave no suspension")
	print("M3 T2 refunds: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
