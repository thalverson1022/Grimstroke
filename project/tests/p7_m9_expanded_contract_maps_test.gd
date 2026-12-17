extends SceneTree

const ROUTE_VIEW = preload("res://scripts/ui/contract_route_view.gd")
const Generator = preload("res://scripts/systems/contract_route_generator/contract_route_generator.gd")
const NodeType = ContractRouteNode.NodeType
const Tier = GearItem.Tier

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var templates := {}
	var elite_positions := {}
	var boss_rarities := {}
	var complementary_forks := 0
	var specialist_forks := 0
	var dense: ContractDef
	for route_seed in range(1, 151):
		var difficulty := (route_seed - 1) % 5 + 1
		var contract := Generator.generate(route_seed, {"completed_contract_count": 9,
			"encounter_difficulty_id": difficulty})
		var opening := contract.offer_node.next_nodes[0] if contract.offer_node.next_nodes.size() == 1 else null
		_check(opening != null and opening.node_type == NodeType.FIGHT and opening.reward != null
			and opening.depth == 0, "the single eligible entry is a rewarded normal fight")
		if opening == null:
			continue
		var paths := _fight_counts(opening)
		_check(paths.min() >= 4 and paths.max() <= 6 and paths.max() - paths.min() <= 1, "four to six fights with at most one extra fight")
		var widths := {}
		var elite_ids := PackedStringArray()
		var nodes := _nodes(opening)
		for node in nodes:
			widths[node.depth] = int(widths.get(node.depth, 0)) + 1
			var role := Generator._reward_role(node)
			var reward := node.reward
			_check(reward.generated_gear_choice_count == 2, "two gear choices")
			_check(reward.generated_gear_tier in Generator._reward_gear_tiers(difficulty, role), "valid map-time base rarity")
			if node.node_type == NodeType.FIGHT:
				_check(reward.generated_gear_slots.size() == 1, "normal fight uses one shared slot")
			else:
				_check(reward.generated_gear_slots == GearGenerator.ALL_SLOTS, "harder fights draw from all seven slots")
			if role == "elite":
				elite_ids.append(node.generated_node_id)
			if role == "boss" and difficulty == 5:
				boss_rarities[reward.generated_gear_tier] = true
			if contract.template_id == "woven_boss_approach" and node.depth == 1 and difficulty == 5:
				specialist_forks += 1
				var axes := {}
				for choice in node.next_nodes:
					axes[choice.generated_encounter_payload["route_pressure_axes"]["primary"]] = true
				if axes.size() == node.next_nodes.size():
					complementary_forks += 1
		_check(widths.values().max() <= 6 and widths.keys().max() <= 5, "six lanes and five columns after the opening")
		if contract.template_id not in templates:
			var frozen := SaveSystem._generated_contract_to_data(contract)
			var restored := SaveSystem._generated_contract_from_data(frozen, PackedStringArray())
			_check(restored != null and SaveSystem._generated_contract_to_data(restored) == frozen,
				"snapshot restores the opening, exact branch rolls and reward rarities")
			var replay := Generator.generate(route_seed, {"completed_contract_count": 9, "encounter_difficulty_id": difficulty})
			_check(Generator.graph_signature(replay) == Generator.graph_signature(contract), "same seed reproduces the offer")
		templates[contract.template_id] = true
		if contract.template_id == "woven_boss_approach" and elite_ids.size() == 1:
			elite_positions[elite_ids[0]] = true
		if widths.values().max() == 6:
			dense = contract

	_check(templates.size() == 12, "all twelve layouts are reachable")
	_check(elite_positions.size() == 4, "all four Woven approaches can contain its elite")
	_check(specialist_forks > 0 and complementary_forks == specialist_forks, "Woven forks offer different primary threats")
	_check(boss_rarities.size() == 3, "highest difficulty bosses roll Unique, Epic and Cursed")
	_check(Generator._reward_gear_tiers(5, "boss") == [Tier.UNIQUE, Tier.EPIC, Tier.EPIC, Tier.CURSED, Tier.CURSED],
		"highest boss rarity distribution is 20/40/40")
	_check(Generator._reward_gear_tiers(4, "elite") == [Tier.CURSED, Tier.EPIC],
		"elite rarity distribution is 50/50")
	_check(Generator._reward_gear_tiers(2, "captain") == [Tier.BASIC]
		and Generator._reward_gear_tiers(3, "captain") == [Tier.MASTER]
		and Generator._reward_gear_tiers(5, "captain") == [Tier.EPIC]
		and Generator._reward_gear_tiers(3, "elite") == [Tier.MASTER]
		and Generator._reward_gear_tiers(2, "boss") == [Tier.MASTER]
		and Generator._reward_gear_tiers(3, "boss") == [Tier.CURSED, Tier.EPIC],
		"Captain, Elite and Boss rarity boundaries match the reward table")
	_check(dense != null, "six-lane layout exists")
	if dense != null:
		await _check_dense_view(dense)
	print("Expanded contract maps: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)


func _check_dense_view(contract: ContractDef) -> void:
	var opening := contract.offer_node.next_nodes[0]
	for width in [1280, 960]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(width, width * 9 / 16)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var view := ROUTE_VIEW.new()
		view.size = Vector2(viewport.size)
		viewport.add_child(view)
		view.show_contract(contract)
		view.set_route_state(PackedStringArray([opening.id]))
		await process_frame
		_check(view.node_anchor(contract.offer_node.id) == null and view.node_anchor(opening.id) != null,
			"only the normal opening fight is visible at departure")
		var lanes: Dictionary = {}
		for node in _nodes(opening):
			if not lanes.has(node.depth):
				lanes[node.depth] = []
			var rect := view.node_anchor(node.id).get_global_rect()
			for other: Rect2 in lanes[node.depth]:
				_check(not rect.intersects(other), "adjacent lanes have separate hover and click targets")
			lanes[node.depth].append(rect)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var output := SaveSystem.save_path.get_base_dir().path_join("expanded_map_%d.png" % width)
			_check(viewport.get_texture().get_image().save_png(output) == OK, "capture six-lane map")
		viewport.queue_free()
		await process_frame


func _fight_counts(node: ContractRouteNode) -> Array[int]:
	if node.node_type == NodeType.BOSS:
		return [1]
	var counts: Array[int] = []
	for next in node.next_nodes:
		for count in _fight_counts(next):
			counts.append(1 + count)
	return counts


func _nodes(root_node: ContractRouteNode) -> Array[ContractRouteNode]:
	var pending: Array[ContractRouteNode] = [root_node]
	var seen: Array[ContractRouteNode] = []
	while not pending.is_empty():
		var node: ContractRouteNode = pending.pop_back()
		if node in seen:
			continue
		seen.append(node)
		pending.append_array(node.next_nodes)
	return seen


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
