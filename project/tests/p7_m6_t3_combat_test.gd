extends "res://tests/p7_m6_t2_fixture.gd"

const Chronos := {"id": "chrono_potion", "rarity": "Legendary"}


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	check_profiles_and_events(root.get_node("BuildState"))
	check_branch("gormac", "ezmerelda")
	check_branch("ezmerelda", "gormac")
	check_last_life("Defeat")
	check_last_life("Encounter withdrawal")
	check_last_life("Mountain abandonment")
	check(no_generations(), "no persistent Adventure generation from mountain play")
	check_sentinels()
	print("M6 T3 combat: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_profiles_and_events(state) -> void:
	var boar: Monster = state.mountain_target_monster("boarceratops")
	var gormac: Monster = state.mountain_target_monster("gormac")
	var ezmerelda: Monster = state.mountain_target_monster("ezmerelda")
	var yeti: Monster = state.mountain_target_monster("yeti_chieftain")
	check(boar.hp == 100000 and boar.armor == 1200 and is_equal_approx(boar.poison_resistance, 9.0 / 14.0) and boar.block == 220 and boar.absorb == 220, "Boarceratops has the approved defenses")
	check(gormac.hp == 134750 and gormac.armor == 1750 and gormac.block == 150 and gormac.absorb == 40 and gormac.poison_resistance == 0.35 and gormac.crit_negation == 0.4 and gormac.dodge_chance == 0.15, "Gormac has the approved physical defenses")
	check(ezmerelda.hp == 139750 and ezmerelda.armor == 500 and ezmerelda.block == 20 and ezmerelda.absorb == 250 and ezmerelda.poison_resistance == 0.8 and ezmerelda.dodge_chance == 0.1, "Ezmerelda has the approved elemental defenses")
	check(yeti.hp == 148153 and yeti.armor == 750 and yeti.block == 30 and yeti.absorb == 30 and yeti.poison_resistance == 0.6, "Yeti has the approved base defenses")
	check(yeti.slow == 0.75 and yeti.suppress == 0.65, "Yeti has the approved aura")
	var practice := TrainingRoomState.new()
	check(practice.select_mountain_encounter("yeti_chieftain") and practice.encounter_duration_ms() == 62000, "Practice uses Yeti's authored duration")
	check(practice.select_mountain_encounter("mysterious_hermit") and practice.encounter_duration_ms() == 62000, "Practice uses Hermit's authored duration")
	check(practice.select_mountain_encounter("pumacorn") and practice.encounter_duration_ms() == 58000, "Practice uses Pumacorn's authored duration")
	check(practice.select_mountain_encounter("banshee_harpee") and practice.encounter_duration_ms() == 60000, "Harpee uses the default round duration")
	var hit := PhysicalDamageEffect.new()
	hit.amount = 65000.0
	var probe := Skill.new()
	probe.id = "test.mountain_probe"
	probe.base_execution_ms = 1000
	probe.min_execution_ms = 1000
	probe.effects = [hit]
	var stats := PlayerStats.new()
	var result := CombatResolver.resolve_with_potions([probe], stats, gormac, 60000, 7, true, [], true)
	check(result.is_valid and result.cast_events.any(func(event: CombatResolver.CastEvent) -> bool: return event.stun_duration_ms == 750), "Gormac stuns a direct hit over 12% of max HP")
	check(result.cast_events.size() >= 4 and result.cast_events[2].interrupt_triggered and result.cast_events[3].interrupt_skipped, "Gormac interrupts the third qualifying use and skips the next use")
	hit.amount = 1.0
	result = CombatResolver.resolve_with_potions([probe], stats, ezmerelda, 15000, 7, true, [], true)
	check(result.is_valid and result.cast_events.size() >= 10 and result.cast_events[9].cleanse_triggered and not result.tick_events.is_empty() and result.tick_events[0].time_ms == 2000, "Ezmerelda cleanses on the tenth attack and doubles natural Poison cadence")
	result = CombatResolver.resolve_with_potions([probe], stats, yeti, 4000, 7, true, [], true)
	check(result.is_valid and not result.cast_events.is_empty() and result.cast_events[0].time_ms == 1750 and not result.tick_events.is_empty() and result.tick_events[0].time_ms == 1650, "Yeti applies the approved execution and natural Poison cadence modifiers")
	var opening_death := [{"id": "death_potion", "rarity": "Basic"}]
	var dummy := Monster.new()
	dummy.hp = 225
	result = CombatResolver.resolve_with_potions([], stats, dummy, 60000, 7, true, opening_death, true)
	check(result.is_valid and result.is_win and result.duration_ms == 0 and result.cast_events.is_empty() and result.tick_events.is_empty() and result.total_damage == 0 and result.total_health_removed == 225, "opening health removal wins before all combat events")
	dummy.hp = 1
	result = CombatResolver.resolve_with_potions([probe], stats, dummy, 1000, 7, true, [], true)
	check(result.is_valid and result.is_win and result.duration_ms == 1000 and result.cast_events.size() == 1, "lethal cast at the deadline wins")
	stats.poison_damage_per_tick = 100.0
	result = CombatResolver.resolve_with_potions([probe], stats, dummy, 4000, 7, true, [{"id": "poison_potion", "rarity": "Basic"}], true)
	check(result.is_valid and result.is_win and result.duration_ms == 1000 and result.cast_events.is_empty() and result.tick_events.size() == 1, "due killing Poison tick prevents the simultaneous cast and later ticks")
	result = CombatResolver.resolve([probe], stats, dummy, 4000, 7)
	check(result.is_valid and result.is_win and result.duration_ms == 4000 and result.cast_events.size() == 4, "ordinary combat keeps its full simulation window")
	check_killing_proc(probe, stats, dummy)
	check_forced_tick_playback(probe, stats, dummy)


func check_killing_proc(probe: Skill, stats: PlayerStats, dummy: Monster) -> void:
	dummy.hp = 50
	var child := Skill.new()
	child.id = "test.mountain_killing_proc"
	var hit := PhysicalDamageEffect.new()
	hit.amount = 100.0
	var steal := preload("res://scripts/resources/steal_gold_effect.gd").new()
	steal.amount = 3
	child.effects = [hit, steal]
	var repeat := TriggeredSkillEffect.new()
	repeat.skill = child
	repeat.chance = 1.0
	stats.triggered_skill_effects = [repeat, repeat]
	var result := CombatResolver.resolve_with_potions([probe], stats, dummy, 60000, 7, true, [], true)
	check(result.is_valid and result.is_win and result.duration_ms == 1000 and result.cast_events.size() == 2 and result.gold_stolen == 3, "killing proc keeps its own theft and prevents sibling and descendant procs")
	stats.triggered_skill_effects.clear()


func check_forced_tick_playback(probe: Skill, stats: PlayerStats, dummy: Monster) -> void:
	dummy.hp = 50
	probe.base_execution_ms = 500
	probe.min_execution_ms = 500
	probe.effects.append(preload("res://scripts/resources/forced_poison_tick_effect.gd").new())
	var poison := [{"id": "poison_potion", "rarity": "Basic"}]
	var result := CombatResolver.resolve_with_potions([probe], stats, dummy, 60000, 7, true, poison, true)
	var merged := CombatPlayback._merge_events(result)
	check(result.is_valid and result.is_win and result.duration_ms == 500 and merged.size() == 2 and not merged[0].is_tick and merged[1].is_tick, "cast impact plays before the same-time forced tick that ends combat")
	var playback := CombatPlayback.new()
	playback.start(result)
	playback.skip()
	check(playback.elapsed_ms() == 500 and playback.countdown_remaining_ms() == 59500, "early victory freezes the remaining timer at its final event")
	check(is_equal_approx(CombatRecap.summarize(result, dummy).required_dps, 50.0 / 60.0), "short victory uses the full authorized time to calculate required DPS")
	stats.legendary_arctic_mittens = true
	result = CombatResolver.resolve_with_potions([probe], stats, dummy, 60000, 7, false, poison, true)
	check(is_equal_approx(CombatRecap.summarize(result, dummy).required_dps, 50.0 / 80.0), "required DPS accounts for Arctic Mittens' clock rate")
	stats.legendary_arctic_mittens = false
	result = CombatResolver.resolve_with_potions([probe], stats, dummy, 4000, 7, false, poison)
	merged = CombatPlayback._merge_events(result)
	playback.start(result)
	playback.skip()
	check(merged.size() > 2 and merged[0].is_tick and not merged[1].is_tick and playback.countdown_remaining_ms() == 0, "ordinary forced-tick playback retains its sequence and full countdown")


func check_branch(chosen: String, other: String) -> void:
	var state = fresh_mountain_fixture(true)
	state.ranked_build = null
	var registry := BuildContentRegistry.adventure()
	var thief := registry.trees["tree.thief"] as SubclassTree
	state.add_talent_points(1)
	var unlocked: bool = state.configure_ranked_build(thief) and state.select_talent(registry.talents["talent.keen_eye"])
	unlocked = unlocked and state.unlocked_skills().any(func(skill: Skill) -> bool: return skill.id == "skill.steal")
	check(unlocked, "invest one Thief point to unlock Steal")
	if not unlocked: return
	var candidate = SaveSystem.detached_candidate(state)
	candidate.cathedral_blessings = [CathedralFixture.blessing_record("time", GearItem.Tier.LEGENDARY)]
	var potion := Chronos.duplicate()
	potion.instance_id = Phase7AdventureState.allocate(candidate.phase7, "instance")
	candidate.carried_potions = [potion]
	var prepared := SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id())
	check(prepared, "carry Chronos and Time blessing: " + SaveSystem.last_error)
	candidate.free()
	if not prepared: return
	var before := SaveSystem._serialize(state)
	check(state.begin_mountain_ascent() and not state.can_visit_town() and not state.can_respec(), "ascent leaves town services and refunds inaccessible")
	var ascent: String = state.phase7.mountain.ascent_id
	check(not state.can_enter_playable_mountain_encounter(chosen), "first fork cannot be skipped")
	check(enter_playable(state, "boarceratops"), "enter the required Boarceratops round")
	var stale: Dictionary = state.mountain_round_context()
	check(state.use_fight_potion(potion.instance_id), "apply Chronos to the actual entered round")
	prepare_controlled_steal(state, 1.0)
	check(not state.resolve_mountain_round(stale).is_valid, "stale captured round context cannot resolve")
	var result := settle_actual(state, false)
	if not result.is_valid: return
	check(result.nominal_duration_ms == 82000 and result.duration_ms == 82000 and result.gold_stolen > 0, "loss runs full Chronos and blessing window and earns native theft")
	check(state.phase7.lives == 2 and state.applied_fight_potions.is_empty() and state.cathedral_blessings[0].attempts == 4, "loss charges one life, one potion and one blessing attempt")
	check(state.retry_mountain_round(), "retry from the original Boarceratops entry")
	prepare_controlled_steal(state, 50000.0)
	result = settle_actual(state, true)
	if not result.is_valid: return
	check(result.nominal_duration_ms == 70000 and result.duration_ms < result.nominal_duration_ms and result.gold_stolen > 0, "killing Steal pays native theft and ends the modified round immediately")
	check(state.advance_mountain_round() and not state.can_enter_playable_mountain_encounter("boarceratops"), "acknowledge victory and close the cleared node")
	check(enter_playable(state, other) and state.phase7.expedition.branches.is_empty(), "inspecting/entering the other fork does not commit it")
	check(state.flee_mountain_encounter() and state.phase7.lives == 1 and state.phase7.expedition.withdrawal_covered and state.mountain_abandonment_cost() == 0, "flee charges once, keeps the checkpoint and covers immediate exit")
	check(state.phase7.mountain.checkpoints.has(other) and enter_playable(state, chosen), "a fled encounter does not close its alternate route")
	prepare_controlled_steal(state, 50000.0)
	if not settle_actual(state, true).is_valid: return
	check(not state.phase7.expedition.withdrawal_covered, "settled new attempt clears paid withdrawal coverage")
	check(state.advance_mountain_round() and state.phase7.expedition.branches.boarceratops == chosen and not state.can_enter_playable_mountain_encounter(other), "winning one fork closes its sibling")
	check(enter_playable(state, "yeti_chieftain"), "enter Yeti after the chosen fork")
	check(state.current_target_duration_ms() == 62000, "Adventure uses Yeti's authored duration")
	prepare_controlled_steal(state, 50000.0)
	result = settle_actual(state, true)
	if not result.is_valid: return
	check(result.nominal_duration_ms == 72000, "Time blessing extends Yeti's 62-second base round")
	check(state.advance_mountain_round() and state.mountain_abandonment_cost() == 1, "uncovered exit after combat has a life cost")
	check(state.can_enter_playable_mountain_encounter("mysterious_hermit") and state.mountain_target_monster("finale") != null, "upper route opens after Yeti and finale has an authored profile")
	var latest := SaveSystem._serialize(state)
	for field in ["shop_offers", "town_potion_offers", "town_upgrade_offers", "town_services", "completed_contract_count", "shop_round_index", "pending_contract_offers"]:
		check(snapshot_equal(before[field], latest[field]), "ascent preserves " + field)
	check(before.build.earned_talent_points == latest.build.earned_talent_points, "ascent neither grants nor spends talent points")
	check(state.phase7.reserved_offer_id == before.phase7.reserved_offer_id and state.phase7.mountain.ascent_id == ascent, "ascent preserves reserved contract and ascent identity")


func check_last_life(cause: String) -> void:
	var state = fresh_mountain_fixture()
	state.phase7.lives = 1
	check(state.begin_mountain_ascent() and enter_playable(state, "boarceratops"), "start one-life " + cause)
	match cause:
		"Defeat":
			state.set_locked(true)
			settle_actual(state, false)
		"Encounter withdrawal":
			check(state.flee_mountain_encounter(), "flee spends the last life")
		"Mountain abandonment":
			state.selected_class = state.selected_class.duplicate(true)
			state.selected_class.base_stats.physical_damage_multiplier = 50000.0
			var rotation: Array[Skill] = [load("res://data/skills/stab.tres") as Skill]
			state.set_rotation(rotation)
			state.set_locked(true)
			settle_actual(state, true)
			check(state.advance_mountain_round() and state.abandon_mountain_ascent() and state.phase7.mountain.is_empty(), "abandon spends the last life and clears the ascent")
	check(state.phase7.lives == 0 and state.phase7.status == "failed" and state.phase7.cause == cause and not state.can_visit_town() and not state.retry_mountain_round() and not SaveSystem.suspend_run(state), "one-life " + cause + " ends Adventure")


func enter_playable(state, id: String) -> bool:
	return state.can_enter_playable_mountain_encounter(id) and state.enter_mountain_encounter(id, state.phase7.revision, state.next_adventure_action_id(), true)


func prepare_controlled_steal(state, multiplier: float) -> void:
	# Change detached fixture stats only. Keep the real authored skill, target,
	# resolver, seeded attempt, and transaction in the tested path.
	state.selected_class = state.selected_class.duplicate(true)
	state.selected_class.base_stats.crit_chance = 1.0
	state.selected_class.base_stats.physical_damage_multiplier = multiplier
	var rotation: Array[Skill] = [load("res://data/skills/steal.tres") as Skill]
	state.set_rotation(rotation)
	state.set_locked(true)


func settle_actual(state, won: bool) -> CombatResolver.CombatResult:
	var context: Dictionary = state.mountain_round_context()
	var gold_before: int = state.gold
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context, true)
	var matches: bool = result.is_valid and result.is_win == won and result.combat_rng != null and result.combat_rng.seed == context.get("seed")
	check(matches, "resolve seeded %s: %s" % [context.get("encounter", "missing round"), result.failure])
	if not matches:
		result.is_valid = false
		return result
	check(state.gold == gold_before, "simulation leaves wallet unchanged before commit")
	var committed: bool = state.commit_mountain_round_result(result, {}, context.revision, context.action_id)
	check(committed, "commit actual attempt: " + SaveSystem.last_error)
	if not committed:
		result.is_valid = false
		return result
	check(state.gold == gold_before + result.gold_stolen and state.phase7.result.stolen_gold == result.gold_stolen, "commit credits exactly native theft")
	check(not state.commit_mountain_round_result(result, {}, context.revision, context.action_id) and state.gold == gold_before + result.gold_stolen, "duplicate result cannot credit theft twice")
	check(state.current_reward() == null and state.reward_result_basis.is_empty() and state.pending_reward_choices.is_empty(), "mountain round produces no victory rewards")
	return result
