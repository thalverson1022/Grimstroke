extends "res://tests/p7_m2_t3b_ui_test.gd"
## Isolated, synthetic persistence substep profile. Never use default player paths.
func timed(label: String, action: Callable) -> Variant:
	var start := Time.get_ticks_usec()
	var result: Variant = action.call()
	print("SAVE_TIMING ", label, " ms=", (Time.get_ticks_usec() - start) / 1000.0)
	return result

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "save timing namespace isolated")
	var state = root.get_node("BuildState")
	state.reset()
	check(Phase7AdventureBoundary.initialize(), "release boundary ready")
	check(SaveSystem.delete_save(), "synthetic profile empty")
	var registry: BuildContentRegistry = timed("registry_create", func(): return BuildContentRegistry.adventure())
	timed("registry_validate", func(): return registry.validate_ranked())
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(timed("initial_save", func(): return SaveSystem.save_run(state)), "initial save")
	check(timed("shop_initialize", func(): return state.initialize_town_shop()), "shop initialize")
	for cycle in 3:
		var data: Dictionary = timed("serialize_" + str(cycle), func(): return SaveSystem._serialize(state))
		timed("envelope_validation_" + str(cycle), func(): return SaveSystem._data_error(data))
		timed("full_data_validation_" + str(cycle), func(): return SaveSystem._full_data_error(data))
		timed("build_decode_" + str(cycle), func(): return BuildSaveCodec.decode(data.build, registry))
		var payload := JSON.stringify(data, "\t", true, true)
		timed("strict_json_" + str(cycle), func(): return StrictSaveJson.read(payload))
		timed("canonical_item_probes_" + str(cycle), func():
			for item in state.shop_offers: SaveSystem._canonical_authored_gear_path_for_id(item.id)
			return true)
		var candidate = state.get_script().new()
		timed("copy_state_" + str(cycle), func():
			SaveSystem.copy_state(state, candidate)
			return true)
		timed("candidate_stats_" + str(cycle), func(): return candidate.current_player_stats())
		candidate.free()
		check(timed("save_run_" + str(cycle), func(): return SaveSystem.save_run(state)), "repeat save")
	print("Phase7 save timing: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
