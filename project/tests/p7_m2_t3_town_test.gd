extends SceneTree
var failed := false
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print("CHECK ", checks, ": ", label)
	if not ok:
		failed = true
		push_error("FAILED: " + label)
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated T3 paths")
	if failed:
		quit(1)
		return
	var state = root.get_node("BuildState")
	check(SaveSystem.delete_save(), "fresh synthetic profile")
	state.reset()
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	state.gold = 10000
	check(SaveSystem.save_run(state), "baseline saved")
	check(state.can_visit_town(), "fresh selected subclass routes to town")
	check(state.initialize_town_shop(), "initial stock commits")
	check(state.shop_offers.size() == 6 and state.town_shop_slots.size() == 6, "six initial gear slots")
	var ids: Array = state.shop_offers.map(func(item): return item.instance_id)
	var revision: int = state.phase7.revision
	check(state.initialize_town_shop() and state.phase7.revision == revision, "opening stock is read only")
	check(state.shop_offers.map(func(item): return item.instance_id) == ids, "reopen preserves exact stock")
	var id: String = state.shop_offers[0].instance_id
	var price: int = state.shop_purchase_price_for(state.shop_offers[0])
	var gold: int = state.gold
	check(state.town_shop_transaction("buy", id), "town purchase")
	check(state.gold == gold - price and state.inventory.size() == 1 and state.shop_offers.size() == 5, "purchase transfers once")
	check(state.town_shop_slots[0].sold and state.town_shop_slots[0].instance_id == id, "sold slot retains ordered identity")
	check(not state.town_shop_transaction("buy", id), "duplicate stale purchase rejected")
	check(SaveSystem.load_run_result(state).status == "loaded", "partial stock reload")
	check(state.town_shop_slots[0].sold and state.shop_offers.size() == 5, "sold stock persists")
	check(state.town_shop_transaction("sell", id), "inventory sale")
	check(state.inventory.is_empty() and not state.town_shop_transaction("sell", id), "sale removes ownership once")
	var weapon_id: String = state.equipped_weapon.instance_id
	check(state.town_shop_transaction("sell", weapon_id), "equipped sale")
	check(state.equipped_weapon == null, "equipped sale persists removal")
	id = state.shop_offers[0].instance_id
	gold = state.gold
	revision = state.phase7.revision
	var count: int = state.shop_offers.size()
	SaveSystem.write_fault = func(stage): return stage == "write"
	check(not state.town_shop_transaction("buy", id), "failed purchase does not publish")
	check(state.gold == gold and state.phase7.revision == revision and state.shop_offers.size() == count and state.inventory.is_empty(), "failed purchase preserves live ownership and wallet")
	SaveSystem.write_fault = Callable()
	if FileAccess.file_exists(SaveSystem.save_path + ".tmp"): DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
	check(state.town_shop_transaction("buy", id), "purchase retry")
	gold = state.gold
	SaveSystem.write_fault = func(stage): return stage == "write"
	check(not state.town_shop_transaction("sell", id) and state.gold == gold and state.inventory.size() == 1, "failed sale preserves live item and gold")
	SaveSystem.write_fault = Callable()
	if FileAccess.file_exists(SaveSystem.save_path + ".tmp"): DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
	revision = state.phase7.revision
	check(state.town_shop_transaction("reroll", "", revision), "paid gear reroll")
	gold = state.gold
	check(not state.town_shop_transaction("reroll", "", revision) and state.gold == gold, "stale reroll callback cannot charge again")
	check(state.shop_offers.size() == 6 and state.town_shop_slots.filter(func(slot): return slot.sold).is_empty(), "reroll replaces six slots")
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "tutorial departure commits")
	check(state.adventure_resume_destination() == "expedition" and not state.can_visit_town(), "active tutorial cannot visit town")
	check(not state.town_shop_transaction("reroll") and not state.initialize_town_shop(), "active expedition rejects services")
	check(not state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "duplicate departure rejected")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.adventure_resume_destination() == "expedition", "expedition resumes")
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	check(not state.complete_expedition_to_town(), "completion blocked before reward claim")
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	state.pending_reward_choices.append(load("res://data/gear/bandit_blade.tres").duplicate(true))
	check(not state.complete_expedition_to_town(), "pending gear choice blocks town")
	state.pending_reward_choices.clear()
	var potion_stock: Array = state.town_potion_offers.duplicate(true)
	var stock_ids: Array = state.shop_offers.map(func(item): return item.instance_id)
	check(state.complete_expedition_to_town(), "tutorial completion bridge")
	check(state.town_potion_offers == potion_stock, "tutorial preserves exact potion stock")
	check(state.phase7.tutorial_completed and state.can_visit_town() and state.phase7.expedition.is_empty(), "completed tutorial returns town")
	check(state.pending_contract_offers.size() == 3 and state.shop_offers.map(func(item): return item.instance_id) == stock_ids, "tutorial unlocks contracts without stock refresh")
	check(state.ghit_introduction_pending and state.acknowledge_ghit_introduction(), "acknowledge required broker introduction")
	var offer_id: String = state.contract_offer_key(state.pending_contract_offers[0])
	check(state.reserve_adventure_offer(offer_id, state.phase7.revision, state.next_adventure_action_id()), "reserve contract from town")
	check(state.can_visit_town() and state.pending_contract_offers.size() == 3, "reservation retains town and offer set")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.phase7.reserved_offer_id == offer_id, "reservation reload")
	check(state.depart_adventure("contract", state.phase7.revision, state.next_adventure_action_id()), "Road contract departure")
	check(state.run_phase == state.RunPhase.CONTRACT_ROUTE and state.active_contract != null and state.current_route_node != null, "Road departure compatible with existing map")
	check(not state.can_return_to_contract_offer() and not state.select_pending_contract_offer(offer_id) and not state.accept_contract_offer(offer_id), "active expedition cannot reopen or switch town offers")

	check(not state.should_open_shop_after_current_reward(), "Adventure never opens automatic shop")
	# Resolve a synthetic boss at its exact committed route endpoint.
	var terminal = state.current_route_node
	while not terminal.next_nodes.is_empty(): terminal = terminal.next_nodes[0]
	check(state._prepare_contract_route_node_for_combat(terminal), "materialize actual generated boss fixture")
	state.current_route_node = terminal
	state.run_phase = state.RunPhase.RESULT
	state.last_fight_won = true
	state.claimed_route_reward_ids.append(terminal.id)
	check(state._is_terminal_contract_victory_pending() and state.has_claimed_current_reward(), "terminal boss and claimed result are coherent")
	check(SaveSystem.save_run(state), "claimed contract terminal fixture")
	var completed: int = state.completed_contract_count
	var round_index: int = state.shop_round_index
	SaveSystem.write_fault = func(stage): return stage == "write"
	check(not state.complete_expedition_to_town() and state.completed_contract_count == completed and not state.phase7.expedition.is_empty(), "failed contract completion retains result and expedition")
	check(state.town_potion_offers == potion_stock, "failed completion preserves potion stock")
	SaveSystem.write_fault = Callable()
	if FileAccess.file_exists(SaveSystem.save_path + ".tmp"): DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
	var completion_ok: bool = state.complete_expedition_to_town()
	check(completion_ok, "contract completion retry: " + SaveSystem.last_error)
	check(state.town_potion_offers.size() == 3 and state.town_potion_offers != potion_stock, "contract completion refreshes potion offer identities")
	check(state.completed_contract_count == completed + 1 and state.shop_round_index == round_index + 1 and state.can_visit_town(), "contract completion credits and refreshes once")
	check(not state.complete_expedition_to_town() and state.completed_contract_count == completed + 1, "contract completion duplicate blocked")
	check(SaveSystem.load_run_result(state).status == "loaded" and state.can_visit_town(), "contract completion reloads town")
	# Supported T2 presenter save is normalized only by explicit navigation command.
	state.phase7.tutorial_completed = false
	state.run_phase = state.RunPhase.PLANNING
	state.current_encounter_index = 1
	state.tavern_map_choice_made = true
	state.active_contract = null
	state.current_route_node = null
	check(SaveSystem.save_run(state), "legacy T2 presenter fixture")
	gold = state.gold
	SaveSystem.write_fault = func(stage): return stage == "write"
	check(not state.prepare_adventure_navigation() and state.phase7.expedition.is_empty() and state.gold == gold, "failed compatibility commit preserves live save")
	SaveSystem.write_fault = Callable()
	if FileAccess.file_exists(SaveSystem.save_path + ".tmp"): DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
	check(state.prepare_adventure_navigation() and state.phase7.expedition.kind == "tutorial" and state.current_encounter_index == 1, "T2 tutorial resume retains expedition progress")
	check(not state.can_visit_town() and state.gold == gold, "T2 active tutorial cannot visit free services")

	state.phase7.result = {"schema": 1, "attempt_id": state.phase7.run_id + "/attempt/1", "outcome": "loss", "summary": "fixture"}
	check(state.adventure_resume_destination() == "result", "result obligation wins routing")
	state.run_phase = state.RunPhase.RUN_ENDED
	check(state.adventure_resume_destination() == "ended" and not state.can_visit_town(), "ended run stays ended")
	print("Phase7 M2 T3 behavior: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
