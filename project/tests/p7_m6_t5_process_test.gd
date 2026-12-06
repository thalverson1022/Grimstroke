extends "res://tests/p7_m6_t2_fixture.gd"

const Mountain = preload("res://scripts/systems/mountain_adventure_state.gd")
const LEGENDARY := preload("res://data/gear/wyvern_kriss.tres")
const STAB := preload("res://data/skills/stab.tres")
const FINALE := "finale"
const MIRROR := "frosted_mirror"


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	var state = root.get_node("BuildState")
	var expected_path := SaveSystem.save_path.get_base_dir().path_join("finale_expected.json")
	var phase := OS.get_environment("GRIMSTROKE_SUSPEND_PHASE")
	match phase:
		"finale_park":
			seed_sentinels()
			state = fresh_mountain_fixture(true)
			park_first_round(state, expected_path)
		"finale_resume":
			if consume(state, expected_path):
				play_first_round(state, expected_path)
		"finale_finish":
			if consume(state, expected_path):
				abandon_second_round(state)
		_: check(false, "known finale process phase")
	check_sentinels()
	print("M6 T5 process ", phase, ": ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func park_first_round(state, expected_path: String) -> void:
	var candidate = SaveSystem.detached_candidate(state)
	var added: bool = candidate.add_inventory_item(LEGENDARY)
	var ascent_id: String = "%s/ascent/%d" % [candidate.phase7.run_id, candidate.phase7.next_ascent]
	var preview := Mountain.round_entry(1)
	preview.mirror_eligible_at_reveal = true
	var found := false
	for seed_value in 4096:
		if MIRROR in Mountain.offers(seed_value, ascent_id, preview):
			candidate.adventure_seed = seed_value
			found = true
			break
	var ready: bool = added and found and SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id())
	candidate.free()
	check(ready, "prepare owned Legendary and seed for a real Mirror draw: " + SaveSystem.last_error)
	if not ready:
		return
	reach_upper_fork(state)
	clear_mountain_encounter(state, "mysterious_hermit", 2)
	var entered: bool = state.enter_mountain_encounter(FINALE, -1, "", true)
	check(entered and checkpoint(state).round == 1 and checkpoint(state).selected_offerings.is_empty()
		and MIRROR in checkpoint(state).locked_offers, "enter the playable finale with an unchosen Mirror pair")
	if entered:
		park(state, expected_path)


func play_first_round(state, expected_path: String) -> void:
	var mirror_id: String = state.inventory[0].instance_id
	var chosen: bool = state.reveal_mountain_offers() and state.choose_mountain_offering(MIRROR, mirror_id)
	check(chosen and checkpoint(state).mirror_instance_id == mirror_id, "choose the restored offer and exact backpack Legendary")
	if not chosen:
		return
	var detached: ClassDef = state.selected_class.duplicate()
	detached.base_stats = detached.base_stats.duplicate()
	detached.base_stats.physical_damage_multiplier = 1000000.0
	state.selected_class = detached
	var rotation: Array[Skill] = [STAB]
	state.set_rotation(rotation)
	state.set_locked(true)
	var context: Dictionary = state.mountain_round_context()
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
	var won: bool = result.is_valid and result.is_win and result.duration_ms < result.effective_window_ms
	check(won, "defeat the Ice Queen through the actual resumed combat path")
	if not won:
		return
	var committed: bool = state.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id)
	var advanced: bool = committed and state.advance_mountain_round()
	check(advanced and checkpoint(state).round == 2 and checkpoint(state).selected_offerings == [MIRROR]
		and checkpoint(state).mirror_instance_id == mirror_id and MIRROR not in checkpoint(state).locked_offers,
		"advance to a second locked pair with Mirror carried forward exactly once")
	if advanced:
		park(state, expected_path)


func abandon_second_round(state) -> void:
	var entry := checkpoint(state)
	var item: GearItem = state.blacksmith_owned_item(entry.mirror_instance_id)
	var item_data: Variant = SaveSystem._gear_entry_to_data(item)
	var reservation: String = state.phase7.reserved_offer_id
	var gold: int = state.gold
	check(entry.round == 2 and item != null and entry.selected_offerings == [MIRROR]
		and entry.locked_offers.size() == 2 and state.current_target_monster().hp == 240000,
		"fresh Resume restores the White Dragon, exact Mirror identity and unchosen second pair")
	check(state.abandon_mountain_ascent() and state.phase7.lives == 2 and state.can_visit_town()
		and state.phase7.mountain.is_empty() and state.phase7.reserved_offer_id == reservation and state.gold == gold
		and snapshot_equal(item_data, SaveSystem._gear_entry_to_data(state.blacksmith_owned_item(entry.mirror_instance_id))),
		"abandonment spends one life, returns to town and preserves the item and reservation")
	check(no_generations(), "the abandoned finale cannot reappear through Resume")


func park(state, expected_path: String) -> void:
	if SaveSystem.suspend_run(state):
		put(expected_path, JSON.stringify(snapshot(state), "", true, true))
	else:
		check(false, "park the exact finale checkpoint: " + SaveSystem.last_error)


func consume(state, expected_path: String) -> bool:
	var expected: Variant = StrictSaveJson.read(FileAccess.get_file_as_string(expected_path)).data
	var loaded: bool = SaveSystem.resume_run_result(state).status == "loaded"
	check(loaded, "consume the finale suspension in a fresh process: " + SaveSystem.last_error)
	if not loaded:
		return false
	var same := snapshot_equal(canonical_snapshot(snapshot(state)), expected)
	check(same and no_generations(), "Resume restores the exact pair, chosen identities and run ledger and consumes the save")
	return same


func snapshot(state) -> Dictionary:
	return {"mountain": state.phase7.mountain, "expedition": state.phase7.expedition,
		"lives": state.phase7.lives, "gold": state.gold, "run_id": state.phase7.run_id,
		"reservation": state.phase7.reserved_offer_id, "inventory": SaveSystem._serialize(state).inventory}
