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
	check(state.earned_talent_points == 45, "new Adventure earns maximum talent budget")
	var expected := {0: "gear.legendary.mithril_karambit", 1: "gear.legendary.wingjammer", 2: "gear.legendary.signet_of_the_old_kings", 3: "gear.legendary.helm_of_the_samurai", 4: "gear.legendary.cloak_of_speed", 5: "gear.road_playtest_pants"}
	for slot in expected:
		check(state.equipped_item_for_slot(slot).id == expected[slot], "requested item equipped in slot %d" % slot)
	var values := {"percent_physical_damage": 0.4, "crit_damage": 1.5, "increased_magic_find": 0.6, "chance_for_retrigger": 0.12, "immune_to_interrupt": 1.0}
	for affix in state.equipped_legs.affixes:
		check(values.has(affix.stat_id) and is_equal_approx(affix.value, values.get(affix.stat_id, -1.0)), "maximum Unique pants affix " + affix.stat_id)
	check(state.equipped_legs.affixes.size() == 5, "exactly five pants affixes")
	check(SaveSystem.suspend_run(state), "loadout suspends: " + SaveSystem.last_error)
	state.reset()
	game._on_continue_pressed()
	await screen_settled(game)
	check(state.earned_talent_points == 45 and state.equipped_legs != null, "Resume restores points and pants")
	for slot in expected:
		check(state.equipped_item_for_slot(slot) != null and state.equipped_item_for_slot(slot).id == expected[slot], "Resume preserves gear slot %d" % slot)
	state.equipped_legs = null
	game._on_subclass_select_advanced()
	check(state.equipped_legs == null, "town revisit does not regrant loadout")
	state.reset()
	check(state.earned_talent_points == 0 and state.equipped_legs == null, "ordinary reset unaffected")
	game._on_contract_test_pressed(123, 6)
	await screen_settled(game)
	check(state.earned_talent_points == 6 and state.equipped_legs == null, "contract Test Mode keeps its own preset")
	game.queue_free()
	await process_frame
	print("Road loadout: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
