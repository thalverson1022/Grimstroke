extends Control
## The Tavern owns transitions and departure. This control owns the preview selection.

signal back_requested
signal offer_accept_requested

const ROUTE_VIEW = preload("res://scripts/ui/contract_route_view.gd")

var route_view: ROUTE_VIEW
var back_button: Button
var accept_button: Button
var _status: Label
var _footer: VBoxContainer
var _offer: ContractDef
var _selection: ContractRouteNode
var _eligible: PackedStringArray
var _interactive := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	route_view = ROUTE_VIEW.new()
	route_view.name = "ContractRouteView"
	route_view.draw_biome_background = false
	add_child(route_view)
	route_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	route_view.node_selected.connect(_select)

	_footer = VBoxContainer.new()
	_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_footer)
	_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_footer.offset_top = -86
	_footer.offset_bottom = -20
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	_footer.add_child(row)
	accept_button = _action("ContractPreviewAccept", "Accept", row, func(): offer_accept_requested.emit())
	back_button = _action("ContractPreviewBack", "Back", row, func(): back_requested.emit())
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	_status.hide()
	_footer.add_child(_status)
	set_interactive(false)


func prepare(offer: ContractDef) -> void:
	_offer = offer
	_selection = null
	_eligible.clear()
	if offer.offer_node != null:
		for node in offer.offer_node.next_nodes:
			_eligible.append(node.id)
	route_view.show_contract(offer)
	route_view.set_route_state(_eligible)
	_status.hide()
	set_interactive(false)


func set_interactive(enabled: bool) -> void:
	_interactive = enabled
	route_view.set_interactive(enabled)
	back_button.disabled = not enabled
	accept_button.disabled = not enabled or _selection == null
	if not enabled:
		back_button.release_focus()
		accept_button.release_focus()


func selected_node() -> ContractRouteNode:
	if _interactive and _selection != null and _offer.offer_node.next_nodes.has(_selection):
		return _selection
	return null


func report_departure_error(message: String) -> void:
	_status.text = message
	_status.show()


func _select(node: ContractRouteNode) -> void:
	if not _interactive or not node.id in _eligible:
		return
	_selection = node
	accept_button.disabled = false
	_status.hide()
	route_view.set_route_state(_eligible, node.id)


func _action(id: String, caption: String, parent: Control, callback: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.custom_minimum_size = Vector2(120, 40)
	button.add_theme_font_override("font", CardStyle.DATA_FONT)
	button.add_theme_font_size_override("font_size", 25)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
