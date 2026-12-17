extends SceneTree
## Render the T1 review fixture in an isolated Godot session.

const OFFER_CARD = preload("res://scripts/ui/contract_offer_card.gd")
const FOREST := "res://assets/backgrounds/biomes/forest.jpg"


class ScenicMap extends Control:
	const SIZE := Vector2(1280, 720)
	const BOUNDS := Rect2(113, 185, 1054, 332)
	const GOLD := Color("#e3bf74")
	const AVAILABLE := Color("#ba5247")
	const SELECTED := Color("#76aa58")
	const LOCKED := Color("#554d47")
	const TRAIL_AHEAD := Color("#ab976f")
	const TRAIL_CHOSEN := Color("#ffd36d")
	const TRAIL_UNAVAILABLE := Color("#69717d")
	const ROLE_COLORS := {
		ContractRouteNode.NodeType.FIGHT: Color("#b4dc96"),
		ContractRouteNode.NodeType.CAPTAIN: Color("#94c8f5"),
		ContractRouteNode.NodeType.ELITE: Color("#f2a969"),
		ContractRouteNode.NodeType.BOSS: Color("#ff9186"),
	}

	var contract: ContractDef
	var nodes: Array[ContractRouteNode]
	var positions: Dictionary = {}
	var start_paths: Array[ContractRouteNode]
	var selected: ContractRouteNode
	var inspected: ContractRouteNode
	var artwork: Texture2D
	var node_font := FontVariation.new()
	var title_font: Font
	var tooltip_style: StyleBox
	var reachable: Array[ContractRouteNode]

	func _ready() -> void:
		size = SIZE
		var image := Image.load_from_file(ProjectSettings.globalize_path(FOREST))
		assert(image != null and not image.is_empty(), "Haunted Forest biome artwork must load")
		artwork = ImageTexture.create_from_image(image)
		start_paths = contract.offer_node.next_nodes
		selected = start_paths[0]
		node_font.base_font = CardStyle.DATA_FONT
		node_font.variation_embolden = 0.9
		title_font = get_theme_font("font", "PanelHeader")
		tooltip_style = get_theme_stylebox("panel", "TooltipPanel").duplicate()
		if tooltip_style is StyleBoxFlat:
			tooltip_style.bg_color = Color(0.025, 0.025, 0.025, 0.84)
		reachable = [selected]
		var index := 0
		while index < reachable.size():
			for next in reachable[index].next_nodes:
				if next not in reachable:
					reachable.append(next)
			index += 1
		var max_depth := 1
		var max_lane := 1
		for node in nodes:
			max_depth = maxi(max_depth, node.depth)
			max_lane = maxi(max_lane, node.lane)
		for node in nodes:
			var lane := float(node.lane) / max_lane
			if node.node_type == ContractRouteNode.NodeType.START or node.node_type == ContractRouteNode.NodeType.BOSS:
				lane = 0.5
			positions[node.id] = BOUNDS.position + BOUNDS.size * Vector2(float(node.depth) / max_depth, lane)

	func _draw() -> void:
		var cover := maxf(SIZE.x / artwork.get_width(), SIZE.y / artwork.get_height())
		var image_size := artwork.get_size() * cover
		draw_texture_rect(artwork, Rect2((SIZE - image_size) * 0.5, image_size), false)
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#100c09", 0.36))
		for node in nodes:
			for next in node.next_nodes:
				if node != contract.offer_node or next != selected:
					var tint := TRAIL_AHEAD if node in reachable else TRAIL_UNAVAILABLE
					_trail(positions[node.id], positions[next.id], tint)
		_trail(positions[contract.offer_node.id], positions[selected.id], TRAIL_CHOSEN)
		for node in nodes:
			_marker(node)
		_text(contract.selected_biome, Vector2(640, 100), 37, GOLD, title_font)
		_action("Back", Vector2(550, 644), false)
		_action("Accept", Vector2(730, 644), true)
		if inspected != null:
			_overtip(inspected)

	func _trail(from: Vector2, to: Vector2, color: Color) -> void:
		var distance := 0.0
		var previous := from
		var reach := Vector2((to.x - from.x) * 0.44, 0)
		for step in range(1, 81):
			var point := from.bezier_interpolate(from + reach, to - reach, to, step / 80.0)
			distance += previous.distance_to(point)
			if fposmod(distance, 15.0) < 9.0:
				draw_line(previous, point, Color("#181410", 0.8), 5.0, true)
				draw_line(previous, point, color, 2.8, true)
			previous = point

	func _marker(node: ContractRouteNode) -> void:
		var p: Vector2 = positions[node.id]
		var is_start := node == contract.offer_node
		var radius := 11.0 if node.node_type == ContractRouteNode.NodeType.BOSS else 8.0
		var color := LOCKED
		if is_start:
			color = GOLD
		elif node == selected:
			color = SELECTED
		elif node in start_paths:
			color = AVAILABLE
		draw_circle(p, radius + 3.0, Color("#17120d"), true, -1.0, true)
		draw_circle(p, radius, color, true, -1.0, true)
		draw_arc(p, radius, 0, TAU, 32, Color("#e1cda3", 0.76), 1.4, true)
		if inspected == node:
			draw_arc(p, radius + 6.0, 0, TAU, 40, GOLD, 1.6, true)
		var caption := "Start" if is_start else node.display_name
		var name_color: Color = ROLE_COLORS.get(node.node_type, GOLD)
		_text(caption, p + Vector2(0, -24), 27, name_color, node_font)

	func _text(value: String, center: Vector2, font_size: int, color: Color, font: Font = CardStyle.DATA_FONT) -> void:
		var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var baseline := center + Vector2(-width * 0.5, 0)
		draw_string_outline(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color("#100c09"))
		draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

	func _action(caption: String, center: Vector2, primary: bool) -> void:
		var bounds := Rect2(center - Vector2(67, 19), Vector2(134, 43))
		_panel(bounds, Color("#28301e") if primary else Color("#241d17"), GOLD if primary else Color("#786345"))
		_text(caption, center + Vector2(0, 10), 25, Color("#f2e4c7"))

	func _panel(bounds: Rect2, fill: Color, border: Color) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(1)
		style.set_corner_radius_all(7)
		style.shadow_color = Color("#0b0806", 0.8)
		style.shadow_size = 6
		draw_style_box(style, bounds)

	func _overtip(node: ContractRouteNode) -> void:
		var p: Vector2 = positions[node.id]
		var bounds := Rect2(clampf(p.x + 26, 18, SIZE.x - 278), p.y - 140, 260, 95)
		draw_style_box(tooltip_style, bounds)
		var center := bounds.get_center().x
		_text(node.display_name, Vector2(center, bounds.position.y + 24), 24, ROLE_COLORS[node.node_type])
		var tags: Variant = node.route_preview.get("archetype_tags", [])
		_text("  /  ".join(PackedStringArray(tags)), Vector2(center, bounds.position.y + 48), 19, Color("#f0e2c5"))
		var entries := OFFER_CARD._contract_reward_icon_entries(node.reward)
		var x := center - entries.size() * 34.0
		for entry in entries:
			var icon: Texture2D = entry["icon"]
			draw_texture_rect(icon, Rect2(x, bounds.position.y + 60, 23, 23), false)
			_text(entry["text"], Vector2(x + 40, bounds.position.y + 77), 19, entry["color"])
			x += 68


func _initialize() -> void:
	call_deferred("_render")


func _render() -> void:
	var contract: ContractDef
	for seed in range(64):
		contract = ContractRouteGenerator.generate(seed, {
			"allowed_biomes": PackedStringArray(["Haunted Forest"]),
			"completed_contract_count": 8,
		})
		if contract.template_id == "woven_boss_approach":
			break
	if contract.template_id != "woven_boss_approach" or contract.selected_biome != "Haunted Forest":
		push_error("FAILED: dense Haunted Forest route unavailable")
		quit(1)
		return
	var nodes: Array[ContractRouteNode] = [contract.offer_node]
	var boss: ContractRouteNode
	var index := 0
	while index < nodes.size():
		var node := nodes[index]
		for next in node.next_nodes:
			if next not in nodes:
				nodes.append(next)
		if node.node_type == ContractRouteNode.NodeType.BOSS:
			boss = node
		index += 1
	print("Prototype fixture: seed %d, %s, %d nodes, boss %s" % [contract.source_seed, contract.template_id, nodes.size(), boss.display_name])

	var script: Script = get_script()
	var output := script.resource_path.get_base_dir()
	for width in [1280, 960]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(width, width * 9 / 16)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var map := ScenicMap.new()
		map.contract = contract
		map.nodes = nodes
		map.scale = Vector2.ONE * (width / ScenicMap.SIZE.x)
		viewport.add_child(map)
		for variant in ["map", "overtip"]:
			if variant == "overtip":
				map.inspected = boss
				map.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			var path := output.path_join("contract_%s_%d.png" % [variant, width])
			var capture := viewport.get_texture().get_image()
			if capture.get_size() != viewport.size or capture.save_png(path) != OK:
				push_error("FAILED: could not capture " + path)
				quit(1)
				return
		viewport.queue_free()
	print("PASS: four horizontal contract prototype renders")
	quit()
