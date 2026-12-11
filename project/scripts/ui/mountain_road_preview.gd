extends "res://scripts/ui/mountain_road_map.gd"
## Shared scenic Road view. Selection is local; the owning screen commits every action.
const ART_SIZE := Vector2(2752, 1536)
const ZOOM := 1.75
const LANDMARK := Vector2(0.47, 0.26)
const LANDMARK_SCREEN := Vector2(0.50, 0.46)
const ENTRY_TRANSITION_SEC := 1.05
const ENTRY_FADE_DELAY := 0.26
const ENTRY_ZOOM := 2.65
const POINTS := {
	"boarceratops": Vector2(0.465, 0.43),
	"gormac": Vector2(0.365, 0.34),
	"ezmerelda": Vector2(0.565, 0.34),
	"yeti_chieftain": Vector2(0.475, 0.28),
	"mysterious_hermit": Vector2(0.425, 0.18),
	"pumacorn": Vector2(0.545, 0.225),
	"banshee_harpee": Vector2(0.525, 0.155),
	"finale": Vector2(0.478, 0.085),
}
var zoom_progress := 1.0
var reveal := 1.0
var _actions: HBoxContainer
var _departure_legal := true
var _alternate_branch: Array = []
var _chosen_trail: Array = []
var location_labels: Dictionary = {}
const DOT_AVAILABLE := UIColors.HEALTH_BAR_FILL_LIGHT
const DOT_CHOSEN := UIColors.TEXT_POISON
const DOT_UNAVAILABLE := Color("#55585e")
const DOT_CLEARED := UIColors.HEALTH_BAR_FILL_LIGHT
const TRAIL_AHEAD := Color("#ab976f")
const TRAIL_AVAILABLE := Color("#b97768")
const TRAIL_CHOSEN := Color("#ffd36d")
const TRAIL_UNAVAILABLE := Color("#69717d")
const DASH_LENGTH := 11.0
const DASH_GAP := 7.0
const LOCATIONS := {
	"boarceratops": "Mountain Road", "gormac": "Broken Pass", "ezmerelda": "Fey Hollow",
	"yeti_chieftain": "Frostbound Gate", "mysterious_hermit": "Hermit's Ledge",
	"pumacorn": "Windscar Ridge", "banshee_harpee": "Wailing Cliffs", "finale": "Frozen Summit",
}
const CLUES := {
	"boarceratops": "A wall of horn and hide blocks the trail. The smallest cuts barely trouble it.",
	"gormac": "Repeat yourself and he will finish the argument. His hide has outlasted many sharp opinions.",
	"ezmerelda": "Her court has little patience for lingering nuisances. Even the most persistent gifts are swept away.",
	"yeti_chieftain": "The air grows heavy around the gatekeeper. Every hurried step becomes a struggle.",
	"mysterious_hermit": "The shack looks empty, but a faint light burns inside.",
	"pumacorn": "Every narrow escape seems to thicken its hide. What misses today may trouble you tomorrow.",
	"banshee_harpee": "She insists you pause between verses. Longer, this time.",
	"finale": "A queen waits beneath the ice. Something far older stirs above her throne.",
}

static func source_point(point: Vector2, viewport: Vector2) -> Vector2:
	var cover := maxf(viewport.x / ART_SIZE.x, viewport.y / ART_SIZE.y)
	return point * ART_SIZE * cover + (viewport - ART_SIZE * cover) * 0.5

static func camera_offset(viewport: Vector2, progress: float) -> Vector2:
	return (viewport * LANDMARK_SCREEN - source_point(LANDMARK, viewport) * ZOOM) * progress

static func zoom_into_departure(progress: float, view: Control, marker: Vector2) -> void:
	var zoom := lerpf(1.0, ENTRY_ZOOM, progress)
	var focus := marker.lerp(view.size * 0.5, progress)
	view.scale = Vector2.ONE * zoom
	view.position = (focus - marker * zoom).clamp(view.size * (1.0 - zoom), Vector2.ZERO)

func _ready() -> void:
	name = "MountainRoadMap"
	selected_id = ""
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	graph = Control.new()
	graph.name = "MountainTrail"
	graph.size_flags_vertical = SIZE_EXPAND_FILL
	graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(graph)
	graph.draw.connect(_draw_paths)
	graph.resized.connect(_position_nodes)
	var label_font := FontVariation.new()
	label_font.base_font = CardStyle.DATA_FONT
	label_font.variation_embolden = 0.9 # Cathedral Tribute / Payoff / Bribe treatment.
	for id: String in NODES:
		var button := GearCompareButton.new()
		button.tooltip_builder = _node_tooltip.bind(id)
		button.name = id.to_pascal_case()
		button.custom_minimum_size = Vector2(44, 44)
		for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
		button.focus_entered.connect(_update_label_tint.bind(id))
		button.focus_exited.connect(_update_label_tint.bind(id))
		button.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				button.release_focus.call_deferred())
		button.pressed.connect(_select.bind(id))
		graph.add_child(button)
		preload("res://scripts/ui/focus_tooltip.gd").bind(button, button.tooltip_builder)
		node_buttons[id] = button
		var label := _label(graph, "Location" + id.to_pascal_case(), 32)
		label.add_theme_font_override("font", label_font)
		label.text = LOCATIONS[id]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
		location_labels[id] = label
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 12)
	graph.add_child(_actions)
	entry_button = _action(_actions, "AcceptMountainNode", "Accept", _accept)
	town_button = _action(_actions, "LeaveMountain", "Leave", _leave)
	entry_button.custom_minimum_size = Vector2.ZERO
	town_button.custom_minimum_size = Vector2.ZERO
	var action_size := entry_button.get_minimum_size().max(town_button.get_minimum_size())
	entry_button.custom_minimum_size = action_size
	town_button.custom_minimum_size = action_size
	# Shared map API aliases: one action per intent, never duplicate controls.
	depart_button = entry_button
	close_button = town_button
	feedback_label = _label(graph, "MountainMapFeedback", 19)
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.hide()
	show_route({}, [], true)
	_position_nodes()

func _node_tooltip(id: String) -> Control:
	return CardStyle.build_text_tooltip(node_buttons[id], CLUES[id], NODES[id][0])

func show_route(snapshot: Dictionary, enterable: Array, preview: bool = false, departure_legal: bool = true) -> void:
	_departure_legal = departure_legal
	super.show_route(snapshot, enterable, preview, departure_legal)
	entry_button.show()
	town_button.show()
	if not eligible(selected_id): selected_id = ""
	_update_selection()

func eligible(id: String) -> bool:
	if _preview: return _departure_legal and id == "boarceratops"
	var active: String = _snapshot.get("active_encounter", "")
	return id == active if not active.is_empty() else id in _enterable

func select_entry() -> void:
	selected_id = ""
	_update_selection()

func _select(id: String) -> void:
	selected_id = id if eligible(id) else ""
	_update_selection()

func _accept() -> void:
	if not eligible(selected_id) or reveal < 0.99: return
	if _preview: depart_requested.emit()
	else: encounter_requested.emit(selected_id)

func _leave() -> void:
	if reveal < 0.99: return
	if _preview: close_requested.emit()
	else: town_requested.emit()

func set_frame(progress: float) -> void:
	zoom_progress = progress
	_position_nodes()

func departure_marker_position() -> Vector2:
	return marker_position(selected_id)

func marker_position(id: String) -> Vector2:
	return _node_center(id)

func set_reveal(value: float) -> void:
	reveal = value
	_actions.modulate.a = value
	for id: String in node_buttons:
		node_buttons[id].modulate.a = value
		node_buttons[id].disabled = value < 0.99
		location_labels[id].modulate.a = value
	_update_selection()

func _node_center(id: String) -> Vector2:
	return source_point(POINTS[id], size) * lerpf(1.0, ZOOM, zoom_progress) + camera_offset(size, zoom_progress)

func _position_nodes() -> void:
	for id: String in node_buttons:
		var button: Button = node_buttons[id]
		button.size = Vector2(44, 44)
		button.position = _node_center(id) - button.size * 0.5
		var label: Label = location_labels[id]
		label.size = Vector2(250, 40)
		label.position = _node_center(id) - Vector2(125, 58)
	if is_instance_valid(_actions):
		_actions.size = _actions.get_combined_minimum_size()
		_actions.position = size - _actions.size - Vector2(24, 24)
	if is_instance_valid(feedback_label):
		feedback_label.position = Vector2(40, size.y - 110)
		feedback_label.size.x = size.x - 80
	graph.queue_redraw()

func _update_selection() -> void:
	_update_trail_choice()
	for id: String in node_buttons:
		node_buttons[id].tooltip_text = "%s\n\n%s" % [NODES[id][0], CLUES[id]]
		_update_label_tint(id)
	entry_button.disabled = not eligible(selected_id) or reveal < 0.99
	graph.queue_redraw()

func _update_label_tint(id: String) -> void:
	var label := location_labels.get(id) as Label
	if not is_instance_valid(label): return
	if node_buttons[id].has_focus():
		label.modulate = Color("#ffe6b3")
	else:
		label.modulate = Color.WHITE if eligible(id) or _statuses.get(id) == "Cleared" else Color(0.57, 0.60, 0.64)
	label.modulate.a = reveal

func _node_status(id: String) -> String:
	if id == selected_id and eligible(id): return "Chosen"
	if eligible(id) or _statuses.get(id) in ["Cleared", "Current encounter", "Closed", "Route unopened"]:
		return _statuses[id]
	if (not _preview and not _snapshot.get("active_encounter", "").is_empty() and id in _alternate_branch) or (_preview and id == "boarceratops"):
		return "Unavailable"
	return "Not available yet"

func _dot_tint(id: String) -> Color:
	if id == selected_id: return DOT_CHOSEN
	return DOT_AVAILABLE if eligible(id) else DOT_UNAVAILABLE

func _update_trail_choice() -> void:
	_alternate_branch.clear()
	_chosen_trail.clear()
	var choice: String = _snapshot.get("active_encounter", "") if selected_id.is_empty() else selected_id
	if choice.is_empty(): return
	var location := choice
	_chosen_trail.append(location)
	while ROUTE.NEXT[location].size() == 1:
		location = ROUTE.NEXT[location][0]
		_chosen_trail.append(location)
	for fork: String in ROUTE.BRANCH_POINTS:
		if choice not in ROUTE.NEXT[fork]: continue
		var chosen_trail := _trail_from(choice)
		for sibling: String in ROUTE.NEXT[fork]:
			if sibling == choice: continue
			for alternative: String in _trail_from(sibling):
				if alternative not in chosen_trail: _alternate_branch.append(alternative)

func _trail_from(id: String) -> Array:
	var trail := [id]
	for next: String in ROUTE.NEXT[id]:
		trail.append_array(_trail_from(next))
	return trail

func _trail_tint(start: String, end: String) -> Color:
	var from_status := _node_status(start)
	var to_status := _node_status(end)
	const CLOSED := ["Closed", "Route unopened", "Unavailable"]
	if start in _alternate_branch or end in _alternate_branch or from_status in CLOSED or to_status in CLOSED:
		return TRAIL_UNAVAILABLE
	if start in _chosen_trail and end in _chosen_trail: return TRAIL_CHOSEN
	if from_status in ["Cleared", "Current encounter", "Chosen"]:
		if to_status in ["Cleared", "Current encounter", "Chosen"]: return TRAIL_CHOSEN
		if eligible(end): return TRAIL_AVAILABLE
	return TRAIL_AHEAD

func _draw_paths() -> void:
	for start: String in NODES:
		for end: String in ROUTE.NEXT[start]:
			var a := _node_center(start)
			var b := _node_center(end)
			var tangent := (b - a) / 3.0
			var bend := Vector2((b.x - a.x) * 0.17, 0.0)
			var curve := Curve2D.new()
			curve.add_point(a, Vector2.ZERO, tangent + bend)
			curve.add_point(b, -tangent + bend)
			var length := curve.get_baked_length()
			var tint := _trail_tint(start, end)
			var width := 4.0 if tint == TRAIL_CHOSEN else 3.0
			tint.a = reveal
			var distance := 0.0
			while distance < length:
				var dash_start := curve.sample_baked(distance)
				var dash_end := curve.sample_baked(minf(distance + DASH_LENGTH, length))
				graph.draw_line(dash_start, dash_end, Color(0.02, 0.03, 0.05, 0.85 * reveal), 7.0, true)
				graph.draw_line(dash_start, dash_end, tint, width, true)
				distance += DASH_LENGTH + DASH_GAP

	for id: String in node_buttons:
		var point := _node_center(id)
		var tint := _dot_tint(id)
		tint.a = reveal
		graph.draw_circle(point, 15, Color(0.025, 0.03, 0.04, reveal), true, -1.0, true)
		graph.draw_circle(point, 12, tint, true, -1.0, true)
		if _statuses.get(id) == "Cleared":
			var cross := DOT_CLEARED
			cross.a = reveal
			for axis: Vector2 in [Vector2(8, 8), Vector2(8, -8)]:
				graph.draw_line(point - axis, point + axis, Color(0.025, 0.03, 0.04, reveal), 8.0, true)
			for axis: Vector2 in [Vector2(8, 8), Vector2(8, -8)]:
				graph.draw_line(point - axis, point + axis, cross, 4.0, true)
