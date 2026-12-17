extends "res://tests/p7_m8_contract_flat_census.gd"
## Compare saved route output before and after adoption of the tested defense ranges.

const EXPECTED := {
	10: [Vector2i(80, 120), Vector2i(90, 130), Vector2i(100, 150), Vector2i(110, 160)],
	15: [Vector2i(130, 190), Vector2i(140, 210), Vector2i(170, 230), Vector2i(180, 260)],
	25: [Vector2i(200, 275), Vector2i(220, 290), Vector2i(250, 325), Vector2i(275, 375)],
}
const BOUNDARY_LEVELS := [1, 9, 11, 14, 19, 24, 31]

var rolls: Array[Dictionary] = []
var offers := 0
var node_count := 0
var round_trips := 0


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var before_path := OS.get_environment("M8_SPECIALIST_BASELINE")
	if not _require(output.begins_with("res://reports/") and before_path.begins_with("res://reports/")
			and SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(),
			"Use the isolated generator comparison"): return
	var before_generator: Script = load(before_path)
	if not _require(before_generator != null, "Load the pre-adoption generator"): return
	for level: int in LEVELS + BOUNDARY_LEVELS:
		var seeds: Array = ROUTE_SEEDS if level in LEVELS else ROUTE_SEEDS.slice(0, 2)
		for difficulty: String in DIFFICULTIES:
			for route_seed: int in seeds:
				var settings := {"completed_contract_count": level - 1, "route_difficulty": difficulty,
					"earned_talent_points": mini(45, 6 + (level - 1) * 3)}
				var before: ContractDef = before_generator.generate(route_seed, settings)
				var after := ContractRouteGenerator.generate(route_seed, settings)
				if not _compare_offer(before, after, level, route_seed, difficulty): return
		print("Checked C", level)
	var coverage := {}
	for row: Dictionary in rolls:
		coverage["%d_%s_%s" % [row.level, row.role, row.axis]] = true
	for level: int in LEVELS:
		for role: String in ["elite", "boss"]:
			for axis: String in ["block", "absorb"]:
				if not _require(coverage.has("%d_%s_%s" % [level, role, axis]), "Cover every approved level, role and specialist"): return
	var report := FileAccess.open(output.path_join("specialist_verification.json"), FileAccess.WRITE)
	if not _require(report != null, "Write verification evidence"): return
	report.store_string(JSON.stringify({"offers": offers, "nodes": node_count, "round_trips": round_trips,
		"changed": rolls}, "\t") + "\n")
	report.close()
	print("PASS: live generator matches one-defense trials, only eligible specialists changed, committed routes survive decode")
	quit()


func _compare_offer(before: ContractDef, after: ContractDef, level: int, route_seed: int, difficulty: String) -> bool:
	var original := SaveSystem._generated_contract_to_data(before)
	var current := SaveSystem._generated_contract_to_data(after)
	if not _require(original.nodes.size() == current.nodes.size(), "Preserve route shape"): return false
	var first_change := rolls.size()
	for index in original.nodes.size():
		var node: Dictionary = original.nodes[index]
		var generated: Dictionary = current.nodes[index]
		var old_state: Dictionary = node.generated_state
		var old_payload: Dictionary = old_state.generated_encounter_payload
		var new_payload: Dictionary = generated.generated_state.generated_encounter_payload
		var role: String = old_payload.get("monster_kind", "")
		var archetypes: Array = old_payload.get("archetype_ids", [])
		var archetype: String = archetypes[0] if not archetypes.is_empty() else ""
		var axis: String = {"aegis": "block", "nullify": "absorb"}.get(archetype, "")
		var old_defenses: Dictionary = old_payload.get("defense_overrides", {})
		if level not in LEVELS or role not in ["elite", "boss"] or float(old_defenses.get(axis, 0)) <= 0:
			continue
		var band := 25 if level >= 25 else 15 if level >= 15 else 10
		var offset := (2 if role == "boss" else 0) + (1 if axis == "absorb" else 0)
		var limits: Vector2i = EXPECTED[band][offset]
		var value := float(new_payload.defense_overrides.get(axis, 0))
		if not _require(value == floorf(value) and value >= limits.x and value <= limits.y, "Match trial range for " + axis): return false
		var manual_trial := GeneratedMonsterDraft.from_dictionary(old_payload).to_monster()
		manual_trial.set(axis, value)
		var actual := GeneratedMonsterDraft.from_dictionary(new_payload).to_monster()
		for defense: String in GeneratedMonsterDraft.MONSTER_DEFENSE_FIELDS:
			if not _require(actual.get(defense) == manual_trial.get(defense), "Match the isolated trial defense " + defense): return false
		rolls.append({"level": level, "role": role, "axis": axis, "seed": route_seed, "route": difficulty,
			"node": node.id, "before": old_defenses[axis], "after": value, "range": [limits.x, limits.y]})
		old_defenses[axis] = value
		old_state.combat_preview.defense_overrides[axis] = value
		for mechanics: Array in [old_payload.selected_mechanics, old_state.combat_preview.selected_mechanics, old_state.debug_preview.selected_mechanics]:
			for entry: Dictionary in mechanics:
				if entry.id != axis: continue
				entry.value = int(value)
				entry.godot_value = value
				entry.extras.specialist_original_value = rolls.back().before
				entry.extras.specialist_range = [limits.x, limits.y]
	if not _require(current == original, "Preserve all unrelated route, reward, timer, HP and mechanic data at C%d %d %s" % [level, route_seed, difficulty]): return false
	if rolls.size() > first_change:
		var serialized := StrictSaveJson.read(JSON.stringify(current))
		var restored := SaveSystem._generated_contract_from_data(serialized.data, PackedStringArray())
		if not _require(restored != null and SaveSystem._generated_contract_to_data(restored) == serialized.data,
				"Preserve committed specialist values in the route save codec"): return false
		round_trips += 1
	offers += 1
	node_count += current.nodes.size()
	return true
