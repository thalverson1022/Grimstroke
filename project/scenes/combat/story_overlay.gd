extends Control

const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
## Shared Ponesville narrative: Adventure presents it before the town menu;
## legacy Test Mode retains its original pre-Tavern modal presentation.
## Proceed is the only dismissal action.

signal proceed_pressed

const FLOW_TEXT := preload("res://scripts/ui/adventure_flow_text.gd")
const INTRO_STORY_TEXT := "You find yourself in the shadow of the Dahm Henge Mountain. The highest peak, Peak Deeps is shrouded in darkness. You have heard tail of the secrets that lie there but know of none who had tried their hand at uncovering those hidden treasures and returned to tell the tale."
const TAVERN_BACKGROUND_TINT := UIColors.SCRIM_SOFT
const STORY_BACKGROUND_TEXTURE := preload("res://assets/backgrounds/Ponesville.jpg")

var narrative_text := INTRO_STORY_TEXT
var action_text := FLOW_TEXT.ACTION_PROCEED
var use_parent_background := false
var parent_story_top := 0.0
var _proceed_button: Button
var _error_label: Label
var _story_content: VBoxContainer
var _story_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var panel: PanelContainer
	if use_parent_background:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.anchor_top = parent_story_top
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)
		panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		center.add_child(panel)
	else:
		panel = CardStyle.build_modal_panel(self, false)
		var style := CardStyle.make_stylebox(24)
		style.bg_color = UIColors.PANEL_DEEP
		style.set_border_width_all(3)
		panel.add_theme_stylebox_override("panel", style)

		var background := TextureRect.new()
		background.texture = STORY_BACKGROUND_TEXTURE
		background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.add_child(background)

		var background_tint := ColorRect.new()
		background_tint.color = TAVERN_BACKGROUND_TINT
		background_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.add_child(background_tint)

	var content := VBoxContainer.new()
	_story_content = content
	content.custom_minimum_size = Vector2(900, 0 if use_parent_background and parent_story_top > 0.0 else 420)
	content.add_theme_constant_override("separation", 24)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(content)

	_story_label = Label.new()
	_story_label.name = "StoryLabel"
	_story_label.text = narrative_text
	_story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_label.custom_minimum_size = Vector2(820, 0)
	if use_parent_background:
		_story_label.custom_minimum_size.x = 0
		_story_label.add_theme_font_size_override("font_size", 26)
		if parent_story_top > 0.0:
			_story_label.add_theme_color_override("font_outline_color", Color("#16120f"))
			_story_label.add_theme_constant_override("outline_size", 7)

	content.add_child(_story_label)

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(button_row)

	_proceed_button = Button.new()
	var proceed_button := _proceed_button
	proceed_button.name = "StoryProceedButton"
	proceed_button.text = action_text
	proceed_button.pressed.connect(_on_proceed_pressed)
	button_row.add_child(proceed_button)
	_error_label = Label.new()
	_error_label.name = "IntroductionSaveError"
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	content.add_child(_error_label)
	_error_label.hide()
	if use_parent_background:
		resized.connect(_fit_parent_story)
		_fit_parent_story()



func _on_proceed_pressed() -> void:
	if not use_parent_background: UI_MOTION.hide(self)
	proceed_pressed.emit()


func show_save_error(message: String) -> void:
	_error_label.show()
	_error_label.text = message
	_proceed_button.text = "Retry " + action_text
	_proceed_button.grab_focus()


func _fit_parent_story() -> void:
	_story_content.custom_minimum_size.x = minf(1200.0, maxf(0.0, size.x - 96.0))


func clear_save_error() -> void:
	_error_label.hide()
	_error_label.text = ""
	_proceed_button.text = action_text
