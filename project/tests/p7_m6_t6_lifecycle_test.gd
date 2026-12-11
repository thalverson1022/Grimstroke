extends "res://tests/p7_m6_t2_fixture.gd"

const Mountain = preload("res://scripts/systems/mountain_adventure_state.gd")
const NIGHTKISS = preload("res://data/gear/nightkiss_kitana.tres")
const STAB = preload("res://data/skills/stab.tres")
const HOLD = preload("res://data/skills/hold.tres")

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	check_mirror_lifecycle()
	check_counter_lifecycle()
	check_healing_receipt()
	check_sentinels()
	print("M6 T6 lifecycle: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

func prepare_finale(choices: Array, legendary: bool = false):
	var state = fresh_mountain_fixture(true)
	if legendary:
		check(state.add_inventory_item(NIGHTKISS), "own Nightkiss")
		check(state.equip_from_inventory(state.inventory.back()), "equip Nightkiss")
	var ascent_id: String = "%s/ascent/%d" % [state.phase7.run_id, state.phase7.next_ascent]
	var found := false
	for seed_value in 65536:
		var selected: Array = []
		var matches := true
		for index in choices.size():
			var entry := Mountain.round_entry(index + 1)
			entry.selected_offerings = selected.duplicate()
			entry.mirror_eligible_at_reveal = legendary
			if choices[index] not in Mountain.offers(seed_value, ascent_id, entry):
				matches = false
				break
			selected.append(choices[index])
		if matches:
			state.adventure_seed = seed_value
			found = true
			break
	check(found, "find deterministic real offer sequence")
	reach_upper_fork(state)
	clear_mountain_encounter(state, "mysterious_hermit", 2)
	check(state.enter_mountain_encounter("finale", -1, "", true), "enter authored finale")
	return state

func skill_ids(state) -> Array:
	var ids: Array = []
	for skill: Skill in state.unlocked_skills(): ids.append(skill.id)
	return ids

func check_mirror_lifecycle() -> void:
	var state = prepare_finale(["frosted_mirror"], true)
	var item_id: String = state.equipped_weapon.instance_id
	var original: Variant = SaveSystem._gear_entry_to_data(state.equipped_weapon)
	var exclusive: Skill = null
	for skill: Skill in state.unlocked_skills():
		if skill.id.contains("exsanguinate"): exclusive = skill
	check(exclusive != null, "Nightkiss initially grants Exsanguinate")
	if exclusive == null: return
	var sequence: Array[Skill] = [STAB, exclusive, HOLD]
	state.set_rotation(sequence)
	var preview: Dictionary = state.preview_mountain_mirror(item_id)
	check(exclusive.display_name in preview.removed_skills and exclusive.id in skill_ids(state), "Mirror preview describes skill loss without changing availability")
	check(state.choose_mountain_offering("frosted_mirror", item_id), "commit source-specific Mirror")
	check(exclusive.id not in skill_ids(state) and state.rotation.size() == 2 and state.rotation[0].id == STAB.id and state.rotation[1].id == HOLD.id,
		"Mirror removes only unavailable sequence entries, preserving order")
	check(not state.current_player_stats().special_effects.legendary.get("nightkiss", false), "Mirror suppresses selected Legendary effect")
	roundtrip_mountain(state, "Mirror suppression and normalized sequence")
	check(exclusive.id not in skill_ids(state) and state.rotation.size() == 2, "Resume retains suppression and edited sequence")
	check(state.flee_mountain_encounter(), "flee Mirror finale")
	check(exclusive.id not in skill_ids(state) and not state.finale_effect_context().is_empty(), "route inspection cannot erase Mirror")
	roundtrip_mountain(state, "fled Mirror suppression")
	check(state.enter_mountain_encounter("finale", -1, "", true), "reenter same Mirror checkpoint")
	check(state.add_inventory_item(load("res://data/gear/wyvern_kriss.tres")), "own independent replacement Wyvern")
	var replacement: GearItem = state.inventory.back()
	check(replacement.instance_id != item_id and state.equip_from_inventory(replacement), "equip independent replacement")
	check(state.current_player_stats().special_effects.legendary.get("wyvern", false) and is_equal_approx(state.current_player_stats().poison_tick_interval_multiplier, 0.5), "replacement Legendary independently supplies its complete effect")
	check(state.equip_from_inventory(state.blacksmith_owned_item(item_id)), "reequip suppressed original")
	check(exclusive.id not in skill_ids(state), "suppression follows original item identity")
	var edited: Array[Skill] = [HOLD, STAB]
	state.set_rotation(edited)
	check(state.abandon_mountain_ascent(), "covered abandonment clears effects")
	check(exclusive.id in skill_ids(state) and state.current_player_stats().special_effects.legendary.get("nightkiss", false), "cleanup restores Legendary and skill availability")
	check(state.rotation.size() == 2 and state.rotation[0].id == HOLD.id and state.rotation[1].id == STAB.id, "cleanup preserves sequence edits without reinserting removed skills")
	check(snapshot_equal(original, SaveSystem._gear_entry_to_data(state.blacksmith_owned_item(item_id))), "Mirror never edits item payload")

func check_counter_lifecycle() -> void:
	var state = prepare_finale(["frozen_crown", "frozen_vial", "haunting_song"])
	check(state.choose_mountain_offering("frozen_crown"), "select Crown")
	var original_class: ClassDef = state.selected_class
	var boosted: ClassDef = original_class.duplicate()
	boosted.base_stats = original_class.base_stats.duplicate()
	boosted.base_stats.crit_chance = 1.0
	boosted.base_stats.physical_damage_multiplier = 1000000.0
	state.selected_class = boosted
	var sequence: Array[Skill] = [STAB]
	state.set_rotation(sequence)
	state.set_locked(true)
	var context: Dictionary = state.mountain_round_context()
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
	check(result.is_valid and result.is_win and result.mountain_signature.get("crown", 0) == 1, "killing critical event earns Crown before round stops")
	check(state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id) and state.advance_mountain_round(), "commit Crown and advance")
	check(checkpoint(state).entry_signature.get("crown", 0) == 1 and state.choose_mountain_offering("frozen_vial"), "next form inherits Crown and accepts Vial")
	var weak: ClassDef = original_class.duplicate()
	weak.base_stats = original_class.base_stats.duplicate()
	weak.base_stats.crit_chance = 1.0
	state.selected_class = weak
	state.set_locked(true)
	context = state.mountain_round_context()
	result = state.resolve_mountain_round(context)
	check(result.is_valid and not result.is_win and result.mountain_signature.get("crown", 0) > 1, "weak critical build loses after accumulating extra Crown")
	var incoming: Dictionary = checkpoint(state).entry_signature.duplicate(true)
	check(state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id), "commit actual failed attempt")
	var lives: int = state.phase7.lives
	roundtrip_mountain(state, "failed finale counters")
	check(state.retry_mountain_round() and checkpoint(state).entry_signature == incoming and state.phase7.lives == lives, "retry restores incoming counters without refunding life")
	state.selected_class = boosted
	state.set_locked(true)
	context = state.mountain_round_context()
	result = state.resolve_mountain_round(context)
	check(result.is_valid and result.is_win and result.mountain_signature.crown == 2, "retry carries only incoming Crown plus winning event")
	check(state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id) and state.advance_mountain_round(), "advance with successful counters")
	check(state.choose_mountain_offering("haunting_song"), "select third burden")
	state.set_locked(true)
	context = state.mountain_round_context()
	result = state.resolve_mountain_round(context)
	check(result.is_valid and result.is_win and result.mountain_signature.crown == 3, "third form carries and increments Crown")
	check(state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id)
		and state.claim_peak_reward(state.peak_reward_choices()[0]) and state.advance_mountain_round(), "final victory cleans up ascent after the reward")
	check(state.finale_effect_context().is_empty() and state.phase7.first_conquest.offerings == ["frozen_crown", "frozen_vial", "haunting_song"], "conquest retains choice history but removes active burdens")
	state.selected_class = original_class

func check_healing_receipt() -> void:
	var old_metrics := {"duration_ms": 1000, "total_damage": 30.0, "total_health_removed": 0.0, "dps": 30.0}
	check(Mountain.metrics_valid(old_metrics), "pre-T6 four-field metrics remain compatible")
	for invalid: Variant in [-1, INF, "5", 31.0]:
		var metrics := old_metrics.duplicate()
		metrics.enemy_healing = invalid
		check(not Mountain.metrics_valid(metrics), "reject invalid or excessive healing metric")
	var state = prepare_finale(["chilling_kiss"])
	check(state.choose_mountain_offering("chilling_kiss"), "choose Kiss for persistent result")
	var sequence: Array[Skill] = [STAB, HOLD]
	state.set_rotation(sequence)
	state.set_locked(true)
	var context: Dictionary = state.mountain_round_context()
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
	check(result.is_valid and not result.is_win and result.enemy_healing > 0.0, "Kiss actually heals during weak attack gaps")
	check(state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id), "commit healed result with net-health evidence")
	var healing: float = result.enemy_healing
	roundtrip_mountain(state, "Kiss result healing")
	check(is_equal_approx(state.phase7.result.metrics.get("enemy_healing", 0.0), healing), "Resume preserves healing needed to reconstruct remaining HP")
