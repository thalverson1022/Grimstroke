extends RefCounted

const HEALTH_BAR_HEIGHT := 18.0
const HEALTH_BAR_INSET := 3.0


class HealthBarDepthOverlay:
	extends Control

	var source_bar: ProgressBar

	func bind(bar: ProgressBar) -> void:
		source_bar = bar
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if source_bar != null and not source_bar.value_changed.is_connected(_on_bar_value_changed):
			source_bar.value_changed.connect(_on_bar_value_changed)

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		if source_bar == null:
			return
		var track_rect := Rect2(Vector2.ZERO, size)
		var inner_rect := track_rect.grow(-HEALTH_BAR_INSET)
		if inner_rect.size.x <= 0.0 or inner_rect.size.y <= 0.0:
			return
		var ratio := 0.0
		if source_bar.max_value > source_bar.min_value:
			ratio = clampf(
				(float(source_bar.value) - float(source_bar.min_value))
				/ (float(source_bar.max_value) - float(source_bar.min_value)),
				0.0,
				1.0
			)
		var fill_width := inner_rect.size.x * ratio
		draw_rect(Rect2(inner_rect.position, Vector2(inner_rect.size.x, 1.0)), UIColors.PANEL_EDGE_LIGHT, true)
		draw_rect(
			Rect2(Vector2(inner_rect.position.x, inner_rect.end.y - 2.0), Vector2(inner_rect.size.x, 2.0)),
			UIColors.HEALTH_BAR_TRACK_INNER,
			true
		)
		if fill_width <= 0.0:
			return
		var fill_rect := Rect2(inner_rect.position, Vector2(fill_width, inner_rect.size.y))
		draw_rect(Rect2(fill_rect.position, Vector2(fill_rect.size.x, 3.0)), UIColors.HEALTH_BAR_SHEEN, true)
		draw_rect(
			Rect2(Vector2(fill_rect.position.x, fill_rect.end.y - 3.0), Vector2(fill_rect.size.x, 3.0)),
			UIColors.HEALTH_BAR_FILL_SHADOW,
			true
		)
		if fill_width >= 8.0:
			draw_line(
				Vector2(fill_rect.end.x - 1.0, fill_rect.position.y + 2.0),
				Vector2(fill_rect.end.x - 1.0, fill_rect.end.y - 2.0),
				UIColors.HEALTH_BAR_FILL_LIGHT,
				1.0
			)

	func _on_bar_value_changed(_value: float) -> void:
		queue_redraw()


static func create() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = "EnemyHealthBar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, HEALTH_BAR_HEIGHT)
	bar.clip_contents = true
	var bar_background := StyleBoxFlat.new()
	bar_background.bg_color = UIColors.HEALTH_BAR_TRACK
	bar_background.border_color = UIColors.HEALTH_BAR_TRACK_BORDER
	bar_background.set_border_width_all(2)
	bar_background.border_width_top = 1
	bar_background.border_width_left = 1
	bar_background.border_width_right = 3
	bar_background.border_width_bottom = 4
	bar_background.border_blend = true
	bar_background.set_corner_radius_all(6)
	bar_background.shadow_color = UIColors.PANEL_DROP_SHADOW
	bar_background.shadow_size = 4
	bar_background.shadow_offset = Vector2(0, 2)
	bar.add_theme_stylebox_override("background", bar_background)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = UIColors.HEALTH_BAR_FILL
	bar_fill.border_color = UIColors.HEALTH_BAR_FILL_SHADOW
	bar_fill.border_width_top = 1
	bar_fill.border_width_left = 1
	bar_fill.border_width_right = 2
	bar_fill.border_width_bottom = 3
	bar_fill.border_blend = true
	bar_fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", bar_fill)
	var bar_depth_overlay := HealthBarDepthOverlay.new()
	bar_depth_overlay.name = "HealthBarDepthOverlay"
	bar_depth_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar_depth_overlay.bind(bar)
	bar.add_child(bar_depth_overlay)
	return bar
