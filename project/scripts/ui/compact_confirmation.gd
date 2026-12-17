extends ConfirmationDialog
## Shared native confirmation presentation. Pointer users start without an
## unsolicited focus outline; Tab/arrow navigation retains normal focus cues.
func _ready() -> void:
	var accept := get_ok_button()
	var cancel := get_cancel_button()
	if accept.get_index() > cancel.get_index():
		accept.get_parent().move_child(accept, cancel.get_index())
	get_label().custom_minimum_size.x = 360
	get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about_to_popup.connect(func(): _release_initial_focus.call_deferred())
	for button in [get_ok_button(), get_cancel_button()]:
		var release_pointer_focus := func():
			if is_instance_valid(button) and button.is_inside_tree(): button.release_focus()
		button.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and not event.pressed: release_pointer_focus.call_deferred())

func _release_initial_focus() -> void:
	var focused := gui_get_focus_owner()
	if focused != null: focused.release_focus()

func popup_compact() -> void:
	size = Vector2i.ZERO
	popup_centered(Vector2i(430, 0))
