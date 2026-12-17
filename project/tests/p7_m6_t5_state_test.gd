extends "res://tests/p7_m6_t2_fixture.gd"

const Mountain = preload("res://scripts/systems/mountain_adventure_state.gd")
const FINALE := "finale"
const MIRROR := "frosted_mirror"
const KISS := "chilling_kiss"
const LEGENDARY := preload("res://data/gear/wyvern_kriss.tres")
const REPLACEMENT := preload("res://data/gear/nightkiss_kitana.tres")
const STAB := preload("res://data/skills/stab.tres")
const HOLD := preload("res://data/skills/hold.tres")


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	check_offer_sampling()
	check_finale_lifecycle()
	check(no_generations(), "ordinary finale transitions create no suspension files")
	check_sentinels()
	print("M6 T5 finale state: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_offer_sampling() -> void:
	const SAMPLE_COUNT := 8192
	var entry := Mountain.round_entry(2)
	entry.selected_offerings = [KISS]
	for owns_legendary in [false, true]:
		entry.mirror_eligible_at_reveal = owns_legendary
		var eligible := Mountain.OFFERINGS.duplicate()
		eligible.erase(KISS)
		if not owns_legendary:
			eligible.erase(MIRROR)
		var first_counts := {}
		var second_counts := {}
		var ordered_pairs := {}
		var valid := true
		for seed_value in SAMPLE_COUNT:
			var pair := Mountain.offers(seed_value, "fixture/ascent/1", entry)
			if pair.size() != 2 or pair[0] == pair[1] or pair[0] not in eligible or pair[1] not in eligible:
				valid = false
				break
			first_counts[pair[0]] = first_counts.get(pair[0], 0) + 1
			second_counts[pair[1]] = second_counts.get(pair[1], 0) + 1
			ordered_pairs[pair] = true
		check(valid and ordered_pairs.size() == eligible.size() * (eligible.size() - 1),
			"every ordered pair is distinct and eligible across fixed seeds (Mirror eligible: %s)" % owns_legendary)
		# Exercise both positions with a fixed sample and enough margin to detect weighting bias.
		var expected := float(SAMPLE_COUNT) / float(eligible.size())
		for offering in eligible:
			check(absf(first_counts.get(offering, 0) - expected) < expected * 0.12
				and absf(second_counts.get(offering, 0) - expected) < expected * 0.12,
				"%s appears at comparable rates in both offer positions" % offering)


func check_finale_lifecycle() -> void:
	var state = fresh_mountain_fixture(true)
	var potion_ids := prepare_finale_fixture(state)
	if potion_ids.size() != 2:
		return
	var initial_stock: Array = state.town_potion_offers.duplicate(true)
	var reservation: String = state.phase7.reserved_offer_id
	var contract_board := SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers)
	reach_upper_fork(state)
	clear_mountain_encounter(state, "mysterious_hermit", 2)
	var entered: bool = state.can_enter_playable_mountain_encounter(FINALE) and state.enter_mountain_encounter(FINALE, -1, "", true)
	check(entered, "the cleared Hermit route opens the playable finale: " + SaveSystem.last_error)
	if not entered:
		return
	check_profile(state, 1, "Ice Queen", 192000, 950, 0.6)
	var first_pair: Array = checkpoint(state).locked_offers.duplicate()
	check(first_pair.size() == 2 and KISS in first_pair and MIRROR not in first_pair
		and not checkpoint(state).mirror_eligible_at_reveal and state.cathedral_blessings[0].attempts == 5,
		"an active Cathedral blessing does not qualify as ownership for Mirror")
	if first_pair.size() != 2 or KISS not in first_pair:
		return
	var rejected: String = first_pair[0] if first_pair[1] == KISS else first_pair[1]
	prepare_round(state, [STAB])
	var before_choice: Dictionary = state.mountain_round_context()
	var blocked: CombatResolver.CombatResult = state.resolve_mountain_round(before_choice)
	check(not blocked.is_valid and not state.can_start_current_fight() and not state.use_fight_potion(potion_ids[0]),
		"an unchosen pair blocks the fight and potion consumption")
	state.set_locked(false)
	roundtrip_mountain(state, "unchosen live finale")
	check(state.reveal_mountain_offers() and checkpoint(state).locked_offers == first_pair,
		"Resume and repeated reveal retain the original pair")

	var gained_legendary: bool = state.add_inventory_item(LEGENDARY)
	check(gained_legendary and state.reveal_mountain_offers() and checkpoint(state).locked_offers == first_pair,
		"gaining an eligible Legendary after reveal does not add Mirror to the first pair")
	if not gained_legendary:
		return
	var choice: Dictionary = state.mountain_round_context()
	var snapshot := SaveSystem._serialize(state)
	check(not state.choose_mountain_offering(KISS, "", choice.revision - 1, choice.action_id)
		and not state.choose_mountain_offering("not_an_offering", "", choice.revision, choice.action_id)
		and snapshot_equal(snapshot, SaveSystem._serialize(state)),
		"stale and unoffered choices leave the unchosen checkpoint untouched")
	var chosen: bool = state.choose_mountain_offering(KISS, "", choice.revision, choice.action_id)
	check(chosen, "confirm the Ice Queen offering exactly once: " + SaveSystem.last_error)
	if not chosen:
		return
	check(not state.choose_mountain_offering(rejected) and checkpoint(state).selected_offerings == [KISS],
		"a second confirmation cannot add or replace the current choice")
	roundtrip_mountain(state, "chosen Ice Queen offering")
	check(state.use_fight_potion(potion_ids[0]), "use Legendary Chrono after confirming the choice")
	prepare_round(state, [STAB], 1000000.0)
	check(not state.resolve_mountain_round(before_choice).is_valid, "a context captured before confirmation cannot resolve the prepared round")
	var queen := settle_actual_round(state, true)
	if queen == null:
		return
	check(queen.nominal_duration_ms == 72000 and queen.effective_window_ms == 72000
		and queen.duration_ms > 0 and queen.duration_ms < queen.effective_window_ms
		and queen.duration_ms == queen.victory_time_ms and queen.overkill_damage > 0.0,
		"the Queen's first lethal hit ends the extended round immediately")
	check(state.phase7.result.potions.size() == 1 and state.applied_fight_potions.is_empty()
		and state.carried_potions.size() == 1 and state.cathedral_blessings[0].attempts == 4 and state.phase7.lives == 3,
		"the Queen's committed win spends the selected potion and one blessing charge")
	roundtrip_mountain(state, "actual Ice Queen result")
	var advanced: bool = state.advance_mountain_round()
	check(advanced and not state.advance_mountain_round(), "the Ice Queen's committed result advances only once")
	if not advanced:
		return
	check_profile(state, 2, "White Dragon", 240000, 1600, 2.0 / 3.0)
	var second_pair: Array = checkpoint(state).locked_offers.duplicate()
	check(second_pair.size() == 2 and MIRROR in second_pair and rejected in second_pair and KISS not in second_pair
		and checkpoint(state).mirror_eligible_at_reveal,
		"the next reveal excludes the chosen effect, returns the rejected offer and includes Mirror for backpack ownership")
	if MIRROR not in second_pair:
		return

	var old_legendary: GearItem = state.inventory[0]
	var old_id := old_legendary.instance_id
	check(state.destroy_inventory_item(old_legendary) and state.reveal_mountain_offers()
		and checkpoint(state).locked_offers == second_pair,
		"losing the only qualifying item keeps the displayed Mirror pair")
	check(not state.choose_mountain_offering(MIRROR, old_id)
		and not state.choose_mountain_offering(MIRROR, state.equipped_weapon.instance_id)
		and checkpoint(state).selected_offerings == [KISS],
		"Mirror rejects a retired identity and a currently owned non-Legendary")
	roundtrip_mountain(state, "unavailable Mirror remains in the locked pair")

	var added: bool = state.add_inventory_item(REPLACEMENT)
	check(added, "prepare another eligible Legendary for the locked Mirror")
	if not added:
		return
	var replacement: GearItem = state.inventory[0]
	check(state.equip_from_inventory(replacement), "equip the eligible item during preparation")
	roundtrip_mountain(state, "newly equipped Legendary with the same Mirror pair")
	var mirror_id: String = state.equipped_weapon.instance_id
	check(mirror_id != "" and mirror_id != old_id and state.equipped_weapon.id == REPLACEMENT.id
		and state.choose_mountain_offering(MIRROR, mirror_id),
		"Mirror now commits the replacement Legendary's exact equipped identity")
	if checkpoint(state).mirror_instance_id != mirror_id:
		return
	var item_data: Variant = SaveSystem._gear_entry_to_data(state.equipped_weapon)
	check(not state.choose_mountain_offering(MIRROR, mirror_id), "the same Mirror confirmation cannot commit twice")
	roundtrip_mountain(state, "chosen Mirror identity")

	var completed := finish_dragons(state, potion_ids[1], second_pair, mirror_id)
	if not completed:
		return
	check(snapshot_equal(item_data, SaveSystem._gear_entry_to_data(state.blacksmith_owned_item(mirror_id))),
		"the selected Mirror item's exact payload stays intact through conquest")
	check(state.phase7.reserved_offer_id == reservation and state.completed_contract_count == 0,
		"conquest preserves reservation and contract progression")
	var restored_board: Variant = canonical_snapshot(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers))
	var original_board: Variant = canonical_snapshot(contract_board)
	check(snapshot_equal(original_board, restored_board), "conquest preserves contract offers: " + first_difference(original_board, restored_board))
	var restored_stock: Variant = canonical_snapshot(state.town_potion_offers)
	var original_stock: Variant = canonical_snapshot(initial_stock)
	check(snapshot_equal(original_stock, restored_stock), "conquest preserves stock: " + first_difference(original_stock, restored_stock))


func finish_dragons(state, chrono_id: String, second_pair: Array, mirror_id: String) -> bool:
	check(state.use_fight_potion(chrono_id) and state.carried_potions.is_empty(),
		"select only the remaining Basic Chrono for round two")
	prepare_round(state, [HOLD])
	var loss := settle_actual_round(state, false)
	if loss == null:
		return false
	check(loss.total_health_loss() == 0.0 and loss.victory_time_ms == -1 and loss.duration_ms == 63000
		and loss.effective_window_ms == 63000 and state.phase7.lives == 2,
		"a zero-damage attempt times out with the Dragon at full HP and spends one life")
	check(state.phase7.result.potions.size() == 1 and state.phase7.result.blessing_charges.size() == 1
		and state.applied_fight_potions.is_empty() and state.cathedral_blessings[0].attempts == 3,
		"the loss still commits the potion and blessing charge")
	roundtrip_mountain(state, "actual second-round defeat")
	var retry_entry := checkpoint(state).duplicate(true)
	retry_entry.result = {}
	var retried: bool = state.retry_mountain_round()
	check(retried and snapshot_equal(retry_entry, checkpoint(state)) and state.phase7.lives == 2
		and state.carried_potions.is_empty() and state.cathedral_blessings[0].attempts == 3,
		"retry restores the exact chosen round entry and keeps spent resources")
	if not retried:
		return false
	check(state.flee_mountain_encounter() and state.phase7.lives == 1
		and state.phase7.mountain.active_encounter == "" and state.phase7.expedition.last_cleared_node == "mysterious_hermit",
		"fleeing costs another life and returns to the last cleared location")
	roundtrip_mountain(state, "withdrawn second-round checkpoint")
	var reentered: bool = state.enter_mountain_encounter(FINALE, -1, "", true)
	check(reentered and snapshot_equal(retry_entry, checkpoint(state))
		and checkpoint(state).locked_offers == second_pair and checkpoint(state).mirror_instance_id == mirror_id
		and state.phase7.lives == 1 and state.cathedral_blessings[0].attempts == 3,
		"re-entry retains round two, the same pair and Mirror identity, and both life costs")
	if not reentered:
		return false

	check_profile(state, 2, "White Dragon", 240000, 1600, 2.0 / 3.0)
	prepare_round(state, [STAB, HOLD], 1000000.0)
	var retry := settle_actual_round(state, true)
	if retry == null:
		return false
	check(retry.combat_rng.seed != loss.combat_rng.seed and retry.effective_window_ms == 60000
		and retry.duration_ms < retry.effective_window_ms and state.phase7.result.potions.is_empty(),
		"the replay uses its own attempt seed, edited sequence and clean timer")
	var advanced: bool = state.advance_mountain_round()
	check(advanced, "a successful replay opens the third round: " + SaveSystem.last_error)
	if not advanced:
		return false
	check_profile(state, 3, "White Dragon", 240000, 1600, 2.0 / 3.0)
	var third_pair: Array = checkpoint(state).locked_offers.duplicate()
	check(third_pair.size() == 2 and third_pair[0] != third_pair[1] and KISS not in third_pair and MIRROR not in third_pair,
		"round three offers two new choices with both selected effects excluded")
	if third_pair.size() != 2:
		return false
	var selected: bool = state.choose_mountain_offering(third_pair[0])
	check(selected, "confirm the third finale offering")
	if not selected:
		return false
	prepare_round(state, [STAB], 1000000.0)
	var last := settle_actual_round(state, true)
	if last == null:
		return false
	check(last.effective_window_ms == 60000 and last.total_health_loss() >= 240000.0
		and state.cathedral_blessings[0].attempts == 1 and state.phase7.lives == 1,
		"the final form has its own full HP and timer, and spends the final attempt's blessing charge")
	roundtrip_mountain(state, "actual final Dragon result before conquest")
	check(state.claim_peak_reward(state.peak_reward_choices()[0]), "claim a Legendary before returning to town")
	var conquered: bool = state.advance_mountain_round()
	check(conquered and not state.advance_mountain_round() and state.phase7.location == "town"
		and state.phase7.mountain.is_empty() and state.phase7.first_conquest.offerings == [KISS, MIRROR, third_pair[0]]
		and state.phase7.first_conquest.lives == 1 and state.run_encounter_history.size() == 9,
		"the third win records one conquest and preserves all nine attempts")
	return conquered


func prepare_finale_fixture(state) -> Array[String]:
	state.gold = maxi(state.gold, 100)
	var belt: Dictionary = state.town_upgrade_offers[0]
	for offer: Dictionary in state.town_upgrade_offers:
		if offer.id == "potion_belt": belt = offer
	belt.id = "potion_belt"
	belt.level = 1
	check(state.town_relic_transaction(belt.offer_id, state.phase7.revision), "buy the fixture's two-slot Potion Belt")
	var candidate = SaveSystem.detached_candidate(state)
	var potion_ids: Array[String] = []
	for rarity in ["Legendary", "Basic"]:
		var instance := Phase7AdventureState.allocate(candidate.phase7, "instance")
		potion_ids.append(instance)
		candidate.carried_potions.append({"id": "chrono_potion", "rarity": rarity, "instance_id": instance})
	candidate.cathedral_blessings = [CathedralFixture.blessing_record("damage_10", GearItem.Tier.EPIC)]
	var ascent_id: String = candidate.phase7.run_id + "/ascent/" + str(candidate.phase7.next_ascent)
	var first := Mountain.round_entry(1)
	var second := Mountain.round_entry(2)
	second.selected_offerings = [KISS]
	second.mirror_eligible_at_reveal = true
	var found := false
	# Select a fixture seed, then let the production transitions reveal each pair.
	for seed_value in 4096:
		var pair := Mountain.offers(seed_value, ascent_id, first)
		if KISS not in pair:
			continue
		var rejected: String = pair[0] if pair[1] == KISS else pair[1]
		var next_pair := Mountain.offers(seed_value, ascent_id, second)
		if MIRROR in next_pair and rejected in next_pair:
			candidate.adventure_seed = seed_value
			found = true
			break
	var prepared: bool = found and SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id())
	candidate.free()
	check(prepared, "prepare two distinct Chronos, an active blessing and a deterministic offer seed: " + SaveSystem.last_error)
	if not prepared: potion_ids.clear()
	return potion_ids


func check_profile(state, round_number: int, name: String, hp: int, armor: int, resistance: float) -> void:
	var target: Monster = state.current_target_monster()
	check(checkpoint(state).round == round_number and target != null and target.display_name == name
		and target.hp == hp and target.armor == armor and is_equal_approx(target.poison_resistance, resistance)
		and target.block == 0.0 and target.absorb == 0.0 and state.current_target_duration_ms() == 60000,
		"round %d starts with the authored %s profile and its own minute" % [round_number, name])


func prepare_round(state, skills: Array[Skill], multiplier: float = 1.0) -> void:
	# Use canonical unlocked skills with detached stats for decisive, repeatable wins.
	var detached: ClassDef = state.selected_class.duplicate()
	detached.base_stats = detached.base_stats.duplicate()
	detached.base_stats.physical_damage_multiplier = multiplier
	state.selected_class = detached
	state.set_rotation(skills)
	state.set_locked(true)


func settle_actual_round(state, expect_win: bool) -> CombatResolver.CombatResult:
	var context: Dictionary = state.mountain_round_context()
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
	var resolved := result.is_valid and result.is_win == expect_win
	check(resolved, "resolve finale round %d with expected outcome: %s" % [context.entry.round, result.failure])
	if not resolved:
		return null
	var committed: bool = state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id)
	check(committed, "commit the production result and receipt: " + SaveSystem.last_error)
	if not committed:
		return null
	var snapshot := SaveSystem._serialize(state)
	check(not state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id)
		and snapshot_equal(snapshot, SaveSystem._serialize(state)), "the same resolution cannot spend again")
	return result
