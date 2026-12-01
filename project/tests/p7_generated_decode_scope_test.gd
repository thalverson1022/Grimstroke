extends "res://tests/p7_m2_t2_integrity_test.gd"
## A generated route cache lasts one synchronous operation and returns isolated graphs.
func fixture() -> Dictionary:
	var offer := ContractRouteNode.new()
	offer.id = "offer"
	offer.generated_node_id = "offer"
	offer.node_type = ContractRouteNode.NodeType.OFFER
	var fight := ContractRouteNode.new()
	fight.id = "fight"
	fight.generated_node_id = "fight"
	fight.node_type = ContractRouteNode.NodeType.FIGHT
	fight.duration_ms = 1000
	var draft := GeneratedMonsterDraft.new()
	draft.id = "monster.test"
	draft.hp = 100
	draft.duration_ms = 1000
	fight.generated_encounter_payload = draft.to_dictionary()
	fight.reward = EncounterReward.new()
	fight.reward.gold_amount = 10
	var branch := ContractRouteNode.new()
	branch.id = "branch"
	branch.generated_node_id = "branch"
	branch.node_type = ContractRouteNode.NodeType.START
	branch.next_nodes.append(fight)
	branch.outgoing_node_ids = PackedStringArray(["fight"])
	offer.next_nodes.append(fight)
	offer.next_nodes.append(branch)
	offer.outgoing_node_ids = PackedStringArray(["fight", "branch"])
	var contract := ContractDef.new()
	contract.id = "contract.test"
	contract.generated_route_id = "route.test"
	contract.source_seed = 1
	contract.generator_version = "older_supported_version"
	contract.offer_node = offer
	return SaveSystem._generated_contract_to_data(contract)

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "generated decode test namespace isolated")
	var value := fixture()
	SaveSystem._registry_scope_depth += 1
	var notices := PackedStringArray()
	var first := SaveSystem._generated_contract_from_data(value, notices)
	check(first != null and SaveSystem._operation_generated_contracts.size() == 1, "valid primitive route enters operation cache")
	check(notices.size() == 1 and first.route_notices.size() == 1, "supported version mismatch notice retained")
	var first_branch: ContractRouteNode = first.offer_node.next_nodes[1]
	check(first_branch.next_nodes[0] == first.offer_node.next_nodes[0], "decoded merge edges refer to one shared target")
	first.offer_node.next_nodes[0].generated_encounter_payload.hp = 999
	first.offer_node.next_nodes[0].reward.gold_amount = 999
	first.offer_node.next_nodes.clear()
	first.generated_modifiers.append({"changed": true})
	var repeated_notices := PackedStringArray()
	var second := SaveSystem._generated_contract_from_data(value, repeated_notices)
	check(second != first and second.offer_node != first.offer_node and second.offer_node.next_nodes.size() == 2, "consumer graph mutations cannot alter cached route edges")
	check(second.offer_node.next_nodes[1] != first_branch and second.offer_node.next_nodes[1].next_nodes[0] == second.offer_node.next_nodes[0], "clone preserves internal merge identity without aliasing another consumer")
	check(second.offer_node.next_nodes[0].generated_encounter_payload.hp == 100 and second.offer_node.next_nodes[0].reward.gold_amount == 10 and second.generated_modifiers.is_empty(), "nested payload reward and modifiers remain detached")
	check(repeated_notices == notices and second.route_notices == notices, "cached decode preserves version notices")
	var changed := value.duplicate(true)
	changed.nodes[1].generated_state.generated_encounter_payload.hp = 200
	var third := SaveSystem._generated_contract_from_data(changed, PackedStringArray())
	check(third != null and third.offer_node.next_nodes[0].generated_encounter_payload.hp == 200, "same IDs with changed payload decode changed data")
	changed = value.duplicate(true)
	changed.schema_version = 1.0
	check(SaveSystem._generated_contract_from_data(changed, PackedStringArray()) == null and SaveSystem.last_route_decode_error == "contract schema", "numeric-type change cannot reuse integer schema validation")
	changed = value.duplicate(true)
	changed.nodes[0].outgoing_node_ids = ["missing"]
	check(SaveSystem._generated_contract_from_data(changed, PackedStringArray()) == null and SaveSystem.last_route_decode_error == "unknown outgoing node", "changed invalid edge is rejected despite cached IDs")
	var count: int = SaveSystem._operation_generated_contracts.size()
	changed = value.duplicate(true)
	changed.nodes[1].reward.fixed_gear_rewards = [{"resource_path": "res://data/gear/placeholder_dagger.tres"}]
	check(SaveSystem._generated_contract_from_data(changed, PackedStringArray()) != null and SaveSystem._operation_generated_contracts.size() == count, "authored reward resources bypass decoded cache")
	for index in 12:
		changed = value.duplicate(true)
		changed.id += str(index)
		SaveSystem._generated_contract_from_data(changed, PackedStringArray())
	check(SaveSystem._operation_generated_contracts.size() == SaveSystem.GENERATED_DECODE_MAX_ENTRIES and SaveSystem._operation_generated_contract_bytes <= SaveSystem.GENERATED_DECODE_MAX_BYTES, "operation cache entry and byte bounds retained")
	SaveSystem._end_registry_scope()
	check(SaveSystem._operation_generated_contracts.is_empty() and SaveSystem._operation_generated_contract_bytes == 0, "operation return releases every template")
	print("Phase7 generated decode scope: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
