extends Node

const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
## Keyboard containment for the two talent modal implementations.
var modal: Control
var previous_focus: Control
var marked: Control
var details: AcceptDialog
var keyboard_active := false

func _ready() -> void:
	modal = get_parent()
	modal.visibility_changed.connect(_visibility_changed)
	details = AcceptDialog.new()
	details.title = "Talent details"
	details.dialog_autowrap = true
	var close_key := InputEventKey.new()
	close_key.keycode = KEY_ESCAPE
	var close_shortcut := Shortcut.new()
	close_shortcut.events = [close_key]
	details.get_ok_button().shortcut = close_shortcut
	modal.add_child(details)

func _visibility_changed() -> void:
	if modal.visible:
		previous_focus = get_viewport().gui_get_focus_owner()
		_focus_first.call_deferred()
	elif is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()

func controls() -> Array[Control]:
	var result: Array[Control] = []
	for node in modal.find_children("*", "Control", true, false):
		if node is Control and node.is_visible_in_tree() and node.focus_mode == Control.FOCUS_ALL and not (node is BaseButton and node.disabled):
			if node is Button and node.flat and node.get_parent() == modal: continue
			result.append(node)
	var game = get_tree().root.get_node_or_null("GameRoot")
	if game != null and game._drawer_layer != null:
		for control in [game._drawer_layer.stats_button, game._drawer_layer.inventory_button]:
			if control.is_visible_in_tree() and not control.disabled: result.append(control)
		for control in game._settings_menu_layer.find_children("*", "Button", true, false):
			if control.is_visible_in_tree() and not control.disabled: result.append(control)
	return result

func _focus_first() -> void:
	var items := controls()
	if not items.is_empty(): items[0].grab_focus()

func mark(control: Control) -> void:
	if is_instance_valid(marked):
		marked.remove_theme_stylebox_override("focus")
		if marked.has_meta("action_key"): marked.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	marked = control
	if control == null: return
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color.TRANSPARENT
	outline.border_color = UIColors.TEXT_NORMAL
	outline.set_border_width_all(2)
	control.add_theme_stylebox_override("focus", outline)

func _process(_delta: float) -> void:
	if keyboard_active and modal.is_visible_in_tree() and not details.visible:
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and modal.is_ancestor_of(focus) and (not is_instance_valid(marked) or focus != marked):
			mark(focus)

func _input(event: InputEvent) -> void:
	if not modal.is_visible_in_tree() or details.visible: return
	var game = get_tree().root.get_node_or_null("GameRoot")
	if game != null and ((game._settings_menu_layer != null and game._settings_menu_layer._overlay.visible) or game._drawer_layer._native_modal()): return
	var owner_screen = modal.get_parent()
	# An inspection opened from the persistent menu owns keyboard input until
	# dismissed; the mounted talent destination must not trap its Tab key.
	if owner_screen.get("_dismissal_stack") != null:
		var stack: Array = owner_screen.get("_dismissal_stack")
		if not stack.is_empty() and stack.back() != modal and is_instance_valid(stack.back()) and stack.back().visible: return
	if UI_MOTION.active(modal):
		if event is InputEventKey or event is InputEventAction: get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		keyboard_active = false
		mark(null)
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	keyboard_active = true
	var focus := get_viewport().gui_get_focus_owner()
	if event.keycode == KEY_ESCAPE:
		if owner_screen.has_method("dismiss_latest_overlay"): owner_screen.dismiss_latest_overlay()
		elif modal.has_method("close_overlay"): modal.close_overlay()
		else: UI_MOTION.hide(modal)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_TAB:
		var items := controls()
		if items.is_empty(): return
		var index := items.find(focus)
		var next := items[posmod(index + (-1 if event.shift_pressed else 1), items.size())]
		next.grab_focus()
		mark(next)
		get_viewport().set_input_as_handled()
	elif focus != null and modal.is_ancestor_of(focus):
		mark(focus)
		if event.keycode == KEY_F1 and focus is IconTooltipButton:
			details.dialog_text = focus._get_tooltip(Vector2.ZERO)
			details.popup_centered(Vector2i(520, 380))
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_DELETE and str(focus.get_meta("action_key", "")).begins_with("buy:"):
			var view = focus
			while view != null and not view.has_method("transact"): view = view.get_parent()
			if view != null:
				var key: String = focus.get_meta("action_key")
				view.transact("refund", key.trim_prefix("buy:"), key)
			get_viewport().set_input_as_handled()
