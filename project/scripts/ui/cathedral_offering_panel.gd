extends VBoxContainer
const GEAR_DRAG = preload("res://scripts/ui/gear_drag.gd")
const DETAIL_FONT = preload("res://assets/fonts/VT323-Regular.ttf")
const CONFIRMATION = preload("res://scripts/ui/compact_confirmation.gd")
const SERVICE = preload("res://scripts/systems/cathedral_service.gd")
const POTIONS = preload("res://scripts/systems/potion_catalog.gd")
const BLESSING_ICONS = preload("res://scripts/ui/cathedral_blessing_icons.gd")
const POTION_CARD = preload("res://scripts/ui/potion_card.gd")
const BURN_SHADER = preload("res://scripts/ui/cathedral_burn.gdshader")
const RITUAL_EFFECT = preload("res://scripts/ui/cathedral_ritual_effect.gd")
const BLESSING_LIGHT := {
	"angelic": Color(1.0, 0.77, 0.28),
	"demonic": Color(0.77, 0.31, 1.0),
	"legendary": Color(1.0, 0.97, 0.85),
}
const RITUAL_WARNING := "Arengesus is greedy. The more you offer the more you are rewarded, but nothing comes without sacrifice."
const TITHE_LABELS := ["Tribute", "Payoff", "Bribe"]
const TITHE_CHANCE_HINTS := [
	"Lowest chance of a premium outcome.",
	"Higher chance of a premium outcome.",
	"Highest chance of a premium outcome.",
]
signal selection_changed(item_id: String)

var can_select: Callable
var can_transact: Callable
var commit_ritual: Callable
var commit_reward: Callable
var hud_host: Control
var artwork: Texture2D
var selected_item_id := ""
var slot: GearCompareButton
var _icon: TextureRect
var _tithe_level := 0
var _tithe_buttons: Array[Button] = []
var _ritual: Button
var _buff_row: HFlowContainer
var _attempts: Label
var _revealing := false
var _dud := false
var _confirmation: ConfirmationDialog

func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var stage := CardStyle.add_service_art(self, artwork, "CathedralAltarArt")
	slot = GearCompareButton.new()
	slot.name = "CathedralOfferingSlot"
	stage.add_child(slot)
	slot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	slot.offset_left = -37
	slot.offset_right = 37
	slot.offset_top = -22
	slot.offset_bottom = 52
	slot.pressed.connect(_on_slot_pressed)
	slot.gui_input.connect(_on_slot_input)
	GEAR_DRAG.bind(slot, _drag_item, _accept_drop, _drop_item, &"cathedral", _finish_drag)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(_icon)
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.offset_left = 8
	_icon.offset_top = 8
	_icon.offset_right = -8
	_icon.offset_bottom = -8
	_attempts = Label.new()
	_attempts.name = "BlessingAttempts"
	_attempts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attempts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_attempts.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_attempts.add_theme_font_override("font", DETAIL_FONT)
	_attempts.add_theme_font_size_override("font_size", 28)
	_attempts.add_theme_color_override("font_outline_color", Color.BLACK)
	_attempts.add_theme_constant_override("outline_size", 5)
	slot.add_child(_attempts)
	_attempts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var footer_margin := MarginContainer.new()
	footer_margin.add_theme_constant_override("margin_left", 12)
	footer_margin.add_theme_constant_override("margin_right", 12)
	add_child(footer_margin)
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	footer_margin.add_child(footer)
	var tithes := HBoxContainer.new()
	tithes.add_theme_constant_override("separation", 8)
	footer.add_child(tithes)
	var tithe_group := ButtonGroup.new()
	var bold_font := FontVariation.new()
	bold_font.base_font = DETAIL_FONT
	bold_font.variation_embolden = 0.9
	for level in SERVICE.TITHE_MULTIPLIERS.size():
		var tithe := _button("", _choose_tithe.bind(level))
		tithe.name = "CathedralTithe%d" % (level + 1)
		tithe.custom_minimum_size.y = 78
		tithe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tithe.toggle_mode = true
		tithe.button_group = tithe_group
		tithes.add_child(tithe)
		var raised := tithe.get_theme_stylebox("normal")
		var raised_hover := tithe.get_theme_stylebox("hover")
		var recessed := tithe.get_theme_stylebox("pressed")
		tithe.add_theme_stylebox_override("normal", recessed)
		tithe.add_theme_stylebox_override("hover", recessed)
		tithe.add_theme_stylebox_override("pressed", raised)
		tithe.add_theme_stylebox_override("hover_pressed", raised_hover)
		tithe.tooltip_text = TITHE_CHANCE_HINTS[level] + "\nA dud is still possible."
		_add_tithe_label_and_pips(tithe, level, bold_font)
		CardStyle.add_shop_price_badge(tithe, 0)
		var pill := tithe.get_node("PriceBadge") as PanelContainer
		pill.anchor_left = 0.5
		pill.anchor_right = 0.5
		pill.offset_left = -32
		pill.offset_right = 32
		pill.offset_top = -32
		pill.offset_bottom = -7
		_tithe_buttons.append(tithe)
	_ritual = _button("Perform ritual", _confirm_ritual)
	_ritual.name = "CathedralRitualButton"
	footer.add_child(_ritual)
	_buff_row = HFlowContainer.new()
	_buff_row.name = "CathedralPlayerBlessings"
	_buff_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_host.add_child(_buff_row)
	_buff_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_buff_row.anchor_left = 0.06
	_buff_row.anchor_right = 0.06
	_buff_row.offset_top = 188
	_buff_row.offset_right = 180
	BuildState.build_changed.connect(_refresh)
	BuildState.run_state_changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	if is_instance_valid(_buff_row): _buff_row.queue_free()

func _add_tithe_label_and_pips(button: Button, level: int, bold_font: FontVariation) -> void:
	var title := Label.new()
	title.name = "TierLabel"
	title.text = TITHE_LABELS[level]
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", bold_font)
	title.add_theme_font_size_override("font_size", 22)
	button.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 5
	var pips := HBoxContainer.new()
	pips.name = "PremiumChancePips"
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 5)
	button.add_child(pips)
	pips.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	pips.offset_top = 32
	pips.offset_bottom = 38
	for index in TITHE_LABELS.size():
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(6, 6)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(2)
		style.set_border_width_all(1)
		style.border_color = UIColors.TEXT_GOLD.darkened(0.15)
		style.bg_color = UIColors.TEXT_GOLD if index <= level else UIColors.BADGE_BACKDROP
		pip.add_theme_stylebox_override("panel", style)
		pips.add_child(pip)

func _drag_item() -> GearItem:
	if _revealing or BuildState.has_pending_cathedral_rewards(): return null
	if not can_select.is_valid() or not can_select.call(selected_item_id): return null
	return BuildState.blacksmith_owned_item(selected_item_id)

func _finish_drag(data: Dictionary, _successful: bool, canceled: bool, hovered: Control) -> void:
	if canceled or data.item_id != selected_item_id: return
	if hovered == slot or (hovered != null and slot.is_ancestor_of(hovered)): return
	select_item("")

func _accept_drop(data: Dictionary) -> bool:
	return not _revealing and data.origin != &"cathedral" and can_select.is_valid() and can_select.call(data.item_id)

func _drop_item(data: Dictionary) -> void:
	# Native drag dispatch still holds the source and target controls here.
	_stage_dropped_item.call_deferred(data)

func _stage_dropped_item(data: Dictionary) -> void:
	if _accept_drop(data): select_item(data.item_id)

func select_item(item_id: String) -> void:
	if _revealing: return
	if item_id != selected_item_id:
		close_confirmation()
		_tithe_level = 0
		_dud = false
	selected_item_id = item_id
	_refresh()

func _refresh(show_committed_reward: bool = false) -> void:
	if _revealing and not show_committed_reward: return
	var item: GearItem = BuildState.blacksmith_owned_item(selected_item_id)
	if item == null: selected_item_id = ""
	selection_changed.emit(selected_item_id)
	var reward := _altar_reward()
	var shown_gear: GearItem = reward.get("gear", item)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var slot_style := CardStyle.make_gear_item_stylebox(shown_gear, false, state)
		if shown_gear == null:
			slot_style.bg_color.a = CardStyle.EMPTY_SERVICE_SLOT_OPACITY
			if reward.has("potion"): slot_style.bg_color = POTION_CARD.RARITY_COLORS.get(reward.potion.rarity, UIColors.PANEL_DEEP)
		slot.add_theme_stylebox_override(state, slot_style)
	_icon.texture = reward.get("texture", GearIcons.icon_for(item))
	_attempts.text = str(reward.blessing.attempts) if reward.has("blessing") and reward.blessing.attempts > 0 else ""
	slot.text = ("—" if _dud else "+") if _icon.texture == null else ""
	slot.tooltip_builder = Callable()
	if not reward.is_empty():
		slot.tooltip_text = reward.detail
	elif item != null:
		slot.tooltip_text = "\n".join(CardStyle.gear_tooltip_lines(item))
		slot.tooltip_builder = CardStyle.build_gear_tooltip.bind(slot, item)
	else:
		slot.tooltip_text = BuildState.cathedral_result if _dud else "Drag gear here, or use its inventory action menu."
	_refresh_tithes(item)
	BLESSING_ICONS.populate(_buff_row, BuildState.cathedral_blessings)


func _button(label: String, action: Callable) -> Button:
	var control := Button.new()
	control.text = label
	control.add_theme_font_override("font", DETAIL_FONT)
	control.add_theme_font_size_override("font_size", 20)
	control.pressed.connect(action)
	return control


func _choose_tithe(level: int) -> void:
	_tithe_level = level
	_refresh()


func _refresh_tithes(item: GearItem) -> void:
	var pending: bool = BuildState.has_pending_cathedral_rewards()
	for level in SERVICE.TITHE_MULTIPLIERS.size():
		var cost := SERVICE.price(item.tier, level) if item != null else 0
		var button := _tithe_buttons[level]
		var price := button.find_child("PriceLabel", true, false) as Label
		price.text = str(cost) if cost > 0 else "—"
		button.accessibility_name = "%s, %d gold total" % [TITHE_LABELS[level], cost] if cost > 0 else TITHE_LABELS[level]
		button.disabled = pending or cost == 0
		button.set_pressed_no_signal(level == _tithe_level)
	var quote: Dictionary = BuildState.cathedral_quote(selected_item_id, _tithe_level)
	_ritual.disabled = not quote.ok
	_ritual.tooltip_text = "" if quote.ok else quote.reason


func _confirm_ritual() -> void:
	if not _can_commit() or is_instance_valid(_confirmation): return
	var item_id := selected_item_id
	var level := _tithe_level
	var quote: Dictionary = BuildState.cathedral_quote(item_id, level)
	if not quote.ok:
		_refresh()
		return
	var item: GearItem = BuildState.blacksmith_owned_item(item_id)
	var revision: int = BuildState.phase7.revision
	var action_id: String = BuildState.next_adventure_action_id()
	var dialog := _make_confirmation("%s · %dg" % [item.display_name, quote.fee], RITUAL_WARNING, "Offer")
	dialog.dialog_hide_on_ok = false
	dialog.confirmed.connect(func():
		if _confirmation != dialog: return
		if item_id != selected_item_id or not _can_commit():
			_show_outcome(dialog, "Ritual unavailable", "The offering is no longer current.")
			return
		_revealing = true
		if commit_ritual.call(item_id, level, quote.fee, revision, action_id):
			close_confirmation()
			selected_item_id = ""
			_tithe_level = 0
			_ritual.disabled = true
			_play_reveal()
		else:
			_revealing = false
			_show_outcome(dialog, "Ritual unavailable", SaveSystem.last_error), CONNECT_ONE_SHOT)
	dialog.popup_compact()


func _show_outcome(dialog: ConfirmationDialog, title: String, message: String) -> void:
	dialog.title = title
	dialog.dialog_text = message
	dialog.ok_button_text = "Close"
	dialog.get_cancel_button().hide()
	dialog.confirmed.connect(close_confirmation, CONNECT_ONE_SHOT)


func _play_reveal() -> void:
	slot.disabled = true
	for button in _tithe_buttons: button.disabled = true
	var motion := create_tween()
	if CombatEffectIcons.reduced_motion:
		motion.tween_property(_icon, "modulate:a", 0.0, 0.08)
		motion.tween_callback(_show_revealed_reward)
		motion.tween_property(_icon, "modulate:a", 1.0, 0.12)
		motion.tween_callback(_finish_reveal)
		return
	var material := ShaderMaterial.new()
	material.shader = BURN_SHADER
	_icon.material = material
	var effect := RITUAL_EFFECT.new()
	effect.name = "CathedralRitualEffect"
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.get_parent().add_child(effect)
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effect.sprite_rect = Rect2(slot.position + _icon.position, _icon.size)
	motion.tween_method(func(progress: float):
		material.set_shader_parameter("progress", progress)
		effect.burn(progress), 0.0, 1.0, 0.44)
	motion.tween_interval(0.08)
	var reward := _altar_reward()
	var transformed: bool = reward.has("gear") and BuildState.cathedral_return_position != -1
	var accent: Color = RITUAL_EFFECT.AMBER
	if reward.has("blessing"):
		accent = BLESSING_LIGHT[SERVICE.blessing_family(reward.blessing)]
	elif reward.has("gear"):
		accent = GearGenerator.tier_color(reward.gear.tier)
	var resting_y := _icon.position.y
	motion.tween_callback(func():
		_show_revealed_reward()
		effect.finish(accent, reward.is_empty())
		if transformed:
			GearUpgradeEffect.play(slot, reward.tier)
		else:
			_icon.material = null
			_icon.modulate.a = 0.0
			if not reward.is_empty(): _icon.position.y = resting_y + 12.0)
	motion.tween_method(func(progress: float):
		effect.burn(progress)
		if transformed:
			material.set_shader_parameter("progress", 1.0 - progress)
		else:
			_icon.modulate.a = progress
			if not reward.is_empty(): _icon.position.y = lerpf(resting_y + 12.0, resting_y, progress),
		0.0, 1.0, 0.38).set_trans(Tween.TRANS_SINE)
	motion.tween_callback(effect.queue_free)
	motion.tween_callback(_finish_reveal)


func _show_revealed_reward() -> void:
	_dud = not BuildState.has_pending_cathedral_rewards()
	_refresh(true)


func _finish_reveal() -> void:
	_icon.material = null
	_icon.modulate.a = 1.0
	_revealing = false
	slot.disabled = false
	_refresh()


func _altar_reward() -> Dictionary:
	if not BuildState.cathedral_pending_gear.is_empty():
		var gear: GearItem = BuildState.cathedral_pending_gear[0]
		var reason: String = BuildState.cathedral_claim_error(gear)
		return {"id": gear.instance_id, "name": gear.display_name, "gear": gear, "tier": gear.tier, "texture": GearIcons.icon_for(gear),
			"detail": "\n".join(CardStyle.gear_tooltip_lines(gear)) + "\n" + _collect_hint(reason)}
	if not BuildState.cathedral_pending_potions.is_empty():
		var potion: Dictionary = BuildState.cathedral_pending_potions[0]
		var title: String = potion.rarity + " " + POTIONS.ENTRIES[potion.id].name
		var reason := "Make room in your Potion Belt." if BuildState.carried_potions.size() >= BuildState.potion_capacity() else ""
		return {"id": potion.instance_id, "name": title, "potion": potion, "texture": POTION_CARD.icon_texture(potion.id),
			"detail": title + "\n" + POTIONS.description(potion.id, potion.rarity) + "\n" + _collect_hint(reason)}
	var blessing: Dictionary = BuildState.cathedral_pending_blessing
	if not blessing.is_empty():
		return {"id": "blessing", "blessing": blessing, "tier": blessing.block,
			"texture": BLESSING_ICONS.texture_for(blessing), "detail": SERVICE.description(blessing)}
	return {}


func _collect_hint(reason: String) -> String:
	return ("Click to collect." if reason.is_empty() else reason) + " Right-click to destroy."


func _on_slot_pressed() -> void:
	if _revealing or is_instance_valid(_confirmation): return
	var reward := _altar_reward()
	if not reward.is_empty():
		_resolve_reward(reward.id, true, BuildState.phase7.revision, BuildState.next_adventure_action_id())
	elif not selected_item_id.is_empty():
		select_item("")
	elif _dud:
		_dud = false
		_refresh()


func _on_slot_input(event: InputEvent) -> void:
	if _revealing or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		return
	var reward := _altar_reward()
	if reward.has("gear") or reward.has("potion"):
		slot.accept_event()
		_confirm_destroy(reward.id, reward.name)


func _confirm_destroy(id: String, reward_name: String) -> void:
	if not _can_commit() or is_instance_valid(_confirmation): return
	var revision: int = BuildState.phase7.revision
	var action_id: String = BuildState.next_adventure_action_id()
	_open_confirmation("Destroy reward", "Destroy %s?" % reward_name, "Destroy",
		func(): _resolve_reward(id, false, revision, action_id))


func _resolve_reward(id: String, claim: bool, revision: int, action_id: String) -> void:
	if not _can_commit(): return
	var reward := _altar_reward()
	var start := _icon.get_global_rect()
	if not commit_reward.call(id, claim, revision, action_id):
		var dialog := _make_confirmation("Reward unavailable", SaveSystem.last_error, "Close")
		dialog.get_cancel_button().hide()
		dialog.confirmed.connect(close_confirmation, CONNECT_ONE_SHOT)
		dialog.popup_compact()
	_refresh()
	if claim and id == "blessing" and BuildState.cathedral_pending_blessing.is_empty() and not CombatEffectIcons.reduced_motion:
		_fly_blessing(reward.texture, start)


func _fly_blessing(texture: Texture2D, start: Rect2) -> void:
	var flight := CardStyle.make_pixel_icon(texture, Vector2.ZERO)
	flight.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud_host.add_child(flight)
	flight.z_index = 20
	flight.global_position = start.position
	flight.size = start.size
	var target := _buff_row.global_position
	var motion := flight.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(flight, "global_position", target, 0.44)
	motion.parallel().tween_property(flight, "size", Vector2(28, 28), 0.44)
	motion.tween_callback(flight.queue_free)


func _can_commit() -> bool:
	return can_transact.is_valid() and can_transact.call()


func _open_confirmation(title: String, message: String, action_text: String, commit: Callable) -> void:
	var dialog := _make_confirmation(title, message, action_text)
	dialog.confirmed.connect(func():
		if _confirmation != dialog: return
		close_confirmation()
		commit.call())
	dialog.popup_compact()


func _make_confirmation(title: String, message: String, action_text: String) -> ConfirmationDialog:
	_confirmation = CONFIRMATION.new()
	_confirmation.title = title
	_confirmation.dialog_text = message
	_confirmation.ok_button_text = action_text
	var dialog := _confirmation
	dialog.canceled.connect(close_confirmation)
	add_child(dialog)
	return dialog


func close_confirmation() -> void:
	if not is_instance_valid(_confirmation): return
	_confirmation.hide()
	_confirmation.queue_free()
	_confirmation = null
