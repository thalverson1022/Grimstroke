extends SceneTree
## Select a Boarceratops macro per frozen setup, then run paired holdouts.

const Catalog = preload("res://scripts/systems/mountain_encounter_catalog.gd")
const Mountain = preload("res://scripts/systems/mountain_adventure_state.gd")
const FIXTURES := "res://data/playtest/"
const PRIMARIES := ["assassin", "bladedancer", "shadow", "thief"]
const BRACKET_POINTS := {"early": 15, "middle": 36}
const SCREEN_SEED := 83299
const TUNING := [83311, 83339, 83341, 83357]
const HOLDOUT := [83401, 83407, 83417, 83423, 83431, 83437, 83443, 83449, 83459, 83471,
	83477, 83497, 83507, 83521, 83527, 83543, 83549, 83557, 83561, 83563]
const PILOT := ["skill.venom_jab", "skill.stab", "skill.touch_of_darkness", "skill.poison_strike",
	"skill.virulent_poison", "skill.toxic_flurry"]
const BEAM_WIDTH := 2

var target: Monster
var stats: PlayerStats
var entry: Dictionary
var unlocked: Array[Skill]
var screened: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var primary := OS.get_environment("M8_BOAR_PRIMARY")
	if not _require(primary in PRIMARIES, "Set M8_BOAR_PRIMARY to one reference primary"): return
	var bracket := OS.get_environment("M8_BOAR_BRACKET")
	if bracket.is_empty(): bracket = "middle"
	if not _require(BRACKET_POINTS.has(bracket), "Set M8_BOAR_BRACKET to early or middle"): return
	var fixture := FIXTURES + bracket + "_" + primary + ".json"
	var fixture_hash := FileAccess.get_sha256(fixture)
	var registry := BuildContentRegistry.test_mode()
	var model := TrainingRoomState.new()
	model.content_registry = registry
	model.practice_save_path = PracticeSaveSystem.core_save_path
	if not _require(not fixture_hash.is_empty() and DirAccess.copy_absolute(
			ProjectSettings.globalize_path(fixture), ProjectSettings.globalize_path(model.practice_save_path)) == OK,
			"Copy frozen fixture into isolated Practice path"): return
	var loaded := PracticeSaveSystem.load_setup(model)
	if not _require(loaded.status == "loaded", str(loaded)): return
	var snapshot := _snapshot(model)
	var basic := model.rotation.duplicate()
	unlocked = model.unlocked_skills()
	stats = model.current_player_stats()
	target = _reference_boarceratops()
	entry = Mountain.round_entry()
	if not _require(model.selected_trees[0].id == "tree." + primary
			and model.earned_talent_points == BRACKET_POINTS[bracket]
			and model.equipped_gear().size() == 7 and model.configured_gold == 1637
			and model.legendary_missing_attempts == 0 and stats.derivation_error.is_empty()
			and not basic.is_empty() and target.hp == 100000 and Catalog.BASE_DURATION_MS == 60000,
			"Verify frozen " + bracket + " build and recorded Boarceratops profile"): return

	var candidates := _select_candidates(basic, primary)
	for row: Dictionary in candidates:
		var total := 0.0
		for combat_seed: int in TUNING:
			total += _resolve(row.bar, combat_seed).dps
		row.score = total / TUNING.size()
	_sort(candidates)
	var chosen: Array[Skill] = candidates[0].bar
	print(primary, " locked ", _skill_ids(chosen), " after ", screened.size(), " screens")
	var basic_trials := _holdout_trials(basic)
	var tailored_trials := _holdout_trials(chosen)
	if not _require(basic_trials.size() == HOLDOUT.size() and tailored_trials.size() == HOLDOUT.size()
			and _snapshot(model) == snapshot and FileAccess.get_sha256(fixture) == fixture_hash
			and FileAccess.get_sha256(model.practice_save_path) == fixture_hash,
			"Paired trials are valid and the frozen setup is unchanged"): return
	var report := FileAccess.open(output.path_join("boar_study.json"), FileAccess.WRITE)
	if not _require(report != null, "Write study evidence"): return
	report.store_string(JSON.stringify({
		"bracket": bracket, "talent_points": model.earned_talent_points,
		"primary": primary, "secondary": model.selected_trees[1].id,
		"fixture": fixture.get_file(), "fixture_sha256": fixture_hash, "baseline_verified": true,
		"target": {"id": "boarceratops", "hp": target.hp, "window_ms": Catalog.BASE_DURATION_MS,
			"armor": target.armor, "resistance": target.poison_resistance, "block": target.block, "absorb": target.absorb},
		"screen_seed": SCREEN_SEED, "tuning_seeds": TUNING, "holdout_seeds": HOLDOUT,
		"screened": screened.size(), "finalists": candidates.size(), "unlocked": _skill_ids(unlocked),
		"tuning_mean_dps": candidates[0].score,
		"basic": {"macro": _skill_ids(basic), "names": _skill_names(basic), "trials": basic_trials},
		"tailored": {"macro": _skill_ids(chosen), "names": _skill_names(chosen), "trials": tailored_trials},
	}, "\t") + "\n")
	report.close()
	print("PASS: 20 paired holdout seeds; exact gear, talents, wallet and basic macro preserved")
	quit()


func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error("FAILED: " + message)
		quit(1)
	return condition


func _snapshot(model: TrainingRoomState) -> Dictionary:
	var gear: Array[Dictionary] = []
	for item: GearItem in model.equipped_gear():
		gear.append(SaveSystem._gear_entry_to_data(item, 1))
	return {"gear": gear, "build": BuildSaveCodec.encode(model, model.content_registry),
		"wallet": model.configured_gold}


func _skill_ids(bar: Array[Skill]) -> Array[String]:
	var ids: Array[String] = []
	for skill: Skill in bar:
		ids.append(skill.id)
	return ids


func _skill_names(bar: Array[Skill]) -> Array[String]:
	var names: Array[String] = []
	for skill: Skill in bar:
		names.append(skill.display_name)
	return names


func _reference_boarceratops() -> Monster:
	# Preserve the historical defenses when replaying the bracket studies.
	var recorded := Catalog.monster("boarceratops")
	recorded.armor = 600
	recorded.block = 60.0
	recorded.absorb = 60.0
	return recorded


func _resolve(bar: Array[Skill], combat_seed: int, stop_on_kill: bool = false) -> CombatResolver.CombatResult:
	# Candidates are formed entirely from native, resolved unlocked skills.
	return CombatResolver.resolve_with_potions(bar, stats, target, Catalog.BASE_DURATION_MS,
		combat_seed, false, [], stop_on_kill, entry)


func _screen(bar: Array[Skill]) -> Dictionary:
	var key := ",".join(_skill_ids(bar))
	if not screened.has(key):
		var result := _resolve(bar, SCREEN_SEED)
		assert(result.is_valid, "Invalid screening resolve for " + key)
		screened[key] = {"key": key, "bar": bar, "score": result.dps}
	return screened[key]


func _sort(rows: Array[Dictionary]) -> void:
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.key < b.key if a.score == b.score else a.score > b.score)


func _select_candidates(basic: Array[Skill], primary: String) -> Array[Dictionary]:
	var shortlist: Dictionary = {}
	var original := _screen(basic)
	shortlist[original.key] = original
	if primary == "assassin":
		var pilot: Array[Skill] = []
		for id: String in PILOT:
			for skill: Skill in unlocked:
				if skill.id == id: pilot.append(skill)
		if pilot.size() == PILOT.size():
			var prior := _screen(pilot)
			shortlist[prior.key] = prior
	var parents: Array = [[] as Array[Skill]]
	for length in range(1, BuildResolver.MAX_ROTATION_SIZE + 1):
		var generation: Dictionary = {}
		for parent: Array[Skill] in parents:
			var positions := [parent.size()] if length <= 2 else [0, parent.size()]
			for skill: Skill in unlocked:
				for position: int in positions:
					var bar := parent.duplicate()
					bar.insert(position, skill)
					var row := _screen(bar)
					generation[row.key] = row
		var ranked: Array[Dictionary] = []
		ranked.assign(generation.values())
		_sort(ranked)
		var keep := unlocked.size() if length == 1 else BEAM_WIDTH
		parents.clear()
		for row: Dictionary in ranked.slice(0, keep):
			parents.append(row.bar)
		for row: Dictionary in ranked.slice(0, BEAM_WIDTH):
			shortlist[row.key] = row
		print(primary, " length ", length, ": ", screened.size(), " screens")
	var finalists: Array[Dictionary] = []
	for row: Dictionary in shortlist.values():
		finalists.append(row.duplicate())
	return finalists


func _holdout_trials(bar: Array[Skill]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for combat_seed: int in HOLDOUT:
		var full := _resolve(bar, combat_seed)
		var live := _resolve(bar, combat_seed, true)
		if not full.is_valid or not live.is_valid or live.is_win != (full.total_health_loss() >= target.hp):
			return []
		rows.append({"seed": combat_seed, "dps": full.dps, "damage": full.total_health_loss(),
			"clear_ms": live.victory_time_ms if live.is_win else null})
	return rows
