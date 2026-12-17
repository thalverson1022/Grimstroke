extends "res://tests/p7_m8_farming_probe.gd"
## One known seed and secondary offer, starting from an earned C0 checkpoint.

const SOURCE_SEED := 1001
const CHECKPOINT_NAME := "1001_assassin_secondary_thief_c1.json"
const STICKY_FINGERS := "talent.sticky_fingers"


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var reports := ProjectSettings.globalize_path("res://reports/").replace("\\", "/")
	var output := ProjectSettings.globalize_path(report_dir).replace("\\", "/").simplify_path()
	if actual.to_lower() != (appdata + "/Grimstroke").to_lower() \
			or SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid() \
			or not output.begins_with(reports) or FileAccess.file_exists(SaveSystem.save_path):
		push_error("Run the secondary Thief probe with the isolated Phase 7 runner and a fresh synthetic save path.")
		quit(2)
		return
	state = root.get_node("BuildState")
	case_name = "earned_assassin_secondary_thief"
	primary = "assassin"
	policy = "optimized"
	series = _new_series()
	var source_hash := FileAccess.get_sha256(FARM_CHECKPOINT)
	if not _load_farm_checkpoint():
		quit(1)
		return
	if not _check(state.adventure_seed == SOURCE_SEED and state.completed_contract_count == 0
			and state.selected_trees.size() == 1 and state.selected_trees[0].id == "tree.assassin"
			and state.earned_talent_points == BuildProgression.TAVERN_TOTAL, "earned C0 Assassin seed 1001 checkpoint"):
		quit(1)
		return
	var parent = state
	var original := JSON.stringify(SaveSystem._serialize(parent))
	state = SaveSystem.detached_candidate(parent)
	series.merge({"schema": 1, "seed": SOURCE_SEED, "policy": policy, "checkpoint_sha256": source_hash,
		"scope": "Targeted diagnostic from an earned Assassin C0 checkpoint. Seed 1001 was selected because a prior native journey exposed a Thief secondary offer. C1 uses the unchanged optimized journey policy. The diagnostic chooses Thief only if offered, then buys ranks with the actual C1 award.",
		"initial": _snapshot()})
	var initial_budget: int = state.earned_talent_points
	var status := "native_c1_failed"
	if _contract():
		status = _select_earned_thief(initial_budget)
	series["outcome"] = "internal_error" if internal_errors > 0 else status
	series["final"] = _snapshot()
	_check(series.final.wallet == series.initial.wallet + _ledger_delta(series),
		"wallet reconciles only actual rewards, theft, resale and spending")
	if status == "earned_secondary_thief" and internal_errors == 0:
		var folder := report_dir.path_join("checkpoints")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		var path := folder.path_join(CHECKPOINT_NAME)
		_check(SaveSystem._memory_error(state).is_empty(), "earned C1 state satisfies native save invariants")
		if internal_errors == 0:
			_write_json(path, SaveSystem._serialize(state))
			series["earned_checkpoint"] = path
	state.free()
	state = parent
	_check(JSON.stringify(SaveSystem._serialize(parent)) == original, "original earned state remains unchanged")
	_check(FileAccess.get_sha256(FARM_CHECKPOINT) == source_hash, "source checkpoint bytes remain unchanged")
	if internal_errors > 0: series.outcome = "internal_error"
	_write_json(report_dir.path_join("secondary_thief.json"), series)
	print("M8_SECONDARY_THIEF outcome=", series.outcome, " errors=", internal_errors)
	if internal_errors == 0: print("PASS: native C1 secondary Thief diagnostic recorded")
	quit(1 if internal_errors > 0 else 0)


func _select_earned_thief(initial_budget: int) -> String:
	var earned: int = state.earned_talent_points - initial_budget
	if not _check(state.completed_contract_count == 1 and earned == BuildProgression.CONTRACT_POINTS
			and state.ranked_build.unspent_points() == earned, "C1 awarded exactly three unspent ranks"):
		return "internal_error"
	var offered: Array[String] = []
	var thief: SubclassTree
	for tree: SubclassTree in state.secondary_subclass_choices():
		offered.append(tree.id)
		if tree.id == "tree.thief": thief = tree
	series["secondary_offers"] = offered
	if thief == null: return "thief_not_offered"
	if not _check(state.choose_secondary_tree(thief), "commit the earned and offered Thief secondary"):
		return "internal_error"
	var resolved_thief: SubclassTree = state.selected_trees[1]
	var sticky := RankedBuild._talent(resolved_thief, STICKY_FINGERS)
	if not _check(sticky != null, "earned Thief tree exposes Sticky Fingers"): return "internal_error"
	var wallet: int = state.gold
	for index in earned:
		if not _check(state.select_talent(sticky), "allocate C1 reward point %d to Sticky Fingers" % (index + 1)):
			return "internal_error"
	var skills := _skill_ids(state.unlocked_skills())
	if not _check(state.ranked_build.rank_of(STICKY_FINGERS) == earned and state.ranked_build.unspent_points() == 0
			and "skill.steal" in skills and "skill.mug" in skills and state.gold == wallet,
			"three earned Thief ranks unlock Steal and Mug without changing the wallet"):
		return "internal_error"
	series.events.append({"kind": "secondary", "contract": state.completed_contract_count,
		"offered": offered, "chosen": resolved_thief.id})
	series.events.append({"kind": "talent_ranks", "completed_contracts": state.completed_contract_count,
		"purchases": [STICKY_FINGERS, STICKY_FINGERS, STICKY_FINGERS], "ranks": state.ranked_build.rank_map(),
		"earned_talent_points": state.earned_talent_points, "earned_this_contract": earned, "unlocked_skills": skills})
	return "earned_secondary_thief"


func _ledger_delta(evidence: Dictionary) -> int:
	var delta := 0
	for amount: int in evidence.income.values(): delta += amount
	for amount: int in evidence.spending.values(): delta += amount
	return delta
