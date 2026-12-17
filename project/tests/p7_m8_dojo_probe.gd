extends SceneTree
## Frozen Dojo faucet. An earned town checkpoint can replace the fresh control.

const CHECKPOINT := "res://tests/fixtures/m8_observation_checkpoint.json"
const DUMMY := {"hp": 1000000}
const SECONDS := 60
const TRIAL_COUNT := 24

var failed := false
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed = true
		push_error("FAILED: " + label)

func check_isolation() -> bool:
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var reports := ProjectSettings.globalize_path("res://reports/").replace("\\", "/")
	var output := ProjectSettings.globalize_path(SaveSystem.save_path).replace("\\", "/").simplify_path()
	check(actual.to_lower() == (appdata + "/Grimstroke").to_lower()
		and output.begins_with(reports) and SaveSystem.save_path != SaveSystem.SAVE_PATH
		and Phase7AdventureBoundary.paths_valid(), "isolated paths")
	return not failed


func run() -> void:
	if not check_isolation():
		quit(1)
		return
	var state = root.get_node("BuildState")
	var earned := FileAccess.file_exists(CHECKPOINT)
	var source_sha256 := FileAccess.get_sha256(CHECKPOINT) if earned else ""
	if earned:
		if not load_earned_checkpoint(state):
			quit(1)
			return
		check(state.earned_talent_points >= 6 and state.phase7.tutorial_completed, "earned training checkpoint")
	else:
		initialize_fresh_thief(state)
	var report := measure(state, earned, source_sha256)
	if not report.is_empty() and write_report("dojo_baseline.json", report):
		print("M8_DOJO_GOLD=", report.repeated_gold, " CHECKS=", checks)
	if not failed: print("PASS: unchanged Dojo economy measured")
	quit(1 if failed else 0)


func initialize_fresh_thief(state) -> void:
	state.reset()
	state.phase7.run_id = "run-%032x" % 8080
	state.set_adventure_seed(8080)
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.thief"])
	check(state.initialize_town_shop(), "fresh stock identity initialization")
	check(state.earned_talent_points == 0 and state.gold == 0, "fresh control begins without points or gold")


func measure(state, earned: bool, source_sha256: String, injected_points: int = 0) -> Dictionary:
	var thief_tree := selected_thief_tree(state)
	check(state.can_enter_dojo_training() and thief_tree != null, "legal town checkpoint with a selected Thief tree")
	if failed:
		return {}
	var selected_tree_ids: Array[String] = []
	for tree: SubclassTree in state.selected_trees:
		selected_tree_ids.append(tree.id)
	var checkpoint_thief_points: int = state.ranked_build.tree_points(thief_tree)
	var original := JSON.stringify(SaveSystem._serialize(state))
	var training_source = SaveSystem.detached_candidate(state)
	var spent: Array[String] = []
	if injected_points > 0:
		# Controlled input only on this detached diagnostic branch.
		training_source.add_talent_points(injected_points)
		spent = allocate_to_thief_unlock(training_source, injected_points)
		check(spent.size() == injected_points and training_source.earned_talent_points == injected_points
			and training_source.gold == 0 and training_source.completed_contract_count == 0, "controlled budget allocated with no other grant or progression")
	if earned:
		# One invested Thief point unlocks Steal in either tree position.
		# Leave any further earned points available for the player's own build.
		spent = allocate_to_thief_unlock(training_source, 1)
	var training_points: int = training_source.earned_talent_points
	var training_thief_points: int = training_source.ranked_build.tree_points(selected_thief_tree(training_source))
	var training_ranks: Dictionary = training_source.ranked_build.rank_map()
	var target: Monster = state.DOJO_TARGET_RULES.make_dummy(DUMMY)
	var candidates := []
	var best: Skill = null
	var best_gold := -1
	for skill: Skill in training_source.unlocked_skills():
		if skill.id == "skill.hold": continue
		var rotation: Array[Skill] = [skill]
		var trial := CombatResolver.resolve(rotation, training_source.current_player_stats(), target, SECONDS * 1000, 314159)
		check(trial.is_valid, "candidate training resolution")
		candidates.append({"skill": skill.id, "gold_stolen": trial.gold_stolen, "damage": trial.total_health_loss()})
		if trial.gold_stolen > best_gold:
			best_gold = trial.gold_stolen
			best = skill
	check(best != null, "available training rotation")
	if earned or injected_points > 0:
		check(best_gold > 0, "training branch supplies an unlocked theft rotation")
	if failed:
		training_source.free()
		return {}
	var selected_rotation: Array[Skill] = [best]
	training_source.set_rotation(selected_rotation)
	var repeated = SaveSystem.detached_candidate(training_source)
	var repeated_trials := []
	var independent_trials := []
	for index in TRIAL_COUNT:
		var seed_value := 400001 + index
		repeated_trials.append(train(repeated, seed_value))
		var independent = SaveSystem.detached_candidate(training_source)
		independent_trials.append(train(independent, seed_value))
		independent.free()
		if failed: break
	var wallet_total: int = repeated.gold
	repeated.free()
	training_source.free()
	check(JSON.stringify(SaveSystem._serialize(state)) == original, "source checkpoint state remains unchanged")
	if earned:
		check(FileAccess.get_sha256(CHECKPOINT) == source_sha256, "source checkpoint bytes remain unchanged")
	var scope := "Earned checkpoint with a selected Thief tree" if earned else "Fresh zero-point Thief control"
	if injected_points > 0: scope = "Conditional Dojo only. Synthetic injected talent budget. No connected progression."
	return {
		"scope": scope, "earned_checkpoint": earned, "injected_talent_points": injected_points,
		"checkpoint_sha256": source_sha256,
		"adventure_seed": str(state.adventure_seed), "run_id": state.phase7.run_id,
		"primary_tree_id": selected_tree_ids[0], "selected_tree_ids": selected_tree_ids,
		"checkpoint_thief_invested_points": checkpoint_thief_points, "training_thief_invested_points": training_thief_points,
		"starting_wallet": state.gold, "rank_map": state.ranked_build.rank_map(),
		"branch_spent_earned_ranks": spent if earned else [],
		"branch_spent_injected_ranks": spent if injected_points > 0 else [], "training_rank_map": training_ranks,
		"rotation_selection": "Highest theft among unlocked single skills on independent calibration seed 314159. Paired actual trial seeds differ from calibration. Repeat trials keep the previous trial wallet. Independent trials restart from the same initial wallet.",
		"candidates": candidates, "selected_skill": best.id, "trials": repeated_trials,
		"independent_trials": independent_trials, "wallet_total": wallet_total,
		"repeated_gold": wallet_total - state.gold, "lives": state.phase7.lives, "talent_points": training_points,
		"completed_contracts": state.completed_contract_count, "checks": checks,
		"time_limitation": "Native execution time is not player time; 60s denotes simulated combat at 1x before navigation/Skip choices."}


func write_report(filename: String, report: Dictionary) -> bool:
	var file := FileAccess.open(SaveSystem.save_path.get_base_dir().path_join(filename), FileAccess.WRITE)
	check(file != null, "open Dojo evidence")
	if file == null: return false
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	return true


func load_earned_checkpoint(state) -> bool:
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(CHECKPOINT))
	check(parsed.error == "" and parsed.data is Dictionary, "valid earned checkpoint JSON")
	if failed: return false
	check(not FileAccess.file_exists(SaveSystem.save_path), "fresh synthetic Adventure path")
	if failed: return false
	# Journey snapshots use SaveSystem._serialize. Stage the suspension marker in
	# the synthetic namespace so the regular loader validates and restores it.
	var data: Dictionary = parsed.data
	data["suspension"] = SaveSystem.SUSPENSION
	var staged := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	check(staged != null, "stage copied snapshot for production load")
	if staged == null: return false
	staged.store_string(JSON.stringify(data))
	staged.close()
	var loaded := SaveSystem.load_run_result(state)
	check(loaded.status == "loaded", "restore earned checkpoint: " + str(loaded.get("message", "")))
	return not failed


func allocate_to_thief_unlock(branch, minimum_invested: int) -> Array[String]:
	var invested: Array[String] = []
	var tree := selected_thief_tree(branch)
	var spent: int = branch.ranked_build.tree_points(tree)
	while spent < minimum_invested and branch.ranked_build.unspent_points() > 0:
		var purchased := false
		for talent: Talent in tree.talents:
			if not branch.select_talent(talent): continue
			invested.append(talent.id)
			purchased = true
			break
		if not purchased: break
		spent = branch.ranked_build.tree_points(tree)
	return invested


func selected_thief_tree(state) -> SubclassTree:
	for tree: SubclassTree in state.selected_trees:
		if tree.id == "tree.thief": return tree
	return null


func train(branch, seed_value: int) -> Dictionary:
	var wallet: int = branch.gold
	var revision: int = branch.phase7.revision
	var action_id: String = branch.next_adventure_action_id()
	var before := preserved_fields(branch)
	var began := Time.get_ticks_usec()
	var receipt: Dictionary = branch.resolve_dojo_training(DUMMY, SECONDS, seed_value, revision, action_id)
	var elapsed := Time.get_ticks_usec() - began
	check(not receipt.has("error"), "production training transaction")
	if receipt.has("error"): return receipt
	var result: CombatResolver.CombatResult = receipt.result
	var credited: int = branch.gold
	check(credited - wallet == result.gold_stolen, "wallet equals actual theft")
	var duplicate: Dictionary = branch.resolve_dojo_training(DUMMY, SECONDS, seed_value, revision, action_id)
	check(duplicate.has("error") and branch.gold == credited, "replaying an action cannot credit twice")
	check(preserved_fields(branch) == before, "unchanged lives, progress, stocks, potions and blessing charges")
	return {"seed": seed_value, "gold": result.gold_stolen, "wallet_before": wallet, "wallet": credited,
		"native_microseconds": elapsed, "simulation_seconds": SECONDS}


func preserved_fields(branch) -> Dictionary:
	return {"lives": branch.phase7.lives, "points": branch.earned_talent_points,
		"completed": branch.completed_contract_count, "shop": branch.town_shop_slots.duplicate(true),
		"alchemist": branch.town_potion_offers.duplicate(true), "potions": branch.carried_potions.duplicate(true),
		"blessings": branch.cathedral_blessings.duplicate(true)}
