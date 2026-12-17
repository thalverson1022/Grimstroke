extends "res://tests/p7_m8_reference_boar_probe.gd"
## Replay the locked Middle macros and inspect native overkill and Thief damage.


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(FIXTURES + "boarceratops_macros.json"))
	if not _require(parsed.error.is_empty() and parsed.data is Dictionary, "Read the saved Middle study"): return
	var study: Dictionary = parsed.data
	target = _reference_boarceratops()
	entry = Mountain.round_entry()
	if not _require(target.hp == study.target.hp and Catalog.BASE_DURATION_MS == study.target.window_ms
			and study.holdout_seeds == HOLDOUT, "Use the original profile and seeds"): return
	var cases := {}
	var compare_block := OS.get_environment("M8_BOAR_FINDERS_KEEPERS") == "1"
	var sweep_defenses := OS.get_environment("M8_BOAR_FLAT_DEFENSE") == "1"
	var primaries := ["thief"] if compare_block else PRIMARIES
	for primary: String in primaries:
		var profile: Dictionary = study.profiles[primary]
		var path := FIXTURES + str(profile.fixture)
		var model := TrainingRoomState.new()
		model.content_registry = BuildContentRegistry.test_mode()
		model.practice_save_path = PracticeSaveSystem.core_save_path
		if not _require(DirAccess.copy_absolute(ProjectSettings.globalize_path(path),
				ProjectSettings.globalize_path(model.practice_save_path)) == OK
				and profile.fixture_sha256 == FileAccess.get_sha256(model.practice_save_path),
				"Restore the exact frozen fixture"): return
		if not _require(PracticeSaveSystem.load_setup(model).status == "loaded", "Load " + primary): return
		var snapshot := _snapshot(model)
		unlocked = model.unlocked_skills()
		var bar: Array[Skill] = []
		for id: String in profile.tailored_macro:
			for skill: Skill in unlocked:
				if skill.id == id:
					bar.append(skill)
					break
		if not _require(_skill_ids(bar) == profile.tailored_macro and _skill_ids(model.rotation) == profile.basic_macro,
				"Replay saved macros for " + primary): return
		stats = model.current_player_stats()
		if sweep_defenses:
			cases[primary] = _sweep_defenses(model.rotation, bar)
			if not _require(not cases[primary].is_empty() and _snapshot(model) == snapshot
					and FileAccess.get_sha256(path) == profile.fixture_sha256,
					"Complete defense sweep with the frozen build intact"): return
			print("Swept defenses for ", primary)
			continue
		var tailored := _replay(bar)
		if not _require(tailored.size() == HOLDOUT.size() and _snapshot(model) == snapshot,
				"Replay completed with the frozen build intact"): return
		cases[primary] = {"tailored": tailored}
		if compare_block:
			if not _require(stats.finders_keepers_rank == 2 and target.block == 60 and target.absorb == 60,
					"Verify Finders Keepers rank and boss defenses"): return
			cases[primary].merge({"basic": _replay(model.rotation), "basic_window": _replay(model.rotation, false),
				"tailored_window": _replay(bar, false)})
			# Change only the resolved passive. Keep the saved allocation and kit intact.
			stats.finders_keepers_rank = 0
			cases[primary].merge({"without_basic": _replay(model.rotation), "without_tailored": _replay(bar),
				"without_basic_window": _replay(model.rotation, false), "without_tailored_window": _replay(bar, false)})
			for group: String in cases[primary]:
				var expected_block := 60.0 if group.begins_with("without_") else 0.0
				var rows: Array = cases[primary][group]
				if not _require(rows.size() == HOLDOUT.size(), "Complete all paired seeds"): return
				for row: Dictionary in rows:
					if not _require(row.starting_block == expected_block and row.starting_absorb == 60.0,
							"Only Block changes in the counterfactual"): return
			if not _require(_snapshot(model) == snapshot and FileAccess.get_sha256(path) == profile.fixture_sha256,
					"Frozen setup remains intact"): return
		elif primary == "thief":
			var basic := _replay(model.rotation)
			model.set_practice_gold(0)
			stats = model.current_player_stats()
			var zero_tailored := _replay(bar)
			var zero_basic := _replay(model.rotation)
			model.set_practice_gold(1637)
			if not _require(_snapshot(model) == snapshot and basic.size() == HOLDOUT.size()
					and zero_tailored.size() == HOLDOUT.size() and zero_basic.size() == HOLDOUT.size(),
					"Isolate starting-gold sensitivity and restore the baseline"): return
			cases[primary].merge({"basic": basic, "zero_tailored": zero_tailored, "zero_basic": zero_basic})
		print("Replayed ", primary)
	var filename := "finders_keepers.json" if compare_block else "boar_margins.json"
	if sweep_defenses: filename = "flat_defense.json"
	var report := FileAccess.open(output.path_join(filename), FileAccess.WRITE)
	if not _require(report != null, "Write replay report"): return
	report.store_string(JSON.stringify(cases, "\t") + "\n")
	report.close()
	print("PASS: original 20 seeds and frozen macros replayed for ", ", ".join(primaries))
	quit()


func _sweep_defenses(basic: Array[Skill], tailored: Array[Skill]) -> Dictionary:
	var rows := {}
	var live_block := target.block
	var live_absorb := target.absorb
	var live_rank := stats.finders_keepers_rank
	var profiles := [[0, 0], [0, 60], [60, 0], [60, 60], [120, 60], [1000, 60]]
	var ranks := [2, 0] if live_rank == 2 else [live_rank]
	for rank: int in ranks:
		stats.finders_keepers_rank = rank
		for profile: Array in profiles:
			target.block = profile[0]
			target.absorb = profile[1]
			var key := "%d_block_%d_absorb_rank_%d" % [target.block, target.absorb, rank]
			rows[key] = {}
			for group: String in ["basic", "tailored"]:
				var bar: Array[Skill] = basic if group == "basic" else tailored
				var trials: Array[Dictionary] = []
				for combat_seed: int in HOLDOUT:
					var result := _resolve(bar, combat_seed)
					var expected_block := target.block * (1.0 - 0.5 * rank)
					if not result.is_valid or result.defense_debuffs.starting_block != expected_block \
							or result.defense_debuffs.starting_absorb != target.absorb:
						return {}
					trials.append({"seed": combat_seed, "dps": result.dps, "damage": result.total_health_loss(),
						"effective_starting_block": result.defense_debuffs.starting_block})
				rows[key][group] = trials
	stats.finders_keepers_rank = live_rank
	target.block = live_block
	target.absorb = live_absorb
	return rows


func _replay(bar: Array[Skill], stop_on_kill: bool = true) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for combat_seed: int in HOLDOUT:
		var result := _resolve(bar, combat_seed, stop_on_kill)
		if not result.is_valid: return []
		var sources := {}
		var big_score_bonus := 0.0
		for event: CombatResolver.CastEvent in result.cast_events:
			for source: Dictionary in event.damage_contributions:
				var id: String = source.skill_id
				sources[id] = sources.get(id, 0.0) + source.damage
			if event.skill != null and event.skill.id == "skill.big_score":
				big_score_bonus = maxf(big_score_bonus, event.stat_snapshot.get("stolen_gold_base_damage", 0.0))
		rows.append({"seed": combat_seed, "overkill": result.overkill_damage,
			"clear_ms": result.victory_time_ms if stop_on_kill and result.is_win else null,
			"damage": result.total_health_loss(), "dps": result.dps,
			"starting_block": result.defense_debuffs.starting_block, "starting_absorb": result.defense_debuffs.starting_absorb,
			"gold_stolen": result.gold_stolen, "direct_sources": sources, "big_score_max_theft_bonus": big_score_bonus})
	return rows
