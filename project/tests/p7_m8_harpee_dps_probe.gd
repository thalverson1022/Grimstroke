extends "res://tests/p7_m8_t9_pumacorn_probe.gd"
## Compare legal macro styles with native curse carryover and a paired curse-disabled control.

const HARPEE := "banshee_harpee"


func _isolate_mechanics() -> void:
	series = _new_series()
	if not _check(state.begin_mountain_ascent(), "Open isolated Harpee test"): return
	var first := _recorded_harpee(1)
	var second := _recorded_harpee(2)
	if not _check(first.armor == 200 and second.armor == 200
			and first.poison_resistance == 0.5 and second.poison_resistance == 0.5
			and Catalog.duration_ms(HARPEE) == 60000, "Use the recorded Harpee defenses and timer"): return
	var first_off := _without_curse(first)
	var second_off := _without_curse(second)
	var player: PlayerStats = state.current_player_stats()
	var macros := _choose_macros(first_off)
	if not _check(macros.has("free"), "A legal cooldown-free macro exists"): return
	for style: String in macros:
		var bar: Array[Skill] = macros[style]
		for seed_value: int in PUMACORN_EVALUATION:
			var on := _play_round(bar, player, first, Mountain.round_entry(), seed_value)
			var off := _play_round(bar, player, first_off, Mountain.round_entry(), seed_value)
			var records := {"on": {"round_one": on}, "off": {"round_one": off}}
			if on.win:
				var learned := Mountain.round_entry(2)
				learned.entry_signature = on.signature.duplicate(true)
				records["on"]["round_two"] = _play_round(bar, player, second, learned, seed_value)
			if off.win:
				records["off"]["round_two"] = _play_round(bar, player, second_off, Mountain.round_entry(2), seed_value)
			mechanic_rows.append({"file": case_name, "primary": primary, "style": style,
				"seed": seed_value, "ids": _skill_ids(bar), "macro": bar.map(func(skill: Skill) -> String: return skill.display_name),
				"cooldown_slots": _skill_ids(bar.filter(func(skill: Skill) -> bool: return skill.cooldown_ms > 0)),
				"records": records})


func _recorded_harpee(round_number: int) -> Monster:
	var foe := Catalog.monster(HARPEE, round_number)
	foe.hp = 480000 if round_number == 1 else 540000
	foe.armor = 200
	return foe


func _choose_macros(target: Monster) -> Dictionary:
	var active: Array[Skill] = state.unlocked_skills()
	var free: Array[Array] = []
	for candidate: Array[Skill] in _bars():
		var bar := BuildResolver.resolve_rotation(candidate, active)
		bar = bar.filter(func(skill: Skill) -> bool: return skill.cooldown_ms == 0)
		if not bar.is_empty(): free.append(bar)
	var opening := Mountain.round_entry()
	var free_bar: Array[Skill] = _best_plan(free, target, opening, []).bar
	if free_bar.is_empty(): return {}
	var options := {"free": free_bar}
	var cooldowns := active.filter(func(skill: Skill) -> bool: return skill.cooldown_ms > 0)
	if cooldowns.is_empty(): return options
	# Give the cooldown build meaningful exposure while preserving a legal filler.
	# Use two distinct cooldown skills when the earned build has them.
	var heavy: Array[Array] = []
	var fillers: Array[Array] = [free_bar, free[0]]
	for filler: Array[Skill] in fillers:
		for primary_cooldown: Skill in cooldowns:
			var bar: Array[Skill] = [primary_cooldown]
			if cooldowns.size() == 1:
				bar.append_array(filler)
				heavy.append(BuildResolver.resolve_rotation(bar, active))
				continue
			for secondary_cooldown: Skill in cooldowns:
				if secondary_cooldown.id == primary_cooldown.id: continue
				var pair := bar.duplicate()
				pair.append(secondary_cooldown)
				pair.append_array(filler)
				heavy.append(BuildResolver.resolve_rotation(pair, active))
	options["heavy"] = _best_plan(heavy, target, opening, []).bar
	assert(not options.heavy.is_empty())
	return options


func _without_curse(foe: Monster) -> Monster:
	var control := foe.duplicate() as Monster
	control.id = "diagnostic_without_harpee_curse"
	return control


func _play_round(bar: Array[Skill], player: PlayerStats, foe: Monster, round_entry: Dictionary,
		seed_value: int) -> Dictionary:
	var duration := Catalog.duration_ms(HARPEE)
	var native := CombatResolver.resolve_with_potions(bar, player, foe, duration, seed_value, false, [], true, round_entry)
	var full := CombatResolver.resolve_with_potions(bar, player, foe, duration, seed_value, false, [], false, round_entry)
	assert(native.is_valid and full.is_valid and native.is_win == full.is_win and full.duration_ms == duration)
	return {"win": native.is_win, "clear_ms": native.victory_time_ms if native.is_win else null,
		"dps": full.total_health_loss() * 1000.0 / duration, "full_damage": full.total_health_loss(),
		"signature": native.mountain_signature, "entry_signature": round_entry.entry_signature}
