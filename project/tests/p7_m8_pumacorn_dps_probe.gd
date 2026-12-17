extends "res://tests/p7_m8_t9_pumacorn_probe.gd"
## Test the combined HP, timer, and hardening profile in isolated combat.

var window_ms: int


func _isolate_mechanics() -> void:
	series = _new_series()
	if not _check(state.begin_mountain_ascent(), "Open isolated Pumacorn diagnostic"): return
	if OS.get_environment("M8_T9_PUMACORN_120442") == "1":
		_profile(105145, 120442, 58000, 150)
	elif OS.get_environment("M8_T9_PUMACORN_105145") == "1":
		_profile(105145, 105145, 58000)
	else:
		_profile()
		_profile(95355, 95355, 65000)


func _profile(first_hp: int = 0, second_hp: int = 0, trial_duration_ms: int = 0,
		armor_per_dodge: int = 100) -> void:
	var trial := first_hp > 0
	window_ms = trial_duration_ms if trial else ARCHIVED_PUMACORN_DURATION_MS
	var bars := _bars()
	var skills: Array[Skill] = state.unlocked_skills()
	var player: PlayerStats = state.current_player_stats()
	var first := _archived_pumacorn(1)
	var first_entry := Mountain.round_entry()
	if trial: first.hp = first_hp
	var opening_bar: Array[Skill] = BuildResolver.resolve_rotation(_best_plan(bars, first, first_entry, []).bar, skills)
	for seed_value: int in PUMACORN_EVALUATION:
		var opening := _resolve_target(opening_bar, player, first, first_entry, seed_value)
		var opening_window := _full_window(opening_bar, player, first, first_entry, seed_value)
		var details := {"profile": "candidate" if trial else "live", "round_one_hp": first.hp,
			"timer_ms": window_ms, "round_one_win": opening.is_win,
			"round_one_sequence": _skill_ids(opening_bar), "round_one": _metrics(opening, opening_window)}
		var second_entry := Mountain.round_entry(2)
		second_entry.entry_signature = opening.mountain_signature.duplicate(true)
		var dodges: int = second_entry.entry_signature.get("pumacorn_dodges", 0)
		details["dodges"] = dodges
		var control := _archived_pumacorn(2, second_entry.entry_signature)
		if trial: control.hp = second_hp
		var hardened := control.duplicate() as Monster
		if trial:
			hardened.armor = dodges * armor_per_dodge
			hardened.poison_resistance = minf(0.9, dodges * 0.02)
		details["armor"] = [control.armor, hardened.armor]
		details["resistance"] = [control.poison_resistance, hardened.poison_resistance]
		var row := {"file": case_name, "primary": primary, "seed": seed_value, "hp": hardened.hp, "details": details}
		if opening.is_win:
			var fixed: Array[Skill] = BuildResolver.resolve_rotation(_best_plan(bars, control, second_entry, []).bar, skills)
			row["control"] = _round_two(fixed, player, control, second_entry, seed_value)
			if trial:
				var adapted: Array[Skill] = BuildResolver.resolve_rotation(_best_plan(bars, hardened, second_entry, []).bar, skills)
				if armor_per_dodge > 100:
					var prior_armor := hardened.duplicate() as Monster
					prior_armor.armor = dodges * 100
					row["prior_armor"] = _round_two(fixed, player, prior_armor, second_entry, seed_value)
				row["fixed"] = _round_two(fixed, player, hardened, second_entry, seed_value)
				row["adapted"] = _round_two(adapted, player, hardened, second_entry, seed_value)
		mechanic_rows.append(row)


func _resolve_target(bar: Array[Skill], player: PlayerStats, target: Monster, entry: Dictionary,
		seed_value: int, potions: Array = []) -> CombatResolver.CombatResult:
	return CombatResolver.resolve_with_potions(bar, player, target, window_ms, seed_value, false, potions, true, entry)


func _full_window(bar: Array[Skill], player: PlayerStats, target: Monster, entry: Dictionary,
		seed_value: int) -> CombatResolver.CombatResult:
	return CombatResolver.resolve_with_potions(bar, player, target, window_ms, seed_value, false, [], false, entry)


func _metrics(native: CombatResolver.CombatResult, full: CombatResolver.CombatResult) -> Dictionary:
	assert(native.is_valid and full.is_valid and native.nominal_duration_ms == window_ms
		and full.duration_ms == window_ms and native.is_win == full.is_win)
	return {"win": native.is_win, "clear_ms": native.victory_time_ms if native.is_win else null,
		"native_damage": native.total_health_loss(), "full_damage": full.total_health_loss(),
		"dps": full.total_health_loss() * 1000.0 / window_ms}


func _round_two(bar: Array[Skill], player: PlayerStats, target: Monster, entry: Dictionary,
		seed_value: int) -> Dictionary:
	var native := _resolve_target(bar, player, target, entry, seed_value)
	var full := _full_window(bar, player, target, entry, seed_value)
	var result := _metrics(native, full)
	result["macro"] = _skill_ids(bar)
	return result
