extends SceneTree
## Run through the isolated P7 runner. No Adventure transactions or file writes.

const HP_CANDIDATES := [70, 80, 90, 95, 100, 105, 110, 115, 120, 125, 130, 135, 140]
const SINGLE_SEEDS := 384
const MIXED_SEEDS := 64

func _initialize() -> void:
	call_deferred("run")


func sample_bars(pool: Array[Skill], count: int, allow_repeats: bool, limit: int, random: RandomNumberGenerator) -> Array:
	var bars: Array = []
	var used := {}
	for attempt in limit * 20:
		var available := pool.duplicate()
		var rotation: Array[Skill] = []
		for slot in count:
			var index := random.randi_range(0, available.size() - 1)
			rotation.append(available[index])
			if not allow_repeats: available.remove_at(index)
		if rotation.all(func(skill): return skill.id == rotation[0].id): continue
		var key := ",".join(rotation.map(func(skill): return skill.id))
		if used.has(key): continue
		used[key] = true
		bars.append(rotation)
		if bars.size() == limit: break
	return bars


func evaluate(tree: SubclassTree, category: String, rotation: Array[Skill], stats: PlayerStats, encounter: Encounter, seeds: Array[int], thresholds: Array) -> bool:
	var wins := {}
	for hp in thresholds: wins[str(hp)] = 0
	var total := 0.0
	var min_damage := INF
	var max_damage := 0.0
	var no_crit_trials := 0
	var no_crit_wins := 0
	for seed in seeds:
		var result := CombatResolver.resolve(rotation, stats, encounter.monster, encounter.duration_ms, seed)
		if not result.is_valid:
			push_error("FAILED: invalid starter rotation " + str(result.failure))
			return false
		var damage := result.total_health_loss()
		total += damage
		min_damage = minf(min_damage, damage)
		max_damage = maxf(max_damage, damage)
		if not result.cast_events.any(func(event): return event.is_crit) and not result.tick_events.any(func(event): return event.is_crit):
			no_crit_trials += 1
			no_crit_wins += int(result.is_win)
		for hp in thresholds:
			wins[str(hp)] += int(damage >= hp)
	var names := rotation.map(func(skill): return skill.display_name)
	print("BALANCE ", JSON.stringify({"subclass": tree.display_name, "group": category, "bar": names,
		"trials": seeds.size(), "wins": wins, "mean_damage": total / seeds.size(),
		"min_damage": min_damage, "max_damage": max_damage, "no_crit_trials": no_crit_trials,
		"no_crit_wins": no_crit_wins}))
	return true


func run() -> void:
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		push_error("FAILED: use the isolated P7 balance runner")
		quit(1)
		return
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	var rogue: ClassDef = registry.classes["class.rogue"]
	var encounter := RunFlow.load_encounter(0)
	# This monster has no HP-dependent stun. The same full-duration damage
	# can be scored against each candidate HP without altering the fight.
	if encounter.monster.stun_duration_ms != 0:
		push_error("FAILED: threshold reuse requires a monster without stun")
		quit(1)
		return
	var thresholds := HP_CANDIDATES.duplicate()
	if not thresholds.has(encounter.monster.hp):
		thresholds.append(encounter.monster.hp)
	var seeds: Array[int] = []
	var random := RandomNumberGenerator.new()
	random.seed = 190427
	var bar_random := RandomNumberGenerator.new()
	bar_random.seed = 88921
	for index in SINGLE_SEEDS:
		state.set_adventure_seed(random.randi())
		seeds.append(state.current_combat_rng_seed())
	print("TARGET ", encounter.monster.hp, " HP / ", encounter.duration_ms, "ms / armor ", encounter.monster.armor)
	for tree in rogue.trees:
		state.reset()
		state.set_class(rogue)
		state.select_tree(tree)
		var stats: PlayerStats = state.current_player_stats()
		var unlocked: Array[Skill] = state.unlocked_skills()
		var active: Array[Skill] = []
		for skill in unlocked:
			if skill.id != "skill.hold": active.append(skill)
		print("STARTER ", tree.display_name, " points=", state.earned_talent_points, " gear=", state.equipped_gear().map(func(item): return item.id), " skills=", unlocked.map(func(skill): return skill.display_name))
		for skill in unlocked:
			if not evaluate(tree, "single", [skill], stats, encounter, seeds, thresholds):
				quit(1)
				return
		var mixed_seeds := seeds.slice(0, MIXED_SEEDS)
		for count in [2, 3, 4, 6, 10]:
			var repeats: bool = count > active.size()
			for rotation in sample_bars(active, count, repeats, 24, bar_random):
				if not evaluate(tree, "%d active" % count, rotation, stats, encounter, mixed_seeds, thresholds):
					quit(1)
					return
		for rotation in sample_bars(unlocked, 3, false, 60, bar_random):
			if not rotation.any(func(skill): return skill.id == "skill.hold"): continue
			if not evaluate(tree, "3 with Hold", rotation, stats, encounter, mixed_seeds, thresholds):
				quit(1)
				return
	print("Mouthy Drunk balance probe: PASS")
	quit(0)
