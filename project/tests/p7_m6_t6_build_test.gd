extends SceneTree

const Encounters := preload("res://scripts/systems/mountain_encounter_catalog.gd")
const Cathedral := preload("res://scripts/systems/cathedral_service.gd")
const LiveLegendary := preload("res://scripts/systems/legendary_live_stats.gd")
const Rule := preload("res://scripts/resources/stat_derivation_rule.gd")
const ForcedPoisonTickEffect := preload("res://scripts/resources/forced_poison_tick_effect.gd")
const POOL := {"selected_offerings": ["boiling_pool"]}
const BERRIES := {"selected_offerings": ["mysterious_berries"]}

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	_check_mushroom()
	_check_pool()
	_check_mirror_roster()
	_check_mirror_skills()
	_check_berries()
	print("M6 T6 build: ", "PASS" if failures == 0 else "FAIL", " (", checks, " checks)")
	quit(0 if failures == 0 else 1)


func _check_mushroom() -> void:
	var entry := {"selected_offerings": ["glowing_mushroom", "chilling_kiss"]}
	for round_number in range(1, 4):
		var base := Encounters.monster("finale", round_number)
		var target := Encounters.monster("finale", round_number, {}, entry)
		var again := Encounters.monster("finale", round_number, {}, entry)
		check(target.hp == (480000 if round_number == 1 else 600000)
			and target.armor == (713 if round_number == 1 else 1200)
			and is_equal_approx(target.poison_resistance, 0.45 if round_number == 1 else 0.5),
			"Mushroom modifies the round %d starting profile" % round_number)
		check(target != again and target.hp == again.hp and target.armor == again.armor
			and target.block == base.block and target.absorb == base.absorb
			and target.id == base.id and target.display_name == base.display_name,
			"Mushroom applies once per round %d and preserves the remaining defenses" % round_number)
	check(Encounters.monster("boarceratops", 1, {}, entry).hp == 100000,
		"Mushroom applies only to finale profiles")


func _check_pool() -> void:
	var weapon := GearItem.new()
	weapon.id = "test.pool_weapon"
	weapon.tier = GearItem.Tier.UNIQUE
	var forged := modifier(StatCatalog.BASE_DAMAGE, 45.0)
	forged.original_roll = 30.0
	forged.forge_component = 15.0
	forged.slot_token = "a1"
	weapon.forge_locked = true
	weapon.forged_affix_slot = forged.slot_token
	weapon.affixes = [forged, modifier(StatCatalog.INCREASED_ATTACK_SPEED, -0.3, StatModifier.StatCategory.DRAWBACK),
		modifier(StatCatalog.COOLDOWN_REDUCTION, 0.2, StatModifier.StatCategory.RARE),
		modifier(StatCatalog.DISABLE_ENEMY_BLOCK, 1.0, StatModifier.StatCategory.SPECIAL)]
	var helm := GearItem.new()
	helm.slot = GearItem.SlotType.HELM
	helm.affixes = [modifier(StatCatalog.BASE_DAMAGE, 5.0), modifier(StatCatalog.INCREASED_ATTACK_SPEED, 0.1)]
	var talent := Talent.new()
	talent.id = "test.pool_talent"
	talent.stat_modifiers = [modifier(StatCatalog.BASE_DAMAGE, 7.0)]
	var ordinary := stats([weapon, helm], {}, [talent])
	var pooled := stats([weapon, helm], POOL, [talent])
	check(ordinary.derivation_error.is_empty() and pooled.derivation_error.is_empty(),
		"Pool fixtures resolve through the full stat sheet")
	check(ordinary.bonus_physical_damage == 57.0 and pooled.bonus_physical_damage == 12.0
		and is_equal_approx(ordinary.attack_speed, -0.2) and is_equal_approx(pooled.attack_speed, 0.1)
		and ordinary.cooldown_factor < 1.0 and pooled.cooldown_factor == 1.0
		and StatCatalog.DISABLE_ENEMY_BLOCK in ordinary.special_stat_ids
		and StatCatalog.DISABLE_ENEMY_BLOCK not in pooled.special_stat_ids,
		"Pool removes Basic, Rare, Unique, forged, and negative weapon contributions")
	check(pooled.weapon_damage_range() == ordinary.weapon_damage_range()
		and pooled.weapon_damage_tier == GearItem.Tier.UNIQUE and weapon.affixes.size() == 4
		and forged.value == 45.0 and forged.forge_component == 15.0,
		"Pool retains native weapon damage and the original forged item")
	var bejeweled := owned("bejeweled_push_dagger")
	var replacement := stats([bejeweled], POOL)
	check(replacement.bonus_physical_damage == 0.0 and is_equal_approx(replacement.min_cast_time_proc_chance, 0.4)
		and replacement.special_effects.legendary.bejeweled,
		"A replacement weapon is also filtered while retaining its Bejeweled proc")
	var wyvern := owned("wyvern_kriss")
	var wyvern_pool := stats([wyvern], POOL)
	check(wyvern_pool.bonus_base_elemental_damage == 0.0 and wyvern_pool.decay_chance == 0.0
		and wyvern_pool.poison_tick_interval_multiplier == 0.5 and wyvern_pool.special_effects.legendary.wyvern,
		"Pool preserves Wyvern's signature cadence while disabling its affixes")
	var restored := SaveSystem._gear_from_entry(SaveSystem._gear_entry_to_data(wyvern))
	check(stats([restored]).poison_tick_interval_multiplier == 0.5
		and stats([restored], POOL).poison_tick_interval_multiplier == 0.5
		and stats([restored], mirror(restored)).poison_tick_interval_multiplier == 1.0,
		"Wyvern's canonically serialized compatibility affix has the same cadence and suppression rules")
	var wyvern_both := stats([wyvern], {"selected_offerings": ["boiling_pool", "frosted_mirror"],
		"mirror_instance_id": wyvern.instance_id})
	check(wyvern_both.bonus_base_elemental_damage == 0.0 and wyvern_both.poison_tick_interval_multiplier == 1.0,
		"Mirror disables Wyvern's cadence independently of Pool")


func _check_mirror_roster() -> void:
	for authored: GearItem in LegendaryCatalog.all_items():
		var item := authored.duplicate(true) as GearItem
		item.instance_id = "selected-" + item.legendary_effect_id
		var replacement := authored.duplicate(true) as GearItem
		replacement.instance_id = "replacement-" + item.legendary_effect_id
		var effect: String = item.legendary_effect_id
		var entry := mirror(item)
		var ordinary := stats([item])
		var suppressed := stats([item], entry)
		var swapped := stats([replacement], entry, [], [], [item])
		var blessings := [Cathedral.blessing_record("inherit:" + effect, GearItem.Tier.LEGENDARY)]
		var inherited := stats([item], entry, [], blessings)
		check(ordinary.special_effects.legendary.get(effect, false)
			and not suppressed.special_effects.legendary.get(effect, false)
			and swapped.special_effects.legendary.get(effect, false)
			and inherited.special_effects.legendary.get(effect, false),
			"Mirror suppresses only the selected %s source" % effect)
		check(suppressed.derivation_error.is_empty() and suppressed.weapon_damage_range() == ordinary.weapon_damage_range()
			and suppressed.special_stat_ids == ordinary.special_stat_ids and item.affixes.size() == authored.affixes.size(),
			"Mirror preserves native damage and item stats for %s" % effect)
		if effect == "wyvern":
			check(suppressed.poison_tick_interval_multiplier == 1.0 and inherited.poison_tick_interval_multiplier == 0.5
				and ordinary.poison_tick_interval_multiplier == 0.5 and suppressed.bonus_base_elemental_damage == 8.0,
				"Inherited Wyvern preserves the effect without duplicating ordinary affixes")
		elif effect == "bejeweled":
			check(ordinary.min_cast_time_proc_chance == 0.4 and suppressed.min_cast_time_proc_chance == 0.0
				and inherited.min_cast_time_proc_chance == 0.4,
				"Mirror removes the selected Bejeweled proc and preserves the inherited proc")
		elif effect == "signet":
			check(ordinary.legendary_added_ias > 0.0 and suppressed.legendary_added_ias == 0.0
				and ordinary.legendary_added_physical > 0.0 and suppressed.legendary_added_physical == 0.0
				and LiveLegendary.chance(ordinary, ordinary.crit_chance) == 0.0
				and LiveLegendary.chance(suppressed, suppressed.crit_chance) > 0.0
				and LiveLegendary.chance(inherited, inherited.crit_chance) == 0.0,
				"Mirror restores crits unless an independent Signet supplies the conversions and drawback")
		elif effect == "bandit":
			check(ordinary.legendary_added_flat > 0.0 and suppressed.legendary_added_flat == 0.0
				and inherited.legendary_added_flat == ordinary.legendary_added_flat,
				"Mirror suppresses Bandit's live gold bonus by source")
	var negative := owned("signet_of_the_old_kings")
	negative.affixes.append(modifier(StatCatalog.INCREASED_ATTACK_SPEED, -0.25, StatModifier.StatCategory.DRAWBACK))
	check(is_equal_approx(stats([negative], mirror(negative)).attack_speed, -0.25),
		"Mirror retains ordinary negative affixes on the sacrificed Legendary")


func _check_mirror_skills() -> void:
	var rogue := load("res://data/classes/rogue.tres") as ClassDef
	var nightkiss := owned("nightkiss_kitana")
	var exsanguinate := nightkiss.unlocked_skills[0]
	var original := BuildResolver.resolve_unlocked_skills(rogue, [], [], [nightkiss])
	var suppressed := BuildResolver.resolve_unlocked_skills(rogue, [], [], [nightkiss], [], mirror(nightkiss))
	var first := original[0]
	var second := original[1]
	var sequence := BuildResolver.normalize_rotation([second, exsanguinate, first, second], suppressed)
	check(get_skill(original, exsanguinate.id) != null and get_skill(suppressed, exsanguinate.id) == null
		and sequence.removed == [exsanguinate.id] and sequence.rotation.map(func(skill): return skill.id) == [second.id, first.id, second.id],
		"Mirror removes sole-source Exsanguinate and preserves the sequence order and repeats")
	var decrepit := owned("decrepit_blade")
	var independent := Talent.new()
	independent.id = "test.ordinary_poison_strike"
	independent.unlocked_skills = [load("res://data/skills/poison_strike.tres")]
	var legendary := get_skill(BuildResolver.resolve_unlocked_skills(rogue, [], [independent], [decrepit]), "skill.poison_strike")
	var accessible := BuildResolver.resolve_unlocked_skills(rogue, [], [independent], [decrepit], [], mirror(decrepit))
	var retained := BuildResolver.normalize_rotation([legendary], accessible)
	check(legendary.effects[1] is ForcedPoisonTickEffect and retained.removed.is_empty()
		and retained.rotation[0].effects[1] is PoisonDamageEffect,
		"Mirror replaces a retained Poison Strike in the sequence with the ordinary unlocked definition")
	var cloak := owned("cloak_of_speed")
	var bladedancer := load("res://data/subclass_trees/bladedancer.tres") as SubclassTree
	var cloak_entry := mirror(cloak)
	var surviving_cut := BuildResolver.resolve_unlocked_skills(rogue, [bladedancer], [], [cloak], [], cloak_entry)
	var cloak_stats := BuildResolver.resolve_stats(rogue, [bladedancer], [], [cloak], 0, [], {}, [], [], cloak_entry)
	var inherited_cloak := stats([cloak], cloak_entry, [], [Cathedral.blessing_record("inherit:cloak", GearItem.Tier.LEGENDARY)])
	check(get_skill(surviving_cut, "skill.quick_cut") != null and not cloak_stats.special_effects.legendary.has("quick_cut")
		and inherited_cloak.special_effects.legendary.has("quick_cut")
		and inherited_cloak.special_effects.legendary.quick_cut.id == "skill.quick_cut",
		"Mirror keeps a separate Quick Cut unlock and an independent inherited proc")
	var umbral := owned("umbral_stiletto")
	var death_strike := umbral.unlocked_skills[0]
	independent.unlocked_skills = [death_strike]
	var deaths := BuildResolver.resolve_unlocked_skills(rogue, [], [independent], [umbral], [], mirror(umbral))
	check(get_skill(deaths, death_strike.id) != null and not stats([umbral], mirror(umbral)).special_effects.legendary.has("umbral"),
		"Mirror removes Umbral's enhancement while preserving an independent Death Strike unlock")


func _check_berries() -> void:
	var signet := owned("signet_of_the_old_kings")
	var bejeweled := owned("bejeweled_push_dagger")
	var helm := GearItem.new()
	helm.slot = GearItem.SlotType.HELM
	helm.affixes = [modifier(StatCatalog.COOLDOWN_REDUCTION, 0.3, StatModifier.StatCategory.RARE)]
	var talent := Talent.new()
	talent.id = "test.berries_fast_hands"
	talent.footwork_rank = 2
	talent.stat_modifiers = [modifier(StatCatalog.INCREASED_GOLD, 1.0)]
	var fast_hands := Rule.new()
	fast_hands.kind = "fast_hands"
	fast_hands.fraction = 0.5
	talent.stat_derivations = [fast_hands]
	var ordinary := stats([signet, bejeweled, helm], {}, [talent])
	var berries := stats([signet, bejeweled, helm], BERRIES, [talent])
	check(ordinary.attack_speed > 0.5 and berries.attack_speed == 0.0 and berries.legendary_added_ias == 0.0
		and berries.footwork_rank == ordinary.footwork_rank and berries.min_cast_time_proc_chance == 0.4
		and berries.cooldown_factor == ordinary.cooldown_factor and berries.legendary_signet
		and berries.legendary_added_physical == ordinary.legendary_added_physical,
		"Berries override Fast Hands and Signet speed while preserving other speed mechanics and Signet damage")
	var cursed := GearItem.new()
	cursed.affixes = [modifier(StatCatalog.INCREASED_ATTACK_SPEED, -0.25, StatModifier.StatCategory.DRAWBACK)]
	check(stats([cursed]).attack_speed < 0.0 and stats([cursed], BERRIES).attack_speed == 0.0,
		"Berries apply zero to a net negative attack-speed value")


func stats(equipped: Array[GearItem], entry: Dictionary = {}, talents: Array[Talent] = [], blessings: Array = [], carried: Array[GearItem] = []) -> PlayerStats:
	return BuildResolver.resolve_stats(null, [], talents, equipped, 300, carried, {},
		Cathedral.inherited_items(blessings), blessings, entry)


func mirror(gear: GearItem) -> Dictionary:
	return {"selected_offerings": ["frosted_mirror"], "mirror_instance_id": gear.instance_id}


func owned(name: String) -> GearItem:
	var item := (load("res://data/gear/" + name + ".tres") as GearItem).duplicate(true) as GearItem
	item.instance_id = "test-" + name
	return item


func get_skill(skills: Array[Skill], id: String) -> Skill:
	for skill in skills:
		if skill.id == id:
			return skill
	return null


func modifier(id: String, value: float, category := StatModifier.StatCategory.BASIC) -> StatModifier:
	var result := StatModifier.new()
	result.stat_id = id
	result.value = value
	result.original_roll = value
	result.category = category
	result.is_drawback = category == StatModifier.StatCategory.DRAWBACK
	return result


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)
