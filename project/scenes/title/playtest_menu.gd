extends Control

signal start_pressed(bracket: String, primary: String)
signal back_pressed

const BUILDS = preload("res://scripts/systems/playtest_build_catalog.gd")
const BACKGROUND := "res://assets/backgrounds/main_menu.jpg"

var _bracket := "early"
var _primary := ""
var _bracket_buttons := ButtonGroup.new()
var _build_group := ButtonGroup.new()
var _build_buttons: Dictionary = {}
var _build_details: Label
var _start: Button
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := TextureRect.new()
	if ResourceLoader.exists(BACKGROUND): background.texture = load(BACKGROUND)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var scrim := ColorRect.new()
	scrim.color = UIColors.SCRIM_SOFT
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	card.name = "PlaytestCard"
	card.custom_minimum_size.x = 670
	card.add_theme_stylebox_override("panel", CardStyle.make_stylebox(26))
	center.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	card.add_child(content)

	var title := Label.new()
	title.text = "Test Mode"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"TitleHeading"
	title.add_theme_font_size_override("font_size", 42)
	content.add_child(title)
	var description := Label.new()
	description.text = "Choose a build to start in Ponesville with contracts unlocked.\nTest sessions end when you return to the title."
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(description)

	var brackets := HBoxContainer.new()
	brackets.add_theme_constant_override("separation", 8)
	content.add_child(brackets)
	for bracket: String in BUILDS.BRACKETS:
		var button := _choice(BUILDS.BRACKETS[bracket], _bracket_buttons)
		button.name = "Bracket_" + bracket
		button.button_pressed = bracket == _bracket
		button.pressed.connect(_select_bracket.bind(bracket))
		brackets.add_child(button)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	_build_group.allow_unpress = true
	for primary: String in BUILDS.PRIMARIES:
		var button := _choice(BUILDS.PRIMARIES[primary], _build_group)
		button.name = "Build_" + primary
		button.custom_minimum_size.y = 54
		button.add_theme_font_size_override("font_size", 24)
		button.pressed.connect(_select_build.bind(primary))
		grid.add_child(button)
		_build_buttons[primary] = button

	_build_details = Label.new()
	_build_details.name = "SelectedBuildDetails"
	_build_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_build_details)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.hide()
	content.add_child(_status)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	var back := Button.new()
	back.name = "BackButton"
	back.text = "Back"
	back.custom_minimum_size.x = 140
	back.pressed.connect(func(): back_pressed.emit())
	actions.add_child(back)
	_start = Button.new()
	_start.name = "StartTestButton"
	_start.text = "Start Test"
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start.pressed.connect(func(): start_pressed.emit(_bracket, _primary))
	actions.add_child(_start)
	_select_bracket(_bracket)


func preparation_presentation_ready() -> void:
	var selected := _bracket_buttons.get_pressed_button()
	if selected != null: selected.grab_focus()


func _choice(label: String, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.text = label
	button.toggle_mode = true
	button.button_group = group
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _select_bracket(bracket: String) -> void:
	_bracket = bracket
	_primary = ""
	_start.disabled = true
	_build_details.text = "Select a subclass"
	_status.hide()
	for primary: String in _build_buttons:
		var button: Button = _build_buttons[primary]
		var details := BUILDS.build_label(bracket, primary)
		button.set_pressed_no_signal(false)
		button.disabled = details.is_empty()
		button.tooltip_text = "Build unavailable" if details.is_empty() else details


func _select_build(primary: String) -> void:
	var button: Button = _build_buttons[primary]
	_primary = primary if button.button_pressed else ""
	_start.disabled = _primary.is_empty()
	_build_details.text = "Select a subclass" if _primary.is_empty() else button.tooltip_text
	_status.hide()


func show_error(message: String) -> void:
	_status.text = message
	_status.show()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_pressed.emit()
