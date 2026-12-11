extends "res://tests/p7_m6_t3_ui_test.gd"

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated loadout profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	await prepare_town(game, false, false)
	check_standard_start(state, "new")
	check(state.add_inventory_item(preload("res://data/gear/mithril_karambit.tres")), "simulate owned gear in a pre-existing Adventure")
	state.gold = 37
	check(SaveSystem.suspend_run(state), "suspend the existing Adventure: " + SaveSystem.last_error)
	state.reset()
	game._on_continue_pressed()
	await screen_settled(game)
	check(state.gold == 37 and state.inventory.size() == 1 and state.inventory[0].id == "gear.legendary.mithril_karambit",
		"Resume retains existing gold and items")
	state.run_phase = state.RunPhase.RUN_ENDED
	game._on_adventure_restart_pressed()
	await screen_settled(game)
	var content := BuildContentRegistry.adventure()
	state.set_class(content.classes["class.rogue"])
	state.select_tree(content.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await screen_settled(game)
	check_standard_start(state, "restarted")
	game._on_contract_test_pressed(123, 6)
	await screen_settled(game)
	check(state.earned_talent_points == 6 and state.equipped_legs == null, "contract Test Mode keeps its own preset")
	game.queue_free()
	await process_frame
	print("Road loadout: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_standard_start(state, kind: String) -> void:
	check(state.gold == 0 and state.earned_talent_points == 0, kind + " Adventure starts at zero gold and earned points")
	check(state.equipped_gear().size() == 1 and state.equipped_weapon != null and state.equipped_weapon.id == "gear.crude_dagger"
		and state.inventory.is_empty(), kind + " Adventure starts with only the class weapon")
