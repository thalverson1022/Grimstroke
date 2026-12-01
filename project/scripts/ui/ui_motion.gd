class_name UiMotion
extends RefCounted
## Shared pacing for major activities. Gameplay/reward clocks are independent.
const SCREEN := 0.50
const CONTENT := 0.30
const BACKGROUND := 0.50
const DRAWER := 0.30

class InputShield extends Control:
	func _input(event: InputEvent) -> void:
		if is_visible_in_tree() and (event is InputEventKey or event is InputEventAction):
			get_viewport().set_input_as_handled()

static func tween(owner: Node) -> Tween:
	return owner.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

static func active(control: Control) -> bool:
	if not is_instance_valid(control): return false
	var running = control.get_meta("ui_motion_tween") if control.has_meta("ui_motion_tween") else null
	return running != null and is_instance_valid(running) and running.is_running()

static func show(control: Control, done: Callable = Callable()) -> void:
	_visibility(control, true, done)

static func hide(control: Control, done: Callable = Callable()) -> void:
	_visibility(control, false, done)

static func _visibility(control: Control, target: bool, done: Callable) -> void:
	if not control.is_inside_tree():
		control.visible = target
		control.modulate.a = 1.0 if target else 0.0
		if done.is_valid(): done.call()
		return
	if active(control) and bool(control.get_meta("ui_motion_target", true)) == target: return
	if not active(control) and control.visible == target:
		if done.is_valid(): done.call()
		return
	var previous = control.get_meta("ui_motion_tween") if control.has_meta("ui_motion_tween") else null
	if previous != null and is_instance_valid(previous): previous.kill()
	if target and not control.visible: control.modulate.a = 0.0
	control.set_meta("ui_motion_target", target)
	control.show()
	var shield := control.get_node_or_null("UiMotionInputShield") as Control
	if shield == null:
		shield = InputShield.new()
		shield.name = "UiMotionInputShield"
		shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shield.mouse_filter = Control.MOUSE_FILTER_STOP
		shield.z_index = 32
		control.add_child(shield)
	var animation := tween(control)
	control.set_meta("ui_motion_tween", animation)
	animation.tween_property(control, "modulate:a", 1.0 if target else 0.0, CONTENT)
	animation.tween_callback(func():
		control.set_meta("ui_motion_tween", null)
		if not target: control.hide()
		if is_instance_valid(shield):
			# A completion callback can immediately show this same control again.
			# Detach before queuing deletion so that next fade gets its own shield.
			control.remove_child(shield)
			shield.queue_free()
		if done.is_valid(): done.call())

static func swap(outgoing: Control, incoming: Control, done: Callable = Callable()) -> void:
	hide(outgoing, func(): show(incoming, done))


static func target_open(control: Control) -> bool:
	return bool(control.get_meta("ui_motion_target", control.visible))

## A suspended activity is hidden immediately; callers explicitly restore it.
static func settle_visibility(control: Control, target: bool) -> void:
	var animation = control.get_meta("ui_motion_tween") if control.has_meta("ui_motion_tween") else null
	if animation != null and is_instance_valid(animation): animation.kill()
	control.set_meta("ui_motion_tween", null)
	control.set_meta("ui_motion_target", target)
	control.visible = target
	control.modulate.a = 1.0 if target else 0.0
	var shield := control.get_node_or_null("UiMotionInputShield")
	if shield != null:
		control.remove_child(shield)
		shield.queue_free()
