extends "res://tests/p7_memory_gameplay_test.gd"

const Cathedral = preload("res://scripts/systems/cathedral_service.gd")
const Tier = GearItem.Tier
const Ranges = preload("res://scripts/systems/item_modification_catalog.gd")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated Cathedral profiles")
	check(Phase7AdventureBoundary.initialize(), "initialize release boundary")
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "materialize town stock")
	var rng := RandomNumberGenerator.new()
	rng.seed = 784
	var candidate = SaveSystem.detached_candidate(state)
	candidate.gold = 1000
	candidate.cathedral_intro_beat = 2
	candidate.equipped_weapon = GearGenerator.generate(Tier.MASTER, GearItem.SlotType.WEAPON, rng)
	candidate.inventory = [
		GearGenerator.generate(Tier.BASIC, GearItem.SlotType.HELM, rng),
		GearGenerator.generate(Tier.CURSED, GearItem.SlotType.ARMOR, rng),
		GearGenerator.generate(Tier.UNIQUE, GearItem.SlotType.CHARM, rng),
	] as Array[GearItem]
	for index in candidate.potion_capacity():
		candidate.carried_potions.append({"id": "poison_potion", "rarity": "Basic",
			"instance_id": Phase7AdventureState.allocate(candidate.phase7, "instance")})
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "publish full-storage fixture: " + SaveSystem.last_error)
	candidate.free()
	_tables()
	_transformations(state, rng)
	_pending_rewards(state)
	_blessing_attempts(state)
	_blessing_combat_rules()
	print("Cathedral: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func _tables() -> void:
	for tier: int in Cathedral.BLOCKS:
		var row: Array = Cathedral.BLOCK_WEIGHTS[tier]
		var boundary := 0
		for index in row.size():
			check(Cathedral.bucket(row, boundary) == index and Cathedral.bucket(row, boundary + row[index] - 1) == index, "each approved rarity block has exact ticket boundaries")
			boundary += row[index]
		check(boundary == 10000 and Cathedral.price(tier, 2) == 4 * Cathedral.price(tier, 0), "rarity row sums to 100% and highest tithe quadruples the base")
	for group: Array in Cathedral.GROUP_WEIGHTS:
		check(group[0] + group[1] + group[2] == 100, "tithe weights sum to 100%")
	check(Cathedral.price(Tier.CRUDE, 0) == 0, "Crude has no normal ritual")


func _transformations(state, rng: RandomNumberGenerator) -> void:
	var basic: GearItem = state.inventory[0]
	var token := basic.affixes[0].slot_token
	var id := basic.instance_id
	var position: int = state.backpack_position_of(basic)
	check(state.commit_blacksmith("reroll", id, token, state.blacksmith_quote("reroll", id, token).fee, state.phase7.revision, state.next_adventure_action_id()), "Temper the offered item")
	check(state.commit_blacksmith("forge", id, token, state.blacksmith_quote("forge", id, token).fee, state.phase7.revision, state.next_adventure_action_id()), "Imbue the offered item")
	_commit(state, id, "upgrade_master")
	_claim_transformed(state, id)
	var upgraded: GearItem = state.backpack_item_at(position)
	check(upgraded.instance_id == id and upgraded.tier == Tier.MASTER and upgraded.selected_affix_slot == token
		and upgraded.successful_rerolls == 1 and upgraded.forge_locked and upgraded.forged_affix_slot == token,
		"upgrade returns to exact slot and preserves Temper history and Imbue lock")
	check(upgraded.affixes.size() == 2 and Ranges.contains(Ranges.forge_range(upgraded, upgraded.affixes[0]), upgraded.affixes[0].forge_component), "upgrade regenerates a legal forge component")
	_commit(state, id, "maximize")
	_claim_transformed(state, id)
	var maximum: GearItem = state.backpack_item_at(position)
	check(maximum.affixes[0].original_roll == Ranges.original_range(maximum, maximum.affixes[0]).max
		and maximum.affixes[0].forge_component == Ranges.forge_range(maximum, maximum.affixes[0]).max, "maximization uses separate bounds")
	var cursed: GearItem = state.backpack_item_at(1)
	var curse: StatModifier
	for affix in cursed.affixes:
		if affix.is_drawback: curse = affix
	check(curse != null, "Cursed fixture has a drawback")
	if curse == null: return
	var curses := Cathedral.resolve(state, cursed, "maximize", rng)
	check(curses.kind == "returned" and curses.gear.affixes.back().value == Ranges.original_range(cursed, curse).max, "maximizing a curse chooses the least harmful endpoint")
	check(Cathedral.resolve(state, cursed, "special", rng).kind == "dud", "ineligible outcome becomes a dud")
	token = curse.slot_token
	id = cursed.instance_id
	check(state.commit_blacksmith("reroll", id, token, state.blacksmith_quote("reroll", id, token).fee, state.phase7.revision, state.next_adventure_action_id()), "Temper the curse before purification")
	_commit(state, id, "purify")
	_claim_transformed(state, id)
	var purified: GearItem = state.blacksmith_owned_item(id)
	check(purified.retired_affix_slots.has(token) and purified.selected_affix_slot == token and purified.affixes.size() == 3, "purification retains the removed Temper slot")
	var unique: GearItem = state.backpack_item_at(2)
	id = unique.instance_id
	var special_token: String = unique.affixes.back().slot_token
	_commit(state, id, "special")
	_claim_transformed(state, id)
	check(state.blacksmith_owned_item(id).affixes.back().slot_token == special_token, "Unique transformation retains the special slot identity")
	var candidate = SaveSystem.detached_candidate(state)
	for draw in 32:
		var chaos := GearGenerator.generate(Tier.CHAOS, GearItem.SlotType.LEGS, rng)
		if chaos.affixes.any(func(affix): return affix.is_drawback):
			candidate.equipped_legs = chaos
			break
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "publish mixed-sign Chaos fixture")
	candidate.free()
	if state.equipped_legs == null:
		check(false, "Chaos fixture generated")
		return
	var prior: GearItem = state.equipped_legs
	_commit(state, prior.instance_id, "positive")
	_claim_transformed(state, prior.instance_id)
	for index in prior.affixes.size():
		check(state.equipped_legs.affixes[index].value == absf(prior.affixes[index].value), "Chaos conversion flips signs and preserves magnitudes")


func _pending_rewards(state) -> void:
	var equipped_id: String = state.equipped_weapon.instance_id
	_commit(state, equipped_id, "gear_basic")
	check(state.equipped_weapon == null and state.cathedral_pending_gear.size() == 1, "full Backpack holds exact gear after equipped offering is consumed")
	if state.cathedral_pending_gear.is_empty(): return
	var gear: GearItem = state.cathedral_pending_gear[0]
	var gear_snapshot := SaveSystem._gear_entry_to_data(gear) as Dictionary
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "explicit suspension restores pending gear")
	check(canonical_snapshot(SaveSystem._gear_entry_to_data(state.cathedral_pending_gear[0])) == canonical_snapshot(gear_snapshot), "Resume preserves exact gear and affixes")
	var malformed := SaveSystem._serialize(state)
	malformed.inventory[0] = malformed.cathedral_pending_gear[0]
	check(SaveSystem._data_error(malformed).contains("ownership"), "save rejects duplicate pending gear ownership")
	var next_id: String = state.inventory[0].instance_id
	check(not state.cathedral_quote(next_id, 0).ok and not state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "pending gear blocks ritual and departure")
	check(not state.resolve_cathedral_reward(gear.instance_id, true, state.phase7.revision, state.next_adventure_action_id()), "full Backpack rejects claim")
	check(state.town_shop_transaction("sell", next_id), "town sale can make room for pending gear")
	check(state.resolve_cathedral_reward(gear.instance_id, true, state.phase7.revision, state.next_adventure_action_id()), "claim exact gear from pending rewards")
	check(state.blacksmith_owned_item(gear.instance_id) != null and not state.has_pending_cathedral_rewards(), "claimed item retains its identity")
	_commit(state, state.equipped_legs.instance_id, "two_potions")
	var exact: Array = state.cathedral_pending_potions.duplicate(true)
	check(exact.size() == 2 and exact[0].instance_id != exact[1].instance_id, "full Potion Belt holds both independent draws")
	if exact.size() != 2: return
	check(not SaveSystem.has_save() and SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "explicit suspension restores pending potion rewards: " + SaveSystem.last_error)
	check(state.cathedral_pending_potions == exact, "Resume preserves exact potion types, rarities and identities")
	check(state.town_potion_transaction("sell", state.carried_potions[0].instance_id, state.phase7.revision), "town potion sale makes room in belt")
	var claim_revision: int = state.phase7.revision
	var claim_action: String = state.next_adventure_action_id()
	check(state.resolve_cathedral_reward(exact[0].instance_id, true, claim_revision, claim_action)
		and not state.resolve_cathedral_reward(exact[1].instance_id, true, claim_revision, claim_action), "claim resolves one reward and rejects repeated receipt")
	check(state.carried_potions.has(exact[0]) and state.cathedral_pending_potions == [exact[1]], "claim moves exactly one saved potion")
	check(state.resolve_cathedral_reward(exact[1].instance_id, false, state.phase7.revision, state.next_adventure_action_id())
		and not state.has_pending_cathedral_rewards(), "explicit decline clears remaining reward")
	var blessing_id: String = state.inventory[0].instance_id
	var stats: PlayerStats = state.current_player_stats()
	_commit(state, blessing_id, "damage_3")
	check(state.blacksmith_owned_item(blessing_id) == null and state.cathedral_pending_blessing.id == "damage_3"
		and state.cathedral_blessings.is_empty(), "the exact blessing waits on the altar")
	check(state.resolve_cathedral_reward("blessing", true, state.phase7.revision, state.next_adventure_action_id()), "collect blessing")
	var blessed: PlayerStats = state.current_player_stats()
	check(state.cathedral_blessings.size() == 1 and state.cathedral_blessings[0].attempts == 3
		and blessed.bonus_physical_damage == stats.bonus_physical_damage + 1.0
		and blessed.bonus_base_elemental_damage == stats.bonus_base_elemental_damage + 1.0, "collection activates the exact three-attempt damage bonus")
	var dud_id: String = state.inventory[0].instance_id
	_commit(state, dud_id, "dud")
	check(state.blacksmith_owned_item(dud_id) == null and state.cathedral_blessings.size() == 1 and state.cathedral_result.contains("Nothing was returned"), "dud consumes its offering and grants nothing")


func _claim_transformed(state, id: String) -> void:
	check(state.blacksmith_owned_item(id) == null and state.cathedral_pending_gear[0].instance_id == id, "transformed item is at the altar until collected")
	check(state.resolve_cathedral_reward(id, true, state.phase7.revision, state.next_adventure_action_id()), "collect the exact transformed item: " + SaveSystem.last_error)


func _blessing_attempts(state) -> void:
	var candidate = SaveSystem.detached_candidate(state)
	var expiring := Cathedral.blessing_record("victory_gold", Tier.LEGENDARY)
	expiring.attempts = 1
	candidate.cathedral_blessings.append(expiring)
	candidate.cathedral_blessings.append(Cathedral.blessing_record("victory_gold", Tier.LEGENDARY))
	candidate.cathedral_blessings.append(Cathedral.blessing_record("poison_cap", Tier.LEGENDARY))
	candidate.cathedral_blessings.append(Cathedral.blessing_record("poison_rate", Tier.LEGENDARY))
	candidate.cathedral_blessings.append(Cathedral.blessing_record("inherit:wyvern", Tier.LEGENDARY))
	candidate.cathedral_blessings.append(Cathedral.blessing_record("time", Tier.LEGENDARY))
	var midas_id := Phase7AdventureState.allocate(candidate.phase7, "instance")
	candidate.carried_potions = [{"id": "touch_of_midas", "rarity": "Master", "instance_id": midas_id}]
	candidate.phase7.lives = 2
	candidate.cathedral_pending_blessing = Cathedral.blessing_record("life", Tier.LEGENDARY)
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "publish independent and inherited blessing fixture")
	candidate.free()
	var alchemist_restores: int = state.town_services.levels.restore_life
	check(state.resolve_cathedral_reward("blessing", true, state.phase7.revision, state.next_adventure_action_id())
		and state.phase7.lives == 3 and state.town_services.levels.restore_life == alchemist_restores, "collecting life restores one without using an Alchemist charge")
	var rng := RandomNumberGenerator.new()
	check(Cathedral.resolve(state, state.inventory[0], "life", rng).kind == "dud", "restoration at full lives is a dud")
	var stats: PlayerStats = state.current_player_stats()
	check(stats.poison_stack_cap == 30 and stats.poison_tick_interval_multiplier == 0.25
		and stats.special_effects.legendary.wyvern and stats.cathedral_fight_time_ms == 10000, "Poison cap, tick rate, inherited effect and extra time reach live stats")
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded",
		"Save and Quit restores active blessing records")
	check(state.cathedral_blessings[1].attempts == 1 and state.cathedral_blessings[2].attempts == 5, "matching blessings retain independent counters after Resume")
	state.rotation.assign([state.unlocked_skills()[0]])
	state.introduction_pending = false
	state.ghit_introduction_pending = false
	var before_training: Array = state.cathedral_blessings.duplicate(true)
	var training: Dictionary = state.resolve_dojo_training({}, 20, 1, state.phase7.revision, state.next_adventure_action_id())
	check(training.has("result") and training.result.nominal_duration_ms == 30000
		and state.cathedral_blessings == before_training, "Training uses blessings without spending an attempt")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "depart after altar rewards are collected")
	state.choose_current_tavern_encounter()
	state.set_locked(true)
	var target: Monster = state.current_target_monster()
	_check_loss_and_death_potion(state, target)
	check(state.use_fight_potion(midas_id), "prepare Midas alongside two active gold blessings")
	var won := CombatResolver.CombatResult.new()
	won.is_valid = true
	won.is_win = true
	check(state.commit_fight_result(won, target, state.applied_fight_potions.duplicate(true)), "commit a winning attempt with active blessings")
	check(state.reward_result_basis.cathedral_gold == 2 and Cathedral.count(state.cathedral_blessings, "victory_gold") == 1,
		"victory locks both bonuses before spending the expiring charge")
	check(state.cathedral_blessings.any(func(entry): return entry.id == "victory_gold" and entry.attempts == 4),
		"only the non-expiring copy remains")
	for entry: Dictionary in state.cathedral_blessings:
		if entry.id == "victory_gold":
			check(Cathedral.description(entry) == "Legendary Blessing x 4\n+100% Encounter Victory Gold",
				"tooltip reflects the remaining attempts after combat")
	check(Cathedral.description(Cathedral.blessing_record("crit_2", Tier.CURSED)) == "Demonic Blessing x 2\n+100% Critical Damage",
		"Demonic tooltip shows family, attempts and exact effect")
	check(Cathedral.description(Cathedral.blessing_record("poison_cap", Tier.LEGENDARY)) == "Legendary Blessing\n+10 Maximum Poison Stacks",
		"permanent Legendary tooltip omits attempts")
	check(state.current_modified_reward_gold() == floori(float(state.current_base_reward_gold()) * stats.gold_reward_multiplier * 6.0),
		"two gold blessings multiply Midas for six times the normal victory gold")
	var exact_gold: int = state.current_modified_reward_gold()
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded"
		and state.current_modified_reward_gold() == exact_gold, "Resume retains the committed last-charge victory multiplier")


func _check_loss_and_death_potion(state, target: Monster) -> void:
	var branch = SaveSystem.detached_candidate(state)
	var lost := CombatResolver.CombatResult.new()
	lost.is_valid = true
	lost.is_win = false
	check(branch.commit_fight_result(lost, target) and Cathedral.count(branch.cathedral_blessings, "victory_gold") == 1
		and branch.reward_result_basis.cathedral_gold == 0, "a loss spends one charge without crediting victory gold")
	check(not branch.commit_fight_result(lost, target) and branch.retry_current_encounter(),
		"duplicate loss is rejected and retry is available")
	branch.choose_current_tavern_encounter()
	var potion_id := Phase7AdventureState.allocate(branch.phase7, "instance")
	branch.carried_potions = [{"id": "death_potion", "rarity": "Legendary", "instance_id": potion_id}]
	check(branch.use_fight_potion(potion_id), "prepare Death Potion on the retry")
	branch.set_locked(true)
	var potions: Array = branch.applied_fight_potions.duplicate(true)
	var result := CombatResolver.resolve_with_potions(branch.rotation, branch.current_player_stats(), target, branch.current_target_duration_ms(), 7, false, potions)
	check(result.is_valid and result.is_win and result.presentation_initial.opening_health_removed == target.hp
		and branch.commit_fight_result(result, target, potions)
		and branch.cathedral_blessings.any(func(entry): return entry.id == "victory_gold" and entry.attempts == 3),
		"Death Potion victory on retry spends one charge")
	branch.free()


func _blessing_combat_rules() -> void:
	var registry := BuildContentRegistry.adventure()
	for gear in LegendaryCatalog.all_items():
		var inherited: Array[GearItem] = [gear]
		var stats := BuildResolver.resolve_stats(registry.classes["class.rogue"], [], [], [], 0, [], {}, inherited)
		check(stats.special_effects.legendary.get(gear.legendary_effect_id, false) and stats.derivation_error.is_empty(), "inherit exact %s signature" % gear.legendary_effect_id)
		var equipped: Array[GearItem] = [gear]
		var normal := BuildResolver.resolve_stats(registry.classes["class.rogue"], [], [], equipped)
		var duplicate := BuildResolver.resolve_stats(registry.classes["class.rogue"], [], [], equipped, 0, [], {}, inherited)
		check(normal.min_cast_time_proc_chance == duplicate.min_cast_time_proc_chance
			and normal.poison_tick_interval_multiplier == duplicate.poison_tick_interval_multiplier
			and normal.triggered_skill_effects.size() == duplicate.triggered_skill_effects.size(), "equipped %s does not duplicate its inherited payload" % gear.legendary_effect_id)
		var skills := BuildResolver.resolve_unlocked_skills(registry.classes["class.rogue"], [], [], [], inherited)
		for granted in gear.unlocked_skills:
			check(skills.filter(func(skill): return skill.id == granted.id).size() == 1, "inherit exactly one unlocked %s" % granted.id)
	var player := PlayerStats.new()
	player.retrigger_chance = 0.45
	player.special_effects["legendary"] = {"coil": true}
	Cathedral.apply_stats(player, [
		Cathedral.blessing_record("attack_poison", Tier.LEGENDARY),
		Cathedral.blessing_record("retrigger", Tier.LEGENDARY),
		Cathedral.blessing_record("defense_10", Tier.LEGENDARY),
		Cathedral.blessing_record("time", Tier.LEGENDARY),
	])
	var rotation: Array[Skill] = [load("res://data/skills/stab.tres")]
	var monster := Monster.new()
	monster.hp = 1000000
	monster.dodge_chance = 1.0
	monster.block = -8.0
	monster.absorb = 100.0
	monster.cleanse_threshold = 1
	var result := CombatResolver.resolve(rotation, player, monster, 5000, 47115)
	check(result.is_valid and result.nominal_duration_ms == 15000, "blessing extends the actual combat window")
	var roots := {}
	var bonus_casts := {}
	var poison_bonus := 0
	for cast in result.cast_events:
		if cast.origin_kind == "cathedral_repeat":
			var key := "%d:%s" % [cast.root_cast_id, cast.skill.id]
			check(not roots.has(key), "one bonus repetition per skill in a cast chain")
			roots[key] = true
			bonus_casts[cast.cast_id] = true
		check(not bonus_casts.has(cast.parent_cast_id), "bonus repetition cannot emit a child cast")
		if cast.cast_kind == "cast" and cast.stat_snapshot.has("effective_block"):
			check(cast.stat_snapshot.effective_block == -8.0 and cast.stat_snapshot.effective_absorb == 0.0
				and not cast.was_dodged, "suppression preserves negative defenses and removes positive mitigation and Dodge")
	for tick in result.tick_events:
		if tick.origin_kind == "cathedral_poison_repeat": poison_bonus += 1
	check(not bonus_casts.is_empty() and poison_bonus > 0, "skill and Poison retriggers receive the Cathedral bonus")


func _commit(state, id: String, desired: String) -> void:
	var item: GearItem = state.blacksmith_owned_item(id)
	var quote: Dictionary = state.cathedral_quote(id, 0)
	var revision: int = state.phase7.revision
	var action: String = state.next_adventure_action_id()
	var gold: int = state.gold
	check(quote.ok and not state.commit_cathedral(id, 0, quote.fee + 1, revision, action)
		and not state.commit_cathedral(id, 0, quote.fee, revision - 1, action) and state.gold == gold,
		"stale quote and incorrect tithe are rejected")
	var found := false
	for seed in 10000:
		var rng := RunRng.rng_for_context(seed, "cathedral_ritual", [state.phase7.next_action, id.get_slice("/", 2)])
		if Cathedral.draw(item.tier, 0, rng) == desired:
			state.adventure_seed = seed
			found = true
			break
	check(found, "seed an approved " + desired + " outcome")
	check(state.commit_cathedral(id, 0, quote.fee, revision, action), "commit " + desired + ": " + SaveSystem.last_error)
	check(state.gold == gold - quote.fee and state.phase7.revision == revision + 1
		and not state.commit_cathedral(id, 0, quote.fee, revision, action), "charge one tithe and reject duplicate confirmation")
