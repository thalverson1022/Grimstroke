extends Control
## Deterministic pixel embers and altar light, independent of ritual randomness.

const AMBER := Color(1.0, 0.46, 0.12)
const EMBER := Color(1.0, 0.81, 0.34)

var sprite_rect := Rect2()
var _progress := 0.0
var _accent := AMBER
var _finishing := false
var _smoke := false


func burn(progress: float) -> void:
	_progress = progress
	queue_redraw()


func finish(color: Color, smoke: bool) -> void:
	_accent = color
	_finishing = true
	_smoke = smoke
	burn(0.0)


func _draw() -> void:
	if sprite_rect.size.is_zero_approx(): return
	var center := sprite_rect.get_center()
	var brazier := Vector2(center.x, sprite_rect.position.y - 9.0)
	var pulse := sin(_progress * PI)
	if not _finishing or not _smoke:
		draw_set_transform(brazier, 0.0, Vector2(1.0, 0.55))
		for index in 5:
			var light := _accent
			light.a = pulse * (0.035 + 0.014 * index)
			draw_circle(Vector2.ZERO, 72.0 - 10.0 * index, light)
		draw_set_transform(Vector2.ZERO)
	if _smoke:
		_draw_smoke(center)
	else:
		_draw_embers(center)


func _draw_embers(center: Vector2) -> void:
	for index in 14:
		var age := _progress * 1.6 - float(index % 6) * 0.11
		if age < 0.0 or age >= 1.0: continue
		var spread := float((index * 17) % 29 - 14)
		var x := center.x + spread * (1.25 + age) + sin(age * 9.0 + index) * 4.0
		var y := sprite_rect.end.y - sprite_rect.size.y * (_progress if not _finishing else 0.6) - age * 46.0
		var ember := EMBER if index % 3 == 0 else _accent
		ember.a = minf(age * 7.0, 1.0) * (1.0 - age)
		var size_px := 2.0 if index % 3 == 0 else 3.0
		draw_rect(Rect2(Vector2(roundf(x), roundf(y)), Vector2(size_px, size_px)), ember)


func _draw_smoke(center: Vector2) -> void:
	for index in 7:
		var age := _progress - index * 0.055
		if age <= 0.0: continue
		var drift := float((index * 11) % 15 - 7) * (1.0 + age)
		var point := center + Vector2(drift, -44.0 * age)
		var puff := Color(0.53, 0.48, 0.43, 0.65 * sin(age * PI))
		var size_px := 4.0 + 12.0 * age
		draw_rect(Rect2(point.round() - Vector2.ONE * size_px * 0.5, Vector2.ONE * size_px), puff)
