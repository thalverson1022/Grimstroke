extends "res://tests/p7_m8_reference_boar_probe.gd"
## Change one generated flat defense in memory and test native counterplay.

const Potions = preload("res://scripts/systems/potion_catalog.gd")
const CALIBRATION := [83311, 83339]
const EVALUATION := [83401, 83407, 83417, 83423, 83431, 83437, 83443, 83449]
const SEARCH_SKILLS := ["skill.venom_jab", "skill.poison_strike", "skill.stab", "skill.heavy_slash",
	"skill.quick_cut", "skill.rending_thrust", "skill.toxic_flurry", "skill.killers_mark",
	"skill.touch_of_darkness", "skill.beguiling_presence", "skill.virulent_poison", "skill.dance_of_death"]


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not _require(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid()
			and output.begins_with("res://reports/") and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var plan_path := OS.get_environment("M8_CONTRACT_COUNTERPLAY_PLAN")
	if not _require(plan_path.begins_with("res://reports/"), "Use the isolated census selection plan"): return
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(plan_path))
	if not _require(parsed.error.is_empty() and parsed.data is Dictionary, "Read the selected contract fights"): return
	var plan: Dictionary = parsed.data
	var band := OS.get_environment("M8_CONTRACT_BAND")
	var primary := OS.get_environment("M8_BOAR_PRIMARY")
	if not _require(plan.bands.has(band) and primary in ["assassin", "bladedancer", "shadow"], "Select a non-Thief reference and contract band"): return
	var bracket: String = plan.bands[band].bracket
	var path := FIXTURES + bracket + "_" + primary + ".json"
	var fixture_hash := FileAccess.get_sha256(path)
	var model := TrainingRoomState.new()
	model.content_registry = BuildContentRegistry.test_mode()
	model.practice_save_path = PracticeSaveSystem.core_save_path
	if not _require(not fixture_hash.is_empty() and DirAccess.copy_absolute(ProjectSettings.globalize_path(path),
			ProjectSettings.globalize_path(model.practice_save_path)) == OK and
			fixture_hash == FileAccess.get_sha256(model.practice_save_path), "Copy the frozen fixture"): return
	if not _require(PracticeSaveSystem.load_setup(model).status == "loaded", "Load the frozen fixture"): return
	var snapshot := _snapshot(model)
	if not _require(model.selected_trees[0].id == "tree." + primary and model.selected_trees[1].id != "tree.thief"
			and model.earned_talent_points == (36 if bracket == "middle" else 45)
			and model.configured_gold == 1637 and model.equipped_gear().size() == 7,
			"Verify fixed non-Thief trees, gear, talents and starting gold"): return
	var macro_bracket := "middle" if bracket == "middle" else "late"
	var library := _macro_library(model, plan.macros[macro_bracket + "_" + primary])
	var rows := {}
	for selected: Dictionary in plan.bands[band].cases:
		rows[selected.id] = _case(model, selected, library)
		if not _require(not rows[selected.id].is_empty() and _snapshot(model) == snapshot,
				"Validate paired fights and restore frozen gear"): return
		print(band, " ", primary, " finished ", selected.id)
	if not _require(FileAccess.get_sha256(path) == fixture_hash and FileAccess.get_sha256(model.practice_save_path) == fixture_hash,
			"Frozen saved setup remains intact"): return
	var report := FileAccess.open(output.path_join("counterplay.json"), FileAccess.WRITE)
	if not _require(report != null, "Write the paired study"): return
	report.store_string(JSON.stringify({"band": band, "bracket": bracket, "primary": primary,
		"fixture_sha256": fixture_hash, "calibration": CALIBRATION, "seeds": EVALUATION, "cases": rows}, "\t") + "\n")
	report.close()
	print("PASS: original generated fights and disposable higher-defense counterplay")
	quit()


func _from_ids(ids: Array, skills: Array[Skill]) -> Array[Skill]:
	var bar: Array[Skill] = []
	for id: String in ids:
		for skill: Skill in skills:
			if skill.id == id:
				bar.append(skill)
				break
	return bar


func _macro_library(model: TrainingRoomState, prior_ids: Array) -> Array[Array]:
	var skills := model.unlocked_skills()
	var prior := _from_ids(prior_ids, skills)
	var library: Array[Array] = [model.rotation]
	if not prior.is_empty(): library.append(prior)
	for skill: Skill in skills:
		if skill.id not in SEARCH_SKILLS: continue
		if skill.category == Skill.Category.ATTACK: library.append([skill] as Array[Skill])
		if not prior.is_empty():
			var changed := prior.duplicate()
			changed[-1] = skill
			library.append(changed)
	return library


func _choose(library: Array[Array], player: PlayerStats, foe: Monster, window: int) -> Array[Skill]:
	var selected: Array[Skill] = []
	var best := -INF
	var seen := {}
	for bar: Array[Skill] in library:
		var key := ",".join(_skill_ids(bar))
		if seen.has(key): continue
		seen[key] = true
		var damage := 0.0
		for seed_value: int in CALIBRATION:
			var result := CombatResolver.resolve(bar, player, foe, window, seed_value, false)
			assert(result.is_valid, "Invalid calibration fight")
			damage += result.total_health_loss()
		if damage > best:
			best = damage
			selected = bar
	return selected


func _case(model: TrainingRoomState, selected: Dictionary, library: Array[Array]) -> Dictionary:
	var draft := GeneratedMonsterDraft.from_dictionary(selected.payload)
	var original := draft.to_monster()
	var axis: String = selected.axis
	var window: int = draft.duration_ms
	if original.block != selected.block or original.absorb != selected.absorb or original.hp != selected.hp:
		return {}
	var player := model.current_player_stats()
	if player.finders_keepers_rank != 0 or not player.derivation_error.is_empty(): return {}
	var fixed := _choose(library, player, original, window)
	var live := _measure(fixed, player, original, window, [])
	if live.size() != EVALUATION.size(): return {}
	var stages := {}
	var bomb := "shatter_bomb" if axis == "block" else "smoke_bomb"
	var slot := "equipped_armor" if axis == "block" else "equipped_legs"
	var item_path := "cloak_of_speed" if axis == "block" else "serpents_scales"
	var old_item: GearItem = model.get(slot)
	var alternate: GearItem = load("res://data/gear/" + item_path + ".tres")
	if alternate.slot != old_item.slot: return {}
	model.set(slot, alternate)
	var alternate_stats := model.current_player_stats()
	var gear_bar := _from_ids(_skill_ids(fixed), model.unlocked_skills())
	model.set(slot, old_item)
	if not alternate_stats.derivation_error.is_empty(): return {}
	for value: int in selected.values:
		var foe := original.duplicate() as Monster
		foe.set(axis, value)
		var choices: Array[Array] = [fixed]
		choices.append_array(library)
		var retuned := _choose(choices, player, foe, window)
		var baseline := _measure(fixed, player, foe, window, [])
		var arms := {"fixed": baseline, "retuned": baseline if retuned == fixed else _measure(retuned, player, foe, window, [])}
		for rare: String in ["Master", "Epic", "Legendary"]:
			arms[rare.to_lower() + "_bomb"] = _measure(fixed, player, foe, window, [{"id": bomb, "rarity": rare}])
		arms.speed = _measure(fixed, player, foe, window, [{"id": "potion_of_speed", "rarity": "Master"}])
		arms.tears = _measure(fixed, player, foe, window, [{"id": "fallen_angel", "rarity": "Legendary"}])
		if gear_bar.size() == fixed.size():
			arms.gear = _measure(gear_bar, alternate_stats, foe, window, [])
		for arm: String in arms:
			if arms[arm].size() != EVALUATION.size(): return {}
		stages[str(value)] = {"arms": arms, "retuned_macro": _skill_names(retuned)}
	return {"live": live, "fixed_macro": _skill_names(fixed), "stages": stages, "gear": alternate.display_name,
		"gear_replaces": old_item.display_name, "gear_already_equipped": alternate.id == old_item.id, "bomb": bomb,
		"prices": {"master_bomb": Potions.base_price({"rarity": "Master"}), "epic_bomb": Potions.base_price({"rarity": "Epic"}),
			"legendary_bomb": Potions.base_price({"rarity": "Legendary"}), "speed": Potions.base_price({"rarity": "Master"}),
			"tears": Potions.base_price({"rarity": "Legendary"})}}


func _measure(bar: Array[Skill], player: PlayerStats, foe: Monster, window: int, potions: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for seed_value: int in EVALUATION:
		var result := CombatResolver.resolve_with_potions(bar, player, foe, window, seed_value, false, potions)
		if not result.is_valid: return []
		rows.append({"seed": seed_value, "win": result.is_win, "dps": result.dps,
			"damage": result.total_health_loss(), "margin": result.total_health_loss() - foe.hp,
			"starting_block": result.defense_debuffs.starting_block - result.potion_block,
			"starting_absorb": result.defense_debuffs.starting_absorb - result.potion_absorb})
	return rows
