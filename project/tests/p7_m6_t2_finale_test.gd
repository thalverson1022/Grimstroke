extends "res://tests/p7_m6_t2_fixture.gd"

const MountainFixture = preload("res://scripts/systems/mountain_adventure_state.gd")

func invalid_snapshot(state, mutation: Callable, label: String) -> void:
	var data := SaveSystem._serialize(state)
	data.suspension = SaveSystem.SUSPENSION
	mutation.call(data)
	var bytes := JSON.stringify(data, "", true, true)
	put(SaveSystem.save_path, bytes)
	var before := SaveSystem._serialize(state)
	check(SaveSystem.resume_run_result(state).status != "loaded", "reject malformed mountain: " + label)
	check(snapshot_equal(before, SaveSystem._serialize(state)) and FileAccess.get_file_as_string(SaveSystem.save_path) == bytes, "malformed state preserves live session/evidence: " + label)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path))

func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	var state = fresh_mountain_fixture()
	var candidate = SaveSystem.detached_candidate(state)
	candidate.inventory = [candidate._detach_catalog_gear(load("res://data/gear/wyvern_kriss.tres"))] as Array[GearItem]
	Phase7AdventureState.prepare_items(candidate)
	var mirror_id: String = candidate.inventory[0].instance_id
	# Find a deterministic fixture seed; production still draws through its real API.
	var upcoming: String = candidate.phase7.run_id + "/ascent/" + str(candidate.phase7.next_ascent)
	var first := MountainFixture.round_entry(1)
	first.mirror_eligible_at_reveal = true
	var second := MountainFixture.round_entry(2)
	second.mirror_eligible_at_reveal = true
	second.selected_offerings = ["frozen_vial"]
	var found := false
	for seed_value in 4096:
		if "frozen_vial" in MountainFixture.offers(seed_value, upcoming, first) and "frosted_mirror" in MountainFixture.offers(seed_value, upcoming, second):
			candidate.adventure_seed = seed_value
			found = true
			break
	check(found, "deterministic real pair fixture includes Vial then Mirror")
	check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()), "seed Legendary fixture")
	candidate.free()
	reach_upper_fork(state)
	clear_mountain_encounter(state, "mysterious_hermit", 2)
	check(state.enter_mountain_encounter("finale"), "enter finale locks first pair")
	var pair: Array = checkpoint(state).locked_offers.duplicate()
	check(pair.size() == 2 and pair[0] != pair[1] and "frozen_vial" in pair, "two distinct eligible choices")
	state.reveal_mountain_offers()
	check(checkpoint(state).locked_offers == pair, "reveal cannot reroll")
	roundtrip_mountain(state, "unselected locked pair")
	var before_revision: int = state.phase7.revision
	check(not settle_mountain(state, mountain_result()) and state.phase7.revision == before_revision, "attempt requires a committed finale choice")
	check(state.choose_mountain_offering("frozen_vial"), "choose offered Vial")
	check(not state.choose_mountain_offering("frozen_vial"), "duplicate choice cannot select twice")
	var sig := {"vial_physical": 1250, "vial_elemental": 5}
	check(settle_mountain(state, mountain_result(true, 3), sig), "high event counts persist without artificial Vial cap")
	roundtrip_mountain(state, "round-one Vial result")
	check(state.advance_mountain_round(), "advance to second finale round")
	check(checkpoint(state).round == 2 and checkpoint(state).entry_signature == sig and "frozen_vial" not in checkpoint(state).locked_offers, "successful signature carries and selected option is excluded")
	check("frosted_mirror" in checkpoint(state).locked_offers, "Mirror appears using real eligible draw")
	check(not state.choose_mountain_offering("frosted_mirror", state.equipped_weapon.instance_id), "non-Legendary item cannot satisfy Mirror")
	check(state.choose_mountain_offering("frosted_mirror", mirror_id), "Mirror locks exact backpack Legendary")
	roundtrip_mountain(state, "committed Mirror identity")
	invalid_snapshot(state, retire_stock_as_mirror, "retired Mirror cannot reference live stock")
	var item_payload: Dictionary = SaveSystem._gear_entry_to_data(state.inventory[0])
	var failed_signature := {"vial_physical": 1290, "vial_elemental": 12}
	var gold: int = state.gold
	check(settle_mountain(state, mountain_result(false, 17), failed_signature), "failed finale records outgoing signature and theft")
	roundtrip_mountain(state, "failed finale result")
	check(state.retry_mountain_round() and checkpoint(state).entry_signature == sig and checkpoint(state).mirror_instance_id == mirror_id, "retry restores incoming counters and same Mirror")
	check(state.gold == gold + 17 and state.phase7.lives == 2 and snapshot_equal(item_payload, SaveSystem._gear_entry_to_data(state.inventory[0])), "retry keeps costs/theft and original item")
	# Fault-inject explicit suspension while an exact chosen/retry checkpoint is live.
	for stage in ["write", "flush", "replacement"]:
		var before := SaveSystem._serialize(state)
		SaveSystem.write_fault = func(value): return value == stage
		check(not SaveSystem.suspend_run(state), "mountain suspension fault " + stage)
		check(snapshot_equal(before, SaveSystem._serialize(state)) and not SaveSystem.has_save(), "failed save leaves live round retryable")
		SaveSystem.write_fault = Callable()
		roundtrip_mountain(state, "snapshot retry " + stage)
	# Corrupt owned structure through disk, not live setters: all loads are detached.
	invalid_snapshot(state, func(data): data.phase7.mountain.route_version = 99, "route version")
	invalid_snapshot(state, func(data): data.phase7.mountain.ascent_id = "foreign/ascent/1", "ascent identity")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale.round = 4, "round bound")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale.entry_signature.vial_physical = -1, "negative counter")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale.entry_signature.vial_physical = 1.5, "fractional counter")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale.mirror_instance_id = "foreign/instance/1", "Mirror ownership")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale.locked_offers = ["frozen_vial", "frozen_vial"], "duplicate pair")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale.selected_offerings.append("frosted_mirror"), "duplicate selected effect")
	invalid_snapshot(state, func(data): data.phase7.mountain.cleared_nodes = ["finale"], "unreachable route")
	invalid_snapshot(state, func(data): data.phase7.mountain.receipts.append(data.phase7.mountain.receipts[0].duplicate(true)), "duplicate result receipt")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale.entry_signature.harpee_curses = {"unknown": 1}, "foreign encounter signature")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale = null, "wrong nested type")
	invalid_snapshot(state, func(data): data.phase7.mountain.checkpoints.finale.extra = true, "unknown field")
	var won_signature := {"vial_physical": 1255, "vial_elemental": 8}
	check(settle_mountain(state, mountain_result(), won_signature) and state.advance_mountain_round(), "round two advances exactly once")
	check(checkpoint(state).round == 3 and checkpoint(state).entry_signature == won_signature and checkpoint(state).mirror_instance_id == mirror_id, "third round retains successful counters and Mirror")
	var third: String = checkpoint(state).locked_offers[0]
	check(third not in ["frozen_vial", "frosted_mirror"] and state.choose_mountain_offering(third), "third choice excludes previously selected effects")
	roundtrip_mountain(state, "third-round choice")
	check(settle_mountain(state, mountain_result(), won_signature)
		and state.claim_peak_reward(state.peak_reward_choices()[0]) and state.advance_mountain_round(), "final round settles conquest foundation and its reward")
	check(state.phase7.mountain.is_empty() and not state.phase7.first_conquest.is_empty() and state.phase7.first_conquest.offerings.size() == 3, "conquest clears ascent and captures chosen effects")
	check(state.run_encounter_history.size() == 9 and state.highest_run_dps == 100, "conquest retains eight successful rounds and one failed attempt in history")
	check(snapshot_equal(item_payload, SaveSystem._gear_entry_to_data(state.inventory[0])), "conquest leaves original Mirror item intact")
	check_sentinels()
	print("M6 T2 finale checkpoints: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

func retire_stock_as_mirror(data: Dictionary) -> void:
	data.phase7.mountain.checkpoints.finale.mirror_instance_id = data.shop_offers[0].instance_id
	data.phase7.mountain.retired_mirror_id = data.shop_offers[0].instance_id
