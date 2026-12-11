extends "res://tests/p7_m6_t2_fixture.gd"

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	var state = fresh_mountain_fixture(true)
	var reserved: String = state.phase7.reserved_offer_id
	var stock := JSON.stringify(state.town_shop_slots)
	check(state.begin_mountain_ascent() and state.mountain_abandonment_cost() == 0, "legacy pre-entry map remains free to leave")
	check(state.abandon_mountain_ascent() and state.phase7.lives == 3, "pre-entry exit is free")
	var revision: int = state.phase7.revision
	var action: String = state.next_adventure_action_id()
	check(state.begin_mountain_ascent(revision, action, true), "accept first node")
	check(state.phase7.revision == revision + 1 and checkpoint(state).round == 1 and state.phase7.mountain.active_encounter == "boarceratops", "ascent and first checkpoint commit atomically")
	check(not state.begin_mountain_ascent(revision, action, true), "duplicate confirmation cannot create another ascent")
	roundtrip_mountain(state, "accepted first-node preparation")
	check(state.mountain_abandonment_cost() == 1, "accepted first encounter retains leave cost through Resume")
	check(state.abandon_mountain_ascent() and state.phase7.lives == 2, "leave preparation costs one life")
	check(state.phase7.reserved_offer_id == reserved and JSON.stringify(state.town_shop_slots) == stock, "leave preserves reserved contract and town stock")
	check(state.begin_mountain_ascent(-1, "", true) and settle_mountain(state, mountain_result(false)), "first-round defeat")
	check(state.phase7.lives == 1 and state.mountain_abandonment_cost() == 1, "defeat does not cover withdrawal")
	check(state.abandon_mountain_ascent() and state.phase7.lives == 0 and state.phase7.status == "failed", "paid leave on final life ends Adventure")
	state = fresh_mountain_fixture()
	check(state.begin_mountain_ascent(-1, "", true) and state.flee_mountain_encounter(), "paid flee")
	check(state.mountain_abandonment_cost() == 0 and state.abandon_mountain_ascent() and state.phase7.lives == 2, "paid withdrawal covers town exit without double charge")
	check_standard_summit()
	check_legacy_summit_save()
	check_sentinels()
	print("Road departure state: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_standard_summit() -> void:
	var state = fresh_mountain_fixture()
	check(state.add_inventory_item(preload("res://data/gear/mithril_karambit.tres")), "own one eligible Legendary before the ascent")
	var entry: Dictionary = state.MOUNTAIN.round_entry()
	entry.mirror_eligible_at_reveal = true
	var ascent_id: String = "%s/ascent/%d" % [state.phase7.run_id, state.phase7.next_ascent]
	var pair: Array = []
	for seed_value in 1024:
		pair = state.MOUNTAIN.offers(seed_value, ascent_id, entry)
		if state.MOUNTAIN.MIRROR not in pair:
			state.set_adventure_seed(seed_value)
			break
	check(state.MOUNTAIN.MIRROR not in pair, "find a normal opening pair without Mirror while eligible")
	check(state.begin_mountain_ascent(), "open the full Road")
	check(state.inventory.size() == 1 and state.inventory[0].id == "gear.legendary.mithril_karambit",
		"starting the Road preserves the one owned Legendary")
	var owned: Variant = canonical_snapshot(SaveSystem._gear_list_to_data(state.inventory))
	check(not state.enter_mountain_encounter("finale"), "the active Road cannot skip directly to Frozen Summit")
	clear_mountain_encounter(state, "boarceratops")
	clear_mountain_encounter(state, "gormac")
	clear_mountain_encounter(state, "yeti_chieftain")
	clear_mountain_encounter(state, "mysterious_hermit", 2)
	check(state.enter_mountain_encounter("finale") and state.reveal_mountain_offers(), "reach the summit by clearing the route")
	check(checkpoint(state).locked_offers == pair, "the summit uses the ordinary random pair")
	check(snapshot_equal(canonical_snapshot(SaveSystem._gear_list_to_data(state.inventory)), owned),
		"entering the summit preserves ownership and grants no item")
	roundtrip_mountain(state, "standard unchosen summit pair")


func check_legacy_summit_save() -> void:
	var state = fresh_mountain_fixture()
	check(state.add_inventory_item(preload("res://data/gear/mithril_karambit.tres")) and state.begin_mountain_ascent(),
		"prepare the legacy test with an owned Legendary")
	var old = SaveSystem.detached_candidate(state)
	old.phase7.mountain = old.MOUNTAIN.fresh(old.phase7.mountain.ascent_id, old.phase7.lives, true)
	var entry: Dictionary = old.MOUNTAIN.round_entry()
	entry.mirror_eligible_at_reveal = true
	for seed_value in 1024:
		var pair: Array = old.MOUNTAIN.offers(seed_value, old.phase7.mountain.ascent_id, entry)
		if old.MOUNTAIN.MIRROR in pair: continue
		old.set_adventure_seed(seed_value)
		entry.locked_offers = [pair[0], old.MOUNTAIN.MIRROR]
		break
	old.phase7.mountain.checkpoints = {"finale": entry}
	old._mountain_set_position("finale", old.RunPhase.PLANNING)
	var accepted: bool = SaveSystem.commit_candidate(state, old, state.phase7.revision, state.next_adventure_action_id())
	old.free()
	check(accepted, "older locked Mirror pair is still a valid suspended checkpoint: " + SaveSystem.last_error)
	if not accepted: return
	roundtrip_mountain(state, "legacy Summit checkpoint and owned item")
	check(state.phase7.mountain.summit_playtest and checkpoint(state).locked_offers == entry.locked_offers
		and state.inventory.size() == 1, "legacy Resume preserves the already locked pair and already owned item")
