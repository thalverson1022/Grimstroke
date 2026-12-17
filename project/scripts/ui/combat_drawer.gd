extends PanelContainer

const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
## Overlay drawer: content never participates in the combat container layout.
signal opened
signal closed
var persistent_layout := false
var fixed_open := false
var panel_width := 350.0
var fit_content_height := false
var center_vertically := false
var is_open := false
var right_side := false
var _tween: Tween
var _opener: Control
var _content: Control
var _body: VBoxContainer

func _ready() -> void:
	z_index = 300
	visible = false
	add_theme_stylebox_override("panel", CardStyle.make_stylebox(12))
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	add_child(_body)
	resized.connect(_fit)
	get_parent().resized.connect(_fit)
	_fit()

func configure(title: String, content: Control, from_right: bool, opener: Control) -> void:
	_content = content
	right_side = from_right
	_opener = opener
	var row := HBoxContainer.new()
	if not persistent_layout: _body.add_child(row)
	else: row.hide()
	var heading := Label.new()
	heading.text = title
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	heading.theme_type_variation = &"PanelHeader"
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", CardStyle.ACCENT_COLOR)
	row.add_child(heading)
	var back := Button.new()
	back.name = "CloseDrawerButton"
	back.text = "Close"
	back.pressed.connect(close_drawer)
	row.add_child(back)
	if persistent_layout: row.free()
	var scroll := ScrollContainer.new()
	scroll.name = "DrawerContentScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	_fit()

func _fit() -> void:
	var viewport_size := get_parent_control().size
	var width := panel_width if persistent_layout else clampf(viewport_size.x * 0.28, 350, 390)
	var height := maxf(0, viewport_size.y - (104 if persistent_layout else 96))
	if fit_content_height and is_instance_valid(_content):
		height = minf(height, _content.get_combined_minimum_size().y + get_theme_stylebox("panel").get_minimum_size().y)
	size = Vector2(width, height)
	position.y = (viewport_size.y - size.y) * 0.5 if center_vertically else (88.0 if persistent_layout else 96.0)
	if _tween == null or not _tween.is_running():
		position.x = viewport_size.x - width - (32 if persistent_layout else 0) if right_side else (32.0 if persistent_layout else 0.0)
	if is_instance_valid(_content) and not fit_content_height:
		_content.custom_minimum_size.y = maxf(120, size.y - (24 if persistent_layout else 66))

func toggle() -> void:
	if is_open: close_drawer()
	else: open_drawer()

func open_drawer() -> void:
	if is_open: return
	if _tween: _tween.kill()
	var was_visible := visible
	var previous_x := position.x
	is_open = true
	_fit()
	var target := position.x
	if was_visible:
		position.x = previous_x
		var viewport_size := get_parent_control().size
		target = viewport_size.x - size.x - (32 if persistent_layout else 0) if right_side else (32.0 if persistent_layout else 0.0)
	else: position.x = get_parent_control().size.x if right_side else -size.x
	visible = true
	_tween = UI_MOTION.tween(self)
	_tween.tween_property(self, "position:x", target, UI_MOTION.DRAWER)
	opened.emit()

func close_drawer(force: bool = false) -> void:
	if not is_open or (fixed_open and not force): return
	is_open = false
	if _tween: _tween.kill()
	_tween = UI_MOTION.tween(self)
	_tween.tween_property(self, "position:x", get_parent_control().size.x if right_side else -size.x, UI_MOTION.DRAWER)
	_tween.tween_callback(func():
		if not is_open: hide())
	if is_instance_valid(_opener) and _opener.is_visible_in_tree(): _opener.grab_focus()
	closed.emit()
