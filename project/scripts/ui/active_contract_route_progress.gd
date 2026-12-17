extends RefCounted
## Translate the saved expedition checkpoint into display state without changing it.


static func describe(start: ContractRouteNode, current: ContractRouteNode,
		expedition: Dictionary, reward_receipts: Array, inspecting_encounter: bool) -> Dictionary:
	var entered := String(expedition.get("entered_encounter", ""))
	if entered.is_empty() and inspecting_encounter and current != null and current != start:
		entered = current.id
	var cleared := PackedStringArray(expedition.get("cleared_nodes", []))
	if cleared.is_empty():
		# Some older suspensions have ordered reward receipts but no clear list.
		for id in reward_receipts:
			if id != entered:
				cleared.append(String(id))

	var travelled := PackedStringArray([start.id])
	var expected := cleared.duplicate()
	if not entered.is_empty() and not entered in expected:
		expected.append(entered)
	var branches: Dictionary = expedition.get("branches", {})
	var frontier := start
	for id in expected:
		var committed := String(branches.get("" if frontier == start else frontier.id, id))
		if id != committed:
			break
		var next := _next_node(frontier, id)
		if next == null or next.id in travelled:
			break
		travelled.append(next.id)
		frontier = next
	return {"travelled": travelled, "cleared": cleared, "current": entered}


static func _next_node(from: ContractRouteNode, id: String) -> ContractRouteNode:
	for node in from.next_nodes:
		if node != null and node.id == id:
			return node
	return null
