extends "res://tests/p7_m6_t2_fixture.gd"

const ForcedTick = preload("res://scripts/resources/forced_poison_tick_effect.gd")
const DefenseGrant = preload("res://scripts/resources/apply_defense_debuff_effect.gd")
const Consume = preload("res://scripts/resources/consume_status_effect.gd")
const Scheduler = preload("res://scripts/systems/combat_macro_scheduler.gd")
const Encounters = preload("res://scripts/systems/mountain_encounter_catalog.gd")
const POISON := {"id": "poison_potion", "rarity": "Basic"}
const TEARS := {"id": "fallen_angel", "rarity": "Legendary"}
const VIAL := "frozen_vial"
const CROWN := "frozen_crown"
const KISS := "chilling_kiss"
const POEM := "cryptic_poem"
const SONG := "haunting_song"
const BERRIES := "mysterious_berries"


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	check_vial()
	check_crown()
	check_kiss()
	check_song()
	check_poem()
	check_berries()
	check(no_generations(), "simulation creates no automatic suspension")
	check_sentinels()
	print("M6 T6 combat: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func target(hp: int = 10000) -> Monster:
	var value := Monster.new()
	value.id = "finale"
	value.hp = hp
	return value


func probe(id: String, amount: float, windup: int) -> Skill:
	var skill := Skill.new()
	skill.id = id
	skill.base_execution_ms = windup
	skill.min_execution_ms = windup
	if amount > 0.0:
		var hit := PhysicalDamageEffect.new()
		hit.amount = amount
		skill.effects.append(hit)
	return skill


func auto_cast(skill: Skill, source: Skill) -> TriggeredSkillEffect:
	var trigger := TriggeredSkillEffect.new()
	trigger.skill = skill
	trigger.chance = 1.0
	trigger.source_skill_ids = PackedStringArray([source.id])
	trigger.source_origin_kinds = PackedStringArray(["macro"])
	return trigger


func fight(rotation: Array[Skill], player: PlayerStats, enemy: Monster, duration: int, offerings: Array,
		signature: Dictionary = {}, potions: Array = [], round_number: int = 2) -> CombatResolver.CombatResult:
	var result := CombatResolver.resolve_with_potions(rotation, player, enemy, duration, 7, true, potions, true,
		{"round": round_number, "selected_offerings": offerings, "entry_signature": signature})
	check(result.is_valid, "valid combat for %s: %s" % [str(offerings), str(result.failure)])
	return result


func check_vial() -> void:
	var attack := probe("test.vial_root", 100.0, 500)
	var different := probe("test.vial_proc", 100.0, 500)
	var player := PlayerStats.new()
	player.poison_damage_per_tick = 100.0
	player.special_effects = {"damage_conversion": {"physical": true, "magical": true}}
	player.triggered_skill_effects = [auto_cast(different, attack), auto_cast(attack, attack)]
	var enemy := target()
	enemy.armor = 100
	enemy.poison_resistance = 0.5
	enemy.block = 10
	enemy.absorb = 5
	var entry := {"vial_physical": 500, "vial_elemental": 750}
	var first_round := fight([attack], player, enemy, 1000, [VIAL], {}, [POISON], 1)
	check(first_round.mountain_signature == {"vial_physical": 2, "vial_elemental": 1},
		"the Vial begins accumulating both reductions in round one")
	var comparison := fight([attack], player, enemy, 1000, [], {}, [POISON])
	var impaired := fight([attack], player, enemy, 1000, [VIAL], entry, [POISON])
	check(impaired.cast_events.size() == 6 and impaired.tick_events.size() == 1, "six physical executions and one Poison tick resolve")
	if impaired.cast_events.size() != 6 or impaired.tick_events.is_empty(): return
	for index in impaired.cast_events.size():
		var factor := 0.5 if index < 3 else 0.499
		check(is_equal_approx(impaired.cast_events[index].physical_damage, comparison.cast_events[index].physical_damage * factor),
			"originally physical packet %d takes one post-mitigation Vial multiplier despite both conversions" % index)
	check(impaired.tick_events[0].damage == comparison.tick_events[0].damage * 0.25,
		"converted Poison uses its original elemental multiplier after mitigation")
	check(impaired.mountain_signature == {"vial_physical": 502, "vial_elemental": 751} and entry == {"vial_physical": 500, "vial_elemental": 750},
		"only damaging same-skill retriggers and Poison ticks increment their own counters")
	var forced := probe("test.vial_forced", 0.0, 500)
	forced.effects = [ForcedTick.new()]
	player.special_effects = {"legendary": {"coil": true}}
	player.retrigger_chance = 1.0
	var stopped := fight([forced], player, target(), 1000, [VIAL], {"vial_elemental": 999}, [POISON])
	check(stopped.tick_events.size() > 3 and stopped.tick_events[0].origin_kind == "forced_tick"
		and stopped.tick_events[0].damage > 0.0 and stopped.mountain_signature.vial_elemental == 1000
		and stopped.tick_events.slice(1).all(func(tick): return tick.damage == 0.0),
		"the qualifying forced tick reaches 100% and repeated or natural ticks never get minimum damage back")
	player.retrigger_chance = 0.0
	var shutdown := fight([attack], player, target(), 1000, [VIAL], {"vial_physical": 999})
	check(shutdown.mountain_signature.vial_physical == 1000 and shutdown.cast_events.slice(3).all(func(event): return event.physical_damage == 0.0),
		"a qualifying physical retrigger reaches complete shutdown for subsequent casts and procs")


func check_crown() -> void:
	var attack := probe("test.crown", 100.0, 500)
	var enemy := target()
	enemy.block = 10.0
	enemy.absorb = 20.0
	var player := PlayerStats.new()
	player.crit_chance = 1.0
	player.finders_keepers_rank = 1
	var first_round := fight([attack], player, enemy, 1000, [CROWN], {}, [], 1)
	check(first_round.cast_events.size() == 2 and first_round.mountain_signature.get("crown") == 2
		and first_round.cast_events[1].stat_snapshot.effective_absorb == enemy.absorb + 1,
		"Crown gains affect the next hit in the same first round")
	var result := fight([attack], player, enemy, 10000, [CROWN], {"crown": 100},
		[TEARS, {"id": "shatter_bomb", "rarity": "Basic"}, {"id": "smoke_bomb", "rarity": "Basic"}])
	check(result.cast_events.size() == 20 and result.mountain_signature.get("crown", 0) == 120,
		"Crown keeps gaining while Tear suppression hides accumulated defenses")
	if result.cast_events.size() != 20: return
	check(result.cast_events[0].stat_snapshot.effective_block == -10.0 and result.cast_events[0].stat_snapshot.effective_absorb == -10.0,
		"Tears suppress base and Crown, retaining negative defense from bombs")
	check(result.cast_events[19].stat_snapshot.effective_block == 54.5 and result.cast_events[19].stat_snapshot.effective_absorb == 129.0,
		"Crown returns at the exact Tear deadline and combines with base before Finders Keepers and flats")
	player.special_effects = {"enemy_denial": {"block": true}}
	var denied := fight([attack], player, enemy, 500, [CROWN], {"crown": 100})
	check(denied.cast_events[0].stat_snapshot.effective_block == 0.0 and denied.mountain_signature.crown == 101,
		"individual block denial does not stop Crown gains")
	player.special_effects.clear()
	player.finders_keepers_rank = 0
	player.poison_damage_per_tick = 75.0
	player.critical_poison_enabled = true
	var shutdown := fight([attack], player, enemy, 1000, [VIAL, CROWN], {"crown": 100, "vial_physical": 1000}, [POISON])
	check(shutdown.mountain_signature.crown == 101 and shutdown.mountain_signature.get("vial_elemental", 0) == 1
		and shutdown.cast_events.all(func(event): return event.physical_damage == 0.0),
		"zero physical crits under Vial earn nothing while a positive critical Poison tick earns both counters")
	var repeat := probe("test.lethal_repeat", 40.0, 500)
	player.triggered_skill_effects = [auto_cast(repeat, repeat)]
	var kill := fight([repeat], player, target(140), 2000, [VIAL, CROWN, KISS])
	check(kill.is_win and kill.duration_ms == 500 and kill.cast_events.size() == 2 and kill.tick_events.is_empty()
		and kill.mountain_signature == {"crown": 2, "vial_physical": 1}, "the lethal retrigger awards both counters before combat ends")
	player.triggered_skill_effects.clear()
	CathedralFixture.apply_stats(player, [CathedralFixture.blessing_record("defense_10", GearItem.Tier.LEGENDARY)])
	var pen := DefenseGrant.new()
	pen.status = "penetration"
	pen.base_stacks = 30
	attack.effects.append(pen)
	var blessed := fight([attack], player, enemy, 1000, [CROWN], {"crown": 100})
	check(blessed.presentation_initial.finale_defenses == {"block": 0.0, "absorb": 0.0}
		and blessed.cast_events.back().stat_snapshot.effective_block == -30.0
		and blessed.mountain_signature.crown == 102, "Cathedral suppression retains Penetration and full underlying Crown growth")


func check_kiss() -> void:
	var hit := probe("test.kiss_start", 100, 100)
	var blank := probe("test.kiss_zero", 0, 700)
	var finish := probe("test.kiss_finish", 930, 800)
	var player := PlayerStats.new()
	var won := fight([hit, blank, finish], player, target(1000), 1600, [KISS])
	check(won.is_win and won.duration_ms == 1600 and is_equal_approx(won.enemy_healing, 30.0)
		and is_equal_approx(won.total_health_loss(), 1000.0), "Kiss heals from exactly +500ms, ignoring zero damage, before a lethal deadline hit")
	if not won.enemy_healing_events.is_empty():
		check(won.enemy_healing_events[0].start_ms == 600 and won.enemy_healing_events.back().time_ms == 1600
			and won.enemy_healing_events.back().sequence < won.cast_events.back().sequence,
			"healing timeline precedes same-time cast damage and stops at victory")
	var finishing_hit := finish.effects[0] as PhysicalDamageEffect
	finishing_hit.amount = 929.0
	var lost := fight([hit, blank, finish], player, target(1000), 1600, [KISS])
	check(not lost.is_win and lost.total_damage == 1029.0 and is_equal_approx(lost.total_health_loss(), 999.0),
		"timeout uses remaining HP even if cumulative damage exceeded max HP")
	var tiny := probe("test.kiss_tiny", 1, 100)
	var clipped := fight([tiny, probe("test.kiss_wait", 0, 5000)], player, target(1000), 2000, [KISS])
	check(clipped.enemy_healing == 1.0 and clipped.total_health_loss() == 0.0 and clipped.enemy_healing_events.size() == 1
		and is_equal_approx(clipped.enemy_healing_events[0].end_ms, 600.0 + 100.0 / 3.0), "Kiss clips to max HP and records when it fills")
	player.poison_damage_per_tick = 1000.0
	var due := probe("test.kiss_due", 5000, 1000)
	var poison_first := fight([due], player, target(1000), 1000, [KISS, VIAL], {}, [POISON])
	check(poison_first.is_win and poison_first.cast_events.is_empty() and poison_first.tick_events.size() == 1
		and poison_first.mountain_signature.vial_elemental == 1, "due Poison wins before a same-time deadline cast")
	var death := fight([hit], player, target(100), 1000, [KISS, CROWN], {}, [{"id": "death_potion", "rarity": "Basic"}])
	check(death.is_win and death.duration_ms == 0 and death.enemy_healing_events.is_empty() and death.mountain_signature.is_empty(),
		"immediate Death Potion kill never starts healing or earns a signature counter")
	var modified := Encounters.monster("finale", 1, {}, {"selected_offerings": ["glowing_mushroom", KISS]})
	var death_potion := {"id": "death_potion", "rarity": "Legendary"}
	var wait := probe("test.kiss_mushroom", 0.0, 5000)
	var scaled := fight([wait], player, modified, 1000, [KISS, "glowing_mushroom"], {}, [death_potion])
	check(modified.hp == 480000 and is_equal_approx(scaled.enemy_healing, 7200.0),
		"Kiss heals 3% per second from Mushroom's once-modified maximum HP")
	var filled := fight([wait], player, modified, 2500, [KISS, "glowing_mushroom"], {}, [death_potion])
	check(filled.enemy_healing == 25000.0 and filled.total_health_loss() == 0.0,
		"Mushroom increases the healing rate while Kiss clips the restored health at max HP")
	var shutoff := probe("test.kiss_vial", 10000.0, 100)
	player.triggered_skill_effects = [auto_cast(shutoff, shutoff)]
	var impaired := fight([shutoff], player, target(1000), 1000, [KISS, VIAL], {"vial_physical": 999})
	check(impaired.total_damage == 20.0 and is_equal_approx(impaired.enemy_healing, 12.0)
		and impaired.mountain_signature.vial_physical == 1000, "repeated zero-damage Vial hits do not restart the Kiss delay")


func check_song() -> void:
	var active := probe("test.song_cooldown", 10, 100)
	active.cooldown_ms = 500
	var free := probe("test.song_native_zero", 10, 100)
	var player := PlayerStats.new()
	player.cooldown_factor = 0.0
	player.triggered_skill_effects = [auto_cast(active, free)]
	var result := fight([active, active.duplicate() as Skill, free], player, target(), 1000, [SONG])
	var paid := result.cast_events.filter(func(event): return event.skill.id == active.id and event.origin_kind == "macro" and not event.cooldown_blocked)
	var skipped := result.cast_events.filter(func(event): return event.skill.id == active.id and event.cooldown_blocked)
	var zero := result.cast_events.filter(func(event): return event.skill.id == free.id and event.physical_damage > 0.0)
	var repeats := result.cast_events.filter(func(event): return event.skill.id == active.id and event.origin_kind != "macro" and event.physical_damage > 0.0)
	check(paid.size() == 1 and skipped.size() > 1 and zero.size() > 1 and repeats.size() == zero.size(),
		"Song locks across duplicate slots and zero reduced cooldown, retaining native-zero and free triggers")
	var scheduler := Scheduler.new()
	var started := scheduler.start(active, 100, 1.0, true)
	check(started.is_empty() and scheduler.reduce_running_cooldowns(100, 5000).is_empty() and scheduler.is_locked(active.id),
		"running-cooldown recovery cannot change a Song lock")
	var fresh := fight([active], player, target(), 100, [SONG])
	check(fresh.cast_events.size() == 1 and fresh.cast_events[0].physical_damage > 0.0 and fresh.cast_events[0].song_locked,
		"a new round starts available and the deadline cast can use the skill")
	var parry := probe("skill.parry_strike", 10, 100)
	parry.cooldown_ms = 500
	player.readiness_enabled = true
	var no_resource := fight([parry], player, target(), 100, [SONG])
	check(no_resource.cast_events.size() == 1 and no_resource.cast_events[0].resource_unavailable and not no_resource.cast_events[0].song_locked,
		"missing Readiness does not spend the Song use")
	var dodge := target()
	dodge.dodge_chance = 1.0
	var dodged := fight([active], player, dodge, 100, [SONG])
	check(dodged.cast_events[0].was_dodged and dodged.cast_events[0].song_locked,
		"a completed attack still spends its Song use when dodged")
	var clipped := fight([active], player, target(), 99, [SONG])
	check(clipped.cast_events.is_empty() and not clipped.trace.counts.has("cooldown_started"), "clipped windup never starts a cooldown")


func check_poem() -> void:
	var attack := probe("skill.quick_cut", 10.0, 100)
	attack.poison_stacks_applied = 2
	var shred := ArmorReductionEffect.new()
	shred.amount = 399
	var decay := PoisonResistanceReductionEffect.new()
	var defense := DefenseGrant.new()
	defense.status = "penetration"
	defense.base_stacks = 51
	attack.effects.append_array([shred, decay, defense])
	var consume := probe("test.poem_consume", 0, 100)
	consume.category = Skill.Category.DEBUFF
	var consume_effect := Consume.new()
	consume_effect.status = "poison"
	consume_effect.amount = 3
	consume.effects.append(consume_effect)
	var player := PlayerStats.new()
	player.bonus_poison_stacks = 3
	player.bonus_decay_stacks = 4
	player.poison_stack_cap = 5
	player.footwork_rank = 1
	player.bonus_footwork_stacks = 8
	player.readiness_enabled = true
	var result := fight([attack, consume], player, target(), 200, [POEM], {}, [POISON])
	if result.cast_events.size() != 2:
		check(false, "Poem fixture resolves both casts")
		return
	var cast := result.cast_events[0]
	check(result.poison_stack_cap == 3 and result.presentation_initial.poison == 3 and cast.poison_stacks_applied == 3,
		"Poem rounds odd Poison grants and finite caps up, including opening applications")
	check(cast.shred_stacks_applied == 200 and cast.decay_stacks_applied == 3 and cast.status_snapshot.defenses.block == -25.0,
		"Poem applies after bonuses, halves defense-debuff caps, and keeps Decay uncapped")
	check(result.cast_events[1].status_transactions[0].consumed == 3 and result.cast_events[1].status_transactions[0].requested_consumption == 3,
		"Poem preserves both actual and requested consumption")
	var evidence: Array[Dictionary] = result.trace.records.filter(func(record): return record.kind == "effect_lifecycle" and record.payload.effect_id == "footwork" and record.lifecycle_reason == "granted")
	check(evidence.size() == 1 and evidence[0].payload.requested == 5 and evidence[0].payload.stacks_after == 3,
		"Footwork grant rounds 9 to 5 and finite cap rounds 5 to 3")
	var longer := fight([attack], player, target(), 2000, [POEM])
	check(longer.cast_events.back().status_snapshot.shred == 250 and longer.cast_events.back().status_snapshot.decay == 60,
		"Shred stops at its halved cap and uncapped Decay keeps growing")
	player.triggered_skill_effects = [auto_cast(attack, attack)]
	var parry := probe("skill.parry_strike", 10.0, 100)
	var readiness := fight([attack, parry], player, target(), 200, [POEM])
	check(readiness.cast_events.back().skill == parry and not readiness.cast_events.back().resource_unavailable
		and readiness.cast_events.back().lifecycle_snapshot.readiness_consumed == 1,
		"Readiness grants and spends its normal permission charge under Poem")


func check_berries() -> void:
	var attack := probe("test.berries", 10.0, 400)
	attack.min_execution_ms = 100
	var player := PlayerStats.new()
	player.attack_speed = 2.0
	player.hastened_poison_rank = 5
	player.accelerant_rank = 5
	player.poison_damage_per_tick = 10
	player.crit_chance = 1.0
	player.special_effects = {"legendary": {"wingjammer": true}}
	CathedralFixture.apply_stats(player, [CathedralFixture.blessing_record("poison_rate", GearItem.Tier.LEGENDARY)])
	var enemy := target()
	enemy.slow = 0.5
	var fast := fight([attack], player, enemy, 18000, [BERRIES], {},
		[POISON, {"id": "potion_of_speed", "rarity": "Master"}])
	check(fast.cast_events.size() == 30 and fast.cast_events[0].time_ms == 600 and fast.cast_events.back().time_ms == 18000
		and fast.tick_events.size() == 36 and fast.tick_events[0].tick_interval_ms == 500,
		"Berries fixes speed at zero despite potion, preserving Slow and Cathedral Poison cadence")
	check(fast.trace.counts.has("legendary_buff_grant") and fast.cast_events.all(func(event): return event.stat_snapshot.attack_speed == 0.0)
		and fast.trace.records.filter(func(record): return record.kind == "cast_start").all(func(record): return record.payload.attack_speed == 0.0),
		"Berries displays zero live attack speed while Wingjammer grants Dash stacks")
	player.legendary_signet = true
	player.critical_poison_enabled = true
	player.special_effects = {"damage_conversion": {"physical": true}}
	enemy.armor = 100
	enemy.poison_resistance = 1.0
	var signet := fight([attack], player, enemy, 600, [BERRIES], {}, [POISON, {"id": "potion_of_speed", "rarity": "Master"}])
	check(signet.cast_events.size() == 1 and signet.cast_events[0].stat_snapshot.attack_speed == 0.0
		and signet.cast_events[0].physical_damage > 10.0 and not signet.cast_events[0].is_crit
		and signet.tick_events[0].damage == 6.0 and not signet.tick_events[0].is_crit,
		"Berries removes Signet's crit-derived speed but preserves physical scaling, conversion and crit denial")
	player.legendary_signet = false
	player.special_effects.clear()
	player.attack_speed = -0.5
	player.min_cast_time_proc_chance = 1.0
	var minimum := fight([attack], player, enemy, 100, [BERRIES])
	check(minimum.cast_events.size() == 1 and minimum.cast_events[0].time_ms == 100 and minimum.cast_events[0].min_cast_time_proc_applied,
		"Berries preserves Bejeweled minimum-cast procs")
	player.min_cast_time_proc_chance = 0.0
	var negative := fight([attack], player, enemy, 600, [BERRIES])
	check(negative.cast_events.size() == 1 and negative.cast_events[0].time_ms == 600, "Berries also removes net negative speed")
	var ordinary := CombatResolver.resolve([attack], player, enemy, 600, 7)
	check(ordinary.cast_events.is_empty(), "ordinary combat keeps its original speed and full-window scheduling")
	var quick := probe("skill.quick_cut", 10.0, 100)
	var plunge := probe("skill.leaping_plunge", 10.0, 1000)
	plunge.min_execution_ms = 500
	player.footwork_rank = 5
	var footwork := fight([quick, plunge], player, target(), 900, [BERRIES])
	check(footwork.cast_events.size() == 2 and footwork.cast_events.back().time_ms == 900
		and footwork.cast_events.back().lifecycle_snapshot.footwork_consumed == 1,
		"Berries preserves Fancy Footwork's direct execution-time reduction")
