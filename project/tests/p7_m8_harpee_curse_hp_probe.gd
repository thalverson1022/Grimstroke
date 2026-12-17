extends "res://tests/p7_m8_harpee_dps_probe.gd"
## Replay the original curse-on paths, turning only the frozen round-one stacks into HP.

const TRIAL_BASE_HP := 480000
const HP_PER_CURSE := 20000


func _isolate_mechanics() -> void:
	series = _new_series()
	if not _check(state.begin_mountain_ascent(), "Open isolated Harpee test"): return
	var path := OS.get_environment("M8_HARPEE_DPS_BASELINE")
	var archived := StrictSaveJson.read(FileAccess.get_file_as_string(path))
	if not _check(archived.error.is_empty() and archived.data.seeds == PUMACORN_EVALUATION,
			"Use the original Harpee report and seeds"): return
	var first := _recorded_harpee(1)
	var second := _recorded_harpee(2)
	if not _check(Catalog.duration_ms(HARPEE) == 60000, "Preserve the recorded Harpee timer"): return
	var frozen := second.duplicate() as Monster
	frozen.hp = TRIAL_BASE_HP
	var skills: Array[Skill] = state.unlocked_skills()
	var player: PlayerStats = state.current_player_stats()
	var matches := 0
	for previous: Dictionary in archived.data.trials:
		if previous.file != case_name: continue
		matches += 1
		var bar: Array[Skill] = []
		for id: String in previous.ids:
			var found := skills.filter(func(skill: Skill) -> bool: return skill.id == id)
			if not _check(found.size() == 1, "Restore the locked legal macro " + id): return
			bar.append(found[0])
		var seed_value: int = previous.seed
		var opening := _play_round(bar, player, first, Mountain.round_entry(), seed_value)
		var expected: Dictionary = previous.records.on.round_one
		if not _check(_same_result(opening, expected), "Reproduce the round-one clear, damage and carried stacks"): return
		var row := {"file": case_name, "primary": primary, "style": previous.style,
			"seed": seed_value, "macro": previous.macro, "ids": previous.ids, "round_one": opening}
		if opening.win:
			var round_two := Mountain.round_entry(2)
			round_two.entry_signature = opening.signature.duplicate(true)
			var stacks := 0
			for count: int in opening.signature.get("harpee_curses", {}).values(): stacks += count
			var candidate := frozen.duplicate() as Monster
			candidate.hp += HP_PER_CURSE * stacks
			row["carried_stacks"] = stacks
			row["candidate_hp"] = candidate.hp
			row["live"] = _play_round(bar, player, second, round_two, seed_value)
			if not _check(_same_result(row.live, previous.records.on.round_two), "Reproduce the original second round"): return
			row["flat"] = _play_round(bar, player, frozen, round_two, seed_value)
			row["stack_hp"] = _play_round(bar, player, candidate, round_two, seed_value)
		mechanic_rows.append(row)
	_check(matches == 2 * PUMACORN_EVALUATION.size(), "Replay each archived macro style and seed")


func _same_result(actual: Dictionary, expected: Dictionary) -> bool:
	return (actual.win == expected.win and actual.clear_ms == expected.clear_ms
		and is_equal_approx(actual.full_damage, expected.full_damage)
		and actual.signature == expected.signature and actual.entry_signature == expected.entry_signature)
