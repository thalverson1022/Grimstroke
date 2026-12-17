extends "res://tests/p7_m6_t2_fixture.gd"

const Encounters = preload("res://scripts/systems/mountain_encounter_catalog.gd")
const ForcedTick = preload("res://scripts/resources/forced_poison_tick_effect.gd")
const POISON := {"id": "poison_potion", "rarity": "Basic"}
const TEARS := {"id": "fallen_angel", "rarity": "Legendary"}
const HERMIT := "mysterious_hermit"
const PUMA := "pumacorn"
const HARPEE := "banshee_harpee"


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	check_profiles()
	check_hermit()
	check_pumacorn()
	check_harpee()
	check_route_and_retry()
	check(no_generations(), "upper mountain play creates no automatic suspension")
	check_sentinels()
	print("M6 T4 combat: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func probe(id: String, amount: float, windup: int = 1000) -> Skill:
	var skill := Skill.new()
	skill.id = id
	skill.base_execution_ms = windup
	skill.min_execution_ms = windup
	var hit := PhysicalDamageEffect.new()
	hit.amount = amount
	skill.effects.append(hit)
	return skill


func proc_from(skill: Skill) -> TriggeredSkillEffect:
	var trigger := TriggeredSkillEffect.new()
	trigger.skill = skill
	trigger.chance = 1.0
	trigger.source_origin_kinds = PackedStringArray(["macro"])
	return trigger


func resolve_round(rotation: Array[Skill], player: PlayerStats, target: Monster, round_number: int,
		signature: Dictionary = {}, duration: int = 60000, seed: int = 7, potions: Array = []) -> CombatResolver.CombatResult:
	return CombatResolver.resolve_with_potions(rotation, player, target, duration, seed, true, potions, true,
		{"round": round_number, "entry_signature": signature})


func check_profiles() -> void:
	for data in [[HERMIT, 199750, 199750, 0, 0.0], [PUMA, 105145, 120442, 0, 0.0], [HARPEE, 240000, 240000, 650, 0.5]]:
		for round_number in [1, 2]:
			var target := Encounters.monster(data[0], round_number)
			check(target.hp == data[round_number] and target.armor == data[3] and target.poison_resistance == data[4] and target.block == 0 and target.absorb == 0 and target.crit_negation == 0, "%s round %d authored HP and defenses" % [data[0], round_number])
	var below_cap := Encounters.monster(PUMA, 2, {"pumacorn_dodges": 44})
	check(below_cap.armor == 6600 and below_cap.poison_resistance == 0.88, "Pumacorn gains 150 armor and two resistance points per dodge")
	var adapted := Encounters.monster(PUMA, 2, {"pumacorn_dodges": 111})
	check(adapted.armor == 16650 and adapted.poison_resistance == 0.9 and adapted.dodge_chance == 0.0, "Pumacorn caps resistance at 90% and keeps all armor")
	check(Encounters.monster(PUMA).dodge_chance == 0.3 and Encounters.is_playable("finale"), "Pumacorn starts at 30% dodge and finale profiles are available")
	var curses := {"harpee_curses": {"skill.exsanguinate": 2, "skill.pick_pocket": 3}}
	check(Encounters.monster(HARPEE, 1, curses).hp == 240000
		and Encounters.monster(HARPEE, 2, curses).hp == 340000,
		"Harpee sums the carried stacks across skills when constructing round two")


func check_hermit() -> void:
	var attack := probe("test.hermit_root", 20.0, 500)
	var child := probe("test.hermit_proc", 11.0)
	attack.effects.append(attack.effects[0].duplicate() as SkillEffect)
	attack.effects.append(ForcedTick.new())
	var player := PlayerStats.new()
	player.poison_damage_per_tick = 100.0
	player.crit_chance = 1.0
	player.elemental_proc_chance = 1.0
	player.triggered_skill_effects = [proc_from(child)]
	player.special_effects = {"damage_conversion": {"magical": true}}
	var target := Encounters.monster(HERMIT)
	var learned := resolve_round([attack], player, target, 1, {}, 1000, 7, [POISON])
	check(learned.is_valid and learned.mountain_signature.get("hermit_learning", {}) == {attack.id: 2, child.id: 2, "poison": 3}, "Hermit counts multi-hit casts and separate procs once each, and counts forced and natural Poison ticks")
	if learned.cast_events.is_empty(): return
	var opening: Dictionary = learned.mountain_signature.hermit_learning
	check(opening.size() == 3 and not learned.cast_events[0].poison_applications.is_empty(), "critical elemental Poison application creates no extra damage-source counter")
	var incoming := {"hermit_learning": {attack.id: 120, child.id: 10, "poison": 25}}
	var frozen := incoming.duplicate(true)
	target = Encounters.monster(HERMIT, 2)
	target.poison_resistance = 0.6
	target.absorb = 2.0
	var baseline := CombatResolver.resolve_with_potions([attack], player, target, 1000, 7, true, [POISON])
	var adapted := resolve_round([attack], player, target, 2, incoming, 1000, 7, [POISON])
	check(adapted.mountain_signature == frozen and incoming == frozen, "round-two Hermit learning stays fixed")
	check(adapted.cast_events.size() == baseline.cast_events.size() and adapted.tick_events.size() == baseline.tick_events.size(), "Hermit reduction preserves cast and tick cadence")
	for index in adapted.cast_events.size():
		var event := adapted.cast_events[index]
		var factor := 0.5 if event.skill == attack else 0.9
		check(is_equal_approx(event.physical_damage, baseline.cast_events[index].physical_damage * factor)
			and is_equal_approx(event.physical_damage, event.damage_contributions[0].damage), "Hermit applies the cast or proc penalty once after mitigation")
	for index in adapted.tick_events.size():
		check(is_equal_approx(adapted.tick_events[index].damage, baseline.tick_events[index].damage * 0.75), "shared Poison penalty is independent of activating skill")
	var tiny := probe("test.floor", 0.1)
	var floor_result := resolve_round([tiny], PlayerStats.new(), target, 2, {"hermit_learning": {tiny.id: 50}}, 1000)
	check(floor_result.total_damage == 0.5, "Hermit reduction applies after the ordinary minimum damage floor")
	var waiting := probe("test.waiting", 0)
	waiting.effects.clear()
	player = PlayerStats.new()
	var empty := resolve_round([waiting], player, target, 1, {}, 2000)
	check(empty.mountain_signature.get("hermit_learning", {}).get("poison", 0) == 0 and empty.tick_events.size() == 2, "empty Poison clock pulses are never learned")
	player.retrigger_chance = 1.0
	player.special_effects = {"legendary": {"coil": true}}
	var repeated := resolve_round([waiting], player, target, 1, {}, 1000, 7, [POISON])
	check(repeated.tick_events.size() > 1 and repeated.mountain_signature.get("hermit_learning", {}).get("poison") == repeated.tick_events.size(), "free Coil ticks using inherited fuel count independently")
	target.hp = 1
	var death := resolve_round([attack], player, target, 1, {}, 60000, 7, [{"id": "death_potion", "rarity": "Basic"}])
	check(death.is_win and death.duration_ms == 0 and death.mountain_signature.is_empty() and death.cast_events.is_empty() and death.tick_events.is_empty(), "opening kill settles before any Hermit learning")
	var killed := resolve_round([attack], PlayerStats.new(), target, 1, {}, 500)
	check(killed.is_win and killed.duration_ms == 500 and killed.total_damage == 20.0 and killed.mountain_signature.get("hermit_learning", {}).get(attack.id) == 1, "lethal packet keeps its execution's learning and prevents the next hit")


func check_pumacorn() -> void:
	var hit := probe("test.puma_attack", 11.0, 250)
	hit.effects.append(hit.effects[0].duplicate() as SkillEffect)
	var child := probe("test.puma_proc", 7.0)
	child.category = Skill.Category.DEBUFF
	var player := PlayerStats.new()
	player.poison_damage_per_tick = 100.0
	player.triggered_skill_effects = [proc_from(child)]
	player.special_effects = {"damage_conversion": {"magical": true}}
	var target := Encounters.monster(PUMA)
	var result := resolve_round([hit], player, target, 1, {}, 16000, 7, [POISON])
	var root_dodges := 0
	var roots := 0
	var proc_dodges := 0
	var procs := 0
	for event in result.cast_events:
		if event.origin_kind == "macro":
			roots += 1
			root_dodges += int(event.was_dodged)
			check(event.physical_damage == (0.0 if event.was_dodged else 22.0), "one dodge result applies to every packet in an attack")
		else:
			procs += 1
			proc_dodges += int(event.was_dodged)
	var tick_dodges := 0
	for tick in result.tick_events:
		if tick.was_dodged:
			tick_dodges += 1
			check(tick.damage == 0.0 and tick.stacks_consumed == 1 and tick.stacks_remaining == tick.stacks_before - 1, "dodged active Poison tick still consumes its normal stack")
	check(root_dodges > 0 and proc_dodges > 0 and tick_dodges > 0 and procs == roots - root_dodges, "direct, independent elemental proc and Poison dodges occur, with no child from dodged parents")
	check(result.mountain_signature.get("pumacorn_dodges", 0) == root_dodges + proc_dodges + tick_dodges, "Pumacorn gains exactly one stack per successful roll")
	var denied := player.duplicate() as PlayerStats
	denied.special_effects = {"enemy_denial": {"dodge": true}}
	var bypass := resolve_round([hit], denied, target, 1, {}, 16000, 7, [POISON])
	check(bypass.mountain_signature.is_empty() and bypass.cast_events.all(func(event): return not event.was_dodged)
		and bypass.tick_events.all(func(tick): return not tick.was_dodged), "cannot-dodge protects every source and prevents adaptation")
	var suppressed := resolve_round([hit], player, target, 1, {}, 16000, 7, [POISON, TEARS])
	check(suppressed.cast_events.any(func(event): return event.time_ms >= 10000 and event.was_dodged)
		and suppressed.cast_events.all(func(event): return event.time_ms >= 10000 or not event.was_dodged)
		and suppressed.tick_events.all(func(tick): return tick.time_ms >= 10000 or not tick.was_dodged), "Tears suppress dodge before expiry and restore it for the remainder")


func check_harpee() -> void:
	var attack := probe("test.harpee_cooldown", 10.0)
	var fallback := probe("test.harpee_zero", 10.0)
	attack.cooldown_ms = 2000
	var player := PlayerStats.new()
	player.cooldown_factor = 0.5
	player.triggered_skill_effects = [proc_from(attack)]
	player.triggered_skill_effects[0].source_skill_ids = PackedStringArray([attack.id])
	var target := Encounters.monster(HARPEE)
	var first := resolve_round([attack, fallback], player, target, 1, {}, 15000)
	var starts := first.cast_events.filter(func(event): return event.mountain_curse_stacks > 0)
	var repeats := first.cast_events.filter(func(event): return event.origin_kind == "proc")
	check(first.is_valid and starts.size() >= 2 and repeats.size() == starts.size() and first.mountain_signature.get("harpee_curses", {}) == {attack.id: starts.size()}, "Harpee counts native-positive cooldown starts and exempts free repeats and native-zero casts")
	if starts.size() < 2: return
	check(starts[0].cooldown_available_at_ms - starts[0].time_ms == 3500 and starts[1].cooldown_available_at_ms - starts[1].time_ms == 6000, "+5 seconds per start affects the current timer and player CDR follows")
	var incoming := {"harpee_curses": {attack.id: 2}}
	var second := resolve_round([attack, fallback], player, Encounters.monster(HARPEE, 2), 2, incoming, 18000)
	check(second.cast_events[0].time_ms == 1000 and second.cast_events[0].mountain_curse_stacks == 3 and second.cast_events[0].cooldown_available_at_ms == 11200, "round two starts available, then uses (native + 5 seconds per start) × 1.2 × player CDR")
	check(incoming.harpee_curses[attack.id] == 2 and second.mountain_signature.harpee_curses[attack.id] > 3, "round-two Harpee growth continues without mutating the incoming checkpoint")
	check(CombatResolver.harpee_cooldown_ms(attack, 2, 2, 0.5) == 10200 and CombatResolver.harpee_cooldown_ms(fallback, 0, 2, 0.5) == 0, "cooldown preview uses the same formula and native-zero exemption")


func check_route_and_retry() -> void:
	var state = fresh_mountain_fixture()
	state.equip(load("res://data/gear/nightkiss_kitana.tres") as GearItem)
	var stab := load("res://data/skills/stab.tres") as Skill
	var exsanguinate := load("res://data/skills/exsanguinate.tres") as Skill
	var candidate = SaveSystem.detached_candidate(state)
	var potion_id := Phase7AdventureState.allocate(candidate.phase7, "instance")
	candidate.carried_potions = [{"id": "death_potion", "rarity": "Basic", "instance_id": potion_id}]
	candidate.cathedral_blessings = [CathedralFixture.blessing_record("damage_10", GearItem.Tier.EPIC)]
	var prepared := SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id())
	candidate.free()
	check(prepared, "prepare one finite potion and a ten-attempt blessing before departure: " + SaveSystem.last_error)
	if not prepared: return
	reach_upper_fork(state)
	check(state.cathedral_blessings[0].attempts == 7, "the three lower attempts account for their blessing charges")
	check(state.can_enter_playable_mountain_encounter(PUMA) and state.enter_mountain_encounter(PUMA, -1, "", true), "enter the playable Pumacorn route")
	prepare_actual(state, [stab], 500.0)
	var first := settle_actual(state, true)
	if first == null: return
	check(first.nominal_duration_ms == 58000, "Pumacorn round one resolves with its authored timer")
	var dodge: int = first.mountain_signature.get("pumacorn_dodges", 0)
	check(dodge > 0 and state.advance_mountain_round(), "carry actual Pumacorn dodges to round two")
	var target: Monster = state.current_target_monster()
	check(target.hp == 120442 and target.armor == 150 * dodge and is_equal_approx(target.poison_resistance, minf(0.9, 0.02 * dodge)), "round-two preparation uses the persisted Pumacorn defenses")
	var armor_before_retry: int = target.armor
	var resistance_before_retry: float = target.poison_resistance
	var entry_before_retry := first.mountain_signature.duplicate(true)
	check(state.use_fight_potion(potion_id), "apply carried Death Potion in Pumacorn round two")
	prepare_actual(state, [stab], 1.0)
	var puma_loss := settle_actual(state, false)
	if puma_loss == null: return
	check(puma_loss.duration_ms == 58000, "Pumacorn round two times out at its authored timer")
	check(puma_loss.total_health_removed == 250.0 and puma_loss.mountain_signature == entry_before_retry and state.phase7.lives == 2
		and state.carried_potions.is_empty() and state.applied_fight_potions.is_empty() and state.cathedral_blessings[0].attempts == 5, "Pumacorn defeat spends one life, the applied potion and a blessing charge")
	check(state.retry_mountain_round(), "retry failed Pumacorn round two")
	target = state.current_target_monster()
	check(checkpoint(state).entry_signature == entry_before_retry and target.armor == armor_before_retry and target.poison_resistance == resistance_before_retry
		and state.phase7.lives == 2 and state.carried_potions.is_empty() and state.cathedral_blessings[0].attempts == 5, "Pumacorn retry restores the same defenses without refunding resources")
	prepare_actual(state, [stab], 50000.0)
	if settle_actual(state, true) == null: return
	check(state.advance_mountain_round() and not state.can_enter_playable_mountain_encounter(PUMA)
		and state.can_enter_playable_mountain_encounter(HARPEE) and state.enter_mountain_encounter(HARPEE, -1, "", true), "Pumacorn victory clears its encounter and opens Harpee")
	check(checkpoint(state).entry_signature.is_empty() and state.current_target_monster().armor == 650, "Harpee starts with only its own authored defenses")
	prepare_actual(state, [exsanguinate, stab], 100000.0)
	first = settle_actual(state, true)
	if first == null: return
	var carry := first.mountain_signature.duplicate(true)
	check(carry.get("harpee_curses", {}).get(exsanguinate.id) == 1 and state.advance_mountain_round(), "first Harpee victory carries the actual native cooldown start")
	check(state.current_target_monster().hp == 260000, "The carried curse sets Harpee's round-two HP")
	prepare_actual(state, [exsanguinate], 1.0)
	var loss := settle_actual(state, false)
	if loss == null: return
	check(loss.mountain_signature.harpee_curses[exsanguinate.id] > carry.harpee_curses[exsanguinate.id] and state.phase7.lives == 1, "failed Harpee grows during the attempt and spends one life")
	roundtrip_mountain(state, "actual Harpee defeat")
	check(state.current_target_monster().hp == 260000, "Resuming a Harpee defeat keeps the round's starting HP")
	check(state.retry_mountain_round() and checkpoint(state).entry_signature == carry and state.phase7.lives == 1 and PUMA in state.phase7.mountain.cleared_nodes, "Harpee retry restores only entry curses, preserves the life cost, and never repeats Pumacorn")
	check(state.current_target_monster().hp == 260000, "Harpee retry keeps the HP set by the round-one stacks")
	prepare_actual(state, [exsanguinate, stab], 100000.0)
	var retry := settle_actual(state, true)
	if retry == null: return
	check(retry.cast_events[0].mountain_curse_stacks == 2 and state.advance_mountain_round() and state.can_enter_playable_mountain_encounter("finale"), "retry starts from carried stacks and opens the finale")


func prepare_actual(state, skills: Array[Skill], multiplier: float) -> void:
	state.selected_class = state.selected_class.duplicate(true)
	state.selected_class.base_stats.physical_damage_multiplier = multiplier
	state.set_rotation(skills)
	state.set_locked(true)


func settle_actual(state, won: bool) -> CombatResolver.CombatResult:
	var context: Dictionary = state.mountain_round_context()
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context, true)
	var correct: bool = result.is_valid and result.is_win == won
	check(correct, "resolve actual %s round %d: %s" % [context.encounter, context.entry.round, result.failure])
	if not correct: return null
	var altered := {"pumacorn_dodges": 999} if context.encounter == PUMA else {"harpee_curses": {"skill.exsanguinate": 999}}
	check(not state.commit_mountain_round_result(result, altered, context.revision, context.action_id), "actual result refuses altered signature")
	var committed: bool = state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id)
	check(committed and state.phase7.result.signature == result.mountain_signature, "actual signature commits with the attempt receipt: " + SaveSystem.last_error)
	return result if committed else null
