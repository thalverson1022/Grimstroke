extends VBoxContainer
## Read-only route display. The owning screen authorizes and commits actions.

signal encounter_requested(encounter_id: String)
signal town_requested
signal depart_requested
signal close_requested

const ROUTE = preload("res://scripts/systems/mountain_adventure_state.gd")
const NODES := {
	"boarceratops": ["Boarceratops", "The beast that is said to guard the road forward is rumored to be impervious to both blade and element.", Vector2(0.00, 0.50)],
	"gormac": ["Gormac", "He is said to have stone skin and a thick hide but a weak constitution.", Vector2(0.20, 0.20)],
	"ezmerelda": ["Ezmerelda", "Don’t let her frail body fool you. The magic of the forest gives her strength.", Vector2(0.20, 0.80)],
	"yeti_chieftain": ["Yeti Chieftain", "You may find yourself frozen with fear.", Vector2(0.40, 0.50)],
	"mysterious_hermit": ["Mysterious Hermit", "It is rumored that he was once a professor with a dizzying intellect.", Vector2(0.60, 0.20)],
	"pumacorn": ["Pumacorn", "Every narrow escape seems to thicken its hide. What misses today may trouble you tomorrow.", Vector2(0.60, 0.80)],
	"banshee_harpee": ["Banshee Harpee", "She insists you pause between verses. Longer, this time.", Vector2(0.80, 0.80)],
	"finale": ["The White Dragon", "???????????", Vector2(1.00, 0.50)],
}
const NODE_WIDTH := 128.0
const NODE_HEIGHT := 74.0
const PATH_DIM := Color("#706779")
const PATH_LIT := Color("#c8a56a")

var graph: Control
var node_buttons: Dictionary = {}
var selected_id := "boarceratops"
var selection_label: Label
var status_label: Label
var detail_label: Label
var consequence_label: Label
var entry_button: Button
var town_button: Button
var depart_button: Button
var close_button: Button
var feedback_label: Label
var _snapshot: Dictionary = {}
var _enterable: Array = []
var _preview := false
var _statuses: Dictionary = {}


func _ready() -> void:
	name = "MountainRoadMap"
	add_theme_constant_override("separation", 10)
	graph = Control.new()
	graph.name = "MountainRouteGraph"
	graph.draw.connect(_draw_paths)
	graph.resized.connect(_position_nodes)
	add_child(graph)
	get_viewport().size_changed.connect(_fit_graph)
	_fit_graph()
	for id: String in NODES:
		var button := Button.new()
		button.name = id.to_pascal_case()
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 17)
		button.add_theme_font_override("font", CardStyle.DATA_FONT)
		button.pressed.connect(_select.bind(id))
		button.focus_entered.connect(_select.bind(id))
		graph.add_child(button)
		node_buttons[id] = button
	_position_nodes()

	var details := PanelContainer.new()
	details.add_theme_stylebox_override("panel", CardStyle.make_stylebox(12))
	add_child(details)
	var copy := VBoxContainer.new()
	copy.add_theme_constant_override("separation", 4)
	details.add_child(copy)
	var caption := HBoxContainer.new()
	copy.add_child(caption)
	selection_label = _label(caption, "MountainSelection", 22)
	selection_label.size_flags_horizontal = SIZE_EXPAND_FILL
	selection_label.add_theme_color_override("font_color", Color("#ead7ae"))
	status_label = _label(caption, "MountainSelectionStatus", 17)
	detail_label = _label(copy, "MountainFlavor", 19)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.custom_minimum_size.y = 47
	consequence_label = _label(copy, "MountainEntryConsequence", 17)
	consequence_label.text = "Entering commits this encounter. Fleeing costs 1 life."
	feedback_label = _label(self, "MountainMapFeedback", 17)
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.hide()

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	add_child(actions)
	depart_button = _action(actions, "DepartForMountain", "Leave town", func(): depart_requested.emit())
	entry_button = _action(actions, "EnterMountainEncounter", "Enter encounter", func(): encounter_requested.emit(selected_id))
	town_button = _action(actions, "LeaveMountain", "Return to town", func(): town_requested.emit())
	close_button = _action(actions, "CloseMountainMap", "Close map", func(): close_requested.emit())
	show_route({}, [], true)


func show_route(snapshot: Dictionary, enterable: Array, preview: bool = false, departure_legal: bool = true) -> void:
	_snapshot = snapshot
	_enterable = enterable
	_preview = preview
	var active: String = snapshot.get("active_encounter", "")
	var cleared: Array = snapshot.get("cleared_nodes", [])
	var next := ROUTE.reachable(cleared, snapshot.get("summit_playtest", false))
	var future := next.duplicate()
	var index := 0
	while index < future.size():
		for successor: String in ROUTE.NEXT[future[index]]:
			if successor not in future: future.append(successor)
		index += 1
	for id: String in NODES:
		var status := "Ahead"
		if id in cleared: status = "Cleared"
		elif id == active: status = "Current encounter"
		elif id not in future: status = "Closed"
		elif preview and id == "boarceratops": status = "Road entrance"
		elif id in enterable:
			status = "Re-enter" if id in snapshot.get("fled_encounters", []) else "Available"
		elif id in next and active.is_empty() and not preview: status = "Route unopened"
		_statuses[id] = status
	entry_button.visible = not preview and active.is_empty()
	town_button.visible = entry_button.visible
	depart_button.visible = preview
	depart_button.disabled = not departure_legal
	close_button.visible = not preview and not active.is_empty()
	_update_selection()
	graph.queue_redraw()


func select_entry() -> void:
	var active: String = _snapshot.get("active_encounter", "")
	if not active.is_empty(): _select(active)
	elif not _enterable.is_empty(): _select(_enterable.front())
	elif not _snapshot.get("cleared_nodes", []).is_empty():
		var next := ROUTE.reachable(_snapshot.cleared_nodes)
		if not next.is_empty(): _select(next.front())


func report_error(message: String) -> void:
	feedback_label.text = message
	feedback_label.visible = not message.is_empty()


func _select(id: String) -> void:
	selected_id = id
	_update_selection()


func _update_selection() -> void:
	for id: String in node_buttons:
		var button: Button = node_buttons[id]
		var status: String = _statuses.get(id, "")
		button.text = "%s\n%s" % [NODES[id][0], status]
		button.tooltip_text = NODES[id][1]
		var framework := CardStyle.make_stylebox(5)
		framework.bg_color = Color("#272230") if id == selected_id else Color("#16141d")
		var highlighted := id == selected_id or status in ["Available", "Re-enter", "Current encounter", "Cleared"]
		framework.border_color = PATH_LIT if highlighted else PATH_DIM
		button.add_theme_stylebox_override("normal", framework)
	selection_label.text = NODES[selected_id][0]
	status_label.text = _statuses.get(selected_id, "")
	detail_label.text = NODES[selected_id][1]
	entry_button.disabled = selected_id not in _enterable
	consequence_label.visible = entry_button.visible and not entry_button.disabled


func _position_nodes() -> void:
	for id: String in node_buttons:
		var button: Button = node_buttons[id]
		button.size = Vector2(NODE_WIDTH, NODE_HEIGHT)
		button.position = _node_center(id) - button.size * 0.5
	graph.queue_redraw()


func _fit_graph() -> void:
	graph.custom_minimum_size = Vector2(clampf(get_viewport_rect().size.x - 72.0, 840.0, 1040.0), 245.0)


func _node_center(id: String) -> Vector2:
	var point: Vector2 = NODES[id][2]
	return Vector2(NODE_WIDTH * 0.5 + point.x * (graph.size.x - NODE_WIDTH), point.y * graph.size.y)


func _draw_paths() -> void:
	var cleared: Array = _snapshot.get("cleared_nodes", [])
	for start: String in NODES:
		for destination: String in ROUTE.NEXT[start]:
			var lit: bool = start in cleared and (destination in cleared or destination in _enterable or destination == _snapshot.get("active_encounter", ""))
			graph.draw_line(_node_center(start), _node_center(destination), PATH_LIT if lit else PATH_DIM, 3.0, true)


func _label(parent: Control, node_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _action(parent: Control, node_name: String, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = Vector2(176, 42)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
