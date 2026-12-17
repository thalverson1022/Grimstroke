extends SceneTree

const ROUTE_VIEW = preload("res://scripts/ui/contract_route_view.gd")
const OFFER_CARD = preload("res://scripts/ui/contract_offer_card.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var contract := ContractRouteGenerator.generate(1, {
		"allowed_biomes": PackedStringArray(["Haunted Forest"]), "completed_contract_count": 8,
	})
	var script: Script = get_script()
	var output := script.resource_path.get_base_dir()
	for width in [1280, 960]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(width, width * 9 / 16)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var view := ROUTE_VIEW.new()
		view.size = Vector2(viewport.size)
		viewport.add_child(view)
		view.show_contract(contract)
		var first := contract.offer_node.next_nodes[0]
		var eligible := PackedStringArray()
		for node in contract.offer_node.next_nodes:
			eligible.append(node.id)
		view.set_route_state(eligible, first.id)
		var selections: Array[ContractRouteNode] = []
		view.node_selected.connect(func(node: ContractRouteNode) -> void: selections.append(node))
		var boss := _find_node(view, ContractRouteNode.NodeType.BOSS)
		var lower: ContractRouteNode = _find_lowest(view)
		if boss == null or lower == null:
			push_error("FAILED: missing boss or lower branch")
			quit(1)
			return
		await _settle()

		# The boss is locked and near the right edge. A real motion event opens the tip.
		_move(viewport, view.node_anchor(boss.id).get_global_rect().get_center())
		await _settle()
		_verify_tip(view, boss, viewport)
		_check(view._tip_anchor == view.node_anchor(boss.id), "pointer tip belongs to the hovered boss")
		_check(view._selected == first.id and selections.is_empty(), "hover leaves the route selection unchanged")
		await _capture(viewport, output.path_join("forest_witch_hover_%d.png" % width))

		_move(viewport, view.node_anchor(first.id).get_global_rect().get_center())
		await _settle()
		_verify_tip(view, first, viewport)
		_check(view.get_children().filter(func(child: Node) -> bool: return child.name == "EncounterOvertip").size() == 1,
			"moving between encounters leaves one tip")
		_move(viewport, Vector2(10, viewport.size.y - 10))
		await _settle()
		_check(view._tip == null, "moving off the map markers dismisses the pointer tip")

		# Enter on a locked lower node inspects only. Focus uses the same panel as hover.
		var lower_anchor := view.node_anchor(lower.id)
		lower_anchor.grab_focus()
		await _settle()
		_verify_tip(view, lower, viewport)
		_check(not (lower.id in eligible), "lower branch fixture is locked")
		_press_enter(viewport)
		_check(view._selected == first.id and selections.is_empty(), "locked focus and Enter never select an encounter")
		await _capture(viewport, output.path_join("lower_branch_focus_%d.png" % width))

		view.node_anchor(boss.id).grab_focus()
		await _settle()
		_verify_tip(view, boss, viewport)
		view.hide()
		await _settle()
		_check(view._tip == null, "closing the map dismisses the keyboard tip")
		view.show()
		await _settle()
		_check(view._tip == null, "reopening starts without a stale tip")

		# Keep the real encounter and expand its saved labels in this disposable fixture.
		var old_name := lower.display_name
		var old_tags: Variant = lower.route_preview["archetype_tags"]
		var long_tags := PackedStringArray([
			"armor specialist", "poison resistant", "cooldown pressure", "shield breaker",
			"high evasion", "elite support", "physical defense", "damage suppression",
			"expedition pressure", "rising resistance", "short damage window",
		])
		lower.display_name = "Veteran Forest Goblin of the Northern Passage"
		lower.route_preview["archetype_tags"] = long_tags
		view.node_anchor(lower.id).grab_focus()
		await _settle()
		_verify_tip(view, lower, viewport)
		if view._tip != null:
			var tags: Label = view._tip.find_child("ArchetypeTags", true, false)
			_check(tags.get_line_count() > 1, "long archetype list wraps")
			_check(view._tip.get_global_rect().end.y < view.node_anchor(lower.id).get_global_rect().position.y,
				"tall tip flips above the low encounter")
		lower.display_name = old_name
		lower.route_preview["archetype_tags"] = old_tags
		view.show_contract(contract)
		await _settle()
		_check(view._tip == null, "route replacement clears focus tip")
		viewport.queue_free()
		await process_frame
	print("%s: %d encounter tip checks, %d failures" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _verify_tip(view: Control, node: ContractRouteNode, viewport: SubViewport) -> void:
	var tip: PanelContainer = view._tip
	_check(tip != null, node.display_name + " has a visible tip")
	if tip == null:
		return
	var name_label: Label = tip.find_child("EncounterName", true, false)
	var tags_label: Label = tip.find_child("ArchetypeTags", true, false)
	_check(name_label != null and name_label.text == node.display_name, "tip shows the full enemy name")
	var tags := PackedStringArray(node.route_preview.get("archetype_tags", []))
	_check(tags_label != null and tags_label.text == " / ".join(tags), "tip shows exact archetype tags")
	var style: StyleBoxFlat = tip.get_theme_stylebox("panel")
	_check(style.bg_color.r < 0.1 and style.bg_color.a < 1.0, "tip background is translucent black")
	_check(Rect2(Vector2.ZERO, Vector2(viewport.size)).encloses(tip.get_global_rect()), "tip fits inside viewport")
	var entries := OFFER_CARD._contract_reward_icon_entries(node.reward)
	var row: HBoxContainer = tip.find_child("EncounterRewards", true, false)
	_check(row != null and row.get_child_count() == entries.size(), "tip displays exactly the encounter reward rows")
	if row == null:
		return
	for entry in entries:
		var item := row.get_node_or_null(entry["name"])
		var icon := item.get_child(0) as TextureRect if item != null else null
		var amount := item.get_node_or_null("Amount") as Label if item != null else null
		var caption := String(entry["text"])
		if entry["name"] == "ContractGearReward" and node.reward.generated_gear_choice_count > 0:
			caption = "%s %s" % [GearGenerator.tier_name(node.reward.generated_gear_tier), caption]
		_check(icon != null and icon.texture == entry["icon"] and amount != null and amount.text == caption
			and amount.get_theme_color("font_color") == entry["color"], "tip shows the exact reward amount and rarity color")


func _find_node(view: Control, role: int) -> ContractRouteNode:
	for node: ContractRouteNode in view._nodes:
		if node.node_type == role:
			return node
	return null


func _find_lowest(view: Control) -> ContractRouteNode:
	var lowest: ContractRouteNode
	for node: ContractRouteNode in view._nodes:
		if node.depth > 1 and (lowest == null or node.lane > lowest.lane):
			lowest = node
	return lowest


func _move(viewport: SubViewport, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	viewport.push_input(motion, true)


func _press_enter(viewport: SubViewport) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	viewport.push_input(event, true)
	event.pressed = false
	viewport.push_input(event, true)


func _settle() -> void:
	for frame in range(3):
		await process_frame


func _capture(viewport: SubViewport, path: String) -> void:
	await RenderingServer.frame_post_draw
	_check(viewport.get_texture().get_image().save_png(path) == OK, "render saved")


func _check(condition: bool, detail: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Encounter tip check: " + detail)
