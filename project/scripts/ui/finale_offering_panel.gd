extends PanelContainer
## Presents a checkpoint's current pair and emits a deliberate choice to the combat screen.

signal choice_requested(offering_id: String, mirror_instance_id: String)
signal close_requested
signal mirror_item_staged(instance_id: String)
signal mirror_inventory_requested

const CATALOG = preload("res://scripts/systems/finale_offering_catalog.gd")
const LEGENDARIES = preload("res://scripts/systems/legendary_catalog.gd")
const GEAR_DRAG := preload("res://scripts/ui/gear_drag.gd")

var offer_buttons: Dictionary = {}
var confirm_button: Button
var close_button: Button
var mirror_selector: OptionButton
var summary: Label

var _heading: Label
var _instruction: Label
var _offers_grid: GridContainer
var _berries_speed: Label
var _mirror_preview: Label
var _mirror_items: Array[GearItem] = []
var _offers: Array = []
var _round_number := 0
var _committed := false
var _enabled := false
var _selected_offering_id := ""
var _mirror_item_id := ""
var _mirror_effect_preview: Callable
var _cinematic_cards := false
var _tithe_font: FontVariation
var mirror_slot: GearCompareButton


func _ready() -> void:
	if _heading == null:
		_build()


func present(entry: Dictionary, owned_items: Array, bonus_attack_speed: float,
		enabled: bool = true, mirror_effect_preview: Callable = Callable(), starting_round: int = 1,
		cinematic_cards: bool = false) -> void:
	if _heading == null:
		_build()
	var round_number: int = entry.get("round", 1)
	var offers: Array = entry.get("locked_offers", [])
	var chosen: Array = entry.get("selected_offerings", [])
	var committed := chosen.size() >= round_number - starting_round + 1
	if cinematic_cards != _cinematic_cards:
		var frame: StyleBox = StyleBoxEmpty.new() if cinematic_cards else CardStyle.make_stylebox(14)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 14.0)
		add_theme_stylebox_override("panel", frame)
	if round_number != _round_number or offers != _offers or committed != _committed or cinematic_cards != _cinematic_cards:
		_cinematic_cards = cinematic_cards
		_round_number = round_number
		_offers = offers.duplicate()
		_committed = committed
		_selected_offering_id = ""
		_stage_mirror_item("")
		_rebuild_cards()
	_enabled = enabled and offers.size() == 2 and not _committed
	_mirror_effect_preview = mirror_effect_preview
	_heading.text = "Choose an Offering" if _cinematic_cards else "Finale Offerings  ·  Round %d of 3" % _round_number
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _cinematic_cards else HORIZONTAL_ALIGNMENT_LEFT
	_heading.theme_type_variation = &"PanelHeader" if _cinematic_cards else &""
	if _cinematic_cards:
		_heading.remove_theme_font_override("font")
	else:
		_heading.add_theme_font_override("font", CardStyle.DATA_FONT)
	_update_columns()
	summary.visible = not _cinematic_cards and not chosen.is_empty()
	if summary.visible:
		var chosen_names: PackedStringArray = []
		for id: String in chosen:
			var offering_name := CATALOG.offering_name(id)
			if id == CATALOG.MIRROR:
				var mirror_id: String = entry.get("mirror_instance_id", "")
				for item in owned_items:
					if item is GearItem and item.instance_id == mirror_id:
						offering_name += " (%s)" % item.display_name
						break
			chosen_names.append(offering_name)
		summary.text = "Committed · %s" % " · ".join(chosen_names)
	_instruction.visible = not _committed and not _cinematic_cards
	if _berries_speed != null:
		_berries_speed.text = "Current increased attack speed  %s%%" % LEGENDARIES.number_text(bonus_attack_speed * 100.0)
	if CATALOG.MIRROR in offer_buttons:
		_refresh_mirror_items(owned_items)
	_refresh_controls()


func _build() -> void:
	name = "FinaleOfferingPanel"
	_tithe_font = FontVariation.new()
	_tithe_font.base_font = CardStyle.DATA_FONT
	_tithe_font.variation_embolden = 0.9
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", CardStyle.make_stylebox(14))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	add_child(content)
	_heading = _label(content, "FinaleOfferingHeading", 25, UIColors.ACCENT)
	summary = _label(content, "CommittedOfferings", 20, UIColors.TEXT_NORMAL)
	summary.hide()
	_instruction = _label(content, "OfferingInstruction", 20, UIColors.TEXT_NORMAL)
	_instruction.text = "Choose one offering for this and later rounds."
	_offers_grid = GridContainer.new()
	_offers_grid.name = "LockedOffers"
	_offers_grid.add_theme_constant_override("h_separation", 10)
	_offers_grid.add_theme_constant_override("v_separation", 10)
	content.add_child(_offers_grid)
	resized.connect(_update_columns)
	_update_columns()
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	content.add_child(actions)
	close_button = _button(actions, "CloseOfferings", "Close")
	close_button.pressed.connect(func(): close_requested.emit())
	confirm_button = _button(actions, "ConfirmOffering", "Commit Offering")
	confirm_button.disabled = true
	confirm_button.pressed.connect(_confirm)


func _update_columns() -> void:
	_offers_grid.columns = 2 if _cinematic_cards or size.x >= 560.0 else 1


func _rebuild_cards() -> void:
	for child: Node in _offers_grid.get_children():
		_offers_grid.remove_child(child)
		child.queue_free()
	offer_buttons.clear()
	_berries_speed = null
	mirror_selector = null
	_mirror_preview = null
	mirror_slot = null
	_offers_grid.visible = not _committed
	if _committed:
		return
	for offering_id: String in _offers:
		var body: Container = _offers_grid
		if not _cinematic_cards:
			var card := PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var style := CardStyle.make_stylebox(10)
			style.bg_color = UIColors.PANEL_DEEP
			style.border_color = UIColors.STRUCTURE_LINE_LIGHT
			style.shadow_size = 0
			card.add_theme_stylebox_override("panel", style)
			_offers_grid.add_child(card)
			body = VBoxContainer.new()
			body.add_theme_constant_override("separation", 6)
			card.add_child(body)
		var button := _button(body, offering_id, CATALOG.CHOICE_LABELS[offering_id])
		button.toggle_mode = true
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.tooltip_text = CATALOG.HOVER_EFFECTS[offering_id]
		button.tooltip_builder = _offering_tooltip.bind(button, offering_id)
		if _cinematic_cards:
			preload("res://scripts/ui/focus_tooltip.gd").bind(button, button.tooltip_builder)
		var selected_style := CardStyle.make_action_button_stylebox(UIColors.CHOICE_SELECTED, UIColors.ACCENT, "pressed")
		button.add_theme_stylebox_override("pressed", selected_style)
		button.add_theme_stylebox_override("hover_pressed", selected_style)
		button.pressed.connect(_select.bind(offering_id))
		offer_buttons[offering_id] = button
		if _cinematic_cards:
			_style_illustrated_choice(button, offering_id)
		else:
			var rule := _label(body, "Rule", 20, UIColors.TEXT_NORMAL)
			rule.text = CATALOG.RULES.get(offering_id, "")
		match offering_id:
			CATALOG.BERRIES:
				if not _cinematic_cards:
					_berries_speed = _label(body, "CurrentAttackSpeed", 19, UIColors.ACCENT)
			CATALOG.MIRROR:
				if _cinematic_cards:
					_build_mirror_slot(button)
					continue
				mirror_selector = OptionButton.new()
				mirror_selector.name = "MirrorItemSelector"
				mirror_selector.fit_to_longest_item = false
				mirror_selector.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				mirror_selector.add_theme_font_override("font", CardStyle.DATA_FONT)
				mirror_selector.add_theme_font_size_override("font_size", 20)
				mirror_selector.item_selected.connect(_select_mirror_item)
				body.add_child(mirror_selector)
				_mirror_preview = _label(body, "MirrorEffectPreview", 19, UIColors.ACCENT)


func _style_illustrated_choice(button: Button, offering_id: String) -> void:
	button.add_theme_font_override("font", _tithe_font)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(180, 252)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.set_border_width_all(2)
		style.border_color = UIColors.PANEL_BORDER
		if state == "focus": style.border_color = UIColors.ACCENT.lightened(0.3)
		if state in ["pressed", "hover_pressed"]: style.border_color = UIColors.CHOICE_SELECTED.lightened(0.3)
		if state in ["hover", "hover_pressed"]:
			style.border_color = Color("#ffe3a0") if state == "hover" else UIColors.CHOICE_SELECTED.lightened(0.6)
			style.set_border_width_all(6)
			style.set_expand_margin_all(4.0)
		button.add_theme_stylebox_override(state, style)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, Color.TRANSPARENT)
	var icon := TextureRect.new()
	icon.name = "OfferingIcon"
	icon.texture = CATALOG.offering_art(offering_id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	var caption := _label(button, "OfferingCaption", 22, UIColors.TEXT_NORMAL)
	caption.text = button.text
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font", _tithe_font)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_left = 12
	caption.offset_right = -12
	caption.offset_top = -68
	caption.offset_bottom = -8


func _build_mirror_slot(button: Button) -> void:
	mirror_slot = _button(button, "MirrorGearSlot", "+")
	mirror_slot.expand_icon = true
	mirror_slot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	mirror_slot.offset_left = -26
	mirror_slot.offset_right = 26
	mirror_slot.offset_top = -120
	mirror_slot.offset_bottom = -68
	mirror_slot.pressed.connect(_on_mirror_slot_pressed)
	preload("res://scripts/ui/focus_tooltip.gd").bind(mirror_slot, _offering_tooltip.bind(button, CATALOG.MIRROR))
	GEAR_DRAG.bind(mirror_slot, _staged_mirror_item, _accept_mirror_drop, _drop_mirror_item, &"mirror", _finish_mirror_drag)


func _refresh_mirror_items(owned_items: Array) -> void:
	var eligible: Array[GearItem] = []
	var name_counts: Dictionary = {}
	for item in owned_items:
		if item is GearItem and item.tier == GearItem.Tier.LEGENDARY and item.instance_id != "":
			eligible.append(item)
			name_counts[item.display_name] = int(name_counts.get(item.display_name, 0)) + 1
	_mirror_items = eligible
	if _staged_mirror_item() == null:
		_stage_mirror_item("")
	if mirror_selector == null:
		_update_mirror_preview()
		return
	mirror_selector.clear()
	mirror_selector.add_item("Choose a Legendary item")
	mirror_selector.set_item_disabled(0, true)
	var selected_index := 0
	for item: GearItem in _mirror_items:
		var item_name := item.display_name
		if int(name_counts.get(item_name, 0)) > 1:
			item_name += " · #%s" % item.instance_id.get_slice("/", item.instance_id.get_slice_count("/") - 1)
		mirror_selector.add_item(item_name)
		var index := mirror_selector.item_count - 1
		mirror_selector.set_item_metadata(index, item.instance_id)
		var tooltip := "\n".join(CardStyle.gear_tooltip_lines(item))
		mirror_selector.set_item_tooltip(index, tooltip)
		if item.instance_id == _mirror_item_id:
			selected_index = index
	mirror_selector.select(selected_index)
	_update_mirror_preview()


func _update_mirror_preview() -> void:
	var placed := _staged_mirror_item()
	var impact_lines := _mirror_impact_lines(placed)
	if mirror_selector != null:
		mirror_selector.visible = not _mirror_items.is_empty()
		mirror_selector.disabled = not _enabled
		mirror_selector.tooltip_text = "\n".join(CardStyle.gear_tooltip_lines(placed)) if placed != null else ""
	if mirror_slot != null:
		mirror_slot.text = "+" if placed == null else ""
		mirror_slot.icon = GearIcons.icon_for(placed) if placed != null else null
		mirror_slot.tooltip_text = "Drag a Legendary item here. Click to open Inventory." if placed == null else placed.display_name
		mirror_slot.tooltip_builder = Callable()
		if placed != null:
			var tooltip_lines := PackedStringArray(CardStyle.gear_tooltip_lines(placed))
			tooltip_lines.append_array(impact_lines)
			tooltip_lines.append("Drag back to Inventory or click to return.")
			mirror_slot.tooltip_builder = CardStyle.build_gear_tooltip.bind(mirror_slot, placed, "\n".join(tooltip_lines))
		for state_name in ["normal", "hover", "pressed", "disabled"]:
			var style := CardStyle.make_gear_item_stylebox(placed, false, state_name)
			style.bg_color.a = CardStyle.EMPTY_SERVICE_SLOT_OPACITY if placed == null else 1.0
			mirror_slot.add_theme_stylebox_override(state_name, style)
	if _mirror_preview != null:
		var effect := LEGENDARIES.effect_text(placed) if placed != null else ""
		if not effect.is_empty():
			impact_lines.insert(0, "Legendary effect to suppress\n%s" % effect)
		_mirror_preview.text = "Requires an owned Legendary item." if _mirror_items.is_empty() else "\n".join(impact_lines)
		_mirror_preview.visible = not _mirror_preview.text.is_empty()


func _mirror_impact_lines(item: GearItem) -> PackedStringArray:
	var lines := PackedStringArray()
	if item == null or not _mirror_effect_preview.is_valid():
		return lines
	var impact: Dictionary = _mirror_effect_preview.call(item.instance_id)
	var removed := PackedStringArray(impact.get("removed_skills", []))
	var changed := PackedStringArray(impact.get("changed_skills", []))
	if not removed.is_empty():
		lines.append("Unavailable skills · %s" % ", ".join(removed))
	if not changed.is_empty():
		lines.append("Changed skills · %s" % ", ".join(changed))
	var note: String = impact.get("note", "")
	if not note.is_empty():
		lines.append(note)
	return lines


func _select(offering_id: String) -> void:
	if not _enabled or (_cinematic_cards and offering_id == CATALOG.MIRROR and _mirror_item_id.is_empty()):
		return
	_selected_offering_id = offering_id
	_refresh_controls()
	if _cinematic_cards:
		_confirm()


func _select_mirror_item(index: int) -> void:
	if not _enabled or index <= 0 or index >= mirror_selector.item_count:
		return
	_stage_mirror_item(str(mirror_selector.get_item_metadata(index)))
	_update_mirror_preview()
	_select(CATALOG.MIRROR)


func _stage_mirror_item(instance_id: String) -> void:
	if _mirror_item_id == instance_id: return
	_mirror_item_id = instance_id
	if _cinematic_cards: mirror_item_staged.emit(instance_id)


func _staged_mirror_item() -> GearItem:
	for item: GearItem in _mirror_items:
		if item.instance_id == _mirror_item_id: return item
	return null


func _on_mirror_slot_pressed() -> void:
	if _mirror_item_id.is_empty():
		mirror_inventory_requested.emit()
	else:
		_return_mirror_item()


func _return_mirror_item() -> void:
	_stage_mirror_item("")
	_update_mirror_preview()
	_refresh_controls()


func _accept_mirror_drop(data: Dictionary) -> bool:
	return _enabled and data.origin in [&"backpack", &"equipment"] \
		and _mirror_items.any(func(item: GearItem) -> bool: return item.instance_id == data.item_id)


func _drop_mirror_item(data: Dictionary) -> void:
	_stage_mirror_item(data.item_id)
	_update_mirror_preview()
	_refresh_controls()


func _finish_mirror_drag(data: Dictionary, successful_drop: bool, canceled: bool, _hovered: Control) -> void:
	if successful_drop and not canceled and data.item_id == _mirror_item_id:
		_return_mirror_item()


func _refresh_controls() -> void:
	for offering_id: String in offer_buttons:
		var button: Button = offer_buttons[offering_id]
		button.disabled = not _enabled or (_cinematic_cards and offering_id == CATALOG.MIRROR and _mirror_item_id.is_empty())
		button.set_pressed_no_signal(offering_id == _selected_offering_id)
	confirm_button.disabled = not _can_commit()
	confirm_button.visible = not _committed and not _cinematic_cards
	if mirror_slot != null:
		mirror_slot.disabled = not _enabled or _mirror_items.is_empty()


func _can_commit() -> bool:
	return _enabled and offer_buttons.has(_selected_offering_id) and (
		_selected_offering_id != CATALOG.MIRROR or _mirror_item_id != "")


func _confirm() -> void:
	if _can_commit():
		var mirror_id := _mirror_item_id if _selected_offering_id == CATALOG.MIRROR else ""
		choice_requested.emit(_selected_offering_id, mirror_id)


func _offering_tooltip(button: Control, offering_id: String) -> Control:
	return CardStyle.build_text_tooltip(button, CATALOG.HOVER_EFFECTS[offering_id], CATALOG.CHOICE_LABELS[offering_id])


func _button(parent: Control, node_name: String, title: String) -> GearCompareButton:
	var button := GearCompareButton.new()
	button.name = node_name
	button.text = title
	button.add_theme_font_override("font", CardStyle.DATA_FONT)
	button.add_theme_font_size_override("font_size", 22)
	parent.add_child(button)
	return button


func _label(parent: Control, node_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", CardStyle.DATA_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
