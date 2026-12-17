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
	_tithe_relics(state)
	_transformations(state, rng)
	_pending_rewards(state)
	_blessing_attempts(state)
	_blessing_combat_rules()
	_lucky_coin_and_legendary_effects(state)
	await _hidden_offerings(state, rng)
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


func _tithe_relics(state) -> void:
	var branch = SaveSystem.detached_candidate(state)
	var id: String = branch.UPGRADE_CATALOG.TITHE_RELIC
	var item_id: String = branch.inventory[0].instance_id
	check(branch.cathedral_quote(item_id, 0).fee == 35, "a Basic tribute starts at full price")
	for rank in [1, 2]:
		var stock: Array = []
		for relic_id in [id, "backpack", "maximum_lives"]:
			stock.append({"offer_id": "%s/upgrade/%d/%d" % [branch.phase7.run_id, branch.shop_round_index, stock.size()],
				"id": relic_id, "level": branch.town_services.levels[relic_id] + 1, "sold": false})
		branch.town_upgrade_offers = stock
		var before: int = branch.gold
		check(branch.town_relic_transaction(stock[0].offer_id, branch.phase7.revision) and branch.gold == before - 110 * rank,
			"buy tithe relic rank %d for its displayed price" % rank)
		var expected: Array = [17, 35, 70] if rank == 1 else [8, 17, 35]
		for level in 3:
			check(branch.cathedral_quote(item_id, level).fee == expected[level], "rank %d discounts tithe %d" % [rank, level])
	check(SaveSystem.suspend_run(branch) and SaveSystem.resume_run_result(branch).status == "loaded"
		and branch.relic_purchase_order.count(id) == 1 and branch.cathedral_quote(item_id, 1).fee == 17,
		"Resume keeps the upgraded book and quarter-price tithes")
	_commit(branch, item_id, "dud")
	branch.free()
	var older := SaveSystem._serialize(state)
	older.town_services.levels.erase(id)
	for index in 3:
		older.town_upgrade_offers[index].id = ["backpack", "gear_offers", "maximum_lives"][index]
	var restored = SaveSystem.detached_candidate(state)
	check(SaveSystem._data_error(older) == "" and SaveSystem._deserialize(older, restored)
		and restored.town_services.levels[id] == 0 and restored.town_upgrade_offers == older.town_upgrade_offers,
		"older snapshots retain current stock and start without a tithe discount")
	restored.free()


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
	check(upgraded.affixes.size() == 2 and upgraded.affixes[0].forge_range_id.begins_with(Ranges.DOUBLED_FORGE)
		and Ranges.contains(Ranges.forge_range(upgraded, upgraded.affixes[0]), upgraded.affixes[0].forge_component), "upgrade preserves the doubled Imbue bounds")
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
	var base_discount: float = state.current_shop_discount()
	var offer: GearItem = state.shop_offers[0]
	var base_price: int = state.shop_purchase_price_for(offer)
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
	candidate.cathedral_pending_blessing = Cathedral.blessing_record("legendary_discount", Tier.LEGENDARY)
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "publish independent and inherited blessing fixture")
	candidate.free()
	check(state.resolve_cathedral_reward("blessing", true, state.phase7.revision, state.next_adventure_action_id())
		and is_equal_approx(state.current_shop_discount(), base_discount + 0.10)
		and state.shop_purchase_price_for(offer) < base_price, "collecting Legendary Shop Discount reduces a real shop quote")
	candidate = SaveSystem.detached_candidate(state)
	candidate.cathedral_pending_blessing = Cathedral.blessing_record("life", Tier.LEGENDARY)
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "stage life restoration fixture")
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
	check(is_equal_approx(state.current_shop_discount(), base_discount + 0.10)
		and state.shop_purchase_price_for(offer) < base_price
		and state.cathedral_blessings.any(func(entry): return entry.id == "legendary_discount" and entry.attempts == 0),
		"Legendary Shop Discount and lower price survive combat and Resume")
	var row := HFlowContainer.new()
	preload("res://scripts/ui/cathedral_blessing_icons.gd").populate(row, state.cathedral_blessings)
	check(row.get_children().any(func(chip): return chip.tooltip_text.contains("+10% Shop Discount"))
		and row.get_children().any(func(chip): return chip.tooltip_text.contains("Legendary Blessing x 4")),
		"blessing icons retain the permanent discount and show the remaining timed charges")
	row.free()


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


func _lucky_coin_and_legendary_effects(state) -> void:
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "initialize coin fixture stock")
	state.cathedral_intro_beat = 2
	state.gold = 0
	var ordinary: GearItem = load("res://data/gear/lucky_coin.tres")
	var mysterious: GearItem = load(LegendaryCatalog.MYSTERIOUS_LUCKY_COIN_PATH)
	check(state.grant_gear(ordinary), "obtain ordinary Lucky Coin")
	check(state.destroy_inventory_item(state.inventory[0]) and not state._legendary_claim_eligible(mysterious),
		"destroying the Lucky Coin never unlocks a regular Legendary drop")
	check(LegendaryCatalog.MYSTERIOUS_LUCKY_COIN_PATH not in state._unowned_shop_legendary_paths()
		and state._eligible_legendary_rewards([mysterious] as Array[GearItem]).is_empty(),
		"Shop, regular reward choices, and conquest pools exclude the Mysterious Lucky Coin")
	var legacy := SaveSystem._serialize(state)
	legacy.mysterious_coin_unlocked = true
	var restored = SaveSystem.detached_candidate(state)
	check(SaveSystem._data_error(legacy) == "" and SaveSystem._deserialize(legacy, restored)
		and not restored._legendary_claim_eligible(mysterious), "old unlock flags load without opening the drop pool")
	restored.free()

	for level in Cathedral.TITHE_MULTIPLIERS.size():
		var equipped := level == 1
		state.inventory.clear()
		state.equipped_trinket = null
		check(state.grant_gear(ordinary, equipped), "prepare Lucky Coin offering")
		check(SaveSystem.save_run(state), "assign Lucky Coin instance identity")
		var coin: GearItem = state.equipped_trinket if equipped else state.inventory[0]
		var item_id: String = coin.instance_id
		var position: int = -2 if equipped else state.backpack_position_of(coin)
		var fee: int = state.cathedral_tithe_price(ordinary.tier, level)
		state.gold = fee - 1
		check(not state.cathedral_quote(item_id, level).ok, "Lucky Coin offering checks tithe affordability")
		state.gold = fee + 10
		check(state.cathedral_quote(item_id, level).get("fee", -1) == fee, "Lucky Coin uses the selected standard price")
		var revision: int = state.phase7.revision
		var action_id: String = state.next_adventure_action_id()
		if level != 2:
			check(state.commit_cathedral(item_id, level, fee, revision, action_id), "offer Lucky Coin: " + SaveSystem.last_error)
		else:
			var panel = load("res://scripts/ui/cathedral_offering_panel.gd").new()
			panel.can_transact = func(): return true
			panel.commit_ritual = Callable(state, "commit_cathedral")
			root.add_child(panel)
			panel.select_item(item_id)
			var choices_enabled: bool = panel._tithe_buttons.all(func(button: Button) -> bool: return not button.disabled)
			check(panel._tithes.visible and choices_enabled and panel._ritual.text == "Perform ritual",
				"the altar presents all three standard tithes for the Lucky Coin")
			panel._tithe_buttons[level].pressed.emit()
			check(panel._tithe_buttons[level].button_pressed and not panel._ritual.disabled,
				"the selected tithe is active and can be offered")
			panel._ritual.pressed.emit()
			check(panel._confirmation != null and panel._confirmation.title.contains("%dg" % fee),
				"the standard confirmation displays the selected price")
			if panel._confirmation != null: panel._confirmation.confirmed.emit()
			panel._refresh(true)
			check(panel._tithes.visible and panel._altar_reward().get("collect_only", false),
				"the altar presents the guaranteed reward for collection")
			root.remove_child(panel)
			panel.queue_free()
		if failed: return
		check(not state.commit_cathedral(item_id, level, fee, revision, action_id), "duplicate offering is rejected")
		check(state.gold == 10 and state.cathedral_pending_gear.size() == 1
			and state.cathedral_pending_gear[0].id == mysterious.id and state.cathedral_return_position == position
			and state.cathedral_pending_blessing.is_empty() and state.cathedral_pending_potions.is_empty(),
			"one exact Legendary return in the original slot without a conventional outcome")
		check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "resume the pending coin return")
		if failed: return
		check(not state.resolve_cathedral_reward(item_id, false, state.phase7.revision, state.next_adventure_action_id()),
			"the guaranteed altar return can be collected")
		check(state.resolve_cathedral_reward(item_id, true, state.phase7.revision, state.next_adventure_action_id()),
			"collect the guaranteed Legendary return")
		var returned: GearItem = state.equipped_trinket if equipped else state.backpack_item_at(position)
		check(returned != null and returned.id == mysterious.id and returned.tier == Tier.LEGENDARY,
			"the exact Legendary occupies the original slot")
		if failed: return

	check(LegendaryCatalog.effect_text(load("res://data/gear/deaths_door.tres")) == "Gain x200% damage per missing life",
		"Death's Door shows the requested wording")
	var greeves: GearItem = load("res://data/gear/golden_greeves.tres")
	check(LegendaryCatalog.effect_text(greeves) == "Overkill gold is increased by x1000%", "Greeves shows the requested wording")
	check(state._overkill_component(1600.0, true) == 10 * state._overkill_component(1600.0, false)
		and state._overkill_component(1600.0, true) == 500, "Greeves multiplies the ordinary capped bonus by ten")
	var contract := ContractRouteGenerator.generate(44491, {"completed_contract_count": 4})
	var fight: ContractRouteNode = contract.offer_node.next_nodes[0]
	fight.monster = Monster.new()
	fight.reward.gold_amount = 40
	state.active_contract = contract
	state.current_route_node = fight
	state.run_phase = state.RunPhase.RESULT
	state.reward_result_basis = {"is_win": true, "overkill_damage": 400.0}
	var stats := PlayerStats.new()
	stats.legendary_golden_greeves = true
	state.freeze_fought_rewards(stats)
	check(state.reward_result_basis.fought_rewards.overkill_gold == 240
		and state.reward_result_basis.fought_rewards.gold == 280,
		"generated victories cap overkill first and then multiply only the bonus by ten")

func _hidden_offerings(state, rng: RandomNumberGenerator) -> void:
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "prepare hidden offerings in town")
	state.cathedral_intro_beat = 2
	state.gold = 3000
	var town = load("res://scenes/town/town_screen.gd").new()
	root.add_child(town)
	await process_frame
	town.show_destination("Cathedral")
	await process_frame
	check(town.destination == "Cathedral", "enter the Cathedral")
	var weapon := GearItem.SlotType.WEAPON
	var dagger := GearGenerator.generate(Tier.BASIC, weapon, rng)
	_offer_hidden_fixture(state, dagger, 0, "")
	check(state.cathedral_basic_dagger_streak == 1, "the first Basic dagger uses the normal table and begins the streak")
	_offer_hidden_fixture(state, GearGenerator.generate(Tier.BASIC, weapon, rng), 1, "")
	check(state.cathedral_basic_dagger_streak == 2, "the second Basic dagger uses the normal table")
	town.show_destination("")
	await process_frame
	town.show_destination("Cathedral")
	await process_frame
	check(town.destination == "Cathedral" and state.cathedral_basic_dagger_streak == 0, "leaving and reentering the Cathedral clears the streak")
	_offer_hidden_fixture(state, dagger, 2, "")
	_offer_hidden_fixture(state, GearGenerator.generate(Tier.MASTER, weapon, rng), 0, "")
	check(state.cathedral_basic_dagger_streak == 0, "a non-Basic dagger breaks the sequence")
	_offer_hidden_fixture(state, dagger, 1, "")
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded"
		and state.cathedral_basic_dagger_streak == 0, "Save and Quit breaks an unfinished streak")
	_offer_hidden_fixture(state, dagger, 2, "")
	_offer_hidden_fixture(state, dagger, 0, "")
	_offer_hidden_fixture(state, dagger, 1, "gear.legendary.bandit_blade")
	check(state.cathedral_basic_dagger_streak == 0, "the third Basic dagger consumes the streak")
	await process_frame
	town.queue_free()
	await process_frame

	var chaos_charm: GearItem
	var mixed_charm: GearItem
	for attempt in 1000:
		var charm := GearGenerator.generate(Tier.CHAOS, GearItem.SlotType.CHARM, rng)
		if charm.affixes.all(func(affix: StatModifier) -> bool: return affix.value < 0.0):
			chaos_charm = charm
			break
		mixed_charm = charm
	check(chaos_charm != null and mixed_charm != null, "generate all-negative and ordinary Chaos charms")
	if chaos_charm == null or mixed_charm == null: return
	_offer_hidden_fixture(state, chaos_charm, 1, "")
	_offer_hidden_fixture(state, mixed_charm, 2, "")
	_offer_hidden_fixture(state, chaos_charm, 2, "gear.legendary.signet_of_the_old_kings")


func _offer_hidden_fixture(state, gear: GearItem, level: int, expected_legendary: String) -> void:
	if failed: return
	var offering := gear.duplicate(true) as GearItem
	check(state.grant_gear(offering, true) and SaveSystem.save_run(state), "stage the hidden-offering fixture")
	if failed: return
	var item: GearItem = state.equipped_item_for_slot(offering.slot)
	var item_id: String = item.instance_id
	var fee: int = state.cathedral_tithe_price(item.tier, level)
	var gold_before: int = state.gold
	var revision: int = state.phase7.revision
	var action_id: String = state.next_adventure_action_id()
	check(not state.commit_cathedral(item_id, level, fee - 1, revision, action_id), "a stale price cannot commit the ritual")
	check(state.commit_cathedral(item_id, level, fee, revision, action_id), "commit the selected tithe: " + SaveSystem.last_error)
	check(state.gold == gold_before - fee and state.blacksmith_owned_item(item_id) == null, "the ritual spends the chosen tithe and offering")
	if failed: return
	if expected_legendary.is_empty():
		check(state.cathedral_pending_gear.all(func(reward: GearItem) -> bool: return reward.tier != Tier.LEGENDARY),
			"the ordinary ritual does not produce a hidden Legendary")
	else:
		check(state.cathedral_pending_gear.size() == 1 and state.cathedral_pending_gear[0].id == expected_legendary
			and state.cathedral_pending_potions.is_empty() and state.cathedral_pending_blessing.is_empty(),
			"the ritual grants exactly " + expected_legendary)
		if failed: return
		var reward_id: String = state.cathedral_pending_gear[0].instance_id
		check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded"
			and state.cathedral_pending_gear[0].id == expected_legendary, "Resume preserves the exact hidden reward")
		check(state.resolve_cathedral_reward(reward_id, true, state.phase7.revision, state.next_adventure_action_id())
			and state.blacksmith_owned_item(reward_id).id == expected_legendary, "collect the exact hidden reward from the altar")
	for reward: GearItem in state.cathedral_pending_gear.duplicate():
		check(state.resolve_cathedral_reward(reward.instance_id, false, state.phase7.revision, state.next_adventure_action_id()), "settle ordinary gear")
	for potion in state.cathedral_pending_potions.duplicate():
		check(state.resolve_cathedral_reward(potion.instance_id, false, state.phase7.revision, state.next_adventure_action_id()), "settle ordinary potions")
	if not state.cathedral_pending_blessing.is_empty():
		check(state.resolve_cathedral_reward("blessing", true, state.phase7.revision, state.next_adventure_action_id()), "settle ordinary blessing")
