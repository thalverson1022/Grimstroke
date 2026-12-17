extends "res://tests/p7_m8_boar_gate_hp_probe.gd"
## Compare the fork and isolate Gormac's physical and elemental tuning levers.

const FORK_SEEDS := [83401, 83407, 83417, 83423, 83431, 83437, 83443, 83449, 83459, 83471, 83477, 83497]
const VARIANTS := {
	"live": {}, "more_block": {"block": 220.0}, "more_crit_negation": {"crit_negation": 0.55},
	"less_resistance": {"poison_resistance": 0.25},
	"crit_and_resistance": {"crit_negation": 0.55, "poison_resistance": 0.25},
}
const LOWER_REQUIREMENTS := {
	"hp_134750": {"hp": 134750}, "hp_124750": {"hp": 124750},
	"absorb_15": {"absorb": 15.0}, "hp_124750_absorb_15": {"hp": 124750, "absorb": 15.0},
}
const EZMERELDA_VARIANTS := {
	"live": {}, "hp_139750": {"hp": 139750}, "hp_132750": {"hp": 132750},
	"armor_60": {"armor": 60}, "hp_139750_armor_60": {"hp": 139750, "armor": 60},
	"cleanse_14": {"cleanse_threshold": 14}, "keep_shred": {},
}


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(output.begins_with("res://reports/") and SaveSystem.save_path != SaveSystem.SAVE_PATH
			and Phase7AdventureBoundary.paths_valid() and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var source := OS.get_environment("M8_BOAR_GATE_SOURCE")
	if not _require(source.begins_with("res://reports/"), "Read a staged earned checkpoint"): return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var prior := StrictSaveJson.read(FileAccess.get_file_as_string(FIXTURES + "boarceratops_macros.json"))
	if not _require(parsed.error.is_empty() and prior.error.is_empty(), "Read the source and macro references"): return
	var source_hash := FileAccess.get_sha256(source)
	parsed.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage the earned checkpoint"): return
	save.store_string(JSON.stringify(parsed.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(), "Restore earned pre-C10 state"): return
	JourneyPolicy.allocate(state, "optimized")
	var snapshot := SaveSystem._serialize(state)
	var completed: int = state.completed_contract_count
	var points: int = state.earned_talent_points
	if not _require(completed in [8, 9] and points == 6 + 3 * completed and state.ranked_build.points_spent() == points,
			"Verify the exact earned point budget"): return
	var primary: String = state.selected_trees[0].id.get_slice(".", 1)
	var base := _setup(state, {})
	var library := _road_library(base, prior.data.profiles[primary].tailored_macro)
	var study_ezmerelda := OS.get_environment("M8_EZMERELDA_STUDY") == "1"
	var gormac := Catalog.monster("gormac")
	if not study_ezmerelda:
		# Keep the recorded Gormac study comparable after its live update.
		gormac.hp = 150000
		gormac.armor = 1200
		gormac.block = 90.0
	var ezmerelda := Catalog.monster("ezmerelda")
	# Keep the original comparison's defenses after the later Ezmerelda updates.
	ezmerelda.hp = 150000
	ezmerelda.armor = 100
	ezmerelda.absorb = 100.0
	var expected := [134750, 1750, 150.0] if study_ezmerelda else [150000, 1200, 90.0]
	if not _require([gormac.hp, gormac.armor, gormac.block] == expected and gormac.absorb == 40.0
			and gormac.poison_resistance == 0.35 and gormac.crit_negation == 0.4 and gormac.dodge_chance == 0.15
			and ezmerelda.hp == 150000 and ezmerelda.armor == 100 and ezmerelda.block == 20.0 and ezmerelda.absorb == 100.0
			and ezmerelda.poison_resistance == 0.8 and ezmerelda.suppress == 1.0 and ezmerelda.cleanse_threshold == 10
			and Catalog.BASE_DURATION_MS == 60000, "Match the intended fork profiles"): return
	var own := _choose_road_macro(library, base.stats, gormac)
	var fork := _choose_road_macro(library, base.stats, ezmerelda)
	var options: Array[Dictionary] = []
	for choice: Dictionary in _available_preparations(state, false):
		if choice.proof.rarity != "Epic": options.append(choice)
	var common := _choose_road_potion(options, own, gormac)
	var ez_common := _choose_road_potion(options, fork, ezmerelda)
	var lower_requirements := OS.get_environment("M8_GORMAC_LOWER_REQUIREMENTS") == "1"
	var variants := LOWER_REQUIREMENTS if lower_requirements else VARIANTS
	if study_ezmerelda: variants = EZMERELDA_VARIANTS
	var results := {}
	for label: String in variants:
		var candidate := (ezmerelda if study_ezmerelda else gormac).duplicate() as Monster
		for field: String in variants[label]: candidate.set(field, variants[label][field])
		var stats: PlayerStats = base.stats
		if label == "keep_shred": stats = _with_cleanse_shred_immunity(stats)
		var trials := {"none": _fork_trials(fork if study_ezmerelda else own, stats, candidate, [])}
		var potion := ez_common if study_ezmerelda else common
		if not potion.is_empty() and (lower_requirements or label in ["live", "crit_and_resistance", "hp_139750", "hp_139750_armor_60"]):
			trials.common = _fork_trials(potion.macro, potion.stats, candidate, potion.potions)
		results[label] = trials
	if study_ezmerelda:
		results.gormac_live = {"none": _fork_trials(own, base.stats, gormac, [])}
		if not common.is_empty(): results.gormac_live.common = _fork_trials(common.macro, common.stats, gormac, common.potions)
	elif not lower_requirements:
		results.ezmerelda = {"none": _fork_trials(fork, base.stats, ezmerelda, [])}
		if not ez_common.is_empty(): results.ezmerelda.common = _fork_trials(ez_common.macro, ez_common.stats, ezmerelda, ez_common.potions)
	for profile: String in results:
		for arm: String in results[profile]:
			if not _require(results[profile][arm].size() == FORK_SEEDS.size(), "Complete native paired fights"): return
	if not _require(SaveSystem._serialize(state) == snapshot and FileAccess.get_sha256(source) == source_hash, "Freeze the earned setup"): return
	var report := FileAccess.open(output.path_join("gormac.json"), FileAccess.WRITE)
	if not _require(report != null, "Write paired fork evidence"): return
	report.store_string(JSON.stringify({"source_sha256": source_hash, "primary": primary,
		"secondary": state.selected_trees[1].id, "points": points, "completed": completed, "wallet": state.gold,
		"seeds": FORK_SEEDS, "calibration": ROAD_CALIBRATION, "gormac_macro": _skill_names(own), "ezmerelda_macro": _skill_names(fork),
		"armor_bypass": base.stats.special_effects.get("ignore_armor_no_shred", false),
		"shred_cleanse_immune": base.stats.shred_cleanse_immune,
		"conversion": base.stats.special_effects.get("damage_conversion", {}),
		"gormac_potion": common.get("proof", {}), "ezmerelda_potion": ez_common.get("proof", {}),
		"variants": variants, "results": results, "study": "ezmerelda" if study_ezmerelda else "gormac"}, "\t") + "\n")
	report.close()
	print("PASS: paired live fork and isolated Gormac defense trials")
	quit()


func _with_cleanse_shred_immunity(player: PlayerStats) -> PlayerStats:
	var copy := player.duplicate(true) as PlayerStats
	copy.shred_cleanse_immune = true
	if player.derivation_base != null:
		copy.derivation_base = player.derivation_base.duplicate(true)
		copy.derivation_base.shred_cleanse_immune = true
	return copy


func _fork_trials(bar: Array[Skill], stats: PlayerStats, foe: Monster, potions: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for seed_value: int in FORK_SEEDS:
		var result := CombatResolver.resolve_with_potions(bar, stats, foe, Catalog.BASE_DURATION_MS,
			seed_value, false, potions, true, Mountain.round_entry())
		if not result.is_valid: return []
		var tick_damage := 0.0
		var triggers := 0
		var skips := 0
		var stuns := 0
		var cleanses := 0
		var removed := {"poison": 0, "shred": 0, "decay": 0}
		for tick: CombatResolver.TickEvent in result.tick_events:
			tick_damage += tick.damage
		for event: CombatResolver.CastEvent in result.cast_events:
			triggers += int(event.interrupt_triggered)
			skips += int(event.interrupt_skipped)
			stuns += int(event.stun_duration_ms > 0)
			cleanses += int(event.cleanse_triggered)
			for transaction: Dictionary in event.status_transactions:
				if transaction.reason == "cleansed" and removed.has(transaction.status):
					removed[transaction.status] += int(transaction.removed)
		rows.append({"seed": seed_value, "win": result.is_win,
			"clear_ms": result.victory_time_ms if result.is_win else null, "damage": result.total_health_loss(),
			"poison_tick_damage": tick_damage, "interrupts": triggers, "skips": skips, "stuns": stuns,
			"cleanses": cleanses, "cleansed_stacks": removed})
	return rows
