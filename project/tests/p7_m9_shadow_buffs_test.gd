extends "res://tests/p7_memory_gameplay_test.gd"

const Hover = preload("res://scripts/ui/skill_hover_formatter.gd")
const Feedback = preload("res://scripts/ui/skill_category_preview_style.gd")
const BuffText = preload("res://scripts/ui/combat_effect_text.gd")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Shadow profiles")
	var registry := BuildContentRegistry.adventure()
	var shadow: SubclassTree = registry.trees["tree.shadow"]
	var rogue: ClassDef = registry.classes["class.rogue"]
	var gear: Array[GearItem] = [load("res://data/gear/crude_dagger.tres")]
	var build := RankedBuild.new()
	var ranks := {"talent.shadow.snake_oil": 4, "talent.shadow.coated_weapons": 1, "talent.shadow.deception": 5,
		"talent.shadow.death_pact": 2, "talent.shadow.death_touch": 3}
	check(build.configure(shadow, null, 15, ranks), "build the 15/0 Shadow trial allocation")
	var resolved := BuildResolver.resolve_ranked_build(rogue, build, gear)
	check(resolved.error.is_empty(), "resolve the live Shadow build")
	if failed: return
	var stats: PlayerStats = resolved.stats
	check(is_equal_approx(stats.elemental_proc_chance, 1.0), "Shadow has a 100% chance for crits to apply Poison")
	check(is_equal_approx(stats.bonus_physical_damage, 15.0), "primary Shadow gains one base physical damage per Shadow point")
	var view = load("res://scripts/ui/ranked_talent_view.gd").new()
	check(view.bonus_summary(shadow, true).to_lower().contains("+1 base physical damage per invested point"), "the Talent Tree names the physical bonus")
	check(view.bonus_summary(shadow, false) == "Bonus: NONE", "secondary Shadow gains no per-point bonus")
	view.free()

	var presence: Skill
	var stab: Skill
	var beguiling_strike: Skill
	for skill: Skill in resolved.skills:
		match skill.id:
			"skill.beguiling_presence": presence = skill
			"skill.stab": stab = skill
			"skill.toxic_flurry": beguiling_strike = skill
	check(presence != null and stab != null and beguiling_strike != null, "live allocation unlocks the expected skills")
	if failed: return
	var wording: String = Hover.model(presence, null).effect
	check(wording.contains("+2 Base Elemental Damage") and wording.contains("immune to Cleanse") and wording.contains("zero stacks"),
		"skill hover explains the per-stack bonus and unconditional Cleanse protection")
	check(BuffText.rule_for("buff.beguiling_presence").contains("Immune to Cleanse"), "timed buff tooltip explains the protection")
	_check_cleanse_lifetime(presence, stab, stats)
	_check_consumption(presence, beguiling_strike, stats)
	print("Shadow buffs: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func _check_cleanse_lifetime(presence: Skill, stab: Skill, stats: PlayerStats) -> void:
	var target := Monster.new()
	target.hp = 100000000
	target.cleanse_threshold = 1
	stats.increased_buff_duration = 0.2
	var result := CombatResolver.resolve([presence, stab] as Array[Skill], stats, target, 18000, 83501)
	check(result.is_valid, "zero-Decay Cleanse fight resolves")
	var granted := _first_presence_grant(result)
	check(not granted.is_empty(), "zero-Decay cast grants a timed Presence instance")
	if failed: return
	var started: int = granted.time_ms
	var buff: Dictionary = granted.payload.after
	check(buff.units == 0 and buff.magnitude == 0.0 and buff.crit_chance_bonus == 0.0,
		"zero-Decay Presence grants immunity without per-stack bonuses")
	check(buff.expires_at_ms - started == 12000, "Cleanse immunity uses the full scaled Presence duration")
	check(Feedback.outcome(result.cast_events[0]) == "Cleanse Immunity", "zero-Decay cast reports Cleanse Immunity")
	var protected := 0
	var cleanses_after := 0
	for cast in result.cast_events:
		if cast.skill.id != stab.id or cast.cooldown_blocked: continue
		if cast.time_ms >= started and cast.time_ms < buff.expires_at_ms:
			if not cast.cleanse_triggered and int(cast.status_snapshot.poison) > 0:
				protected += 1
		elif cast.time_ms >= buff.expires_at_ms and cast.cleanse_triggered and int(cast.status_snapshot.poison) == 0:
			cleanses_after += 1
	check(protected > 0 and cleanses_after > 0, "Poison survives Cleanse attempts while protected and clears again after expiry")


func _check_consumption(presence: Skill, beguiling_strike: Skill, stats: PlayerStats) -> void:
	var target := Monster.new()
	target.hp = 100000000
	var result := CombatResolver.resolve([beguiling_strike, presence] as Array[Skill], stats, target, 6000, 83501)
	check(result.is_valid, "fueled Presence fight resolves")
	var granted := _first_presence_grant(result)
	check(not granted.is_empty(), "fueled Presence grants its instance")
	if failed: return
	var buff: Dictionary = granted.payload.after
	check(int(buff.units) > 0 and is_equal_approx(float(buff.magnitude), 2.0 * int(buff.units)),
		"Presence grants two base elemental damage per Decay consumed")
	for cast in result.cast_events:
		if cast.skill.id != presence.id or cast.cooldown_blocked: continue
		var consumption: Dictionary = cast.status_transactions.filter(func(event): return event.get("consumed", 0) > 0).front()
		check(consumption.consumed == buff.units and int(cast.status_snapshot.decay) == 0, "Presence consumes all Decay")
		break


func _first_presence_grant(result: CombatResolver.CombatResult) -> Dictionary:
	for event in result.trace.presentation_records:
		if event.kind == "effect_lifecycle" and event.lifecycle_reason == "granted" and event.payload.get("effect_id") == "beguiling_presence":
			return event
	return {}
