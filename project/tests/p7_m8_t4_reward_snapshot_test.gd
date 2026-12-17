extends "res://tests/p7_m8_economy_swap_probe.gd"
## Live regression using the same legitimately earned C8 outfit comparison as T2.


func _compare_outfits(evidence: Dictionary, combined: bool = false) -> void:
	super._compare_outfits(evidence, combined)
	if not combined: return
	var pair: Dictionary = evidence.get("preclaim", {})
	_check(pair.get("status") == "observed" and pair.get("gold_delta", -1) == 0
		and not pair.get("choices_changed", true), "earned post-victory swap preserves gold and loot")
	if not pair.get("combat_outfit", {}).is_empty() and not pair.get("economic_outfit", {}).is_empty():
		_check(pair.combat_outfit.gold_find < pair.economic_outfit.gold_find, "actual swap changes live Gold Find")


func _claim_value(branch) -> Dictionary:
	var fought: Dictionary = branch.reward_result_basis.get("fought_rewards", {}).duplicate(true)
	if not _check(not fought.is_empty(), "fought-build reward receipt exists"): return {}
	var expected: int = branch.current_modified_reward_gold()
	var saved := SaveSystem.save_path
	SaveSystem.save_path = report_dir.path_join("claim_resume.json")
	if not _check(Phase7AdventureBoundary.initialize() and SaveSystem.suspend_run(branch)
			and SaveSystem.resume_run_result(branch).status == "loaded",
			"resume the exact unclaimed reward after the outfit edit"):
		SaveSystem.save_path = saved
		return {}
	_check(branch.reward_result_basis.fought_rewards == fought and branch.current_modified_reward_gold() == expected,
		"Resume preserves the fight-time reward receipt")
	var observed := super._claim_value(branch)
	_check(not observed.is_empty() and not branch.claim_current_reward(), "claim pays only once")
	var choices := SaveSystem._gear_list_to_data(branch.pending_reward_choices)
	_check(SaveSystem.suspend_run(branch) and SaveSystem.resume_run_result(branch).status == "loaded"
		and SaveSystem._gear_list_to_data(branch.pending_reward_choices) == choices,
		"claimed exact loot identities survive Save & Quit and Resume")
	SaveSystem.save_path = saved
	return observed
