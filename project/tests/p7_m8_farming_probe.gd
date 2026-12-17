extends "res://tests/p7_m8_journey_probe.gd"
## Matched Adventure income probes from a supplied earned town checkpoint.

const FARM_CHECKPOINT := "res://tests/fixtures/m8_observation_checkpoint.json"


func _run() -> void:
	report_dir = SaveSystem.save_path.get_base_dir()
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	var reports := ProjectSettings.globalize_path("res://reports/").replace("\\", "/")
	var output := ProjectSettings.globalize_path(report_dir).replace("\\", "/").simplify_path()
	if actual.to_lower() != (appdata + "/Grimstroke").to_lower() \
			or SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid() \
			or not output.begins_with(reports) or FileAccess.file_exists(SaveSystem.save_path):
		push_error("Run the farming probe with the isolated Phase 7 runner and a fresh synthetic save path.")
		quit(2)
		return
	state = root.get_node("BuildState")
	case_name = "earned_checkpoint_farming"
	series = _new_series()
	var source_hash := FileAccess.get_sha256(FARM_CHECKPOINT)
	if not _load_farm_checkpoint():
		quit(1)
		return
	var parent = state
	var baseline := JSON.stringify(SaveSystem._serialize(state))
	primary = state.selected_trees[0].id.get_slice(".", 1)
	policy = "optimized"
	var offer := Policy.choose_offer(state, policy)
	if not _check(offer != null, "visible earned board for farming"):
		quit(1)
		return
	var offer_id: String = state.contract_offer_key(offer)
	var source_completed: int = state.completed_contract_count
	var rows: Array[Dictionary] = []
	for kind: String in ["early_room_then_abandon", "low_pressure_contract"]:
		state = SaveSystem.detached_candidate(parent)
		series = _new_series()
		series["kind"] = kind
		series["initial"] = _snapshot()
		series["locked_outfit"] = true
		series["outcome"] = _run_farm_branch(offer_id, kind == "early_room_then_abandon")
		series["final"] = _snapshot()
		series["offer_count_after"] = state.pending_contract_offers.size()
		series["gold_delta"] = state.gold - series.initial.wallet
		series["life_delta"] = state.phase7.lives - series.initial.lives
		series["next_restoration"] = _visible_restoration()
		series["gold_per_native_second"] = series.gold_delta / series.native_seconds if series.native_seconds > 0.0 else null
		series["gold_per_life_spent"] = float(series.gold_delta) / -series.life_delta if series.life_delta < 0 else null
		rows.append(series)
		state.free()
		state = parent
	series = _new_series()
	_check(_same_opening(rows[0], rows[1]), "both branches resolved the same opening on the same native seed")
	_check(JSON.stringify(SaveSystem._serialize(state)) == baseline, "earned live checkpoint unchanged")
	_check(FileAccess.get_sha256(FARM_CHECKPOINT) == source_hash, "earned source fixture bytes unchanged")
	_write_json(report_dir.path_join("farming.json"), {"schema": 1, "checkpoint_sha256": source_hash,
		"seed": state.adventure_seed, "primary": primary, "policy": policy, "source_completed_contracts": source_completed,
		"same_visible_offer": offer_id, "observations": rows, "errors": series.errors,
		"scope": "Matched detached copies, existing gear and budget, no town preparation. Both branches use the visible lower-pressure next room and stop at their first loss. Native seconds exclude navigation and calibration."})
	if internal_errors == 0: print("PASS: native contract clear and abandonment income diagnostics recorded")
	quit(1 if internal_errors else 0)


func _load_farm_checkpoint() -> bool:
	if not _check(FileAccess.file_exists(FARM_CHECKPOINT), "supplied earned farming checkpoint exists"): return false
	var parsed := StrictSaveJson.read(FileAccess.get_file_as_string(FARM_CHECKPOINT))
	if not _check(parsed.error == "" and parsed.data is Dictionary, "strictly parse earned checkpoint"): return false
	var data: Dictionary = parsed.data
	data["suspension"] = SaveSystem.SUSPENSION
	var staging := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	if not _check(staging != null, "stage copied checkpoint in synthetic Adventure path"): return false
	staging.store_string(JSON.stringify(data))
	staging.close()
	var loaded := SaveSystem.load_run_result(state)
	if not _check(loaded.status == "loaded", "restore earned checkpoint through Adventure loader"): return false
	return _check(state.can_visit_town() and state.phase7.tutorial_completed and not state.selected_trees.is_empty() \
		and state.completed_contract_count < 29, "earned pre-C30 town checkpoint")


func _same_opening(first: Dictionary, second: Dictionary) -> bool:
	if first.fights.is_empty() or second.fights.is_empty(): return false
	var a: Dictionary = first.fights[0].duplicate(true)
	var b: Dictionary = second.fights[0].duplicate(true)
	a.erase("macro_policy_ms")
	b.erase("macro_policy_ms")
	return a == b


func _visible_restoration() -> Dictionary:
	if not state.can_visit_town(): return {}
	for offer: Dictionary in state.town_upgrade_offers:
		if offer.id != "restore_life" or offer.sold: continue
		return {"price": state.UPGRADE_CATALOG.price(offer.id, offer.level), "block_reason": state.relic_purchase_error(offer)}
	return {}


func _run_farm_branch(offer_id: String, abandon_after_first: bool) -> String:
	var number: int = state.completed_contract_count + 1
	var offer: ContractDef = state.pending_contract_offer_by_id(offer_id)
	if not _check(offer != null and offer.offer_node != null, "same offer on diagnostic copy"): return "internal_error"
	var next := Policy.choose_route(offer.offer_node.next_nodes, policy, "low")
	if not _check(next != null, "visible low-pressure opening"): return "internal_error"
	_record_route(offer.offer_node.next_nodes, next, number)
	if not _check(state.accept_adventure_offer(offer_id, next.id, state.phase7.revision,
			state.next_adventure_action_id()), "begin same earned contract"): return "internal_error"
	while state.phase7.status == "alive":
		var result := _attempt(false, number, 0)
		if result == null: return "internal_error"
		if not result.is_win: return "first_loss"
		if not _claim_rewards(): return "internal_error"
		var node: ContractRouteNode = state.current_route_node
		if node.next_nodes.is_empty():
			if not _check(state.complete_expedition_to_town(), "complete matched contract"): return "internal_error"
			return "terminal_first_room" if abandon_after_first else "completed"
		if not _check(state.continue_after_win(), "open next route map"): return "internal_error"
		if abandon_after_first:
			var reason: String = state.contract_abandonment_reason()
			if not reason.is_empty():
				series["abandonment_unavailable"] = reason
				return "abandonment_unavailable"
			series["abandonment_cost_quote"] = state.contract_abandonment_cost()
			if not _check(state.abandon_contract_to_town(state.phase7.revision, state.phase7.expedition.id),
					"abandon cleared opening through native transaction"): return "internal_error"
			return "abandoned"
		next = Policy.choose_route(state.current_route_node.next_nodes, policy, "low")
		if not _check(next != null, "visible low-pressure continuation"): return "internal_error"
		_record_route(state.current_route_node.next_nodes, next, number)
		if not _check(state.choose_contract_route_node(next), "enter ordinary route continuation"): return "internal_error"
	return "adventure_failed"
