extends "res://tests/p7_m8_t9_road_probe.gd"
## Hold both rounds' HP and round one's earned dodge count fixed when testing hardening.

const PUMACORN_EVALUATION := [91121, 91127, 91129, 91139, 91141]
const ARCHIVED_PUMACORN_DURATION_MS := 60000


func _isolate_mechanics() -> void:
	series = _new_series()
	if not _check(state.begin_mountain_ascent(), "open isolated Pumacorn diagnostic"): return
	if OS.get_environment("M8_T9_PUMACORN_FIVE") == "1":
		_test_hardening(5.0, 5.0)
		_test_hardening(5.0, 5.0, 56880, 75145)
		return
	var resistance_scale := 1.5 if OS.get_environment("M8_T9_PUMACORN_MODERATE") == "1" else 2.0
	_test_hardening(2.0, resistance_scale)


func _test_hardening(armor_scale: float, resistance_scale: float, first_hp: int = 0, second_hp: int = 0) -> void:
	var bars := _bars()
	var entry := Mountain.round_entry()
	var target := _archived_pumacorn(1)
	if first_hp > 0: target.hp = first_hp
	var player: PlayerStats = state.current_player_stats()
	var primary_bar: Array[Skill] = _best_plan(bars, target, entry, []).bar
	var opening_bar := BuildResolver.resolve_rotation(primary_bar, state.unlocked_skills())
	for seed_value: int in PUMACORN_EVALUATION:
		var opening := _resolve_target(opening_bar, player, target, entry, seed_value)
		var round_two := Mountain.round_entry(2)
		round_two.entry_signature = opening.mountain_signature.duplicate(true)
		var standard := _archived_pumacorn(2, round_two.entry_signature)
		if second_hp > 0: standard.hp = second_hp
		var hardened := standard.duplicate() as Monster
		hardened.armor = roundi(standard.armor * armor_scale)
		hardened.poison_resistance = minf(0.9, standard.poison_resistance * resistance_scale)
		var standard_plan: Array[Skill] = _best_plan(bars, standard, round_two, []).bar
		var normal_bar := BuildResolver.resolve_rotation(standard_plan, state.unlocked_skills())
		var adapted_plan: Array[Skill] = _best_plan(bars, hardened, round_two, []).bar
		var adapted_bar := BuildResolver.resolve_rotation(adapted_plan, state.unlocked_skills())
		var normal := _resolve_target(normal_bar, player, standard, round_two, seed_value)
		var harder := _resolve_target(normal_bar, player, hardened, round_two, seed_value)
		var adapted := _resolve_target(adapted_bar, player, hardened, round_two, seed_value)
		_check(opening.is_valid and normal.is_valid and harder.is_valid and adapted.is_valid, "all paired rounds valid")
		_record_mechanic("pumacorn_hardening", 2, seed_value, standard.hp, normal_bar, harder, normal, {
			"round_one_win": opening.is_win, "round_one_hp": target.hp, "round_one_sequence": _skill_ids(opening_bar),
			"dodges": round_two.entry_signature.get("pumacorn_dodges", 0), "armor_scale": armor_scale, "resistance_scale": resistance_scale,
			"armor": [standard.armor, hardened.armor], "resistance": [standard.poison_resistance, hardened.poison_resistance],
			"adapted_sequence": _skill_ids(adapted_bar), "adapted": _mechanic_result(adapted),
		})


func _archived_pumacorn(round_number: int, signature: Dictionary = {}) -> Monster:
	var target := Catalog.monster("pumacorn", round_number, signature)
	target.hp = 120000 if round_number == 1 else 140000
	if round_number == 2:
		var dodges: int = signature.get("pumacorn_dodges", 0)
		target.armor = 20 * dodges
		target.poison_resistance = minf(0.9, 0.01 * dodges)
	return target


func _resolve_target(bar: Array[Skill], player: PlayerStats, target: Monster, entry: Dictionary,
		seed_value: int, potions: Array = []) -> CombatResolver.CombatResult:
	return CombatResolver.resolve_with_potions(bar, player, target, ARCHIVED_PUMACORN_DURATION_MS,
		seed_value, false, potions, true, entry)
