extends RefCounted
## Show the same details as mouse hover when inspecting a control with the keyboard.

static func bind_text(owner: Control) -> void:
	owner.focus_mode = Control.FOCUS_ALL
	bind(owner, func() -> Control:
		var lines := owner.tooltip_text.split("\n", true, 1)
		return CardStyle.build_text_tooltip(owner, lines[1] if lines.size() > 1 else "", lines[0])
	)


static func bind(owner: Control, build_tooltip: Callable) -> void:
	owner.focus_entered.connect(func() -> void:
		if owner.get_global_rect().has_point(owner.get_global_mouse_position()): return
		var tip := build_tooltip.call() as Control
		tip.name = "KeyboardTooltip"
		tip.set_as_top_level(true)
		tip.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
		tip.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		owner.add_child(tip)
		var bounds := owner.get_viewport_rect().grow(-8.0)
		var anchor := owner.get_global_rect()
		tip.size = tip.get_combined_minimum_size()
		var x := clampf(anchor.get_center().x - tip.size.x * 0.5, bounds.position.x, maxf(bounds.position.x, bounds.end.x - tip.size.x))
		var y := anchor.end.y + 8.0
		if y + tip.size.y > bounds.end.y:
			y = maxf(bounds.position.y, anchor.position.y - tip.size.y - 8.0)
		tip.global_position = Vector2(x, y)
	)
	owner.focus_exited.connect(_hide.bind(owner))
	owner.mouse_entered.connect(_hide.bind(owner))
	owner.visibility_changed.connect(func() -> void:
		if not owner.is_visible_in_tree(): _hide(owner)
	)


static func _hide(owner: Control) -> void:
	var tip := owner.get_node_or_null("KeyboardTooltip")
	if tip != null:
		owner.remove_child(tip)
		tip.queue_free()
