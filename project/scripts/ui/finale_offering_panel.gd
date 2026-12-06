extends PanelContainer
## Presents a checkpoint's current pair and emits a deliberate choice to the combat screen.

signal choice_requested(offering_id: String, mirror_instance_id: String)
signal close_requested

const CATALOG = preload("res://scripts/systems/finale_offering_catalog.gd")
const LEGENDARIES = preload("res://scripts/systems/legendary_catalog.gd")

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


func _ready() -> void:
	if _heading == null:
		_build()


func present(entry: Dictionary, owned_items: Array, bonus_attack_speed: float,
		enabled: bool = true, mirror_effect_preview: Callable = Callable(), starting_round: int = 1) -> void:
	if _heading == null:
		_build()
	var round_number: int = entry.get("round", 1)
	var offers: Array = entry.get("locked_offers", [])
	var chosen: Array = entry.get("selected_offerings", [])
	var committed := chosen.size() >= round_number - starting_round + 1
	if round_number != _round_number or offers != _offers or committed != _committed:
		_round_number = round_number
		_offers = offers.duplicate()
		_committed = committed
		_selected_offering_id = ""
		_mirror_item_id = ""
		_rebuild_cards()
	_enabled = enabled and offers.size() == 2 and not _committed
	_mirror_effect_preview = mirror_effect_preview
	_heading.text = "Finale Offerings  ·  Round %d of 3" % _round_number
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
	summary.visible = not chosen_names.is_empty()
	summary.text = "Committed · %s" % " · ".join(chosen_names)
	_instruction.visible = not _committed
	confirm_button.visible = not _committed
	if _berries_speed != null:
		_berries_speed.text = "Current increased attack speed  %s%%" % LEGENDARIES.number_text(bonus_attack_speed * 100.0)
	if mirror_selector != null:
		_refresh_mirror_items(owned_items)
	_refresh_controls()


func _build() -> void:
	name = "FinaleOfferingPanel"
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
	_offers_grid.columns = 2 if size.x >= 560.0 else 1


func _rebuild_cards() -> void:
	for card: Node in _offers_grid.get_children():
		_offers_grid.remove_child(card)
		card.queue_free()
	offer_buttons.clear()
	_berries_speed = null
	mirror_selector = null
	_mirror_preview = null
	_offers_grid.visible = not _committed
	if _committed:
		return
	for offering_id: String in _offers:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := CardStyle.make_stylebox(10)
		style.bg_color = UIColors.PANEL_DEEP
		style.border_color = UIColors.STRUCTURE_LINE_LIGHT
		style.shadow_size = 0
		card.add_theme_stylebox_override("panel", style)
		_offers_grid.add_child(card)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 6)
		card.add_child(body)
		var button := _button(body, offering_id, CATALOG.offering_name(offering_id))
		button.toggle_mode = true
		var selected_style := CardStyle.make_action_button_stylebox(UIColors.CHOICE_SELECTED, UIColors.ACCENT, "pressed")
		button.add_theme_stylebox_override("pressed", selected_style)
		button.add_theme_stylebox_override("hover_pressed", selected_style)
		button.pressed.connect(_select.bind(offering_id))
		offer_buttons[offering_id] = button
		var rule := _label(body, "Rule", 20, UIColors.TEXT_NORMAL)
		rule.text = CATALOG.RULES.get(offering_id, "")
		match offering_id:
			CATALOG.BERRIES:
				_berries_speed = _label(body, "CurrentAttackSpeed", 19, UIColors.ACCENT)
			CATALOG.MIRROR:
				mirror_selector = OptionButton.new()
				mirror_selector.name = "MirrorItemSelector"
				mirror_selector.fit_to_longest_item = false
				mirror_selector.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				mirror_selector.add_theme_font_override("font", CardStyle.DATA_FONT)
				mirror_selector.add_theme_font_size_override("font_size", 20)
				mirror_selector.item_selected.connect(_select_mirror_item)
				body.add_child(mirror_selector)
				_mirror_preview = _label(body, "MirrorEffectPreview", 19, UIColors.ACCENT)


func _refresh_mirror_items(owned_items: Array) -> void:
	var eligible: Array[GearItem] = []
	var name_counts: Dictionary = {}
	for item in owned_items:
		if item is GearItem and item.tier == GearItem.Tier.LEGENDARY and item.instance_id != "":
			eligible.append(item)
			name_counts[item.display_name] = int(name_counts.get(item.display_name, 0)) + 1
	_mirror_items = eligible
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
	if selected_index == 0:
		_mirror_item_id = ""
	_update_mirror_preview()


func _update_mirror_preview() -> void:
	mirror_selector.visible = not _mirror_items.is_empty()
	mirror_selector.disabled = not _enabled
	mirror_selector.tooltip_text = ""
	_mirror_preview.text = ""
	if _mirror_items.is_empty():
		_mirror_preview.text = "Requires an owned Legendary item."
	elif mirror_selector.selected > 0:
		var item := _mirror_items[mirror_selector.selected - 1]
		var lines := PackedStringArray()
		var effect := LEGENDARIES.effect_text(item)
		if not effect.is_empty():
			lines.append("Legendary effect to suppress\n%s" % effect)
		if _mirror_effect_preview.is_valid():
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
		_mirror_preview.text = "\n".join(lines)
		mirror_selector.tooltip_text = "\n".join(CardStyle.gear_tooltip_lines(item))
	_mirror_preview.visible = not _mirror_preview.text.is_empty()


func _select(offering_id: String) -> void:
	if _enabled:
		_selected_offering_id = offering_id
	_refresh_controls()


func _select_mirror_item(index: int) -> void:
	if not _enabled or index <= 0 or index >= mirror_selector.item_count:
		return
	_mirror_item_id = str(mirror_selector.get_item_metadata(index))
	_update_mirror_preview()
	_select(CATALOG.MIRROR)


func _refresh_controls() -> void:
	for offering_id: String in offer_buttons:
		var button: Button = offer_buttons[offering_id]
		button.disabled = not _enabled
		button.set_pressed_no_signal(offering_id == _selected_offering_id)
	confirm_button.disabled = not _can_commit()


func _can_commit() -> bool:
	return _enabled and offer_buttons.has(_selected_offering_id) and (
		_selected_offering_id != CATALOG.MIRROR or _mirror_item_id != "")


func _confirm() -> void:
	if _can_commit():
		var mirror_id := _mirror_item_id if _selected_offering_id == CATALOG.MIRROR else ""
		choice_requested.emit(_selected_offering_id, mirror_id)


func _button(parent: Container, node_name: String, title: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = title
	button.add_theme_font_override("font", CardStyle.DATA_FONT)
	button.add_theme_font_size_override("font_size", 22)
	parent.add_child(button)
	return button


func _label(parent: Container, node_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", CardStyle.DATA_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
