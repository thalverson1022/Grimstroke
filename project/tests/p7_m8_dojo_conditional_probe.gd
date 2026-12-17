extends "res://tests/p7_m8_dojo_probe.gd"
## Isolated transaction diagnostic with an expressly injected Thief budget.
## No Adventure journey state, checkpoint or earned wallet is loaded or altered.


func run() -> void:
	if not check_isolation():
		quit(1)
		return
	var source = root.get_node("BuildState").get_script().new()
	initialize_fresh_thief(source)
	var cases := []
	for budget: int in [6, 12]:
		var result := measure(source, false, "", budget)
		if result.is_empty(): break
		cases.append(result)
		print("M8_DOJO_CONDITIONAL injected_points=", budget,
			" skill=", result.selected_skill, " gold=", result.repeated_gold)
	check(source.gold == 0 and source.earned_talent_points == 0 and source.completed_contract_count == 0,
		"fresh diagnostic source has no injected points, gold or progression")
	check(cases.size() == 2, "both synthetic talent budgets measured")
	source.free()
	write_report("dojo_conditional.json", {
		"scope": "Conditional Dojo transaction diagnostic with 6 and 12 injected Thief points. No earned progression, starting gold, or extra gear.",
		"connected_adventure": false, "controlled_input": "injected_talent_points",
		"cases": cases, "checks": checks, "passed": not failed,
	})
	if not failed: print("PASS: conditional Dojo credits native theft")
	quit(1 if failed else 0)
