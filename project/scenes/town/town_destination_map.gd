extends Control
## Ponesville signs and travel targets in the source artwork's coordinates.
const ROAD_VIEW := preload("res://scripts/ui/mountain_road_preview.gd")
const SIGN_ICON_PATH := "res://assets/ui/icons/town_destination_signs.png"
const ICON_SIZE := 16
const ARRIVAL_POINTS := {
	"Tavern": Vector2(0.6075, 0.6804),
	"Shop": Vector2(0.1550, 0.6603),
	"Blacksmith": Vector2(0.4880, 0.6662),
	"Alchemist": Vector2(0.3145, 0.6831),
	"Cathedral": Vector2(0.7670, 0.4834),
	"Weapon Master": Vector2(0.4130, 0.6737),
	"Road": Vector2(0.4640, 0.3303),
}
# Each point marks the roof or hillside where the sign's pointer ends.
const SIGN_POINTS := {
	"Shop": Vector2(0.190, 0.510),
	"Alchemist": Vector2(0.328, 0.572),
	"Weapon Master": Vector2(0.428, 0.615),
	"Blacksmith": Vector2(0.510, 0.551),
	"Tavern": Vector2(0.636, 0.521),
	"Cathedral": Vector2(0.819, 0.435),
	"Road": Vector2(0.464, 0.337),
}
const BRASS := Color("#8a6741")
const PEAK_BRASS := Color("#b3874d")
const BRIGHT_BRASS := Color("#e5ba75")
const CLOSED_BRASS := Color("#645e56")
const POINTER_HEIGHT := 7.0

signal destination_pressed(destination: String)

var _buttons: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_position_signs)


func configure(destinations: Array, titles: Dictionary) -> void:
	var icon_sheet := GameIcons.load_texture(SIGN_ICON_PATH)
	var sign_font := FontVariation.new()
	sign_font.base_font = CardStyle.DATA_FONT
	sign_font.variation_embolden = 0.5
	for destination: String in destinations:
		var peak := destination == "Road"
		var button := Button.new()
		button.name = destination.replace(" ", "") + "Destination"
		button.text = titles[destination]
		button.accessibility_name = button.text
		button.custom_minimum_size = Vector2(0, 42 if peak else 35)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

		if icon_sheet != null:
			var icon := AtlasTexture.new()
			icon.atlas = icon_sheet
			icon.region = Rect2(SIGN_POINTS.keys().find(destination) * ICON_SIZE, 0, ICON_SIZE, ICON_SIZE)
			icon.filter_clip = true
			button.icon = icon
		button.add_theme_font_override("font", sign_font)
		button.add_theme_font_size_override("font_size", 25 if peak else 20)
		button.add_theme_constant_override("h_separation", 6)
		button.add_theme_color_override("font_color", Color("#f3dfbf"))
		button.add_theme_color_override("font_focus_color", Color("#fff0d2"))
		button.add_theme_color_override("font_hover_color", Color("#fff0d2"))
		button.add_theme_color_override("font_pressed_color", Color("#fff0d2"))
		button.add_theme_color_override("font_disabled_color", Color("#b5aea2"))
		button.add_theme_stylebox_override("normal", _sign_style(Color("#241a14"), PEAK_BRASS if peak else BRASS, peak))
		button.add_theme_stylebox_override("hover", _sign_style(Color("#38261a"), BRIGHT_BRASS, peak))
		button.add_theme_stylebox_override("pressed", _sign_style(Color("#1b120d"), BRIGHT_BRASS, peak))
		button.add_theme_stylebox_override("disabled", _sign_style(Color("#24211e"), CLOSED_BRASS, peak))
		button.add_theme_stylebox_override("focus", _focus_style())
		button.pressed.connect(func(): destination_pressed.emit(destination))
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		button.button_down.connect(queue_redraw)
		button.button_up.connect(queue_redraw)
		add_child(button)
		_buttons[destination] = button
	_position_signs()


func refresh(road_closed: bool) -> void:
	var road: Button = _buttons["Road"]
	road.disabled = road_closed
	road.tooltip_text = "Peak Deeps conquered." if road_closed else ""
	queue_redraw()


func marker_position(destination: String) -> Vector2:
	return ROAD_VIEW.source_point(ARRIVAL_POINTS[destination], size)


func sign_pointer_position(destination: String) -> Vector2:
	return ROAD_VIEW.source_point(SIGN_POINTS[destination], size)


func _position_signs() -> void:
	for destination: String in _buttons:
		var button: Button = _buttons[destination]
		button.size = button.get_combined_minimum_size()
		var tip := sign_pointer_position(destination)
		button.position = (tip - Vector2(button.size.x * 0.5, button.size.y + POINTER_HEIGHT)).round()
	queue_redraw()


func _draw() -> void:
	for destination: String in _buttons:
		var button: Button = _buttons[destination]
		var tip := sign_pointer_position(destination).round()
		var trim := PEAK_BRASS if destination == "Road" else BRASS
		if button.disabled:
			trim = CLOSED_BRASS
		elif button.is_hovered() or button.button_pressed:
			trim = BRIGHT_BRASS
		draw_colored_polygon(PackedVector2Array([
			tip + Vector2(-8, -POINTER_HEIGHT - 1.0), tip + Vector2(8, -POINTER_HEIGHT - 1.0),
			tip + Vector2(0, 2),
		]), Color("#130e0a"))
		draw_colored_polygon(PackedVector2Array([
			tip + Vector2(-6, -POINTER_HEIGHT), tip + Vector2(6, -POINTER_HEIGHT), tip,
		]), trim)
		draw_colored_polygon(PackedVector2Array([
			tip + Vector2(-3, -POINTER_HEIGHT), tip + Vector2(3, -POINTER_HEIGHT), tip + Vector2(0, -3),
		]), Color("#493121") if not button.disabled else Color("#35312c"))


func _sign_style(fill: Color, trim: Color, peak: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = trim
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.set_corner_radius_all(4)
	style.corner_detail = 1
	style.shadow_color = Color("#100c09d9")
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = 14 if peak else 10
	style.content_margin_right = style.content_margin_left
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


func _focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = Color("#d0a56b")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.corner_detail = 1
	return style
