extends Control
## Save errors are ordinary in-tree UI, so native close needs no dialog teardown.
signal dismissed
var message := ""

func _ready() -> void:
	name = "AdventureSaveNotice"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 4095
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = UIColors.SCRIM_STRONG
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(430,0)
	panel.add_theme_stylebox_override("panel",CardStyle.make_stylebox(20))
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",16)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "Adventure save"
	title.theme_type_variation = &"PanelHeader"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	var text := Label.new()
	text.name = "SaveNoticeMessage"
	text.text = message
	text.custom_minimum_size.x = 390
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_override("font",CardStyle.DATA_FONT)
	text.add_theme_font_size_override("font_size",22)
	stack.add_child(text)
	var button := Button.new()
	button.name = "SaveNoticeOK"
	button.text = "OK"
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func(): dismissed.emit())
	stack.add_child(button)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey or event is InputEventAction:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"): dismissed.emit()
		get_viewport().set_input_as_handled()
