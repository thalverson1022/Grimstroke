extends "res://tests/p7_talent_draft_test.gd"
func run() -> void:
	var game=load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town=await fresh_town(game)
	var state=root.get_node("BuildState")
	state.earned_talent_points=6
	state.ranked_build.set_budget(6)
	check(SaveSystem.save_run(state),"persist boundary fixture")
	var root_talent: Talent
	for talent in state.ranked_build.primary_tree().talents:
		if talent.required_tree_points==0 and talent.prerequisite_ids.is_empty() and talent.max_ranks>=3 and not talent.get_meta("display_only",false): root_talent=talent;break
	check(root_talent!=null,"reviewed root supports multiple new ranks")
	if failed:
		quit(1)
		return
	var star=game._settings_menu_layer._navigation_buttons["talents"]
	await point_click(star)
	var overlay=town._talents
	check(overlay.edit_draft("buy",root_talent.id),"draft allocation")
	var other=SaveSystem.detached_candidate(state)
	other.gold+=11
	check(town.commit_talent_allocation_candidate(other,state.next_adventure_action_id()),"synthetic unrelated durable wallet transaction clones live trees")
	other.free()
	# Existing owned equipment edits and queue failures must remain isolated
	# from the pending allocation and recover through Yes without a trap.
	var gear=game._drawer_layer.gear_panel
	var weapon_id: String=state.equipped_weapon.instance_id
	SaveSystem.write_fault=func(stage):return stage=="write"
	gear._unequip_to_inventory_with_animation(state.equipped_weapon.slot)
	await settle()
	check(town._save_dirty and state.equipped_weapon==null,"unrelated unequip has visible failed confirmed save")
	await point_click(star)
	await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	check(overlay.visible and overlay.draft_changed() and state.ranked_build.points_spent()==0,"failed queue retry preserves allocation draft")
	SaveSystem.write_fault=Callable()
	await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	check(await town._save_queue.drain(false),"Yes starts retry of failed confirmed queue")
	if overlay.visible: await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	await settle()
	check(not overlay.visible and state.ranked_build.rank_of(root_talent.id)==1 and state.gold==11 and state.equipped_weapon==null and state.inventory.any(func(item):return item.instance_id==weapon_id),"latest wallet and inventory survive allocation commit")
	check(SaveSystem.load_run_result(state).status=="loaded" and state.ranked_build.rank_of(root_talent.id)==1 and state.gold==11,"combined confirmed state reloads")
	check(await town._save_queue.drain(false),"finish confirmed reload notification save before fixture mutation")
	state.completed_contract_count=1
	state.secondary_subclass_choices()
	check(SaveSystem.save_run(state),"persist fixed earned secondary pair: "+SaveSystem.last_error)
	await point_click(star)
	check(overlay.edit_draft("buy",root_talent.id),"add rank before secondary attempt")
	var choice: SubclassTree=overlay.draft_state.secondary_subclass_choices()[0]
	check(overlay.choose_secondary_tree_from_talents(choice) and state.selected_trees.size()==2 and overlay.draft_state.selected_trees.size()==2,"secondary selection rebases an open draft")
	check(overlay.draft_changed() and state.ranked_build.rank_of(root_talent.id)==1 and overlay.draft_state.ranked_build.rank_of(root_talent.id)==2,"secondary selection does not confirm the added rank")
	overlay.reset_tree_draft(state.ranked_build.primary_tree().id)
	check(not overlay.draft_changed() and not overlay.edit_draft("refund",root_talent.id),"secondary rebase preserves confirmed floor")
	# Malformed/stale draft cannot turn this boundary into an indirect respec.
	var model: RankedBuild=overlay.draft_state.ranked_build
	model.configure(model.primary_tree(),model.secondary_tree(),model.budget(),{})
	overlay.request_close()
	await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	check(overlay.visible and state.ranked_build.rank_of(root_talent.id)==1 and overlay._confirm.dialog_text.contains("cannot be refunded"),"commit rejects hostile rank map below floor")
	await dialog_click(overlay._confirm,overlay._confirm.get_cancel_button())
	overlay.reset_tree_draft(state.ranked_build.primary_tree().id)
	overlay.close_overlay()
	await settle()
	check(not overlay.visible,"explicit reset clears stale additions and permits safe exit")
	await point_click(star)
	overlay.edit_draft("buy",root_talent.id)
	state.earned_talent_points+=1
	state.ranked_build.set_budget(state.earned_talent_points)
	overlay.request_close()
	await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	check(overlay._confirm.dialog_text.contains("Choose No to discard") and overlay.draft_changed(),"real budget conflict explains narrow No rebase")
	await dialog_click(overlay._confirm,overlay._confirm.get_cancel_button())
	check(overlay.visible and not overlay.draft_changed() and overlay.draft_state.earned_talent_points==state.earned_talent_points,"stale No reloads latest confirmed budget without committing additions")
	overlay.edit_draft("buy",root_talent.id)
	state.phase7.status="failed"
	overlay.request_close()
	await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	await dialog_click(overlay._confirm,overlay._confirm.get_cancel_button())
	check(overlay.visible and not overlay.draft_changed(),"ended conflict cannot trap an unconfirmed draft")
	overlay.close_overlay()
	await settle()
	check(not overlay.visible,"unchanged ended inspection can close without bypassing edit locks")
	state.phase7.status="alive"
	await point_click(star)
	overlay.edit_draft("buy",root_talent.id)
	game.activate_navigation("abandon",game._settings_menu_layer._navigation_buttons["abandon"])
	await settle()
	await dialog_click(overlay._confirm,overlay._confirm.get_cancel_button())
	check(overlay.visible and SaveSystem.has_save(),"No cancels Abandon before any deletion")
	var expected: Dictionary=overlay.draft_state.ranked_build.rank_map()
	game.activate_navigation("save",game._settings_menu_layer._navigation_buttons["save"])
	await settle()
	await dialog_click(overlay._confirm,overlay._confirm.get_ok_button())
	await screen_settled(game)
	check(game._current_screen.get_script().resource_path.ends_with("title.gd"),"Yes confirms before requested Save Quit")
	var loaded=state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status=="loaded" and loaded.ranked_build.rank_map()==expected,"alternate exit saves confirmed draft only")
	loaded.free()
	var practice:=TrainingRoomState.new()
	practice.set_class(BuildContentRegistry.adventure().classes["class.rogue"])
	practice.set_primary_tree(BuildContentRegistry.adventure().trees["tree.bladedancer"])
	check(practice.select_talent(root_talent) and practice.deselect_talent(root_talent),"Practice retains direct free buy and refund without Adventure draft")
	print("Talent draft boundaries: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
