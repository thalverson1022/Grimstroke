extends RefCounted
## Native pointer dragging shared by equipment, backpacks, and town services.
## Source returns its current GearItem. The two target callbacks receive the
## same read-only payload and the final receiver must apply the intended action.


static func bind(control: Control, source: Callable = Callable(), accepts: Callable = Callable(), dropped: Callable = Callable(), origin: StringName = &"", finished: Callable = Callable()) -> void:
	var binding := Binding.new()
	binding.control = control
	binding.source = source
	binding.accepts = accepts
	binding.dropped = dropped
	binding.origin = origin
	binding.finished = finished
	control.add_child(binding, false, Node.INTERNAL_MODE_BACK)
	control.set_drag_forwarding(binding.begin_drag, binding.can_drop, binding.drop)


static func is_current(data: Variant) -> bool:
	var binding := Binding.from_payload(data)
	return binding != null and binding.matches(data)


static func cancel_in(viewport: Viewport) -> void:
	if viewport != null and Binding.from_payload(viewport.gui_get_drag_data()) != null:
		Binding.from_payload(viewport.gui_get_drag_data())._canceled = true
		viewport.gui_cancel_drag()


class Binding extends Node:
	const PREVIEW_Z_INDEX := 2000
	const FLOAT_SIZE := Vector2(72, 72)

	var control: Control
	var source: Callable
	var accepts: Callable
	var dropped: Callable
	var origin: StringName
	var finished: Callable
	var _canceled := false
	var _payload: Dictionary = {}
	var _preview: Control
	var _icon: TextureRect
	var _card: Panel
	var _target: Binding
	var _glow: Panel

	static func from_payload(data: Variant) -> Binding:
		if data is Dictionary:
			var binding: Variant = data.get("_source")
			if typeof(binding) == TYPE_OBJECT and is_instance_valid(binding) and binding is Binding:
				return binding
		return null

	func _ready() -> void:
		set_process(false)
		set_process_input(false)

	func begin_drag(_position: Vector2) -> Variant:
		if not source.is_valid() or not control.is_visible_in_tree():
			return null
		var gear: GearItem = source.call()
		if gear == null or (not BuildState.is_test_mode and gear.instance_id.is_empty()):
			return null
		_payload = {
			"item_id": gear.instance_id,
			"revision": BuildState.phase7.revision,
			"run_id": BuildState.phase7.run_id,
			"origin": origin,
			"gear": gear,
			"_source": self,
		}
		_payload.make_read_only()
		_canceled = false
		_preview = Control.new()
		_preview.name = "GearDragPreview"
		_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Match inventory gear-motion overlays above the persistent drawers.
		_preview.z_as_relative = false
		_preview.z_index = PREVIEW_Z_INDEX
		_card = Panel.new()
		_card.name = "GearDragPreviewCard"
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_theme_stylebox_override("panel", CardStyle.make_gear_item_stylebox(gear))
		_preview.add_child(_card)
		_icon = TextureRect.new()
		_icon.name = "GearDragPreviewIcon"
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon.texture = GearIcons.icon_for(gear)
		_card.add_child(_icon)
		_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_icon.offset_left = 8
		_icon.offset_top = 8
		_icon.offset_right = -8
		_icon.offset_bottom = -8
		_position_preview()
		control.set_drag_preview(_preview)
		set_process(true)
		set_process_input(true)
		return _payload

	func matches(data: Dictionary) -> bool:
		if not is_inside_tree() or not control.is_visible_in_tree() or not is_same(_payload, data):
			return false
		if not source.is_valid() or data.revision != BuildState.phase7.revision or data.run_id != BuildState.phase7.run_id:
			return false
		var gear: GearItem = source.call()
		return gear != null and gear == data.gear and gear.instance_id == data.item_id

	func _accepts_payload(data: Dictionary) -> bool:
		# Godot identifies the hovered Control from the input event. The
		# forwarded position can come from a different OS cursor position.
		return accepts.is_valid() and dropped.is_valid() and control.is_visible_in_tree() \
			and _is_under_pointer() and bool(accepts.call(data))

	func can_drop(_position: Vector2, data: Variant) -> bool:
		var binding := from_payload(data)
		if binding == null or not binding.matches(data) or not _accepts_payload(data):
			return false
		binding._snap_to(self)
		return true

	func drop(_position: Vector2, data: Variant) -> void:
		var binding := from_payload(data)
		if binding != null and binding.matches(data) and _accepts_payload(data):
			dropped.call(data)

	func _process(_delta: float) -> void:
		if not matches(_payload):
			_canceled = true
			get_viewport().gui_cancel_drag()
			return
		if is_instance_valid(_target) and _target._accepts_payload(_payload):
			_position_preview()
		else:
			_snap_to(null)

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel") and not _payload.is_empty():
			get_viewport().set_input_as_handled()
			_canceled = true
			get_viewport().gui_cancel_drag()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END and not _payload.is_empty():
			var data := _payload
			var success := get_viewport().gui_is_drag_successful()
			var hovered := get_viewport().gui_get_hovered_control()
			var canceled := _canceled
			_clear_drag()
			if finished.is_valid(): finished.call(data, success, canceled, hovered)

	func _exit_tree() -> void:
		if _payload.is_empty():
			return
		var viewport := get_viewport()
		var data := _payload
		# A successful drop can remove its source during the drop callback.
		# Let the viewport finish that drop before canceling an orphaned drag.
		var cancel_if_orphaned := func():
			if is_instance_valid(viewport) and is_same(viewport.gui_get_drag_data(), data):
				viewport.gui_cancel_drag()
		cancel_if_orphaned.call_deferred()
		_clear_drag()

	func _clear_drag() -> void:
		_payload = {}
		_snap_to(null)
		_preview = null
		_icon = null
		_card = null
		set_process(false)
		set_process_input(false)

	func _is_under_pointer() -> bool:
		var hovered := get_viewport().gui_get_hovered_control()
		while hovered != null:
			if hovered == control:
				return true
			if hovered.mouse_filter == Control.MOUSE_FILTER_STOP or hovered.top_level:
				break
			hovered = hovered.get_parent_control()
		return false

	func _snap_to(target: Binding) -> void:
		if is_instance_valid(_target) and _target != target:
			_target._set_glow(false)
		_target = target
		if is_instance_valid(_target):
			_target._set_glow(true)
		_position_preview()

	func _position_preview() -> void:
		if not is_instance_valid(_card):
			return
		if not is_instance_valid(_target):
			_card.size = FLOAT_SIZE
			_card.position = -FLOAT_SIZE * 0.5
			return
		var target_control: Control = _target.control
		var target_transform := target_control.get_global_transform_with_canvas()
		var preview_transform := _preview.get_global_transform_with_canvas().affine_inverse()
		var in_preview := preview_transform * target_transform
		var target_size := target_control.size
		_card.size = in_preview.basis_xform((target_size - Vector2(4, 4)).max(Vector2.ONE)).abs()
		_card.position = in_preview * (target_size * 0.5) - _card.size * 0.5

	func _set_glow(value: bool) -> void:
		if _glow == null and value:
			_glow = Panel.new()
			_glow.name = "GearDropGlow"
			_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.27, 0.59, 0.29, 0.23)
			style.border_color = Color(0.90, 0.88, 0.47)
			style.set_border_width_all(3)
			style.set_corner_radius_all(5)
			style.shadow_color = Color(0.56, 0.88, 0.37, 0.66)
			style.shadow_size = 5
			_glow.add_theme_stylebox_override("panel", style)
			control.add_child(_glow, false, Node.INTERNAL_MODE_BACK)
			_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if is_instance_valid(_glow):
			_glow.visible = value
