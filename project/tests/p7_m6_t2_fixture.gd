extends "res://tests/p7_memory_gameplay_test.gd"

const CathedralFixture = preload("res://scripts/systems/cathedral_service.gd")

func fresh_mountain_fixture(with_offers: bool = false):
	var state = root.get_node("BuildState")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	check(state.initialize_town_shop(), "initialize exact stock")
	state.rotation.assign(state.unlocked_skills().slice(0, 1))
	state.introduction_pending = false
	state.ghit_introduction_pending = false
	if with_offers:
		state.phase7.tutorial_completed = true
		check(state.start_generated_contract_loop_offer(), "materialize existing contract board")
		state.active_contract = null
		state.current_route_node = null
		state.phase7.reserved_offer_id = state.contract_offer_key(state.pending_contract_offers[1])
	check(SaveSystem.save_run(state), "fixture validates in memory: " + SaveSystem.last_error)
	return state

func mountain_result(won: bool = true, theft: int = 0) -> CombatResolver.CombatResult:
	var result := CombatResolver.CombatResult.new()
	result.is_win = won
	result.duration_ms = 1000
	result.total_damage = 100 if won else 1
	result.dps = result.total_damage
	result.gold_stolen = theft
	return result

func checkpoint(state, encounter: String = "") -> Dictionary:
	var mountain: Dictionary = state.phase7.mountain
	return mountain.checkpoints.get(encounter if encounter != "" else mountain.active_encounter, {})

func clear_mountain_encounter(state, id: String, rounds: int = 1) -> void:
	check(state.enter_mountain_encounter(id), "enter " + id + ": " + SaveSystem.last_error)
	for index in rounds:
		check(settle_mountain(state, mountain_result()), "resolve " + id + " round " + str(index + 1) + ": " + SaveSystem.last_error)
		check(state.advance_mountain_round(), "advance " + id + ": " + SaveSystem.last_error)

func reach_upper_fork(state) -> void:
	check(state.begin_mountain_ascent(), "begin ascent: " + SaveSystem.last_error)
	clear_mountain_encounter(state, "boarceratops")
	clear_mountain_encounter(state, "gormac")
	clear_mountain_encounter(state, "yeti_chieftain")

func roundtrip_mountain(state, label: String) -> void:
	var before: Dictionary = state.phase7.mountain.duplicate(true)
	var gold: int = state.gold
	var lives: int = state.phase7.lives
	check(SaveSystem.suspend_run(state), "suspend " + label + ": " + SaveSystem.last_error)
	check(SaveSystem.resume_run_result(state).status == "loaded", "consume Resume " + label + ": " + SaveSystem.last_error)
	check(snapshot_equal(canonical_snapshot(state.phase7.mountain), canonical_snapshot(before)) and state.gold == gold and state.phase7.lives == lives and no_generations(), "exact checkpoint and resource roundtrip " + label)

func isolated_mountain_setup() -> bool:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "distinct disposable profile paths")
	if failed: return false
	check(Phase7AdventureBoundary.initialize(), "initialize existing release epoch")
	return not failed

func sentinel_paths() -> Array[String]:
	return [PracticeSaveSystem.save_path, PracticeSaveSystem.core_save_path, SevenSlotSaveBoundary.marker_path,
		SaveSystem.save_path.get_base_dir().path_join("audio_settings.cfg")]

func seed_sentinels() -> void:
	for path in sentinel_paths(): put(path, "sentinel:" + path.get_file())

func check_sentinels() -> void:
	for path in sentinel_paths():
		check(FileAccess.get_file_as_string(path) == "sentinel:" + path.get_file(), "unrelated profile preserved: " + path.get_file())

# Controlled tests prepare a context explicitly for each intended simulation.
# Stale-result cases supply the original captured revision/action instead.
func settle_mountain(state, result: CombatResolver.CombatResult, signature: Dictionary = {}, revision: int = -1, action: String = "") -> bool:
	var context: Dictionary = state.mountain_round_context()
	var expected: int = context.get("revision", state.phase7.revision) if revision == -1 else revision
	var receipt: String = context.get("action_id", state.next_adventure_action_id()) if action == "" else action
	return state.commit_mountain_round_result(result, signature, expected, receipt)

func reject_mountain_payload(state, mutation: Callable, label: String) -> void:
	var data := SaveSystem._serialize(state)
	data.suspension = SaveSystem.SUSPENSION
	mutation.call(data)
	var text := JSON.stringify(data, "", true, true)
	put(SaveSystem.save_path, text)
	var before := SaveSystem._serialize(state)
	check(SaveSystem.resume_run_result(state).status != "loaded", "reject " + label)
	check(snapshot_equal(before, SaveSystem._serialize(state)) and FileAccess.get_file_as_string(SaveSystem.save_path) == text, "preserve live/evidence on " + label)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.save_path))
