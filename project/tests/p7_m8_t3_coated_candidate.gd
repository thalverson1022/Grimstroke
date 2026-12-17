extends "res://tests/p7_m8_t3_power_probe.gd"
## Conditional changes to cloned talent resources only.
const COATED := "talent.shadow.coated_weapons"


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid():
		quit(2)
		return
	var protocol := JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("GRIMSTROKE_T3_INPUTS"))) as Dictionary
	var prior: Dictionary = protocol.reused_curves
	if FileAccess.get_sha256(prior.path) != prior.sha256:
		quit(2)
		return
	var source := JSON.parse_string(FileAccess.get_file_as_string(prior.path)) as Dictionary
	state = root.get_node("BuildState")
	var rows: Array[Dictionary] = []
	var thief_wallet_rows: Array[Dictionary] = []
	var registry := BuildContentRegistry.adventure()
	for curve: Dictionary in source.curves:
		_setup(curve.primary, 3002)
		var first_effect := true
		for point: Dictionary in curve.points:
			if not point.rank_map.has(COATED): continue
			var budget: int = point.points
			if not first_effect and budget not in [36, 45]: continue
			first_effect = false
			var a: SubclassTree = registry.trees["tree." + curve.primary]
			var b: SubclassTree = registry.trees[curve.secondary] if budget >= 9 else null
			var reference := Monster.new()
			reference.id = "t3_reference"
			reference.hp = 100000000
			var dagger: Array[GearItem] = state.equipped_gear()
			var ranks := {}
			for id: String in point.rank_map:
				var saved_rank: float = point.rank_map[id]
				_check(saved_rank == floorf(saved_rank), "serialized rank has an integer value")
				ranks[id] = int(saved_rank)
			var row := {"primary": curve.primary, "allocation": curve.policy, "budget": budget,
				"ranks": ranks, "variants": {}}
			if curve.primary == "thief" and budget in [36, 45]:
				var ranked := RankedBuild.new()
				if not _check(ranked.configure(a, b, budget, ranks), "legal Thief wallet-control ranks"):
					continue
				var wallet_row := {"allocation": curve.policy, "budget": budget, "wallets": {}}
				for wallet: int in [0, 150, 500, 3500]:
					wallet_row.wallets[str(wallet)] = _measure(_resolve(ranked, dagger, [], [], wallet),
						point.adapted.bar, reference, 20000)
				thief_wallet_rows.append(wallet_row)
			for stacks: int in [2, 1]:
				var one := _coated_tree(a, stacks)
				var two := _coated_tree(b, stacks)
				var ranked := RankedBuild.new()
				if not _check(ranked.configure(one, two, budget, ranks), "legal cloned talent variant: " + ranked.last_error): continue
				var built := _resolve(ranked, dagger, [])
				var bar: Array = point.get("adapted", {}).get("bar", ["skill.stab"])
				row.variants[str(stacks)] = {"stab": _measure(built, ["skill.stab"], reference, 20000),
					"reference_bar": _measure(built, bar, reference, 20000)}
			if not _check(row.variants.has("2") and _matches(row.variants["2"].stab.trials, point.fixed.trials),
					"unmodified variant reproduces the saved fixed-bar results"): continue
			rows.append(row)
	_check(RankedBuild._talent(registry.trees["tree.shadow"], COATED).ranks[0].skill_augments[0].poison_stacks_applied == 2,
		"authored Coated Weapons resource stays at two stacks")
	var legendary := _legendary_controls(protocol) if protocol.has("earned_comparisons") else []
	_write_json(report_dir.path_join("coated_weapons_candidate.json"),
		{"source": prior, "rows": rows, "thief_wallet_controls": thief_wallet_rows,
			"legendary_controls": legendary, "resolutions": resolved_count, "errors": internal_errors})
	if internal_errors == 0: print("PASS T3 Coated Weapons one-stack sensitivity on ", rows.size(), " builds")
	quit(1 if internal_errors else 0)


func _legendary_controls(protocol: Dictionary) -> Array:
	var source: Dictionary = protocol.earned_comparisons
	if not _check(FileAccess.get_sha256(source.path) == source.sha256, "verified earned comparison artifact"): return []
	var saved := JSON.parse_string(FileAccess.get_file_as_string(source.path)) as Dictionary
	var selected := {"1006_bladedancer_optimized_c15": "hands_of_the_lightning_lord",
		"1006_assassin_ordinary_c15": "wyvern", "1003_shadow_competent_c15": "bejeweled"}
	var rows := []
	for input: Dictionary in protocol.checkpoints:
		if not selected.has(input.name): continue
		series = _new_series()
		state.reset()
		var raw := StrictSaveJson.read(FileAccess.get_file_as_string(input.path))
		if not _check(raw.error == "" and FileAccess.get_sha256(input.path) == input.sha256, "earned Legendary source unchanged"): continue
		raw.data["suspension"] = SaveSystem.SUSPENSION
		_write_json(SaveSystem.save_path, raw.data)
		if not _check(SaveSystem.load_run_result(state).status == "loaded", "load Legendary comparison source"): continue
		Policy.allocate(state, input.policy)
		var found: Array = saved.checkpoints.filter(func(row: Dictionary): return row.input == input.name)
		if not _check(found.size() == 1, "find corresponding baseline boss measurement"): continue
		var earned: Dictionary = found[0]
		var offer := Policy.choose_offer(state, input.policy)
		var boss := _find_boss(offer.offer_node, {})
		var draft := GeneratedMonsterDraft.from_dictionary(boss.generated_encounter_payload)
		if not _check(draft != null and draft.duration_ms == earned.boss.window_ms, "same comparison encounter"): continue
		var target := draft.to_monster()
		var gear: Array[GearItem] = state.equipped_gear()
		var no_proc: Array[GearItem] = gear.duplicate()
		var removed := false
		for index: int in gear.size():
			if gear[index].legendary_effect_id != selected[input.name]: continue
			var copy := gear[index].duplicate(false) as GearItem
			copy.legendary_effect_id = ""
			no_proc[index] = copy
			removed = true
		if not _check(removed, "only the requested equipped special power is disabled"): continue
		var bar: Array = earned.variants.adapted.bar
		var current := _measure(_resolve(state.ranked_build, gear, state.cathedral_blessings), bar, target, draft.duration_ms)
		_check(_matches(current.trials, earned.variants.adapted.trials), "reproduce saved earned combat")
		var without := _measure(_resolve(state.ranked_build, no_proc, state.cathedral_blessings), bar, target, draft.duration_ms)
		rows.append({"checkpoint": input.name, "effect": selected[input.name], "boss": earned.boss, "bar": bar,
			"current": current, "without_effect": without, "source_sha256": input.sha256})
		_check(FileAccess.get_sha256(input.path) == input.sha256, "saved Legendary source unchanged after test")
	_check(rows.size() == selected.size(), "all three Legendary effects compared")
	return rows


func _matches(actual: Array, expected: Array) -> bool:
	if actual.size() != expected.size(): return false
	for index: int in actual.size():
		if actual[index].won != expected[index].won: return false
		for field: String in ["seed", "dps", "net", "raw", "theft", "overkill", "victory_ms", "window_ms"]:
			if not is_equal_approx(actual[index][field], expected[index][field]): return false
	return true


func _coated_tree(original: SubclassTree, stacks: int) -> SubclassTree:
	if original == null or original.id != "tree.shadow": return original
	var clone := original.duplicate(false) as SubclassTree
	clone.talents = original.talents.duplicate()
	for index: int in clone.talents.size():
		var talent := clone.talents[index]
		if talent.id != COATED: continue
		var changed := talent.duplicate(false) as Talent
		var rank := talent.ranks[0].duplicate(false) as TalentRank
		var augment := rank.skill_augments[0].duplicate(false) as SkillAugment
		augment.poison_stacks_applied = stacks
		rank.skill_augments = [augment]
		changed.ranks = [rank]
		clone.talents[index] = changed
		break
	return clone
