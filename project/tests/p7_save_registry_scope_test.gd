extends "res://tests/p7_m2_t2_integrity_test.gd"
## Operation cache is temporary; injected content and all persistence gates remain authoritative.
func scope_closed(label: String) -> void:
	check(SaveSystem._registry_scope_depth == 0 and SaveSystem._operation_registry == null and SaveSystem._operation_authored_gear_paths.is_empty() and not SaveSystem._operation_authored_gear_indexed and SaveSystem._operation_json.is_empty() and SaveSystem._operation_generated_contracts.is_empty() and SaveSystem._operation_generated_contract_bytes == 0, label)

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "scope test namespace isolated")
	var state = root.get_node("BuildState")
	state.reset()
	check(SaveSystem.delete_save(), "synthetic scope profile")
	var content := BuildContentRegistry.adventure()
	state.set_class(content.classes["class.rogue"])
	state.select_tree(content.trees["tree.bladedancer"])
	var snapshots: Array[BuildContentRegistry] = []
	var invalid := BuildContentRegistry.new()
	invalid.error = "injected invalid content"
	SaveSystem.write_fault = func(stage: String):
		if stage == "write":
			var first := SaveSystem.registry()
			check(first == SaveSystem.registry(), "same operation reuses registry snapshot")
			snapshots.append(first)
			SaveSystem.registry_override = invalid
			check(SaveSystem.registry() == invalid, "override immediately takes priority inside operation")
			SaveSystem.registry_override = null
			check(SaveSystem.registry() == first, "cleared override resumes operation snapshot")
			check(SaveSystem._canonical_authored_gear_path_for_id("gear.legendary.bandit_blade") == "res://data/gear/bandit_blade.tres", "scoped authored index retains canonical identity")
			check(SaveSystem._canonical_authored_gear_path_for_id("generated/not-authored") == "", "scoped authored index preserves unknown-ID miss")
			var parsed := SaveSystem._strict_read('{"nested":{"value":1}}')
			parsed.data.nested.value = 99
			check(SaveSystem._strict_read('{"nested":{"value":1}}').data.nested.value == 1, "cached parse is detached from returned nested data")
			check(SaveSystem._strict_read('{"nested":{"value":2}}').data.nested.value == 2, "changed text is parsed independently within operation")
			check(SaveSystem._strict_read('{"value":1,"value":2}').error != "", "duplicate keys remain rejected by scoped reader")
		return false
	check(SaveSystem.save_run(state), "first scoped save succeeds")
	scope_closed("successful save releases scope")
	check(SaveSystem.save_run(state), "nested load and second save succeed")
	scope_closed("nested load releases scope")
	check(snapshots.size() == 2 and snapshots[0] != snapshots[1], "next save constructs fresh content snapshot")
	SaveSystem.write_fault = Callable()
	var committed := FileAccess.get_file_as_string(SaveSystem.save_path)
	SaveSystem.registry_override = invalid
	check(not SaveSystem.save_run(state) and FileAccess.get_file_as_string(SaveSystem.save_path) == committed, "invalid override rejects save and preserves committed bytes")
	scope_closed("validation failure releases scope")
	var loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "failed", "invalid override rejects load")
	scope_closed("load failure releases scope")
	SaveSystem.registry_override = null
	check(SaveSystem.load_run_result(loaded).status == "loaded", "later load honors restored packaged content")
	scope_closed("successful load releases scope")
	check(SaveSystem.save_run(state), "later save succeeds after prior validation failures")
	scope_closed("retry releases scope")
	loaded.free()
	SaveSystem.session_only = true
	check(SaveSystem.save_run(state) and SaveSystem.load_run_result(state).status == "failed", "session-only paths remain isolated")
	SaveSystem.session_only = false
	scope_closed("early returns release scope")
	print("Phase7 save registry scope: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
