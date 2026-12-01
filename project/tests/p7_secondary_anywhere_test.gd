extends "res://tests/p7_m2_t5_contracts_test.gd"

func earned_fixture(state) -> void:
	fixture(state)
	state.completed_contract_count = 1
	check(state.secondary_subclass_choices().size() == 2, "first completion exposes two fixed non-primary choices")
	check(SaveSystem.save_run(state), "persist earned pair before inspection")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated secondary profile")
	if failed:
		quit(1)
		return
	var state = root.get_node("BuildState")
	earned_fixture(state)
	var primary: String = state.ranked_build.primary_tree().id
	var pair: Array = state.secondary_subclass_offer_ids.duplicate()
	var points: int = state.earned_talent_points
	var ranks: Dictionary = state.ranked_build.rank_map().duplicate()
	var gold: int = state.gold
	var choice: SubclassTree = state.secondary_subclass_choices()[0]
	var revision: int = state.phase7.revision
	SaveSystem.write_fault = func(stage): return stage == "replacement"
	check(not state.choose_secondary_tree(choice), "failed secondary replacement rejects claim")
	check(state.selected_trees.size() == 1 and state.phase7.revision == revision and state.secondary_subclass_offer_ids == pair and state.last_build_error.contains("not saved"), "failed claim preserves live primary, revision, fixed pair and visible retry message")
	SaveSystem.write_fault = Callable()
	check(state.choose_secondary_tree(choice), "retry claims directly from town Talents")
	check(state.selected_trees.size() == 2 and state.ranked_build.primary_tree().id == primary and state.ranked_build.secondary_tree().id == choice.id, "claim adds only the offered secondary and retains primary role")
	check(state.earned_talent_points == points and state.ranked_build.rank_map() == ranks and state.gold == gold and state.secondary_subclass_offer_ids == pair, "claim preserves budget ranks wallet and pair")
	revision = state.phase7.revision
	check(not state.choose_secondary_tree(choice) and state.phase7.revision == revision, "duplicate selection cannot claim or save again")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.ranked_build.secondary_tree().id == choice.id and state.ranked_build.primary_tree().id == primary and state.secondary_subclass_offer_ids == pair, "selected secondary survives exact reload")
	# A separate earned run leaves the choice pending through departure and a
	# settled result, while its actual combat reward remains unclaimed.
	earned_fixture(state)
	pair = state.secondary_subclass_offer_ids.duplicate()
	reserve_depart(state)
	check(state.needs_secondary_subclass_choice() and state.secondary_subclass_offer_ids == pair, "earned pair survives departure into encounter preparation")
	check(state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "enter an actual encounter before result")
	check(state.commit_fight_result(win(state), state.current_target_monster()), "settle synthetic fight through durable result transaction")
	var receipt: Dictionary = state.phase7.result.duplicate(true)
	check(state.needs_secondary_subclass_choice(), "settled result permits earned selection before claiming its reward")
	check(state.choose_secondary_tree(state.secondary_subclass_choices()[1]), "claim from settled result Talents")
	check(state.phase7.result == receipt and not state.has_claimed_current_reward(), "secondary claim preserves exact pending combat reward receipt")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.selected_trees.size() == 2 and state.phase7.result == receipt, "result selection and pending reward resume together")
	earned_fixture(state)
	state.phase7.status = "failed"
	check(not state.needs_secondary_subclass_choice() and not state.choose_secondary_tree(BuildContentRegistry.adventure().trees[pair[0]]), "ended status rejects stale selection even with a stale planning phase")
	print("Secondary anywhere: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
