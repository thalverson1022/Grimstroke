extends "res://tests/p7_m8_thief_recovery_probe.gd"
## Read-only combat comparisons on detached Adventure checkpoints and explicit controls.

const EVALUATION := [51001, 51002, 51003, 51004, 51005]
const BREAKPOINTS := [0, 1, 3, 6, 9, 12, 15, 18, 20, 24, 25, 30, 36, 45]
const Cathedral = preload("res://scripts/systems/cathedral_service.gd")
var evidence := {}
var resolved_count := 0


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	var inputs := JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("GRIMSTROKE_T3_INPUTS"))) as Dictionary
	if inputs == null or inputs.get("checkpoints", []).is_empty():
		push_error("FAILED: T3 inputs missing")
		quit(2)
		return
	state = root.get_node("BuildState")
	evidence = {"schema": 1, "evaluation_seeds": EVALUATION, "calibration_seeds": [314159, 161803],
		"early": [], "curves": [], "checkpoints": []}
	if inputs.has("reused_curves"):
		var prior: Dictionary = inputs.reused_curves
		if not _check(FileAccess.get_sha256(prior.path) == prior.sha256, "unchanged saved curves artifact"):
			quit(1)
			return
		var saved := JSON.parse_string(FileAccess.get_file_as_string(prior.path)) as Dictionary
		if not _check(saved != null and saved.early.size() == 4 and saved.curves.size() == 8
				and saved.curves.all(func(curve: Dictionary): return curve.points.size() == 46),
				"complete saved Tavern and talent measurements"):
			quit(1)
			return
		evidence.early = saved.early
		evidence.curves = saved.curves
		evidence["reused_curves"] = prior
	else:
		_early()
		_curves()
		evidence["curve_resolution_count"] = resolved_count
		_write_json(report_dir.path_join("curves_and_tavern.json"), evidence)
	for input: Dictionary in inputs.checkpoints:
		_checkpoint_study(input)
	evidence["resolved_attempts"] = resolved_count
	_write_json(report_dir.path_join("power_study.json"), evidence)
	if internal_errors == 0: print("PASS T3 paired native power study: ", resolved_count, " valid comparisons/calibration resolutions")
	quit(1 if internal_errors else 0)


func _setup(tree: String, seed_value: int) -> void:
	primary = tree
	policy = "optimized"
	series = _new_series()
	state.reset()
	state.set_adventure_seed(seed_value)
	state.phase7.run_id = "run-%032x" % seed_value
	state.introduction_pending = true
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree." + tree])


func _early() -> void:
	for tree: String in PRIMARIES:
		_setup(tree, 3001)
		case_name = "t3_" + tree
		if not _prepare_early_tavern():
			evidence.early.append({"primary": tree, "status": "stalled_before_goon", "fights": series.fights})
			continue
		var original: Dictionary = state.ranked_build.rank_map()
		var target: Monster = state.current_target_monster()
		var window: int = state.current_target_duration_ms()
		var pick := _choose_tavern_plan(target, true)
		if not _check(not pick.is_empty(), "find legal Tavern correction"): continue
		var row := {"primary": tree, "status": "earned_goon", "source": _snapshot(),
			"target": _target(target, window), "variants": {}}
		var ordinary := Policy.rotation(state, tree, "ordinary", 0)
		var gear: Array[GearItem] = state.equipped_gear()
		var base := _resolve(state.ranked_build, gear, [])
		row.variants["original_policy"] = _measure(base, _skill_ids(ordinary), target, window)
		# Evaluate the ranked correction on separate seeds after the early search.
		if not _install_tavern_plan(pick, true): continue
		var corrected := _resolve(state.ranked_build, gear, [])
		row.variants["corrected_same_bar"] = _measure(corrected, _skill_ids(ordinary), target, window)
		row.variants["corrected_bar"] = _measure(corrected, pick.rotation, target, window)
		row.variants["corrected_bar"]["ranks"] = state.ranked_build.rank_map()
		row["original_ranks"] = original
		row["live_first_seed"] = str(state.current_combat_rng_seed())
		evidence.early.append(row)
		print("T3 early ", tree)


func _curves() -> void:
	# Controlled budgets and pairings. A late Thief budget is a combat hypothesis.
	var registry := BuildContentRegistry.adventure()
	for tree: String in PRIMARIES:
		for allocation: String in ["ordinary", "optimized"]:
			_setup(tree, 3002)
			var first: SubclassTree = state.selected_trees[0]
			var second: SubclassTree = registry.trees["tree.bladedancer" if tree == "shadow" else "tree.shadow"]
			var dagger: Array[GearItem] = state.equipped_gear()
			var target := Monster.new()
			target.id = "t3_reference"
			target.hp = 100000000
			var row := {"primary": tree, "policy": allocation, "secondary": second.id, "points": []}
			var ranks := {}
			for budget in range(46):
				var previous_ranks := ranks.duplicate()
				var secondary: SubclassTree = second if budget >= 9 else null
				if not _check(state.ranked_build.configure(first, secondary, budget, ranks), "legal prefix budget %s %d" % [tree, budget]): break
				var bought := Policy.allocate(state, allocation)
				if not _check(state.ranked_build.points_spent() == budget, "budget allocated %s %d" % [tree, budget]): break
				ranks = state.ranked_build.rank_map()
				var built := _resolve(state.ranked_build, dagger, [])
				var point := {"points": budget, "rank_purchase": bought, "rank_map": ranks,
					"tree_points": state.ranked_build.tree_points(first), "fixed": _measure(built, ["skill.stab"], target, 20000)}
				if budget in BREAKPOINTS:
					var adapted := _adapt(built, ["skill.stab"], target, 20000)
					point["adapted"] = _measure(built, adapted, target, 20000)
				if budget == 9:
					var single := RankedBuild.new()
					_check(single.configure(first, null, budget, previous_ranks), "isolate secondary innate at identical ranks")
					var with_secondary := RankedBuild.new()
					_check(with_secondary.configure(first, second, budget, previous_ranks), "same ranks with secondary")
					point["secondary_only_fixed"] = _measure(_resolve(with_secondary, dagger, []), ["skill.stab"], target, 20000)
					point["no_secondary_fixed"] = _measure(_resolve(single, dagger, []), ["skill.stab"], target, 20000)
				row.points.append(point)
			evidence.curves.append(row)
			print("T3 curve ", tree, " ", allocation)


func _checkpoint_study(input: Dictionary) -> void:
	series = _new_series()
	state.reset()
	var data := StrictSaveJson.read(FileAccess.get_file_as_string(input.path))
	if not _check(data.error == "" and data.data is Dictionary, "strict checkpoint input"): return
	if not _check(FileAccess.get_sha256(input.path) == input.sha256, "checkpoint matches input hash"): return
	data.data["suspension"] = SaveSystem.SUSPENSION
	_write_json(SaveSystem.save_path, data.data)
	var loaded := SaveSystem.load_run_result(state)
	if not _check(loaded.status == "loaded" and state.can_visit_town(), "load earned town checkpoint " + input.name): return
	primary = state.selected_trees[0].id.get_slice(".", 1)
	policy = input.policy
	var parent = state
	var before := JSON.stringify(SaveSystem._serialize(parent))
	state = SaveSystem.detached_candidate(parent)
	var original := _snapshot()
	Policy.allocate(state, policy)
	var gear: Array[GearItem] = state.equipped_gear()
	var dagger: Array[GearItem] = [load("res://data/gear/crude_dagger.tres") as GearItem]
	var primary_tree: SubclassTree = state.ranked_build.primary_tree()
	var second: SubclassTree = state.ranked_build.secondary_tree()
	var zero := RankedBuild.new()
	_check(zero.configure(primary_tree, second, state.earned_talent_points), "legal unspent points control")
	var full: RankedBuild = state.ranked_build
	var offer := Policy.choose_offer(state, policy)
	var boss: ContractRouteNode = _find_boss(offer.offer_node, {}) if offer != null else null
	if not _check(boss != null, "find boss on actual offered contract"):
		state.free()
		state = parent
		return
	# Generated previews store the committed payload until encounter entry.
	if boss.monster == null:
		var draft := GeneratedMonsterDraft.from_dictionary(boss.generated_encounter_payload)
		if not _check(draft != null and draft.hp > 0 and draft.duration_ms > 0,
				"valid generated boss payload for " + input.name):
			state.free()
			state = parent
			return
		boss = boss.duplicate(false) as ContractRouteNode
		boss.monster = draft.to_monster()
		boss.monster.display_name = state._generated_route_monster_display_name(boss, draft)
		boss.duration_ms = draft.duration_ms
	var row := {"input": input.name, "source_sha256": input.sha256, "policy": policy, "source": original,
		"allocated": _snapshot(), "boss": _target(boss.monster, boss.duration_ms), "variants": {}}
	var active := _resolve(full, gear, state.cathedral_blessings)
	var existing := _skill_ids(state.rotation)
	var adapted := _adapt(active, existing, boss.monster, boss.duration_ms)
	row.variants["earned_bar"] = _measure(active, existing, boss.monster, boss.duration_ms)
	row.variants["adapted"] = _measure(active, adapted, boss.monster, boss.duration_ms)
	row.variants["fixed_full"] = _measure(active, ["skill.stab"], boss.monster, boss.duration_ms)
	row.variants["fixed_no_ranks"] = _measure(_resolve(zero, gear, []), ["skill.stab"], boss.monster, boss.duration_ms)
	row.variants["fixed_crude"] = _measure(_resolve(full, dagger, [], []), ["skill.stab"], boss.monster, boss.duration_ms)
	row.variants["fixed_crude_no_ranks"] = _measure(_resolve(zero, dagger, [], []), ["skill.stab"], boss.monster, boss.duration_ms)
	var crude := _resolve(full, dagger, [], [])
	row.variants["crude_adapted"] = _measure(crude, _adapt(crude, [], boss.monster, boss.duration_ms), boss.monster, boss.duration_ms)
	if input.preparation:
		_preparation(row, active, adapted, gear, boss)
	state.free()
	state = parent
	_check(before == JSON.stringify(SaveSystem._serialize(state)), "original earned build unchanged")
	_check(FileAccess.get_sha256(input.path) == input.sha256, "original saved checkpoint bytes unchanged")
	evidence.checkpoints.append(row)
	_write_json(report_dir.path_join("checkpoint_progress.json"), {"checkpoints": evidence.checkpoints})
	print("T3 checkpoint ", input.name)


func _preparation(row: Dictionary, active: Dictionary, bar: Array, gear: Array[GearItem], boss: ContractRouteNode) -> void:
	var boar: Monster = state.mountain_target_monster("boarceratops")
	var smoke := [{"id": "smoke_bomb", "rarity": "Basic"}]
	var power := Cathedral.blessing_record("damage_3", GearItem.Tier.BASIC)
	var suppress := Cathedral.blessing_record("defense_10", GearItem.Tier.LEGENDARY)
	_check(Cathedral.blessing_error([power, suppress]).is_empty(), "authored conditional blessings")
	var bought_smoke := false
	for offer: Dictionary in state.town_potion_offers:
		if offer.id != "smoke_bomb" or offer.rarity != "Basic" or not state.potion_purchase_error(offer).is_empty(): continue
		bought_smoke = state.town_potion_transaction("buy", offer.instance_id, state.phase7.revision)
		if bought_smoke: break
	var full: RankedBuild = state.ranked_build
	var normal := _resolve(full, gear, [])
	var boosted := _resolve(full, gear, [power])
	var road_bar := _adapt(normal, bar, boar, 60000)
	var counter_bar := _adapt(normal, road_bar, boar, 60000, smoke)
	var native := {}
	native["boar"] = _measure(normal, road_bar, boar, 60000, [], true)
	native["boar_smoke_fixed"] = _measure(normal, road_bar, boar, 60000, smoke, true)
	native["boar_smoke_adapted"] = _measure(normal, counter_bar, boar, 60000, smoke, true)
	native["boar_blessing"] = _measure(boosted, road_bar, boar, 60000, [], true)
	native["boar_smoke_blessing"] = _measure(boosted, road_bar, boar, 60000, smoke, true)
	native["boar_defense_suppression"] = _measure(_resolve(full, gear, [suppress]), road_bar, boar, 60000, [], true)
	native["same_boss_no_defenses"] = _measure(active, bar, _without_defenses(boss.monster), boss.duration_ms)
	var before: int = state.gold
	_forge_for_road()
	var forge := {"cost": before - state.gold, "events": series.events.duplicate(true)}
	var forged: Array[GearItem] = state.equipped_gear()
	# Hold starting wallet fixed because gold can itself change damage.
	if forge.cost > 0:
		var forged_normal := _resolve(full, forged, [], state.inventory, active.stats.current_gold)
		var forged_boosted := _resolve(full, forged, [power], state.inventory, active.stats.current_gold)
		native["boar_forge"] = _measure(forged_normal, road_bar, boar, 60000, [], true)
		native["boar_all_three"] = _measure(forged_boosted, road_bar, boar, 60000, smoke, true)
		native["boss_forge"] = _measure(forged_normal, bar, boss.monster, boss.duration_ms)
	_sacrifice_for_road()
	var gained: Array = state.cathedral_blessings
	if not gained.is_empty():
		var ritual := _resolve(full, gear, gained, state.inventory, active.stats.current_gold)
		native["boss_native_blessing"] = _measure(ritual, bar, boss.monster, boss.duration_ms)
	row["preparation"] = {"smoke_purchased_from_actual_stock": bought_smoke, "forge": forge,
		"service_events": series.events, "native_blessings": gained, "conditional_blessings": [power, suppress],
		"boar_target": _target(boar, 60000), "variants": native}


func _resolve(build: RankedBuild, gear: Array[GearItem], blessings: Array, carried: Variant = null,
		wallet: int = -1) -> Dictionary:
	var carried_items: Array[GearItem] = []
	carried_items.assign(state.inventory if carried == null else carried)
	var result := BuildResolver.resolve_ranked_build(state.selected_class, build, gear,
		state.gold if wallet < 0 else wallet, carried_items, Cathedral.inherited_items(blessings), blessings)
	_check(result.get("error", "") == "", "resolve legal ranked build")
	return result


func _rotation(built: Dictionary, ids: Array) -> Array[Skill]:
	var skills: Array[Skill] = built.skills
	var bar: Array[Skill] = []
	for id: String in ids:
		for skill: Skill in skills:
			if skill.id == id:
				bar.append(skill)
				break
	if bar.is_empty():
		for skill: Skill in skills:
			if skill.id == "skill.stab":
				bar.append(skill)
				break
	return BuildResolver.resolve_rotation(bar, skills)


func _adapt(built: Dictionary, base: Array, target: Monster, window: int, potions: Array = []) -> Array:
	var candidates: Array[Array] = [base]
	var attacks: Array[String] = []
	for skill: Skill in built.skills:
		if skill.category != Skill.Category.ATTACK or skill.id == "skill.hold": continue
		attacks.append(skill.id)
		candidates.append([skill.id])
	var scored: Array[Dictionary] = []
	for bar: Array in candidates:
		scored.append({"bar": bar, "score": _calibrate(built, bar, target, window, potions)})
	scored.sort_custom(func(a: Dictionary, b: Dictionary): return a.score > b.score)
	var strongest: Array = scored[0].bar
	var value: float = scored[0].score
	for index: int in range(mini(3, scored.size())):
		var lead: Array = scored[index].bar
		if lead.is_empty() or lead.size() > 2: continue
		for follow: String in attacks:
			if follow == lead[0]: continue
			var bar := [lead[0], follow]
			var score := _calibrate(built, bar, target, window, potions)
			if score > value:
				value = score
				strongest = bar
	return _skill_ids(_rotation(built, strongest))


func _calibrate(built: Dictionary, bar: Array, target: Monster, window: int, potions: Array) -> float:
	var total := 0.0
	var active := _rotation(built, bar)
	for seed_value: int in [314159, 161803]:
		var fight := CombatResolver.resolve_with_potions(active, built.stats, target, window, seed_value, false, potions)
		_check(fight.is_valid, "valid calibration result")
		resolved_count += 1
		total += fight.total_health_loss()
	return total


func _measure(built: Dictionary, bar: Array, target: Monster, window: int,
		potions: Array = [], end_on_kill: bool = false) -> Dictionary:
	var active := _rotation(built, bar)
	var trials: Array[Dictionary] = []
	for seed_value: int in EVALUATION:
		var fight := CombatResolver.resolve_with_potions(active, built.stats, target, window, seed_value,
			false, potions, end_on_kill)
		_check(fight.is_valid, "valid measured combat")
		resolved_count += 1
		trials.append({"seed": seed_value, "won": fight.is_win, "dps": fight.dps,
			"net": fight.total_health_loss(), "raw": fight.total_damage, "theft": fight.gold_stolen,
			"overkill": fight.overkill_damage, "victory_ms": fight.victory_time_ms, "window_ms": fight.effective_window_ms})
	return {"bar": _skill_ids(active), "trials": trials, "stats": _stats(built.stats)}


func _target(target: Monster, window: int) -> Dictionary:
	return {"name": target.display_name, "id": target.id, "hp": target.hp, "window_ms": window,
		"armor": target.armor, "resistance": target.poison_resistance, "block": target.block,
		"absorb": target.absorb, "cleanse": target.cleanse_threshold, "crit_negation": target.crit_negation}


func _without_defenses(target: Monster) -> Monster:
	var copy := target.duplicate() as Monster
	copy.armor = 0
	copy.poison_resistance = 0.0
	copy.block = 0.0
	copy.absorb = 0.0
	copy.cleanse_threshold = 0
	copy.crit_negation = 0.0
	copy.dodge_chance = 0.0
	copy.slow = 0.0
	copy.suppress = 0.0
	return copy


func _find_boss(node: ContractRouteNode, seen: Dictionary) -> ContractRouteNode:
	if node == null or seen.has(node.id): return null
	seen[node.id] = true
	if node.node_type == ContractRouteNode.NodeType.BOSS: return node
	for next: ContractRouteNode in node.next_nodes:
		var result := _find_boss(next, seen)
		if result != null: return result
	return null
