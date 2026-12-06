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
	check_sentinels()
	print("Road departure state: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
