extends "res://tests/p7_m8_farming_probe.gd"
## Matched income branches from the earned Assassin/Thief C1 save.


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	state = root.get_node("BuildState")
	case_name = "earned_thief_income"
	series = _new_series()
	primary = "assassin"
	policy = "optimized"
	probe_controls = false
	probe_road = false
	if not _load_farm_checkpoint():
		quit(1)
		return
	var parent = state
	var saved := JSON.stringify(SaveSystem._serialize(parent))
	var proof := FileAccess.get_sha256(FARM_CHECKPOINT)
	_check(state.completed_contract_count == 1 and "skill.steal" in _skill_ids(state.unlocked_skills()),
		"earned C1 Thief secondary supplies Steal")
	var offer := Policy.choose_offer(state, policy)
	var offer_id: String = state.contract_offer_key(offer)
	var rows := {}
	for mode: String in ["advance", "theft_then_leave", "road_theft", "dojo"]:
		state = SaveSystem.detached_candidate(parent)
		series = _new_series()
		var start := _snapshot()
		match mode:
			"advance":
				for index in 4:
					if not _contract(): break
				series["outcome"] = "completed_c5" if state.completed_contract_count == 5 else "stalled"
			"theft_then_leave": _theft_retreat(offer, offer_id)
			"road_theft": _road_theft()
			"dojo": _dojo_theft()
		series["initial"] = start
		series["final"] = _snapshot()
		rows[mode] = series
		state.free()
		state = parent
	_check(JSON.stringify(SaveSystem._serialize(parent)) == saved and FileAccess.get_sha256(FARM_CHECKPOINT) == proof,
		"source save and wallet unchanged")
	_write_json(report_dir.path_join("earned_thief_income.json"), {"schema": 1, "source_sha256": proof, "branches": rows})
	if internal_errors == 0: print("PASS: earned Thief contract, life-paid escape, Road and Dojo checks")
	quit(1 if internal_errors else 0)


func _equip_steal() -> void:
	var skills: Array[Skill] = []
	for skill: Skill in state.unlocked_skills():
		if skill.id == "skill.steal": skills.append(skill)
	state.set_rotation(skills)
	_check(_skill_ids(state.rotation) == ["skill.steal"], "equip the already earned theft skill")


func _theft_retreat(offer: ContractDef, offer_id: String) -> void:
	var opening := Policy.choose_route(offer.offer_node.next_nodes, policy, "low")
	if not _check(state.accept_adventure_offer(offer_id, opening.id, state.phase7.revision,
			state.next_adventure_action_id()), "enter actual lower-pressure room"): return
	_equip_steal()
	state.set_locked(true)
	var before: int = state.gold
	var lives: int = state.phase7.lives
	var monster: Monster = state.current_target_monster()
	var result := CombatResolver.resolve(state.rotation, state.current_player_stats(), monster,
		state.current_target_duration_ms(), state.current_combat_rng_seed())
	if not _check(result.is_valid and state.commit_fight_result(result, monster), "settle theft attempt normally"): return
	series["first_room_won"] = result.is_win
	series["gold_stolen"] = result.gold_stolen
	series["native_seconds"] = result.duration_ms / 1000.0
	_check(state.gold - before == result.gold_stolen, "stolen gold is kept independently of reward claim")
	if result.is_win:
		series["fights"].append({"contract": 2, "node": opening.id})
		if not _claim_rewards() or not _check(state.continue_after_win(), "continue to legal map exit"): return
		series["outcome"] = "claim_and_abandon"
	else:
		series["outcome"] = "loss_with_theft"
	# A loss already spent a life. A winning first-room farm must pay to leave.
	if result.is_win:
		_check(state.abandon_contract_to_town(state.phase7.revision, state.phase7.expedition.id), "leave the partial contract")
	_check(state.phase7.lives == lives - 1, "theft sample spends one life")


func _road_theft() -> void:
	if not _check(state.begin_mountain_ascent() and state.enter_mountain_encounter("boarceratops", -1, "", true),
		"enter actual Road opener"): return
	_equip_steal()
	state.set_locked(true)
	var context: Dictionary = state.mountain_round_context()
	var before: int = state.gold
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
	if not _check(result.is_valid and state.commit_mountain_round_result(result, result.mountain_signature,
			context.revision, context.action_id), "settle Road theft and loss through native boundary"): return
	_check(state.gold - before == result.gold_stolen, "Road credits theft without victory gold")
	series["gold_stolen"] = result.gold_stolen
	series["won"] = result.is_win
	series["native_seconds"] = result.duration_ms / 1000.0


func _dojo_theft() -> void:
	_equip_steal()
	var before: int = state.gold
	var lives: int = state.phase7.lives
	for seed: int in [400001, 400002, 400003]:
		var receipt: Dictionary = state.resolve_dojo_training({"hp": 1000000}, 60, seed,
			state.phase7.revision, state.next_adventure_action_id())
		if not _check(receipt.has("result"), "resolve native Dojo theft"): return
		series["fights"].append({"seed": seed, "simulated_theft": receipt.result.gold_stolen})
		_check(state.gold == before and state.phase7.lives == lives, "training pays zero wallet gold and spends no life")
