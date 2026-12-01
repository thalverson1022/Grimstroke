extends "res://tests/p7_nov23_ui_followup_test.gd"
func dialog_click(dialog: Window, button: Button) -> void:
	await settle()
	await super.dialog_click(dialog,button)

func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town = await fresh_town(game)
	var state = root.get_node("BuildState")
	var roots: Array[Talent] = []
	for talent in state.ranked_build.primary_tree().talents:
		if talent.required_tree_points==0 and talent.prerequisite_ids.is_empty() and not talent.get_meta("display_only",false): roots.append(talent)
	check(roots.size()>=2,"two actual reviewed root talents")
	var floor := {roots[0].id:1}
	state.earned_talent_points = 6
	check(state.ranked_build.configure(state.ranked_build.primary_tree(),null,6,floor) and SaveSystem.save_run(state),"persist confirmed rank floor")
	var overlay = town._talents
	var star = game._settings_menu_layer._navigation_buttons["talents"]
	await point_click(star)
	check(overlay.draft_state != null and overlay.draft_state != state,"Adventure uses detached editing state")
	check(not overlay.edit_draft("refund",roots[0].id),"confirmed rank cannot be removed even during tutorial")
	var view = overlay._talent_panel._ranked_view
	await point_click(view.actions["buy:"+roots[1].id])
	check(overlay.draft_state.ranked_build.rank_of(roots[1].id)==1 and state.ranked_build.rank_map()==floor,"actual buy stays in draft")
	check(overlay.edit_draft("refund",roots[1].id) and overlay.edit_draft("buy",roots[1].id),"new rank can refund and rebuy")
	check(not town._save_dirty and SaveSystem.save_run(state),"draft emits no live autosave")
	var loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status=="loaded" and loaded.ranked_build.rank_map()==floor,"independent reload sees confirmed allocation only")
	loaded.free()
	await point_click(star)
	var dialog = overlay._confirm
	check(dialog.dialog_text.begins_with("Are you happy with your choices?") and dialog.get_ok_button().text=="Yes" and dialog.get_cancel_button().text=="No","compact Yes No allocation question")
	await dialog_click(dialog,dialog.get_cancel_button())
	check(overlay.visible and overlay.draft_changed(),"No keeps editing unchanged draft")
	SaveSystem.write_fault = func(stage): return stage=="replacement"
	await point_click(star)
	await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	check(overlay.visible and overlay.draft_changed() and state.ranked_build.rank_map()==floor and overlay._confirm.dialog_text.contains("not saved"),"failed Yes keeps live ranks and retryable draft")
	SaveSystem.write_fault = Callable()
	await dialog_click(overlay._confirm,overlay._confirm.get_cancel_button())
	check(overlay.edit_draft("refund",roots[1].id),"No after failure permits further editing")
	check(overlay.edit_draft("buy",roots[0].id) if roots[0].max_ranks>1 else overlay.edit_draft("buy",roots[1].id),"edit retained draft after failed candidate")
	var expected: Dictionary = overlay.draft_state.ranked_build.rank_map()
	await point_click(star)
	await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	await settle()
	check(not overlay.visible and state.ranked_build.rank_map()==expected,"edited retry durably commits once and closes")
	check(SaveSystem.load_run_result(state).status=="loaded" and state.ranked_build.rank_map()==expected,"confirmed exact ranks reload")
	await point_click(star)
	check(not overlay.edit_draft("refund",roots[0].id),"reopened confirmed ranks locked")
	await point_click(star)
	await settle()
	check(not overlay.visible,"unchanged draft closes without confirmation")
	# The same gate precedes alternate navigation; No never saves or leaves.
	await point_click(star)
	var chosen: Talent
	for talent in roots:
		if overlay.draft_state.ranked_build.rank_of(talent.id)<talent.max_ranks: chosen=talent;break
	check(chosen!=null and overlay.edit_draft("buy",chosen.id),"new session adds an available rank")
	game.activate_navigation("save",game._settings_menu_layer._navigation_buttons["save"])
	check(overlay._confirm!=null and game._current_screen==town,"Save Quit waits for allocation decision")
	await dialog_click(overlay._confirm,overlay._confirm.get_cancel_button())
	check(overlay.visible and game._current_screen==town,"No cancels alternate exit")
	overlay.reset_tree_draft(state.ranked_build.primary_tree().id)
	overlay.close_overlay()
	await settle()
	check(not overlay.visible and state.ranked_build.rank_map()==expected,"reset additions permits safe unchanged exit")
	for size_value in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(size_value)
		await point_click(star)
		view=overlay._talent_panel._ranked_view
		check(not view.find_child("ResetPointsNotice",true,false).visible,"routine restriction status removed")
		await shot("draft_tree_"+str(size_value.x))
		overlay.edit_draft("buy",chosen.id)
		await point_click(star)
		await shot("draft_confirmation_"+str(size_value.x))
		await dialog_click(overlay._confirm,overlay._confirm.get_cancel_button())
		overlay.reset_tree_draft(state.ranked_build.primary_tree().id)
		overlay.close_overlay()
		await settle()
	print("Talent draft: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
