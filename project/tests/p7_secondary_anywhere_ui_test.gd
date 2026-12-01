extends "res://tests/p7_persistent_drawers_test.gd"

class PlaybackGuardHost extends Control:
	var _playback_active := false

func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	var state = root.get_node("BuildState")
	game._on_new_game_pressed(445566)
	await settle()
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	var town = game._current_screen
	var star = game._settings_menu_layer.find_child("TalentsButton", true, false)
	state.completed_contract_count = 1
	state.secondary_subclass_choices()
	state.earned_talent_points = 3
	state.ranked_build.set_budget(3)
	check(SaveSystem.save_run(state), "validate isolated earned-pair UI fixture")
	state.run_state_changed.emit()
	await settle()
	var pair: Array = state.secondary_subclass_offer_ids.duplicate()
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		await click(star)
		var view = town._talents._talent_panel._ranked_view
		var button: Button = view.actions["secondary:" + pair[0]]
		check(not button.disabled and button.is_visible_in_tree(), "earned secondary button selectable at " + str(dimensions.x))
		await shot("secondary_choices_" + str(dimensions.x))
		await click(button)
		var dialog: ConfirmationDialog = view.get_node_or_null("SecondaryChoiceConfirmation")
		check(dialog != null and dialog.visible and state.selected_trees.size() == 1, "pointer opens permanent-choice confirmation without granting")
		if dialog == null:
			quit(1)
			return
		check(dialog.dialog_text == "This choice cannot be undone, so choose wisely" and dialog.get_ok_button().text == "Accept" and dialog.get_cancel_button().text == "Cancel", "secondary confirmation has exact copy and actions")
		await shot("secondary_confirmation_" + str(dimensions.x))
		dialog.hide()
		await settle()
		check(state.secondary_subclass_offer_ids == pair and state.selected_trees.size() == 1, "cancel preserves fixed pair")
		await click(star)
	await click(star)
	var view = town._talents._talent_panel._ranked_view
	var dialog: ConfirmationDialog
	# Recheck a modal opened before playback or run end; RESULT eligibility
	# must never authorize a confirmation during the presentation itself.
	var guard := PlaybackGuardHost.new()
	var old_parent = view.get_parent()
	old_parent.add_child(guard)
	view.reparent(guard)
	view.request_secondary(state.secondary_subclass_choices()[0])
	dialog = view.get_node("SecondaryChoiceConfirmation")
	guard._playback_active = true
	dialog.confirmed.emit()
	dialog.hide()
	await process_frame
	check(state.selected_trees.size() == 1, "confirmation rechecks playback guard after opening")
	guard._playback_active = false
	view.reparent(old_parent)
	guard.queue_free()
	view.request_secondary(state.secondary_subclass_choices()[0])
	dialog = view.get_node("SecondaryChoiceConfirmation")
	state.phase7.status = "failed"
	dialog.confirmed.emit()
	dialog.hide()
	await process_frame
	check(state.selected_trees.size() == 1, "confirmation rechecks ended guard after opening")
	state.phase7.status = "alive"
	await settle()
	var root_talent: Talent
	for talent in state.ranked_build.primary_tree().talents:
		if talent.required_tree_points == 0 and talent.prerequisite_ids.is_empty() and not talent.get_meta("display_only", false):
			root_talent = talent
			break
	var overlay = town._talents
	await click(view.actions["buy:" + root_talent.id])
	await settle()
	check(overlay.draft_changed() and state.ranked_build.rank_of(root_talent.id) == 0, "unconfirmed talent point stays in the draft")
	await click(view.actions["secondary:" + pair[0]])
	dialog = view.get_node("SecondaryChoiceConfirmation")
	dialog.hide()
	await settle()
	check(state.selected_trees.size() == 1 and overlay.draft_changed() and state.secondary_subclass_offer_ids == pair, "cancel with an open draft preserves the rank and earned offers")
	await click(view.actions["secondary:" + pair[0]])
	dialog = view.get_node("SecondaryChoiceConfirmation")
	dialog.confirmed.emit()
	dialog.hide()
	await settle()
	check(state.selected_trees.size() == 2 and state.ranked_build.secondary_tree().id == pair[0], "accept selects secondary in the open talent window")
	check(overlay.draft_changed() and overlay.draft_state.ranked_build.rank_of(root_talent.id) == 1 and state.ranked_build.rank_of(root_talent.id) == 0, "secondary selection preserves the unconfirmed rank without applying it")
	check(overlay.draft_state.ranked_build.secondary_tree().id == pair[0], "secondary tree immediately appears in the same draft")
	await shot("secondary_selected_960")
	await click(star)
	check(overlay._confirm != null and overlay._confirm.dialog_text.begins_with("Are you happy with your choices?"), "closing still asks to confirm the drafted point")
	overlay._confirm.confirmed.emit()
	await settle()
	check(not overlay.visible and state.ranked_build.secondary_tree().id == pair[0] and state.ranked_build.rank_of(root_talent.id) == 1, "confirming points keeps the selected subclass and applies the draft")
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and state.ranked_build.secondary_tree().id == pair[0] and state.ranked_build.rank_of(root_talent.id) == 1, "explicit save and resume retain choice and confirmed point")
	print("Secondary anywhere UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
