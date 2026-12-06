extends Control

const DURATION := 1.52
const SPARK := Color("#e0a4ff")
const AMBER := Color("#ffd38f")
const VIOLET := Color("#b98cff")

var _origin_uv: Vector2
var _targets: Array[TextureRect]
var _labels: Array[Label]
var _final_values: Array[String] = []
var _min_widths: Array[float] = []
var _pieces: Array[TextureRect] = []
var _windup := 0.0
var _travel := 0.0
var _charge := 0.0


func start(texture: Texture2D, tint: ShaderMaterial, origin_uv: Vector2,
		targets: Array[TextureRect], labels: Array[Label]) -> void:
	name = "PumacornDefenseReveal"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 121
	_origin_uv = origin_uv
	_targets = targets
	_labels = labels
	var half := texture.get_width() * 0.5
	for i in 2:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(i * half, 0.0, half, texture.get_height())
		var piece := TextureRect.new()
		piece.texture = atlas
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.material = tint
		piece.size = Vector2(16, 32)
		piece.pivot_offset = piece.size * 0.5
		add_child(piece)
		_pieces.append(piece)
		var label := labels[i]
		_final_values.append(label.text)
		_min_widths.append(label.custom_minimum_size.x)
		label.custom_minimum_size.x = maxf(label.size.x, label.get_combined_minimum_size().x)
	_set_count(0.0)
	_update_pieces()
	var reveal := create_tween()
	reveal.tween_method(_set_windup, 0.0, 1.0, 0.22)
	reveal.tween_method(_set_travel, 0.0, 1.0, 0.57).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	reveal.tween_method(_set_count, 0.0, 1.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal.tween_callback(_finish)


func _set_windup(value: float) -> void:
	_windup = value
	_update_pieces()


func _set_travel(value: float) -> void:
	_travel = value
	_update_pieces()


func _set_count(value: float) -> void:
	_charge = value
	for i in 2:
		var ending := _final_values[i]
		_labels[i].text = str(roundi(float(ending.trim_suffix("%")) * value)) + ("%" if i == 1 else "")
	queue_redraw()


func _finish() -> void:
	for i in 2:
		_labels[i].text = _final_values[i]
		_labels[i].custom_minimum_size.x = _min_widths[i]
	queue_free()


func _destination(index: int) -> Vector2:
	return get_global_transform().affine_inverse() * _targets[index].get_global_rect().get_center()


func _flight_position(index: int, progress: float) -> Vector2:
	var direction := -1.0 if index == 0 else 1.0
	var origin := size * _origin_uv + Vector2(direction * lerpf(8.0, 17.0, _windup), 0.0)
	var target := _destination(index)
	var sweep := origin.lerp(target, 0.5) + Vector2(direction * 50.0, 60.0)
	return origin.bezier_interpolate(sweep, target + Vector2(direction * 22.0, 40.0), target, progress)


func _update_pieces() -> void:
	for i in 2:
		_pieces[i].position = _flight_position(i, _travel) - _pieces[i].size * 0.5
		_pieces[i].rotation = sin(PI * _travel) * (-0.8 if i == 0 else 0.8)
		_pieces[i].modulate.a = 1.0 - smoothstep(0.86, 1.0, _travel)
	queue_redraw()


func _draw() -> void:
	if _pieces.size() != 2: return
	if _travel == 0.0:
		var center := size * _origin_uv
		draw_arc(center, lerpf(12.0, 31.0, _windup), 0.0, TAU, 28, Color(SPARK, 0.78 * (1.0 - _windup)), 2.0, true)
	elif _travel < 1.0:
		for i in 2:
			var trail_color := AMBER if i == 0 else VIOLET
			for j in 7:
				var tail_progress := maxf(0.0, _travel - (j + 1) * 0.035)
				draw_circle(_flight_position(i, tail_progress), lerpf(4.0, 1.0, float(j) / 6.0),
					Color(trail_color, 0.75 - j * 0.10), true, -1.0, true)
	else:
		for i in 2:
			var impact_color := AMBER if i == 0 else VIOLET
			var center := _destination(i)
			var radius := lerpf(9.0, 38.0, _charge)
			draw_arc(center, radius, 0.0, TAU, 32, Color(impact_color, 0.88 * (1.0 - _charge)), 2.0, true)
			for ray in 6:
				var direction := Vector2.from_angle(ray * TAU / 6.0)
				draw_line(center + direction * radius, center + direction * (radius + 7.0),
					Color(impact_color, 0.75 * (1.0 - _charge)), 2.0, true)
