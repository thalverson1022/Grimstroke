extends "res://tests/p7_m8_reference_boar_probe.gd"
## Compare controlled offering pairs without changing the live maximum HP.

const OFFERINGS = preload("res://scripts/systems/finale_offering_catalog.gd")
const FINALE := "finale"
const ROUND_HP := [192000, 240000, 240000]
const CALIBRATION := [83311, 83339]
const EVALUATION := [91121, 91127, 91129, 91139, 91141]
const ARMS := ["favorable", "punishing"]
const PATHS := {
	"favorable": ["favorable", "favorable", "favorable"],
	"punishing": ["punishing", "punishing", "punishing"],
	"punishing_from_two": ["favorable", "punishing", "punishing"],
	"punishing_in_three": ["favorable", "favorable", "punishing"],
}

var model: TrainingRoomState
var mirror_id := ""
var mirror_name := ""


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var primary := OS.get_environment("M8_FINALE_PRIMARY")
	if not _require(primary in PRIMARIES, "Select a Middle primary"): return
	var fixture := FIXTURES + "middle_" + primary + ".json"
	var fixture_hash := FileAccess.get_sha256(fixture)
	model = TrainingRoomState.new()
	model.content_registry = BuildContentRegistry.test_mode()
	model.practice_save_path = PracticeSaveSystem.core_save_path
	if not _require(not fixture_hash.is_empty() and DirAccess.copy_absolute(
			ProjectSettings.globalize_path(fixture), ProjectSettings.globalize_path(model.practice_save_path)) == OK,
			"Copy the frozen Practice fixture"): return
	var loaded := PracticeSaveSystem.load_setup(model)
	if not _require(loaded.status == "loaded" and model.earned_talent_points == 36
			and model.equipped_gear().size() == 7 and model.configured_gold == 1637 and model.gold == model.configured_gold
			and model.selected_trees[0].id == "tree." + primary, "Load the exact Middle build"): return
	var archive := StrictSaveJson.read(FileAccess.get_file_as_string(OS.get_environment("M8_FINALE_MACRO_ARCHIVE")))
	var basic := model.rotation.duplicate()
	if not _require(archive.error.is_empty() and archive.data.fixture_sha256 == fixture_hash
			and archive.data.basic == _skill_names(basic) and archive.data.seeds == EVALUATION,
			"Use the archived macros and combat seeds"): return
	var tuned: Array[Skill] = []
	var available := model.unlocked_skills()
	for skill_name: String in archive.data.tuned:
		var matches := available.filter(func(skill: Skill) -> bool: return skill.display_name == skill_name)
		if not _require(matches.size() == 1, "Restore " + skill_name): return
		tuned.append(matches[0])
	if not _require(not basic.is_empty() and not tuned.is_empty() and model.select_mountain_encounter(FINALE),
			"Open native finale Practice"): return
	var snapshot := _snapshot(model)
	var original_entry := model.mountain_entry.duplicate(true)
	var eligible := Mountain.OFFERINGS.duplicate()
	eligible.erase("glowing_mushroom")
	var owned := model.mountain_mirror_items()
	if owned.is_empty():
		eligible.erase(Mountain.MIRROR)
	else:
		mirror_id = owned[0].instance_id
		mirror_name = owned[0].display_name

	var styles := {}
	var macros := {"basic": basic, "tuned": tuned}
	var pair_archive := OS.get_environment("M8_FINALE_PAIR_ARCHIVE")
	var recorded_pairs := {}
	if not pair_archive.is_empty():
		var recorded := StrictSaveJson.read(FileAccess.get_file_as_string(pair_archive))
		if not _require(recorded.error.is_empty() and recorded.data.fixture_sha256 == fixture_hash
				and recorded.data.calibration == CALIBRATION, "Reuse the same calibrated pairs"): return
		recorded_pairs = recorded.data.styles
	for style: String in macros:
		var bar: Array[Skill] = macros[style]
		var pairs: Array[Dictionary] = []
		if recorded_pairs.has(style):
			if not _require(recorded_pairs[style].ids == _skill_ids(bar), "Reuse the same macro"): return
			pairs.assign(recorded_pairs[style].pairs)
		else:
			pairs = _calibrate(bar, eligible)
		var trials: Array[Dictionary] = []
		for path: String in PATHS:
			for seed_value: int in EVALUATION:
				var selected: Array = []
				var signature := {}
				var rounds: Array[Dictionary] = []
				var reached := true
				for pair: Dictionary in pairs:
					selected.append(pair[PATHS[path][selected.size()]])
					var outcome := _fight(bar, selected, signature, seed_value)
					outcome["reached"] = reached
					rounds.append(outcome)
					signature = outcome.signature
					reached = reached and outcome.win
				trials.append({"arm": path, "seed": seed_value, "rounds": rounds})
		styles[style] = {"macro": _skill_names(bar), "ids": _skill_ids(bar), "pairs": pairs, "trials": trials}
		print(primary, " ", style, " replayed")
	model.mountain_entry = original_entry
	if not _require(_snapshot(model) == snapshot and FileAccess.get_sha256(fixture) == fixture_hash
			and FileAccess.get_sha256(model.practice_save_path) == fixture_hash, "Keep fixture, gear, ranks and saved macro fixed"): return
	var report := FileAccess.open(output.path_join("middle_finale.json"), FileAccess.WRITE)
	if not _require(report != null, "Write finale report"): return
	report.store_string(JSON.stringify({"primary": primary, "secondary": model.selected_trees[1].id,
		"fixture_sha256": fixture_hash, "points": model.earned_talent_points, "mirror_item": mirror_name,
		"offering_names": OFFERINGS.NAMES, "calibration": CALIBRATION, "seeds": EVALUATION, "styles": styles}, "\t"))
	report.close()
	print("PASS: Middle finale offering comparison")
	quit()


func _calibrate(bar: Array[Skill], eligible: Array) -> Array[Dictionary]:
	var pool := eligible.duplicate()
	pool.sort()
	var pairs: Array[Dictionary] = []
	var histories := {"favorable": [], "punishing": []}
	var signatures := {"favorable": [{}, {}], "punishing": [{}, {}]}
	for round_number in range(1, 4):
		var rankings: Array[Dictionary] = []
		for offering: String in pool:
			var score := 0.0
			var outcomes := {}
			for arm: String in ARMS:
				outcomes[arm] = []
				for index in CALIBRATION.size():
					var fight := _fight(bar, histories[arm] + [offering], signatures[arm][index], CALIBRATION[index])
					outcomes[arm].append(fight.signature)
					score += (2.0 - float(fight.clear_ms) / 60000.0 if fight.win else fight.damage / float(fight.hp))
				if round_number == 1:
					outcomes["punishing"] = outcomes[arm].duplicate(true)
					break
			rankings.append({"id": offering, "score": score, "signatures": outcomes})
		rankings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id if a.score == b.score else a.score > b.score)
		var favorable: Dictionary = rankings.front()
		var punishing: Dictionary = rankings.back()
		pairs.append({"round": round_number, "favorable": favorable.id, "punishing": punishing.id,
			"calibration_scores": rankings.map(func(row: Dictionary) -> Array: return [row.id, row.score])})
		histories.favorable.append(favorable.id)
		histories.punishing.append(punishing.id)
		signatures.favorable = favorable.signatures.favorable
		signatures.punishing = punishing.signatures.punishing
		pool.erase(favorable.id)
		pool.erase(punishing.id)
	return pairs


func _fight(bar: Array[Skill], selections: Array, incoming: Dictionary, seed_value: int) -> Dictionary:
	var round_number := selections.size()
	var round_context := Mountain.round_entry(round_number)
	round_context.selected_offerings = selections.duplicate()
	round_context.entry_signature = incoming.duplicate(true)
	if Mountain.MIRROR in selections:
		round_context.mirror_instance_id = mirror_id
	round_context.mirror_eligible_at_reveal = not mirror_id.is_empty()
	model.mountain_entry = round_context
	var foe := model.encounter_target()
	var duration := model.encounter_duration_ms()
	var prepared := BuildResolver.resolve_rotation(bar, model.unlocked_skills())
	var outcome := CombatResolver.resolve_with_potions(prepared, model.current_player_stats(), foe,
		duration, seed_value, false, [], true, round_context)
	assert(outcome.is_valid and duration == 60000 and foe.hp == ROUND_HP[round_number - 1])
	assert(Mountain.result_signature_valid(outcome.mountain_signature, FINALE, round_context))
	return {"hp": foe.hp, "win": outcome.is_win, "clear_ms": outcome.victory_time_ms if outcome.is_win else null,
		"damage": outcome.total_health_loss(), "healing": outcome.enemy_healing, "resolved_macro": _skill_ids(prepared),
		"signature": outcome.mountain_signature}
