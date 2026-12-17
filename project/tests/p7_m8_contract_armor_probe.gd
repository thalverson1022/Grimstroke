extends "res://tests/p7_m8_contract_flat_counterplay.gd"
## Measure the interaction between generated Armor and the native Shred pipeline.

const ARMOR_SEEDS := [83401, 83407, 83417, 83423, 83431, 83437]
const SHRED_COUNTER := {"id": "blood_vile", "rarity": "Basic"}


func _run() -> void:
	var output := SaveSystem.save_path.get_base_dir()
	var userdata := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if not _require(output.begins_with("res://reports/") and SaveSystem.save_path != SaveSystem.SAVE_PATH
			and Phase7AdventureBoundary.paths_valid() and userdata.to_lower() == (appdata + "/Grimstroke").to_lower(),
			"Use the isolated Phase 7 runner"): return
	var source := OS.get_environment("M8_ARMOR_SOURCE")
	var plan_path := OS.get_environment("M8_ARMOR_PLAN")
	var band := OS.get_environment("M8_CONTRACT_BAND")
	if not _require(source.begins_with("res://reports/") and plan_path.begins_with("res://reports/"), "Load staged inputs"): return
	var checkpoint := StrictSaveJson.read(FileAccess.get_file_as_string(source))
	var planned := StrictSaveJson.read(FileAccess.get_file_as_string(plan_path))
	if not _require(checkpoint.error.is_empty() and planned.error.is_empty() and planned.data.bands.has(band), "Read exact inputs"): return
	var hash_before := FileAccess.get_sha256(source)
	checkpoint.data.suspension = SaveSystem.SUSPENSION
	var save := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _require(save != null, "Stage earned Adventure"): return
	save.store_string(JSON.stringify(checkpoint.data))
	save.close()
	var state = root.get_node("BuildState")
	if not _require(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(), "Restore earned build"): return
	var initial := SaveSystem._serialize(state)
	var primary: String = state.selected_trees[0].id.get_slice(".", 1)
	var macro_bracket := "middle" if band == "c10" else "late"
	var player: PlayerStats = state.current_player_stats()
	var skills: Array[Skill] = state.unlocked_skills()
	var prior := _from_ids(planned.data.macros.get(macro_bracket + "_" + primary, []), skills)
	var library: Array[Array] = [state.rotation.duplicate()]
	if not prior.is_empty(): library.append(prior)
	var shred_bars: Array[Array] = []
	for actions: Array in [["skill.rending_thrust", "skill.quick_cut"], ["skill.rending_thrust", "skill.heavy_slash"],
			["skill.pick_pocket", "skill.steal", "skill.big_score", "skill.big_score", "skill.big_score"],
			["skill.poison_strike", "skill.venom_jab", "skill.stab"], ["skill.heavy_slash"], ["skill.stab"]]:
		var bar := _from_ids(actions, skills)
		if bar.size() == actions.size(): shred_bars.append(bar)
	var all_bars := library.duplicate()
	all_bars.append_array(shred_bars)
	var zero := _with_strength(player, 0)
	var blood_stock := _blood_stock(state)
	var rows := {}
	var strength_ladder := OS.get_environment("M8_ARMOR_STRENGTH_LADDER") == "1"
	for selected: Dictionary in planned.data.bands[band]:
		if strength_ladder and selected.role != "boss": continue
		if not _require(state.completed_contract_count < selected.level and (band != "c10" or state.earned_talent_points == 33),
				"Use an earned pre-fight build"): return
		var target := GeneratedMonsterDraft.from_dictionary(selected.payload)
		var original := target.to_monster()
		if not _require(original.armor == selected.armor and original.armor > 0, "Match original sampled Armor"): return
		var fixed := _choose(all_bars, player, original, target.duration_ms)
		if not _require(not fixed.is_empty() and "skill.exsanguinate" not in _skill_ids(fixed),
				"Use a macro without Shred-scaled direct health removal"): return
		var stages := {}
		if strength_ladder:
			if not _require(state.ranked_build.rank_map().get("talent.bladedancer.virulent_corruption", 0) == 1
					and player.shred_value >= 100, "Use a legal build with Virulent Corruption"): return
			var rest := player.shred_value - 100
			for addition: int in [0, 25, 50, 100]:
				var strength := rest + addition
				var altered := _with_strength(player, strength)
				var ordinary := _armor_trials(fixed, altered, original, target.duration_ms, [], strength)
				var with_vile := _armor_trials(fixed, altered, original, target.duration_ms, [SHRED_COUNTER], strength)
				if not _require(ordinary.size() == ARMOR_SEEDS.size() and with_vile.size() == ARMOR_SEEDS.size(),
						"Audit isolated per-stack strength"): return
				stages[str(addition)] = {"shred_per_stack": strength, "native": ordinary, "blood_vile": with_vile}
			rows[selected.role] = {"case": selected.name, "level": selected.level, "armor": original.armor,
				"hp": original.hp, "window_ms": target.duration_ms, "fixed": _skill_names(fixed), "strength_ladder": stages}
			continue
		for multiplier: float in [0.0, 1.0, 1.5, 2.0]:
			var foe := original.duplicate() as Monster
			foe.armor = roundi(multiplier * original.armor)
			var arms := {
				"native": _armor_trials(fixed, player, foe, target.duration_ms, [], player.shred_value),
				"no_shred_strength": _armor_trials(fixed, zero, foe, target.duration_ms, [], 0),
			}
			var adapted := fixed
			if multiplier > 0.0:
				adapted = _choose(all_bars, player, foe, target.duration_ms) if multiplier > 1.0 else fixed
				arms.retuned = arms.native if adapted == fixed else _armor_trials(adapted, player, foe, target.duration_ms, [], player.shred_value)
				arms.blood_vile = _armor_trials(fixed, player, foe, target.duration_ms, [SHRED_COUNTER], player.shred_value)
			for key: String in arms:
				if not _require(arms[key].size() == ARMOR_SEEDS.size(), "Audit effective Armor and all held-out results"): return
			stages[str(multiplier)] = {"armor": foe.armor, "arms": arms, "retuned": _skill_names(adapted)}
		rows[selected.role] = {"case": selected.name, "level": selected.level, "armor": original.armor,
			"hp": original.hp, "window_ms": target.duration_ms, "block": original.block, "absorb": original.absorb,
			"fixed": _skill_names(fixed), "stages": stages}
		print(band, " ", primary, " completed ", selected.role)
	if not _require(SaveSystem._serialize(state) == initial and FileAccess.get_sha256(source) == hash_before,
			"Preserve the earned build and source fixture"): return
	var report := FileAccess.open(output.path_join("armor_study.json"), FileAccess.WRITE)
	if not _require(report != null, "Write paired Armor and Shred evidence"): return
	report.store_string(JSON.stringify({"band": band, "primary": primary, "secondary": state.selected_trees[1].id,
		"source_sha256": hash_before, "completed": state.completed_contract_count, "points": state.earned_talent_points,
		"wallet": state.gold, "shred_per_stack": player.shred_value, "stack_cap": CombatResolver.MAX_SHRED_STACKS,
		"armor_bypass": bool(player.special_effects.get("ignore_armor_no_shred", false)), "blood_vile_stock": blood_stock,
		"seeds": ARMOR_SEEDS, "cases": rows}, "\t") + "\n")
	report.close()
	print("PASS: Armor varied independently with paired Shred diagnostics")
	quit()


func _with_strength(player: PlayerStats, strength: int) -> PlayerStats:
	var copy := player.duplicate(true) as PlayerStats
	copy.shred_value = strength
	if player.derivation_base != null:
		copy.derivation_base = player.derivation_base.duplicate(true)
		copy.derivation_base.shred_value = strength
	return copy


func _blood_stock(state) -> Dictionary:
	for potion: Dictionary in state.carried_potions:
		if potion.id == "blood_vile": return {"source": "carried", "cost": 0}
	for offer: Dictionary in state.town_potion_offers:
		if offer.id == "blood_vile" and not offer.sold:
			return {"source": "stock", "cost": state.potion_purchase_price(offer),
				"available_now": state.potion_purchase_error(offer).is_empty()}
	return {"source": "diagnostic"}


func _armor_trials(bar: Array[Skill], player: PlayerStats, foe: Monster, window: int,
		potions: Array, strength: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for seed_value: int in ARMOR_SEEDS:
		var fight := CombatResolver.resolve_with_potions(bar, player, foe, window, seed_value, false, potions)
		if not fight.is_valid or fight.total_health_removed != 0.0: return []
		var low: int = fight.presentation_initial.armor
		var peak: int = fight.presentation_initial.get("shred", 0)
		var first_zero := 0 if low <= 0 else -1
		var previous_time := 0
		var previous_armor := low
		var nonpositive_ms := 0
		for event: CombatResolver.CastEvent in fight.cast_events:
			var status: Dictionary = event.status_snapshot
			if not status.has("armor"): continue
			if status.armor != foe.armor - status.shred * strength: return []
			if previous_armor <= 0: nonpositive_ms += event.time_ms - previous_time
			previous_armor = status.armor
			previous_time = event.time_ms
			low = mini(low, status.armor)
			peak = maxi(peak, status.shred)
			if first_zero < 0 and low <= 0: first_zero = event.time_ms
		if previous_armor <= 0: nonpositive_ms += fight.effective_window_ms - previous_time
		rows.append({"seed": seed_value, "dps": fight.dps, "damage": fight.total_health_loss(), "wins": fight.is_win,
			"initial_armor": fight.presentation_initial.armor, "min_armor": low, "peak_shred": peak,
			"first_nonpositive_ms": first_zero, "nonpositive_ms": nonpositive_ms, "window_ms": fight.effective_window_ms})
	return rows
