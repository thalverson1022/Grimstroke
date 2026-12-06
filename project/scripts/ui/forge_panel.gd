extends VBoxContainer
## The Forge holds a selection by identity while Adventure commits replace Resources.
const CONFIRMATION = preload("res://scripts/ui/compact_confirmation.gd")
const DETAIL_FONT = preload("res://assets/fonts/VT323-Regular.ttf")
const GEAR_DRAG = preload("res://scripts/ui/gear_drag.gd")
const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
const DICE = preload("res://assets/ui/icons/shop_reroll_dice.png")
const ACTION_LABELS := {"reroll": "Temper", "forge": "Imbue"}
signal selection_changed(item_id: String)

const PREFERENCES_PATH := "user://forge_preferences.cfg"
const DRAWER_WIDTH := 300.0
const DRAWER_GAP := 12.0

var artwork: Texture2D
var drawer_host: Control
var can_transact: Callable
var commit_transaction: Callable
var selected_item_id := ""
var selected_item: GearItem
var selected_stat := ""
var slot: GearCompareButton
var drawer: Control
var transaction_button: Button
var _drawer_panel: PanelContainer
var _drawer_title: Label
var _drawer_scroll: ScrollContainer
var _drawer_action := ""
var _pending_drawer_action := ""
var _drawer_tween: Tween
var _stat_list: VBoxContainer
var _stat_rows: Dictionary = {}
var _buttons: Dictionary = {}
var _skip_modify_confirmation := false
var _icon: TextureRect
var _feedback := ""
var _actions: Dictionary = {}
var _confirmation: ConfirmationDialog


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var stage := CardStyle.add_service_art(self, artwork, "ForgeAnvilArt")

	slot = GearCompareButton.new()
	slot.name = "ForgeGearSlot"
	stage.add_child(slot)
	slot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	slot.offset_left = -37
	slot.offset_right = 37
	slot.offset_top = -37
	slot.offset_bottom = 37
	slot.gui_input.connect(_on_slot_input)
	slot.pressed.connect(_return_staged_item)
	GEAR_DRAG.bind(slot, _drag_item, _accept_item_drop, _drop_item, &"forge", _finish_item_drag)
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slot.add_child(_icon)
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.offset_left = 8
	_icon.offset_top = 8
	_icon.offset_right = -8
	_icon.offset_bottom = -8

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	var action_margin := MarginContainer.new()
	action_margin.add_theme_constant_override("margin_left", 12)
	action_margin.add_theme_constant_override("margin_right", 12)
	action_margin.add_child(actions)
	add_child(action_margin)
	for action: String in ACTION_LABELS:
		var button := _make_button(ACTION_LABELS[action], 30.0)
		button.name = ACTION_LABELS[action] + "Button"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_open_drawer.bind(action))
		actions.add_child(button)
		_compact_button_padding(button, 8.0)
		_actions[action] = button

	var preferences := ConfigFile.new()
	if preferences.load(PREFERENCES_PATH) == OK:
		_skip_modify_confirmation = bool(preferences.get_value("forge", "skip_modify_confirmation", false))
	_build_drawer()
	BuildState.build_changed.connect(_refresh)
	BuildState.run_state_changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	if _drawer_tween != null: _drawer_tween.kill()
	if is_instance_valid(drawer) and not drawer.is_queued_for_deletion():
		drawer.hide()
		drawer.queue_free()


func _make_button(label: String, minimum_height: float) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = minimum_height
	button.add_theme_font_override("font", DETAIL_FONT)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_constant_override("align_to_largest_stylebox", 1)
	return button


func _build_drawer() -> void:
	drawer = Control.new()
	drawer.name = "ForgeServiceDrawer"
	drawer.clip_contents = true
	drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drawer.hide()
	drawer_host.add_child(drawer)

	_drawer_panel = PanelContainer.new()
	_drawer_panel.add_theme_stylebox_override("panel", CardStyle.make_stylebox(12))
	drawer.add_child(_drawer_panel)
	_drawer_panel.position.x = -DRAWER_WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_drawer_panel.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	_drawer_title = Label.new()
	_drawer_title.theme_type_variation = &"PanelHeader"
	_drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_drawer_title)

	_drawer_scroll = ScrollContainer.new()
	_drawer_scroll.name = "ForgeStatScroll"
	_drawer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_drawer_scroll.follow_focus = true
	_drawer_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_drawer_scroll)
	_stat_list = VBoxContainer.new()
	_stat_list.name = "ForgeStatList"
	_stat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stat_list.add_theme_constant_override("separation", 4)
	_drawer_scroll.add_child(_stat_list)

	for action: String in ACTION_LABELS:
		var button := _make_button("", 46.0)
		button.name = ACTION_LABELS[action] + "Transaction"
		button.accessibility_name = ACTION_LABELS[action] + " selected stat"
		button.custom_minimum_size.x = 136
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(_open_confirmation)
		column.add_child(button)
		button.hide()
		_buttons[action] = button
		var is_imbue := action == "forge"
		_add_transaction_art(button, CardStyle.forged_stat_icon() if is_imbue else DICE, 3 if is_imbue else 4)


func _add_transaction_art(button: Button, texture: Texture2D, bottom_padding: int) -> void:
	var art := TextureRect.new()
	art.name = "TransactionIcon"
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	# At 2x scale the transparent bottom padding lines up the artwork with the pill.
	art.offset_left = -8
	art.offset_right = 56
	art.offset_bottom = 15 + bottom_padding * 2
	art.offset_top = art.offset_bottom - 64
	CardStyle.add_shop_price_badge(button, 0)
	_center_price_badge(button.get_node("PriceBadge"))

func _center_price_badge(badge: PanelContainer) -> void:
	badge.anchor_top = 0.5
	badge.anchor_bottom = 0.5
	badge.offset_top = -15
	badge.offset_bottom = 15


func position_drawer(main_rect: Rect2) -> void:
	if not is_instance_valid(drawer): return
	drawer.position = Vector2(main_rect.end.x + DRAWER_GAP, main_rect.position.y)
	drawer.size = Vector2(DRAWER_WIDTH, main_rect.size.y)
	_drawer_panel.size = drawer.size


func _open_drawer(action: String) -> void:
	if not can_transact.call() or is_instance_valid(_confirmation): return
	if _drawer_action == action or _pending_drawer_action == action:
		dismiss_picker()
		return
	if drawer.visible:
		_pending_drawer_action = action
		_drawer_action = ""
		selected_stat = ""
		_slide_drawer(false)
		return
	_show_drawer_action(action)


func _show_drawer_action(action: String) -> void:
	_drawer_action = action
	selected_stat = ""
	_drawer_title.text = ACTION_LABELS[action]
	transaction_button = _buttons[action]
	for key in _buttons:
		_buttons[key].visible = key == action
	_refresh_drawer()
	_drawer_scroll.scroll_vertical = 0
	_slide_drawer(true)


## Town handles Escape before leaving the destination.
func dismiss_picker() -> bool:
	var action := _drawer_action if not _drawer_action.is_empty() else _pending_drawer_action
	if action.is_empty(): return false
	var opener: Button = _actions[action]
	close_confirmation()
	_pending_drawer_action = ""
	_drawer_action = ""
	selected_stat = ""
	_slide_drawer(false)
	opener.grab_focus()
	return true


func _slide_drawer(open: bool) -> void:
	if _drawer_tween != null: _drawer_tween.kill()
	drawer.set_meta("ui_motion_tween", null)
	var target_x := 0.0 if open else -DRAWER_WIDTH
	if CombatEffectIcons.reduced_motion:
		_drawer_panel.position.x = target_x
		if open:
			drawer.show()
		else:
			_finish_drawer_close()
		return
	drawer.show()
	_drawer_tween = UI_MOTION.tween(self)
	drawer.set_meta("ui_motion_tween", _drawer_tween)
	_drawer_tween.tween_property(_drawer_panel, "position:x", target_x, UI_MOTION.DRAWER)
	_drawer_tween.tween_callback(func():
		drawer.set_meta("ui_motion_tween", null)
		if not open: _finish_drawer_close())


func _finish_drawer_close() -> void:
	drawer.hide()
	var next_action := _pending_drawer_action
	_pending_drawer_action = ""
	if not next_action.is_empty() and can_transact.call():
		_show_drawer_action(next_action)


func _on_slot_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		slot.accept_event()
		_return_staged_item()


func _return_staged_item() -> void:
	if _drag_item() != null: _select_item("")


func _drag_item() -> GearItem:
	if is_instance_valid(_confirmation) or not can_transact.is_valid() or not can_transact.call():
		return null
	return selected_item


func _accept_item_drop(data: Dictionary) -> bool:
	if data.origin == &"forge" or is_instance_valid(_confirmation):
		return false
	return can_transact.is_valid() and can_transact.call() and BuildState.blacksmith_owned_item(data.item_id) != null


func _drop_item(data: Dictionary) -> void:
	if _accept_item_drop(data): _select_item(data.item_id)


func _finish_item_drag(data: Dictionary, successful_drop: bool, canceled: bool, _hovered: Control) -> void:
	if successful_drop and not canceled and data.item_id == selected_item_id:
		_select_item("")


func _select_item(instance_id: String) -> void:
	close_confirmation()
	if instance_id != selected_item_id:
		selected_item_id = instance_id
		selected_stat = ""
		_feedback = ""
	_refresh()
	if selected_item != null: slot.grab_focus()


func _refresh() -> void:
	selected_item = BuildState.blacksmith_owned_item(selected_item_id)
	if selected_item == null and selected_item_id != "":
		selected_item_id = ""
		selected_stat = ""
		_feedback = "That item is no longer equipped or carried."
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var slot_style := CardStyle.make_gear_item_stylebox(selected_item, false, state)
		slot_style.bg_color.a = CardStyle.EMPTY_SERVICE_SLOT_OPACITY if selected_item == null else 1.0
		slot.add_theme_stylebox_override(state, slot_style)
	_icon.texture = GearIcons.icon_for(selected_item) if selected_item != null else null
	slot.text = "+" if selected_item == null else ""
	_update_slot_tooltip()
	_refresh_drawer()
	selection_changed.emit(selected_item_id)


func _refresh_drawer() -> void:
	if _drawer_action.is_empty(): return
	var offer: Dictionary = BuildState.blacksmith_quote(_drawer_action, selected_item_id, "")
	var eligible := {}
	for target in offer.targets:
		eligible[target.slot_token] = true
	if selected_item != null and selected_item.forge_locked:
		selected_stat = selected_item.forged_affix_slot
	elif _drawer_action == "reroll" and selected_item != null and eligible.has(selected_item.selected_affix_slot):
		selected_stat = selected_item.selected_affix_slot
	elif not eligible.has(selected_stat):
		selected_stat = ""
	_refresh_stat_rows(eligible, offer.reason)
	_refresh_transaction(offer)


func _refresh_stat_rows(eligible: Dictionary, quote_reason: String) -> void:
	var previous := _stat_rows.duplicate()
	_stat_rows.clear()
	if selected_item != null:
		for index in selected_item.affixes.size():
			var stat := selected_item.affixes[index]
			var token := stat.slot_token
			var row: Button = previous.get(token)
			if row == null: row = _make_stat_row(token)
			previous.erase(token)
			_stat_rows[token] = row
			_stat_list.move_child(row, index)
			row.text = StatModifierFormatter.format(stat)
			if token == selected_item.forged_affix_slot:
				row.text += " (imbued)"
			elif _drawer_action == "reroll" and token == selected_item.selected_affix_slot:
				row.text += " (locked)"
			row.disabled = not eligible.has(token)
			row.set_pressed_no_signal(token == selected_stat)
			row.tooltip_text = row.text
			if row.disabled: row.tooltip_text += "\n" + _ineligible_reason(eligible, quote_reason)
	for row in previous.values():
		_stat_list.remove_child(row)
		row.queue_free()


func _make_stat_row(token: String) -> Button:
	var row := _make_button("", 0.0)
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_theme_font_size_override("font_size", 19)
	row.set_meta("slot_token", token)
	row.toggle_mode = true
	row.pressed.connect(_choose_stat.bind(token))
	_stat_list.add_child(row)
	_compact_button_padding(row, 8.0)
	return row


func _compact_button_padding(button: Button, horizontal: float) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		if not button.has_theme_stylebox(state): continue
		var style := button.get_theme_stylebox(state).duplicate() as StyleBox
		style.set_content_margin(SIDE_LEFT, horizontal)
		style.set_content_margin(SIDE_RIGHT, horizontal)
		style.set_content_margin(SIDE_TOP, 4.0)
		style.set_content_margin(SIDE_BOTTOM, 4.0)
		button.add_theme_stylebox_override(state, style)


func _ineligible_reason(eligible: Dictionary, quote_reason: String) -> String:
	if eligible.is_empty(): return quote_reason
	if _drawer_action == "reroll" and not selected_item.selected_affix_slot.is_empty():
		return "Only the locked stat can be tempered."
	return "This stat is unavailable for this action."


func _choose_stat(token: String) -> void:
	if _drawer_action.is_empty() or is_instance_valid(_confirmation) or not can_transact.call(): return
	var quote: Dictionary = BuildState.blacksmith_quote(_drawer_action, selected_item_id, "")
	for target in quote.targets:
		if target.slot_token == token:
			selected_stat = token
			break
	_refresh_drawer()


func _refresh_transaction(offer: Dictionary) -> void:
	var quote: Dictionary = BuildState.blacksmith_quote(_drawer_action, selected_item_id, selected_stat) if not selected_stat.is_empty() else offer
	transaction_button.disabled = not quote.ok
	transaction_button.tooltip_text = transaction_button.accessibility_name if quote.ok else quote.reason
	var badge := transaction_button.get_node("PriceBadge") as PanelContainer
	var price_label := badge.find_child("PriceLabel", true, false) as Label
	price_label.text = "%dg" % quote.fee if quote.fee > 0 and not offer.targets.is_empty() else "—"
	var badge_width := maxf(80, badge.get_combined_minimum_size().x)
	badge.offset_left = -badge_width - 4
	transaction_button.custom_minimum_size.x = badge_width + 44
	var art := transaction_button.get_node("TransactionIcon") as TextureRect
	art.modulate.a = 0.48 if selected_item == null else 1.0


func _update_slot_tooltip() -> void:
	if selected_item == null:
		slot.tooltip_builder = Callable()
		slot.tooltip_text = "Drag gear here, or use its inventory action menu."
	else:
		slot.tooltip_builder = func() -> Control:
			return CardStyle.build_gear_tooltip(slot, selected_item, slot.tooltip_text)
		slot.tooltip_text = "\n".join(CardStyle.gear_tooltip_lines(selected_item))
		if selected_item.forge_locked: slot.tooltip_text += "\nPermanently locked after imbuing."
		slot.tooltip_text += "\nClick or press Delete to return."
	if _feedback != "": slot.tooltip_text += "\n\n" + _feedback


func _stat_text(item: GearItem, token: String) -> String:
	for index in item.affixes.size():
		var stat := item.affixes[index]
		if stat.slot_token == token:
			return "Stat %d · %s" % [index + 1, StatModifierFormatter.format(stat)]
	return ""


func _open_confirmation() -> void:
	if is_instance_valid(_confirmation) or _drawer_action.is_empty() or not can_transact.call(): return
	var action := _drawer_action
	var instance_id := selected_item_id
	var token := selected_stat
	var quote: Dictionary = BuildState.blacksmith_quote(action, instance_id, token)
	if not quote.ok:
		_show_result(quote.reason)
		_refresh()
		return
	var revision: int = BuildState.phase7.revision
	var action_id: String = BuildState.next_adventure_action_id()
	if action == "reroll" and _skip_modify_confirmation:
		_commit_offer(action, instance_id, token, quote.fee, revision, action_id)
		return
	var dialog := CONFIRMATION.new()
	_confirmation = dialog
	dialog.name = "ForgeConfirmation"
	dialog.title = "Confirm " + ACTION_LABELS[action]
	dialog.ok_button_text = ACTION_LABELS[action]
	dialog.cancel_button_text = "Cancel"
	dialog.dialog_text = _confirmation_text(action, quote)
	var skip: CheckBox
	if action == "reroll":
		var content := VBoxContainer.new()
		content.custom_minimum_size.x = 400
		content.add_theme_constant_override("separation", 8)
		var message := Label.new()
		message.text = dialog.dialog_text
		content.add_child(message)
		skip = CheckBox.new()
		skip.name = "SkipTemperConfirmation"
		skip.text = "Don't show this again"
		skip.add_theme_font_size_override("font_size", 18)
		skip.size_flags_horizontal = Control.SIZE_SHRINK_END
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			skip.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		content.add_child(skip)
		dialog.add_child(content)
	dialog.confirmed.connect(func():
		if _confirmation != dialog: return
		var remember := skip != null and skip.button_pressed
		close_confirmation()
		if _commit_offer(action, instance_id, token, quote.fee, revision, action_id) and remember:
			_skip_modify_confirmation = true
			var preferences := ConfigFile.new()
			preferences.set_value("forge", "skip_modify_confirmation", true)
			preferences.save(PREFERENCES_PATH))
	dialog.canceled.connect(func():
		if _confirmation == dialog: close_confirmation())
	add_child(dialog)
	if skip != null: dialog.get_label().hide()
	dialog.popup_compact()


func _commit_offer(action: String, item_id: String, token: String, fee: int, revision: int, action_id: String) -> bool:
	if not is_inside_tree() or not can_transact.call(): return false
	var committed: bool = commit_transaction.call(action, item_id, token, fee, revision, action_id)
	if committed: _feedback = ""
	_refresh()
	if not committed:
		var reason := SaveSystem.last_error
		_show_result(reason if reason != "" else "The Forge offer changed. Choose an action again.")
		return false
	return true


func close_confirmation() -> void:
	if not is_instance_valid(_confirmation): return
	var dialog := _confirmation
	_confirmation = null
	dialog.hide()
	dialog.queue_free()


func _confirmation_text(action: String, quote: Dictionary) -> String:
	if action == "reroll":
		return "Only one stat can be rerolled. Are you sure?"
	var lines := PackedStringArray()
	var harmful_odds := 0.0
	for target in quote.targets:
		var description := _stat_text(selected_item, target.slot_token)
		if target.harmful:
			description += " (becomes more harmful)"
			harmful_odds += target.probability
		lines.append("%s  %s" % [_percent(target.probability), description])
	var risk := "\n%s chance of worsening a Chaos stat.\n" % _percent(harmful_odds) if harmful_odds > 0.0 else ""
	return "Imbue Odds\n" + "\n".join(lines) + "\n" + risk + "\nPermanently locks this item against tempering and imbuing."


static func _percent(probability: float) -> String:
	var percent := probability * 100.0
	if is_equal_approx(percent, roundf(percent)): return "%d%%" % roundi(percent)
	return "≈%.2f%%" % percent


func _show_result(message: String) -> void:
	_feedback = message
	_update_slot_tooltip()
