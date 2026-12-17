extends "res://tests/p7_m8_flat_gate_verify.gd"
## Compare the approved flat defenses and candidate HP with exact earned departures.

const HP_PROFILES := {"prior": [100000, 60], "hp_only": [118750, 60],
	"live": [100000, 220], "higher_hp": [118750, 220]}
const ROAD_CALIBRATION := [83311, 83339, 83341, 83357]


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if not _require(output.begins_with("res://reports/") and SaveSystem.save_path != SaveSystem.SAVE_PATH
			and Phase7AdventureBoundary.paths_valid() and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var source := OS.get_environment("M8_BOAR_GATE_SOURCE")
	if not _require(source.begins_with("res://reports/"), "Restore archived earned data in isolation"): return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var prior := StrictSaveJson.read(FileAccess.get_file_as_string(FIXTURES + "boarceratops_macros.json"))
	if not _require(parsed.error.is_empty() and prior.error.is_empty(), "Read exact source and prior study"): return
	var source_hash := FileAccess.get_sha256(source)
	parsed.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage archived Adventure"): return
	save.store_string(JSON.stringify(parsed.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(), "Load earned town checkpoint"): return
	var allocated := JourneyPolicy.allocate(state, "optimized")
	var completed: int = state.completed_contract_count
	var points: int = state.earned_talent_points
	if not _require(completed in [8, 9] and points == 6 + 3 * completed and state.ranked_build.points_spent() == points,
			"Verify exact 30- or 33-point departure"): return
	var snapshot := SaveSystem._serialize(state)
	var primary: String = state.selected_trees[0].id.get_slice(".", 1)
	var base := _setup(state, {})
	var live := Catalog.monster("boarceratops")
	live.armor = 600
	if not _require(live.hp == 100000 and live.block == 220.0 and live.absorb == 220.0 and live.armor == 600
			and is_equal_approx(live.poison_resistance, 9.0 / 14.0) and Catalog.BASE_DURATION_MS == 60000,
			"Read the recorded Road profile for the HP trial"): return
	var library := _road_library(base, prior.data.profiles[primary].tailored_macro)
	var macro := _choose_road_macro(library, base.stats, live)
	var available := _available_preparations(state, false)
	var common: Array[Dictionary] = []
	var epic: Array[Dictionary] = []
	for option: Dictionary in available:
		if option.proof.rarity == "Epic":
			epic.append(option)
		else:
			common.append(option)
	var treatments := {"none": {"macro": macro, "stats": base.stats, "potions": [], "proof": {}}}
	for name: String in ["common", "epic"]:
		var pick := _choose_road_potion(common if name == "common" else epic, macro, live)
		if not pick.is_empty(): treatments[name] = pick
	var profiles := {}
	for name: String in HP_PROFILES:
		var numbers: Array = HP_PROFILES[name]
		var foe := live.duplicate() as Monster
		foe.hp = numbers[0]
		foe.block = numbers[1]
		foe.absorb = numbers[1]
		var outcomes := {}
		for group: String in treatments:
			var treatment: Dictionary = treatments[group]
			var rows := _road_heldout(treatment, foe)
			if not _require(rows.size() == HOLDOUT.size(), "Finish paired Road outcomes for " + name): return
			outcomes[group] = rows
		profiles[name] = {"hp": foe.hp, "block": foe.block, "absorb": foe.absorb, "outcomes": outcomes}
	if not _require(SaveSystem._serialize(state) == snapshot and FileAccess.get_sha256(source) == source_hash,
			"Keep the earned checkpoint, stats and gear fixed"): return
	var report := FileAccess.open(output.path_join("boar_gate.json"), FileAccess.WRITE)
	if not _require(report != null, "Write paired HP and defense results"): return
	var receipts := {}
	for group: String in treatments: receipts[group] = treatments[group].proof
	report.store_string(JSON.stringify({"source_sha256": source_hash, "primary": primary,
		"secondary": state.selected_trees[1].id, "completed": completed, "points": points, "gold": state.gold,
		"equipped": base.gear, "earned_points_allocated": allocated, "calibration": ROAD_CALIBRATION,
		"holdout": HOLDOUT, "macro": _skill_names(macro), "macro_ids": _skill_ids(macro),
		"receipts": receipts, "profiles": profiles}, "\t") + "\n")
	report.close()
	print("PASS: earned Road gate profile pairs completed")
	quit()


func _road_library(base: Dictionary, ids: Array) -> Array[Array]:
	var library: Array[Array] = [base.bar]
	var prior := _from_ids(ids, base.skills)
	if not prior.is_empty(): library.append(prior)
	for skill: Skill in base.skills:
		if skill.id not in SEARCH_SKILLS: continue
		if skill.category == Skill.Category.ATTACK: library.append([skill] as Array[Skill])
		if not prior.is_empty():
			var bar := prior.duplicate()
			bar[-1] = skill
			library.append(bar)
			var first := prior.duplicate()
			first[0] = skill
			library.append(first)
	return library


func _choose_road_macro(library: Array[Array], stats: PlayerStats, foe: Monster) -> Array[Skill]:
	var best: Array[Skill] = []
	var score := -INF
	var seen := {}
	for candidate: Array[Skill] in library:
		var key := ",".join(_skill_ids(candidate))
		if seen.has(key): continue
		seen[key] = true
		var amount := _road_calibration(candidate, stats, foe, [])
		if amount > score:
			best = candidate
			score = amount
	return best


func _choose_road_potion(options: Array[Dictionary], macro: Array[Skill], foe: Monster) -> Dictionary:
	var best := {}
	var score := -INF
	for option: Dictionary in options:
		var legal := _from_ids(_skill_ids(macro), option.skills)
		if legal.size() != macro.size(): continue
		var amount := _road_calibration(legal, option.stats, foe, option.potions)
		if amount > score:
			best = {"macro": legal, "stats": option.stats, "potions": option.potions, "proof": option.proof}
			score = amount
	return best


func _road_calibration(bar: Array[Skill], stats: PlayerStats, foe: Monster, potions: Array) -> float:
	var damage := 0.0
	for seed_value: int in ROAD_CALIBRATION:
		var fight := CombatResolver.resolve_with_potions(bar, stats, foe, Catalog.BASE_DURATION_MS, seed_value,
			false, potions, false, Mountain.round_entry())
		assert(fight.is_valid, "Valid Road calibration")
		damage += fight.total_health_loss()
	return damage


func _road_heldout(treatment: Dictionary, foe: Monster) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for seed_value: int in HOLDOUT:
		var fight := CombatResolver.resolve_with_potions(treatment.macro, treatment.stats, foe, Catalog.BASE_DURATION_MS,
			seed_value, false, treatment.potions, true, Mountain.round_entry())
		if not fight.is_valid: return []
		rows.append({"seed": seed_value, "win": fight.is_win, "damage": fight.total_health_loss(),
			"clear_ms": fight.victory_time_ms if fight.is_win else null})
	return rows
