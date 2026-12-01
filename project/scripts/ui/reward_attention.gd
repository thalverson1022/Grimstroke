extends Panel
## Presentation-only worn-gold cue. One tween runs only while attention is visible.
var _pulse: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = UIColors.TEXT_GOLD
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.shadow_color = Color(UIColors.TEXT_GOLD, 0.8)
	style.shadow_size = 12
	add_theme_stylebox_override("panel", style)
	hide()

func set_attention(active: bool) -> void:
	if visible == active: return
	visible = active
	if _pulse != null:
		_pulse.kill()
		_pulse = null
	modulate.a = 1.0
	if active:
		_pulse = create_tween().set_loops()
		_pulse.tween_property(self, "modulate:a", 0.45, 0.8)
		_pulse.tween_property(self, "modulate:a", 1.0, 0.8)
