extends "res://tests/p7_m6_t2_fixture.gd"

const Encounters = preload("res://scripts/systems/mountain_encounter_catalog.gd")
const FINALE := "finale"
const ROUND_MS := 60000
const CHRONO := {"id": "chrono_potion", "rarity": "Legendary"}
const POISON := {"id": "poison_potion", "rarity": "Basic"}
const SHRED := {"id": "blood_vile", "rarity": "Basic"}


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	check_profiles()
	check_round_deadlines()
	check_round_reset()
	check_playable_rounds()
	check(no_generations(), "finale combat creates no automatic suspension")
	check_sentinels()
	print("M6 T5 combat: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_profiles() -> void:
	check(Encounters.is_playable(FINALE) and Encounters.BASE_DURATION_MS == ROUND_MS,
		"finale is playable and uses the standard 60-second base window")
	check(Encounters.monster(FINALE, 0) == null and Encounters.monster(FINALE, 4) == null,
		"finale exposes exactly three rounds")
	for round_number in range(1, 4):
		var target := Encounters.monster(FINALE, round_number)
		var queen := round_number == 1
		check(target != null and target.id == FINALE and target.combat_role == "boss"
			and target.display_name == ("Ice Queen" if queen else "White Dragon"),
			"round %d binds its form to the finale encounter identity" % round_number)
		if target == null: continue
		check(target.hp == (192000 if queen else 240000) and target.armor == (950 if queen else 1600)
			and is_equal_approx(target.poison_resistance, 0.6 if queen else 2.0 / 3.0),
			"round %d has the accepted HP, armor and resistance" % round_number)
		check(target.block == 0.0 and target.absorb == 0.0 and target.crit_negation == 0.0
			and target.dodge_chance == 0.0 and target.cleanse_threshold == 0 and target.slow == 0.0
			and target.suppress == 0.0 and target.stun_duration_ms == 0 and target.interrupt_skip_count == 0,
			"round %d starts without additional defenses" % round_number)


func probe(windup: int) -> Skill:
	var skill := Skill.new()
	skill.id = "test.finale_hit"
	skill.base_execution_ms = windup
	skill.min_execution_ms = windup
	var hit := PhysicalDamageEffect.new()
	hit.amount = 10000000.0
	skill.effects = [hit]
	return skill


func resolve_round(round_number: int, attack: Skill, player: PlayerStats, potions: Array = []) -> CombatResolver.CombatResult:
	return CombatResolver.resolve_with_potions([attack], player, Encounters.monster(FINALE, round_number),
		Encounters.BASE_DURATION_MS, 7, true, potions, true, {"round": round_number, "entry_signature": {}})


func check_round_deadlines() -> void:
	for round_number in range(1, 4):
		var player := PlayerStats.new()
		var early := resolve_round(round_number, probe(500), player)
		check(early.is_valid and early.is_win and early.duration_ms == 500
			and early.nominal_duration_ms == ROUND_MS and early.cast_events.size() == 1 and early.tick_events.is_empty(),
			"round %d ends at the killing cast before any later events" % round_number)
		var deadline := resolve_round(round_number, probe(ROUND_MS), player)
		check(deadline.is_valid and deadline.is_win and deadline.duration_ms == ROUND_MS
			and deadline.cast_events.size() == 1 and deadline.cast_events[0].time_ms == ROUND_MS,
			"round %d allows a kill exactly at its deadline" % round_number)
		var late := resolve_round(round_number, probe(ROUND_MS + 1), player)
		check(late.is_valid and not late.is_win and late.duration_ms == ROUND_MS and late.cast_events.is_empty(),
			"round %d times out before a cast finishing after its deadline" % round_number)
		var opening_target := Encounters.monster(FINALE, round_number)
		opening_target.hp = 225 # Controlled low-HP fixture for opening-kill ordering.
		var death := CombatResolver.resolve_with_potions([], player, opening_target, ROUND_MS, 7, true,
			[{"id": "death_potion", "rarity": "Basic"}], true, {"round": round_number, "entry_signature": {}})
		check(death.is_valid and death.is_win and death.duration_ms == 0 and death.cast_events.is_empty()
			and death.tick_events.is_empty() and death.mountain_signature.is_empty(),
			"round %d settles an opening Death Potion kill before all combat events" % round_number)


func check_round_reset() -> void:
	var player := PlayerStats.new()
	var attack := probe(500)
	attack.cooldown_ms = 10000
	var first := resolve_round(1, attack, player, [CHRONO, POISON, SHRED])
	check(first.is_valid and first.is_win and first.nominal_duration_ms == 72000
		and first.presentation_initial.poison == 20 and first.presentation_initial.shred == 100
		and first.cast_events.size() == 1 and first.cast_events[0].cooldown_available_at_ms == 10500,
		"the Queen round applies its potions and starts the attack's native cooldown")
	for round_number in [2, 3]:
		var result := resolve_round(round_number, attack, player)
		check(result.is_valid and result.is_win and result.immediate_victory_hp == 240000
			and result.nominal_duration_ms == ROUND_MS and result.presentation_initial.armor == 1600
			and result.presentation_initial.poison == 0 and result.presentation_initial.shred == 0,
			"Dragon round %d starts at full HP with a fresh timer and ordinary stacks" % round_number)
		check(result.cast_events.size() == 1 and result.cast_events[0].time_ms == 500
			and result.cast_events[0].cooldown_available_at_ms == 10500,
			"Dragon round %d starts with the attack off cooldown" % round_number)


func check_playable_rounds() -> void:
	var state = fresh_mountain_fixture()
	reach_upper_fork(state)
	clear_mountain_encounter(state, "mysterious_hermit", 2)
	var entered: bool = state.can_enter_playable_mountain_encounter(FINALE) and state.enter_mountain_encounter(FINALE, -1, "", true)
	check(entered, "the completed Hermit route opens the playable finale")
	if not entered: return
	var stab := load("res://data/skills/stab.tres") as Skill
	for round_number in range(1, 4):
		var target: Monster = state.current_target_monster()
		var entry: Dictionary = checkpoint(state)
		check(entry.round == round_number and state.current_target_duration_ms() == ROUND_MS
			and target != null and target.hp == roundi((192000 if round_number == 1 else 240000) * (2.5 if "glowing_mushroom" in entry.selected_offerings else 1.0)),
			"BuildState loads round %d at its full health and base timer" % round_number)
		var chosen: bool = state.choose_mountain_offering(entry.locked_offers[0])
		check(chosen, "commit the offered choice for round %d" % round_number)
		if not chosen: return
		state.selected_class = state.selected_class.duplicate(true)
		state.selected_class.base_stats.physical_damage_multiplier = 100000.0
		var sequence: Array[Skill] = [stab]
		state.set_rotation(sequence)
		state.set_locked(true)
		var context: Dictionary = state.mountain_round_context()
		var result: CombatResolver.CombatResult = state.resolve_mountain_round(context, true)
		var won := result.is_valid and result.is_win and result.mountain_encounter == FINALE
		check(won and result.mountain_round == round_number and result.duration_ms < ROUND_MS,
			"BuildState resolves round %d at its killing event" % round_number)
		if not won: return
		var committed: bool = state.commit_mountain_round_result(result, result.mountain_signature,
			context.revision, context.action_id)
		check(committed, "commit the round %d result" % round_number)
		if not committed: return
		if round_number == 3 and state.peak_reward_pending():
			var reward: GearItem = state.peak_reward_choices()[0]
			check(state.claim_peak_reward(reward), "claim the final Dragon reward before returning to town")
			if failed: return
		var advanced: bool = state.advance_mountain_round()
		check(advanced, "commit and advance from round %d: %s" % [round_number, SaveSystem.last_error])
		if not advanced: return
	check(not state.is_mountain_ascent() and state.phase7.latest_conquest.offerings.size() == 3,
		"the final killing event completes the ascent after all three rounds")
