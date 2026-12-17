extends Control
## Scenic presentation of a generated contract. The caller owns route state and commits.

signal node_selected(node: ContractRouteNode)

const ENCOUNTER_TIP = preload("res://scripts/ui/contract_encounter_tip.gd")
const DESIGN_SIZE := Vector2(1280, 720)
const GRAPH := Rect2(113, 185, 1054, 332)
const GOLD := Color("#e3bf74")
const AVAILABLE := Color("#ba5247")
const SELECTED := Color("#76aa58")
const CURRENT := Color("#94c8f5")
const LOCKED := Color("#55585e")
const CLOSED_NAME := Color("#9199a3")
const TRAIL_AHEAD := Color("#ab976f")
const TRAIL_CHOSEN := Color("#ffd36d")
const TRAIL_UNAVAILABLE := Color("#69717d")
const ROLE_COLORS := {
	ContractRouteNode.NodeType.FIGHT: Color("#b4dc96"),
	ContractRouteNode.NodeType.CAPTAIN: Color("#94c8f5"),
	ContractRouteNode.NodeType.ELITE: Color("#f2a969"),
	ContractRouteNode.NodeType.BOSS: Color("#ff9186"),
}
const BIOME_IMAGES := {
	"Swamp": "swamp.jpg",
	"Cave": "cave.jpg",
	"Graveyard": "graveyard.jpg",
	"Haunted Forest": "forest.jpg",
	"Ruined Keep": "keep.jpg",
	"Ancient Ruins": "ruins.jpg",
}

var _contract: ContractDef
var _nodes: Array[ContractRouteNode] = []
var _edges: Array[Vector2i] = []
var _positions: Array[Vector2] = []
var _by_id: Dictionary = {}
var _buttons: Dictionary = {}
var _artwork: Texture2D
var _artwork_cache: Dictionary = {}
var _node_font := FontVariation.new()
var _eligible: PackedStringArray
var _selected: String
var _current: String
var _cleared: PackedStringArray
var _travelled: PackedStringArray
var _reachable: Dictionary = {}
var _forced_trail: Dictionary = {}
var _origin := Vector2.ZERO
var _factor := 1.0
var _label_width := 220.0
var _tip: PanelContainer
var _tip_anchor: Control
var draw_biome_background := true
var biome_background_opacity := 1.0


func _ready() -> void:
	_node_font.base_font = CardStyle.DATA_FONT
	_node_font.variation_embolden = 0.9
	resized.connect(_layout)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree(): _dismiss_tip()
	)
	_layout()


func show_contract(contract: ContractDef) -> void:
	_dismiss_tip()
	for button: Button in _buttons.values():
		remove_child(button)
		button.queue_free()
	_contract = contract
	_nodes.clear()
	_by_id.clear()
	_edges.clear()
	_buttons.clear()
	_artwork = null
	if contract != null and contract.offer_node != null:
		_artwork = _biome_artwork(contract.selected_biome)
		_collect_nodes(contract.offer_node)
		# New routes keep the departure node for saves and transactions, off the map.
		if contract.offer_node.depth < 0:
			_nodes.erase(contract.offer_node)
		_nodes.sort_custom(func(a: ContractRouteNode, b: ContractRouteNode) -> bool:
			if a.depth != b.depth: return a.depth < b.depth
			if a.lane != b.lane: return a.lane < b.lane
			return a.id < b.id
		)
		for index in _nodes.size():
			_by_id[_nodes[index].id] = index
		for index in _nodes.size():
			var node := _nodes[index]
			for next in node.next_nodes:
				if next != null and _by_id.has(next.id):
					_edges.append(Vector2i(index, _by_id[next.id]))
			if node != contract.offer_node:
				_add_node_button(node)
	set_route_state(PackedStringArray())
	_layout()


func set_route_state(eligible_ids: PackedStringArray, selected_id: String = "",
		cleared_ids: PackedStringArray = PackedStringArray(),
		travelled_ids: PackedStringArray = PackedStringArray(), current_id: String = "") -> void:
	_eligible = eligible_ids.duplicate()
	_selected = selected_id if selected_id in _eligible and _by_id.has(selected_id) else ""
	_current = current_id if _by_id.has(current_id) else ""
	_cleared = cleared_ids.duplicate()
	_travelled = travelled_ids.duplicate()
	_reachable.clear()
	_forced_trail.clear()
	if not _nodes.is_empty():
		var first := _index_of(_selected)
		if first < 0:
			first = maxi(0, _index_of(_travelled[-1])) if not _travelled.is_empty() else 0
		if first >= 0:
			var pending: Array[ContractRouteNode] = [_nodes[first]]
			while not pending.is_empty():
				var node: ContractRouteNode = pending.pop_back()
				if node == null or _reachable.has(node.id):
					continue
				_reachable[node.id] = true
				pending.append_array(node.next_nodes)
		# As on Mountain Road, highlight the chosen continuation until the next fork.
		var chosen := _index_of(_current if _selected.is_empty() else _selected)
		if chosen >= 0:
			var node := _nodes[chosen]
			while node.next_nodes.size() == 1 and not _forced_trail.has(node.id):
				var next := node.next_nodes[0]
				if next == null: break
				_forced_trail[node.id] = next.id
				node = next
	queue_redraw()


## The focus and pointer target for the encounter overtip.
func node_anchor(node_id: String) -> Control:
	return _buttons.get(node_id)


func biome_texture() -> Texture2D:
	return _artwork


func set_interactive(enabled: bool) -> void:
	if not enabled:
		for button: Button in _buttons.values():
			if button.has_focus(): button.release_focus()
		_dismiss_tip()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if enabled else Control.MOUSE_BEHAVIOR_DISABLED
	process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED


func _index_of(id: String) -> int:
	return int(_by_id.get(id, -1))


func _collect_nodes(start: ContractRouteNode) -> void:
	var seen := {}
	var pending: Array[ContractRouteNode] = [start]
	while not pending.is_empty():
		var node: ContractRouteNode = pending.pop_back()
		if node == null or seen.has(node.id):
			continue
		seen[node.id] = true
		_nodes.append(node)
		pending.append_array(node.next_nodes)


func _add_node_button(node: ContractRouteNode) -> void:
	var button := Button.new()
	button.text = node.display_name
	button.clip_text = true
	button.focus_mode = Control.FOCUS_ALL
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, empty)
	for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(color, Color.TRANSPARENT)
	button.pressed.connect(_request_selection.bind(node))
	button.focus_entered.connect(queue_redraw)
	button.focus_exited.connect(queue_redraw)
	button.mouse_entered.connect(_inspect_encounter.bind(button, node))
	button.focus_entered.connect(_inspect_encounter.bind(button, node))
	button.mouse_exited.connect(_dismiss_tip.bind(button))
	button.focus_exited.connect(_dismiss_tip.bind(button))
	add_child(button)
	_buttons[node.id] = button


func _request_selection(node: ContractRouteNode) -> void:
	if node.id in _eligible:
		node_selected.emit(node)


func _inspect_encounter(anchor: Control, node: ContractRouteNode) -> void:
	if not is_visible_in_tree() or _tip_anchor == anchor:
		return
	_dismiss_tip()
	_tip_anchor = anchor
	_tip = ENCOUNTER_TIP.build(anchor, node, ROLE_COLORS.get(node.node_type, GOLD))
	_tip.z_index = 1
	_tip.minimum_size_changed.connect(_position_tip, CONNECT_DEFERRED)
	add_child(_tip)
	_position_tip()


func _dismiss_tip(anchor: Control = null) -> void:
	if _tip == null or (anchor != null and anchor != _tip_anchor):
		return
	remove_child(_tip)
	_tip.queue_free()
	_tip = null
	_tip_anchor = null


func _position_tip() -> void:
	if _tip == null:
		return
	var bounds := get_global_rect().intersection(get_viewport_rect()).grow(-8.0)
	var anchor := _tip_anchor.get_global_rect()
	_tip.size = _tip.get_combined_minimum_size()
	var x := clampf(anchor.get_center().x - _tip.size.x * 0.5,
		bounds.position.x, maxf(bounds.position.x, bounds.end.x - _tip.size.x))
	var y := anchor.end.y + 8.0
	if y + _tip.size.y > bounds.end.y:
		y = maxf(bounds.position.y, anchor.position.y - _tip.size.y - 8.0)
	_tip.global_position = Vector2(x, y)


func _layout() -> void:
	_factor = maxf(0.001, minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y))
	_origin = (size - DESIGN_SIZE * _factor) * 0.5
	_positions.clear()
	if _nodes.is_empty() or _node_font.base_font == null:
		queue_redraw()
		return
	var depth_min := _nodes[0].depth
	var depth_span := maxi(1, _nodes[-1].depth - depth_min)
	var lane_min := _nodes[0].lane
	var lane_max := lane_min
	for node in _nodes:
		lane_min = mini(lane_min, node.lane)
		lane_max = maxi(lane_max, node.lane)
	_label_width = minf(218.0, GRAPH.size.x / depth_span - 12.0)
	var hit_top := 54.0
	if lane_max > lane_min:
		hit_top = minf(hit_top, GRAPH.size.y / float(lane_max - lane_min) - 21.0)
	for node in _nodes:
		var lane := inverse_lerp(lane_min, lane_max, node.lane) if lane_max > lane_min else 0.5
		if node.depth == depth_min or node.node_type == ContractRouteNode.NodeType.BOSS:
			lane = 0.5
		var position_on_map := GRAPH.position + GRAPH.size * Vector2(float(node.depth - depth_min) / depth_span, lane)
		_positions.append(position_on_map)
		var button: Button = _buttons.get(node.id)
		if button != null:
			var hit_width := clampf(_name_width(node.display_name), 42.0, _label_width)
			button.position = _origin + (position_on_map - Vector2(hit_width * 0.5, hit_top)) * _factor
			button.size = Vector2(hit_width, hit_top + 19.0) * _factor
	_position_tip()
	queue_redraw()


func _draw() -> void:
	if draw_biome_background:
		if _artwork != null:
			var cover := maxf(size.x / _artwork.get_width(), size.y / _artwork.get_height())
			var image_size := _artwork.get_size() * cover
			draw_texture_rect(_artwork, Rect2((size - image_size) * 0.5, image_size), false, Color(1, 1, 1, biome_background_opacity))
		draw_rect(Rect2(Vector2.ZERO, size), Color("#100c09", 0.36))
	if _positions.is_empty():
		return
	draw_set_transform(_origin, 0.0, Vector2.ONE * _factor)
	for color in [TRAIL_UNAVAILABLE, TRAIL_AHEAD, TRAIL_CHOSEN]:
		for edge in _edges:
			if _trail_color(_nodes[edge.x].id, _nodes[edge.y].id) == color:
				_draw_trail(_positions[edge.x], _positions[edge.y], color)
	for index in _nodes.size():
		_draw_marker(_nodes[index], _positions[index])
	_draw_text(_contract.selected_biome, Vector2(640, 100), 37, GOLD, get_theme_font("font", "PanelHeader"))


func _trail_color(from: String, to: String) -> Color:
	var step := _travelled.find(from)
	if step >= 0 and step + 1 < _travelled.size() and _travelled[step + 1] == to:
		return TRAIL_CHOSEN
	var frontier := _travelled[-1] if not _travelled.is_empty() else _contract.offer_node.id
	if not _selected.is_empty() and from == frontier and to == _selected:
		return TRAIL_CHOSEN
	if _forced_trail.get(from, "") == to:
		return TRAIL_CHOSEN
	return TRAIL_AHEAD if _reachable.has(from) else TRAIL_UNAVAILABLE


func _draw_trail(from: Vector2, to: Vector2, color: Color) -> void:
	var curve := Curve2D.new()
	var reach := Vector2((to.x - from.x) * 0.44, 0)
	curve.add_point(from, Vector2.ZERO, reach)
	curve.add_point(to, -reach)
	var length := curve.get_baked_length()
	var width := 4.0 if color == TRAIL_CHOSEN else 3.0
	for distance in range(0, ceili(length), 18):
		var start := curve.sample_baked(distance)
		var finish := curve.sample_baked(minf(distance + 11.0, length))
		draw_line(start, finish, Color(0.02, 0.03, 0.05, 0.85), 7.0, true)
		draw_line(start, finish, color, width, true)


func _draw_marker(node: ContractRouteNode, point: Vector2) -> void:
	var is_start := node == _contract.offer_node
	var is_cleared := node.id in _cleared
	var radius := 11.0 if node.node_type == ContractRouteNode.NodeType.BOSS else 8.0
	var color := LOCKED
	if is_start:
		color = GOLD
	elif node.id == _selected:
		color = SELECTED
	elif node.id == _current:
		color = CURRENT
	elif node.id in _eligible or is_cleared:
		color = AVAILABLE
	draw_circle(point, radius + 3.0, Color("#17120d"), true, -1.0, true)
	draw_circle(point, radius, color, true, -1.0, true)
	draw_arc(point, radius, 0, TAU, 32, Color("#e1cda3", 0.76), 1.4, true)
	if node.id == _current:
		draw_arc(point, radius + 5.0, 0, TAU, 40, CURRENT, 1.8, true)
	if is_cleared and not is_start:
		for axis in [Vector2(6, 6), Vector2(6, -6)]:
			draw_line(point - axis, point + axis, Color("#f3d0b6"), 2.0, true)
	if _shows_focus_ring(node.id):
		draw_arc(point, radius + 6.0, 0, TAU, 40, GOLD, 1.6, true)
	var caption := "Start" if is_start else node.display_name
	var font_size := mini(27, floori(27.0 * _label_width / maxf(1.0, _name_width(caption))))
	_draw_text(caption, point + Vector2(0, -24), font_size, _node_name_color(node), _node_font)


func _shows_focus_ring(id: String) -> bool:
	var button: Button = _buttons.get(id)
	return id in _eligible and button != null and button.has_focus()


func _node_name_color(node: ContractRouteNode) -> Color:
	if node != _contract.offer_node and not _reachable.has(node.id) and not node.id in _travelled \
			and not node.id in _cleared and node.id != _current:
		return CLOSED_NAME
	return ROLE_COLORS.get(node.node_type, GOLD)


func _name_width(caption: String) -> float:
	return _node_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 8.0


func _draw_text(value: String, center: Vector2, font_size: int, color: Color, font: Font) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := center - Vector2(width * 0.5, 0)
	draw_string_outline(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color("#100c09"))
	draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _biome_artwork(biome: String) -> Texture2D:
	var filename: String = BIOME_IMAGES.get(biome, "")
	if filename.is_empty():
		return null
	if not _artwork_cache.has(biome):
		var path := "res://assets/backgrounds/biomes/".path_join(filename)
		var texture := load(path) as Texture2D
		if texture == null:
			return null
		_artwork_cache[biome] = texture
	return _artwork_cache[biome]
