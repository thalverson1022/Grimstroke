extends "res://tests/p7_m6_t2_fixture.gd"

func rejected_without_mutation(state, action: Callable, label: String) -> void:
	var before := SaveSystem._serialize(state)
	check(not action.call(), "reject " + label)
	check(snapshot_equal(before, SaveSystem._serialize(state)), "rejection preserves entire live state: " + label)

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	var state = fresh_mountain_fixture(true)
	var board := SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers)
	var reservation: String = state.phase7.reserved_offer_id
	var stock := SaveSystem._serialize(state)
	check(state.begin_mountain_ascent(), "begin while preserving reserved contract")
	var ascent: String = state.phase7.mountain.ascent_id
	rejected_without_mutation(state, func(): return state.begin_mountain_ascent(), "nested ascent")
	rejected_without_mutation(state, func(): return state.enter_mountain_encounter("finale"), "skip mandatory route")
	rejected_without_mutation(state, func(): return settle_mountain(state, mountain_result()), "result without entered round")
	clear_mountain_encounter(state, "boarceratops")
	rejected_without_mutation(state, func(): return state.enter_mountain_encounter("boarceratops"), "replay cleared encounter")
	check(state.enter_mountain_encounter("gormac"), "enter first lower branch")
	var first_entry: Dictionary = checkpoint(state).duplicate(true)
	check(state.flee_mountain_encounter() and state.phase7.lives == 2, "paid withdrawal retains checkpoint")
	check(state.enter_mountain_encounter("ezmerelda"), "uncleared alternative remains reachable")
	check(state.flee_mountain_encounter() and state.phase7.lives == 1, "second withdrawal spends another life")
	check(state.phase7.mountain.checkpoints.has("gormac") and state.phase7.mountain.checkpoints.has("ezmerelda"), "both reachable fled checkpoints retained")
	roundtrip_mountain(state, "two fled branches")
	check(state.enter_mountain_encounter("gormac") and snapshot_equal(checkpoint(state), first_entry), "re-entry restores original branch entry")
	check(settle_mountain(state, mountain_result()) and state.advance_mountain_round(), "victory commits the selected branch")
	rejected_without_mutation(state, func(): return state.enter_mountain_encounter("ezmerelda"), "closed opposite branch")
	var restored_board: Array = canonical_snapshot(SaveSystem._pending_contract_offers_to_data(state.pending_contract_offers))
	check(snapshot_equal(canonical_snapshot(board), restored_board), "ascent preserves exact board: " + first_difference(canonical_snapshot(board), restored_board))
	check(state.phase7.reserved_offer_id == reservation, "ascent preserves reservation")
	for field in ["shop_offers", "town_potion_offers", "town_upgrade_offers", "town_services", "completed_contract_count", "shop_round_index"]:
		check(snapshot_equal(stock[field], SaveSystem._serialize(state)[field]), "mountain wins do not refresh/advance " + field)
	reject_mountain_payload(state, erase_withdrawal, "erased withdrawal after fork closure")
	# Retry restores boss entry only; theft/costs and legal loadout edits survive.
	state = fresh_mountain_fixture()
	var candidate = SaveSystem.detached_candidate(state)
	candidate.cathedral_blessings = [CathedralFixture.blessing_record("damage_10", GearItem.Tier.EPIC)]
	candidate.carried_potions = [{"id": "death_potion", "rarity": "Basic", "instance_id": Phase7AdventureState.allocate(candidate.phase7, "instance")}]
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "prepare finite consumables before departure")
	candidate.free()
	reach_upper_fork(state)
	check(state.enter_mountain_encounter("mysterious_hermit"), "enter two-round encounter")
	var skill_id: String = state.rotation[0].id
	var learned := {"hermit_learning": {skill_id: 75, "poison": 4}}
	check(settle_mountain(state, mountain_result(true, 11), learned), "round one commits learning and theft")
	roundtrip_mountain(state, "successful first-round result")
	check(state.advance_mountain_round() and checkpoint(state).round == 2, "advance to second-round entry")
	var incoming: Dictionary = checkpoint(state).entry_signature.duplicate(true)
	var remaining_charges: int = state.cathedral_blessings[0].attempts
	var potion_id: String = state.carried_potions[0].instance_id
	check(state.use_fight_potion(potion_id) and state.carried_potions.is_empty(), "actual potion Use prepares entered mountain round")
	var before_gold: int = state.gold
	var loss := mountain_result(false, 13)
	var before_revision: int = state.phase7.revision
	var action: String = state.next_adventure_action_id()
	check(settle_mountain(state, loss, incoming, before_revision, action), "failed round consumes resources and records theft")
	check(state.gold == before_gold + 13 and state.phase7.lives == 2 and state.applied_fight_potions.is_empty() and state.cathedral_blessings[0].attempts == remaining_charges - 1, "failure charges one life/charge, keeps theft and consumed potion")
	reject_mountain_payload(state, replenish_potion, "potion replenishment beyond shared ascent capacity")
	rejected_without_mutation(state, func(): return settle_mountain(state, loss, incoming, before_revision, action), "duplicate attempt receipt")
	roundtrip_mountain(state, "failed second round")
	check(state.phase7.result.metrics.duration_ms == 1000 and state.phase7.result.metrics.dps == 1 and state.highest_run_dps == 100 and not state.run_encounter_history.is_empty(), "failed result retains compact recap and durable history")
	check(state.retry_mountain_round(), "retry restores preparation")
	check(snapshot_equal(checkpoint(state).entry_signature, incoming) and state.gold == before_gold + 13 and state.phase7.lives == 2 and state.cathedral_blessings[0].attempts == remaining_charges - 1, "retry cannot refund run ledger")
	rejected_without_mutation(state, func(): return settle_mountain(state, loss, incoming, before_revision, action), "stale loss after retry cannot spend again")
	check(state.flee_mountain_encounter() and state.phase7.lives == 1, "flee preserves learned second-round state")
	check(state.enter_mountain_encounter("pumacorn"), "upper alternative can be entered after Hermit withdrawal")
	roundtrip_mountain(state, "upper alternative with Hermit checkpoint retained")
	check(checkpoint(state, "mysterious_hermit").round == 2 and snapshot_equal(checkpoint(state, "mysterious_hermit").entry_signature, incoming), "opening other branch cannot erase Hermit learning")
	# Independent longer-route rounds carry only their own signature state.
	state = fresh_mountain_fixture()
	reach_upper_fork(state)
	check(state.enter_mountain_encounter("pumacorn"), "enter longer route")
	var dodge := {"pumacorn_dodges": 23}
	check(settle_mountain(state, mountain_result(), dodge) and state.advance_mountain_round(), "Pumacorn carries first-round dodge count")
	roundtrip_mountain(state, "Pumacorn second-round entry")
	rejected_without_mutation(state, func(): return settle_mountain(state, mountain_result(), {"pumacorn_dodges": 24}), "Pumacorn round-two accumulation")
	check(settle_mountain(state, mountain_result(), dodge) and state.advance_mountain_round(), "clear Pumacorn")
	check(state.enter_mountain_encounter("banshee_harpee") and checkpoint(state).entry_signature.is_empty(), "Harpee starts without Pumacorn adaptation")
	var cooldown_skill: String = (load("res://data/skills/exsanguinate.tres") as Skill).id
	var curse := {"harpee_curses": {cooldown_skill: 2}}
	check(settle_mountain(state, mountain_result(), curse) and state.advance_mountain_round(), "Harpee carries per-skill stacks")
	var grown := {"harpee_curses": {cooldown_skill: 9}}
	check(settle_mountain(state, mountain_result(false), grown) and state.retry_mountain_round(), "failed Harpee round retries")
	check(checkpoint(state).entry_signature == curse and "pumacorn" in state.phase7.mountain.cleared_nodes, "Harpee retry drops failed growth and never repeats Pumacorn")
	check(settle_mountain(state, mountain_result(), grown) and state.advance_mountain_round(), "Harpee successful growth settles")
	# Abandonment after a covered flee retains resources but clears the ascent.
	state = fresh_mountain_fixture(true)
	check(state.begin_mountain_ascent() and state.enter_mountain_encounter("boarceratops"), "start independent exit case")
	ascent = state.phase7.mountain.ascent_id
	check(state.flee_mountain_encounter() and state.abandon_mountain_ascent(), "paid withdrawal covers immediate abandonment")
	check(state.phase7.lives == 2 and state.phase7.mountain.is_empty() and state.can_visit_town(), "abandon clears ascent without a second life charge")
	check(state.begin_mountain_ascent() and state.phase7.mountain.ascent_id != ascent and state.phase7.mountain.checkpoints.is_empty(), "new ascent has fresh identity and checkpoints")
	check(state.enter_mountain_encounter("boarceratops") and settle_mountain(state, mountain_result(false)), "next failure spends one life")
	check(state.retry_mountain_round() and settle_mountain(state, mountain_result(false)), "last life ends run")
	check(state.phase7.status == "failed" and state.phase7.lives == 0 and not SaveSystem.suspend_run(state) and not state.retry_mountain_round() and not state.can_visit_town(), "zero-life ending has no resume or revival")
	check(no_generations(), "all gameplay is memory-only")
	check_sentinels()
	print("M6 T2 state lifecycle: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

func erase_withdrawal(data: Dictionary) -> void:
	data.phase7.mountain.withdrawals -= 1
	data.phase7.lives += 1

func replenish_potion(data: Dictionary) -> void:
	data.carried_potions.append({"id": "death_potion", "rarity": "Basic", "instance_id": data.phase7.run_id + "/instance/" + str(data.phase7.next_instance)})
	data.phase7.next_instance += 1
