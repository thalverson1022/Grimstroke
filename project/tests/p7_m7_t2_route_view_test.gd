extends SceneTree

const ROUTE_VIEW = preload("res://scripts/ui/contract_route_view.gd")
const EXAMPLES := {
	"woven_boss_approach": "Haunted Forest",
	"five_way_market": "Graveyard",
	"split_spill_rejoin": "Ruined Keep",
}
const OTHER_TEMPLATES := ["braided_sideboard", "elite_orbit", "hourglass_detour"]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var examples := {}
	for shape: String in EXAMPLES:
		examples[shape] = _find_contract(shape, EXAMPLES[shape])
	for shape in OTHER_TEMPLATES:
		examples[shape] = _find_contract(shape, "Cave")
	var script: Script = get_script()
	var output := script.resource_path.get_base_dir()
	for shape: String in examples:
		var contract: ContractDef = examples[shape]
		_check(contract != null, shape + " fixture generated")
		if contract == null: continue
		for width: int in ([1280, 960] if EXAMPLES.has(shape) else [960]):
			var viewport := SubViewport.new()
			viewport.size = Vector2i(width, width * 9 / 16)
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(viewport)
			var view := ROUTE_VIEW.new()
			view.size = Vector2(viewport.size)
			viewport.add_child(view)
			view.show_contract(contract)
			_check_graph(view, contract, Rect2(Vector2.ZERO, Vector2(viewport.size)))

			var start := contract.offer_node
			var first := start.next_nodes[0]
			var alternate := start.next_nodes[1]
			var eligible := _encounter_ids(start.next_nodes)
			view.set_route_state(eligible)
			_check(view._trail_color(start.id, alternate.id) == view.TRAIL_AHEAD, "unselected board shows all approaches")
			var received: Array[ContractRouteNode] = []
			view.node_selected.connect(func(node: ContractRouteNode) -> void:
				received.append(node)
				view.set_route_state(eligible, node.id)
			)
			await process_frame
			var anchor := view.node_anchor(first.id)
			_mouse_click(viewport, anchor.get_global_rect().get_center())
			_check(received == [first], "pointer emits the eligible encounter")
			_check(view._trail_color(start.id, first.id) == view.TRAIL_CHOSEN, "selected entry is gold")
			_check(view._trail_color(start.id, alternate.id) == view.TRAIL_UNAVAILABLE, "other entry is gray after selection")
			_check(view._node_name_color(alternate) == view.CLOSED_NAME, "excluded branch name is gray")
			var next := first.next_nodes[0]
			var onward: Color = view.TRAIL_CHOSEN if first.next_nodes.size() == 1 else view.TRAIL_AHEAD
			_check(view._trail_color(first.id, next.id) == onward, "selected trail stays gold until the next fork")
			_check(view._node_name_color(next) != view.CLOSED_NAME, "reachable future name retains its difficulty color")

			view.node_anchor(next.id).grab_focus()
			_accept(viewport)
			_check(received == [first] and not view._shows_focus_ring(next.id), "keyboard inspection of a locked node shows no selection ring")
			_mouse_click(viewport, view.node_anchor(next.id).get_global_rect().get_center())
			_check(received == [first] and not view._shows_focus_ring(next.id), "clicking a locked node never selects or draws a ring")
			view.node_anchor(alternate.id).grab_focus()
			_check(view._shows_focus_ring(alternate.id), "eligible alternate retains keyboard focus feedback")
			_accept(viewport)
			_check(received == [first, alternate], "keyboard changes the selected entry")
			_check(view._trail_color(start.id, first.id) == view.TRAIL_UNAVAILABLE, "abandoned selection turns gray")
			_check(view._trail_color(start.id, alternate.id) == view.TRAIL_CHOSEN, "keyboard selection updates gold entry")
			view.node_anchor(alternate.id).release_focus()

			if shape == "split_spill_rejoin":
				var gate := alternate.next_nodes[0]
				var final_gate := gate.next_nodes[0]
				_check(view._trail_color(gate.id, final_gate.id) == view.TRAIL_CHOSEN, "forced path after a rejoin stays gold")
				view.set_route_state(_encounter_ids(gate.next_nodes), final_gate.id,
					PackedStringArray([alternate.id, gate.id]),
					PackedStringArray([start.id, alternate.id, gate.id]))
				_check(view._trail_color(start.id, alternate.id) == view.TRAIL_CHOSEN, "travelled edge stays gold")
				_check(view._trail_color(gate.id, final_gate.id) == view.TRAIL_CHOSEN, "active next edge is gold")
			if EXAMPLES.has(shape):
				await process_frame
				await RenderingServer.frame_post_draw
				var capture := viewport.get_texture().get_image()
				var filename := "%s_%d.png" % [shape, width]
				_check(capture.get_size() == viewport.size, "capture resolution")
				_check(capture.save_png(output.path_join(filename)) == OK, "capture saved: " + filename)
			await process_frame
			viewport.queue_free()
			await process_frame
	print("%s: %d route-view checks, %d failures" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_graph(view: Control, contract: ContractDef, bounds: Rect2) -> void:
	var pending: Array[ContractRouteNode] = [contract.offer_node]
	var expected_ids := {}
	var expected_edges := {}
	while not pending.is_empty():
		var node: ContractRouteNode = pending.pop_back()
		if expected_ids.has(node.id): continue
		expected_ids[node.id] = true
		for target_id in node.outgoing_node_ids:
			expected_edges[node.id + ">" + target_id] = true
		pending.append_array(node.next_nodes)
	_check(view._nodes.size() == expected_ids.size(), "node count matches contract")
	_check(view._edges.size() == expected_edges.size(), "edge count matches contract")
	_check(view._artwork != null, "biome art resolves")
	for edge: Vector2i in view._edges:
		var from: ContractRouteNode = view._nodes[edge.x]
		var to: ContractRouteNode = view._nodes[edge.y]
		var target_id := to.generated_node_id if not to.generated_node_id.is_empty() else to.id
		_check(expected_edges.erase(from.id + ">" + target_id), "drawn edge corresponds to exactly one real link")
		_check(view._positions[edge.x].x < view._positions[edge.y].x, "edge runs left to right")
	for node: ContractRouteNode in view._nodes:
		_check(expected_ids.erase(node.id), "drawn node corresponds to exactly one real node")
		var button: Control = view.node_anchor(node.id)
		if node != contract.offer_node:
			_check(button != null and bounds.encloses(button.get_rect()), "encounter hit area fits on screen")


func _find_contract(shape: String, biome: String) -> ContractDef:
	for seed in range(48):
		var contract := ContractRouteGenerator.generate(seed, {
			"allowed_biomes": PackedStringArray([biome]), "completed_contract_count": 8,
		})
		if contract.template_id == shape:
			print("%s: %s, seed %d" % [shape, biome, seed])
			return contract
	return null


func _encounter_ids(nodes: Array[ContractRouteNode]) -> PackedStringArray:
	var ids := PackedStringArray()
	for node in nodes:
		ids.append(node.id)
	return ids


func _mouse_click(viewport: SubViewport, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	viewport.push_input(event, true)
	event.pressed = false
	viewport.push_input(event, true)


func _accept(viewport: SubViewport) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	viewport.push_input(event, true)
	event.pressed = false
	viewport.push_input(event, true)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Route view check: " + message)
