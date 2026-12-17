extends "res://tests/p7_m8_t3_power_probe.gd"
## Same earned budget and enemy seeds across planned and randomized choices.

const FIXTURES := "res://tests/fixtures/m8_study"
const CONTRACTS := [1, 3, 8, 9, 10, 11, 13, 15, 18, 20, 25, 30]
const ROUTE_SEEDS := [72031, 72046, 72061, 72092, 72107, 72122]


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	state = root.get_node("BuildState")
	series = _new_series()
	case_name = "t7_contract_pressure"
	var curve := []
	for depth: int in CONTRACTS:
		for seed_value: int in ROUTE_SEEDS:
			var contract := _generated(depth, seed_value)
			for node: ContractRouteNode in _nodes(contract):
				var target := GeneratedMonsterDraft.from_dictionary(node.generated_encounter_payload)
				curve.append({"depth": depth, "seed": seed_value, "role": target.monster_kind,
					"room": node.id, "route_depth": node.depth, "biome": node.biome, "tags": node.route_preview.get("archetype_tags", []),
					"hp": target.hp, "window_ms": target.duration_ms, "defenses": target.defense_overrides})
	var comparisons := []
	for file: String in DirAccess.get_files_at(FIXTURES):
		if not file.ends_with(".json"): continue
		_comparison(file, comparisons)
	_check(not comparisons.is_empty(), "earned comparisons ran")
	_write_json(report_dir.path_join("t7_pressure.json"), {"curve": curve, "budget_trials": comparisons,
		"resolutions": resolved_count, "evaluation_seeds": EVALUATION})
	if internal_errors == 0:
		print("PASS: generated contract census and matched earned-build combat")
	quit(1 if internal_errors else 0)


func _generated(depth: int, seed_value: int) -> ContractDef:
	return ContractRouteGenerator.generate(seed_value, {"completed_contract_count": depth - 1,
		"route_difficulty": "medium"})


func _nodes(contract: ContractDef) -> Array[ContractRouteNode]:
	var frontier: Array[ContractRouteNode] = [contract.offer_node]
	var fights: Array[ContractRouteNode] = []
	var visited := {}
	while not frontier.is_empty():
		var node: ContractRouteNode = frontier.pop_front()
		if visited.has(node.id): continue
		visited[node.id] = true
		frontier.append_array(node.next_nodes)
		if not node.generated_encounter_payload.is_empty(): fights.append(node)
	return fights


func _comparison(file: String, output: Array) -> void:
	var path := FIXTURES.path_join(file)
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(path))
	if not _check(parsed.error == "" and parsed.data is Dictionary, "valid earned checkpoint"): return
	parsed.data.suspension = SaveSystem.SUSPENSION
	_write_json(SaveSystem.save_path, parsed.data)
	var restored := SaveSystem.load_run_result(state)
	if not _check(restored.status == "loaded" and state.can_visit_town(),
			"restore earned %s (%s)" % [file, restored]): return
	var depth: int = state.completed_contract_count
	var earned: int = state.earned_talent_points
	var spent: int = state.ranked_build.points_spent()
	var gear: Array[GearItem] = state.equipped_gear()
	var actual := _resolve(state.ranked_build, gear, state.cathedral_blessings)
	var actual_bar := _skill_ids(state.rotation)
	var rng := RandomNumberGenerator.new()
	rng.seed = 72001
	var scattered_ranked := _random_ranks(spent, rng)
	var scattered := _resolve(scattered_ranked, gear, state.cathedral_blessings)
	var actual_random_bar := _random_bar(actual.skills, rng)
	var scattered_random_bar := _random_bar(scattered.skills, rng)
	var probes := [1, 3] if depth == 0 else ([9, 10] if depth == 8 else [depth + 1])
	if depth >= 15: probes = [18, 20, 25, 30]
	if OS.get_environment("M8_T7_LATE_ONLY") == "1":
		probes = [25, 30]
	elif OS.get_environment("M8_T7_MID_ONLY") == "1":
		probes = [10, 11]
	var equipped_ids := gear.map(func(item: GearItem): return item.instance_id)
	if depth >= 8:
		var road: Monster = state.mountain_target_monster("boarceratops")
		var road_bar := _adapt(actual, actual_bar, road, 60000)
		output.append({"source": file, "completed": depth, "route_choice": "road_opening", "contract": 0,
			"target": _target(road, 60000), "variants": {"adapted_bar": _measure(actual, road_bar, road, 60000).trials}})
	for target_depth: int in probes:
		for seed_value: int in [72031, 72092]:
			var contract := _generated(target_depth, seed_value)
			var targets := _selected_nodes(contract)
			for label: String in targets:
				if OS.get_environment("M8_T7_LATE_ONLY") == "1" and label != "boss": continue
				var node: ContractRouteNode = targets[label]
				var draft := GeneratedMonsterDraft.from_dictionary(node.generated_encounter_payload)
				var row := _fight_row(draft, node, actual, scattered, actual_bar, actual_random_bar, scattered_random_bar, label == "boss")
				row.merge({"source": file, "sha256": FileAccess.get_sha256(path), "completed": depth,
					"contract": target_depth, "seed": seed_value, "route_choice": label, "points": earned,
					"spent": spent, "wallet": state.gold, "gear_ids": equipped_ids, "random_ranks": scattered_ranked.rank_map()})
				output.append(row)


func _selected_nodes(contract: ContractDef) -> Dictionary:
	var result := {}
	for node: ContractRouteNode in _nodes(contract):
		if node.node_type == ContractRouteNode.NodeType.BOSS: result["boss"] = node
		if result.has("branch_a"): continue
		var paths: Array[ContractRouteNode] = node.next_nodes.filter(
			func(path: ContractRouteNode): return not path.generated_encounter_payload.is_empty())
		if paths.size() >= 2:
			result["branch_a"] = paths[0]
			result["branch_b"] = paths[1]
	return result


func _fight_row(draft: GeneratedMonsterDraft, node: ContractRouteNode, actual: Dictionary, scattered: Dictionary,
		actual_bar: Array, random_bar: Array, scattered_bar: Array, boss: bool) -> Dictionary:
	var target := draft.to_monster()
	var window := draft.duration_ms
	var planned := _adapt(actual, actual_bar, target, window)
	var variants := {
		"earned_bar": _measure(actual, actual_bar, target, window).trials,
		"adapted_bar": _measure(actual, planned, target, window).trials,
		"random_bar": _measure(actual, random_bar, target, window).trials,
		"random_allocation_and_bar": _measure(scattered, scattered_bar, target, window).trials,
	}
	if boss:
		var adapted_scattered := _adapt(scattered, scattered_bar, target, window)
		variants["random_allocation_adapted_bar"] = _measure(scattered, adapted_scattered, target, window).trials
		var original: Dictionary = draft.pressure_metadata.get("trial_original", {})
		if not original.is_empty():
			for axis: String in ["hp", "duration_ms", "defenses"]:
				var isolated := GeneratedMonsterDraft.from_dictionary(node.generated_encounter_payload)
				if axis != "hp": isolated.hp = original.hp
				if axis != "duration_ms": isolated.duration_ms = original.duration_ms
				if axis != "defenses": isolated.defense_overrides = original.defenses
				variants[axis + "_only"] = _measure(actual, planned, isolated.to_monster(), isolated.duration_ms).trials
		var potions: Array = state.carried_potions
		if not potions.is_empty():
			variants["carried_potions"] = _measure(actual, planned, target, window, potions).trials
	return {"room": node.id, "role": draft.monster_kind, "biome": node.biome, "planned": planned,
		"random": random_bar, "random_allocation_bar": scattered_bar,
		"target": _target(target, window), "variants": variants}


func _random_ranks(spent: int, rng: RandomNumberGenerator) -> RankedBuild:
	var build := RankedBuild.new()
	var source: RankedBuild = state.ranked_build
	_check(build.configure(source.primary_tree(), source.secondary_tree(), state.earned_talent_points), "legal alternate build")
	var talents: Array[String] = []
	for tree: SubclassTree in state.selected_trees:
		for talent: Talent in tree.talents:
			talents.append(talent.id)
	for index in spent:
		var tickets := talents.duplicate()
		while not tickets.is_empty():
			var selected := rng.randi_range(0, tickets.size() - 1)
			var id: String = tickets[selected]
			tickets.remove_at(selected)
			if build.buy(id): break
	_check(build.points_spent() == spent, "random allocation spends the same legal points")
	return build


func _random_bar(skills: Array[Skill], rng: RandomNumberGenerator) -> Array[String]:
	var pool := skills.filter(func(skill: Skill): return skill.id != "skill.hold")
	var attacks := pool.filter(func(skill: Skill): return skill.category == Skill.Category.ATTACK)
	var lead: Skill = attacks[rng.randi_range(0, attacks.size() - 1)]
	pool.erase(lead)
	var ids: Array[String] = [lead.id]
	for index in mini(2, pool.size()):
		var selected := rng.randi_range(0, pool.size() - 1)
		ids.append(pool[selected].id)
		pool.remove_at(selected)
	return ids
