extends VBoxContainer
## Selection preview only; no gear transfer or modification transaction.
var artwork: Texture2D
var selected_item: GearItem
var slot: Button
var picker: PanelContainer
var _picker_list: VBoxContainer
var _choices: Array[GearItem] = []
var _icon: TextureRect
var _caption: Label

func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(440, 294)
	add_child(stage)
	var art := TextureRect.new()
	art.texture = artwork
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot = Button.new()
	slot.name = "ForgeGearSlot"
	stage.add_child(slot)
	slot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	slot.offset_left = -44
	slot.offset_right = 44
	slot.offset_top = -44
	slot.offset_bottom = 44
	slot.pressed.connect(_open_picker)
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
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 18)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_caption)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	add_child(actions)
	for action in ["Reroll", "Forge Upgrade"]:
		var button := Button.new()
		button.name = action.replace(" ", "") + "Button"
		button.text = action
		button.custom_minimum_size.y = 38
		button.disabled = true
		button.tooltip_text = "Coming soon. " + ("Reroll one stat slot; repeated rerolls cost more." if action == "Reroll" else "Upgrade a stat once, then permanently lock this item against further Forge changes.")
		actions.add_child(button)
	var availability := Label.new()
	availability.text = "Not yet available."
	availability.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	availability.add_theme_font_size_override("font_size", 16)
	add_child(availability)
	picker = PanelContainer.new()
	picker.name = "ForgeGearPicker"
	stage.add_child(picker)
	picker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	picker.offset_left = -150
	picker.offset_right = 150
	picker.offset_top = -110
	picker.offset_bottom = 110
	picker.add_theme_stylebox_override("panel", CardStyle.make_stylebox())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	picker.add_child(scroll)
	_picker_list = VBoxContainer.new()
	_picker_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_picker_list)
	picker.hide()
	BuildState.build_changed.connect(_refresh)
	_refresh()

func _owned_items() -> Array[GearItem]:
	var result: Array[GearItem] = []
	for field in Phase7AdventureState.EQUIPMENT:
		var item: GearItem = BuildState.get(field)
		if item != null: result.append(item)
	for item in BuildState.inventory:
		if item != null: result.append(item)
	return result

func _open_picker() -> void:
	_choices = _owned_items()
	for child in _picker_list.get_children():
		_picker_list.remove_child(child)
		child.queue_free()
	_picker_button("Clear slot", 0)
	for index in _choices.size():
		_picker_button(_choices[index].display_name, index + 1)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(func(): picker.hide(); slot.grab_focus())
	_picker_list.add_child(cancel)
	picker.show()
	_picker_list.get_child(0).grab_focus()

func _picker_button(label: String, id: int) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 38
	button.clip_text = true
	button.tooltip_text = label
	button.pressed.connect(_select.bind(id))
	_picker_list.add_child(button)

func _unhandled_input(event: InputEvent) -> void:
	if picker.visible and event.is_action_pressed("ui_cancel"):
		picker.hide()
		slot.grab_focus()
		get_viewport().set_input_as_handled()

func _select(id: int) -> void:
	selected_item = _choices[id - 1] if id > 0 and id <= _choices.size() else null
	picker.hide()
	slot.grab_focus()
	_refresh()

func _refresh() -> void:
	if selected_item != null and not _owned_items().has(selected_item): selected_item = null
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		slot.add_theme_stylebox_override(state, CardStyle.make_gear_item_stylebox(selected_item, false, state))
	_icon.texture = GearIcons.icon_for(selected_item) if selected_item != null else null
	slot.text = "+" if selected_item == null else ""
	slot.tooltip_text = "Choose gear" if selected_item == null else "\n".join(CardStyle.gear_tooltip_lines(selected_item))
	_caption.text = "Choose a piece of gear" if selected_item == null else selected_item.display_name
