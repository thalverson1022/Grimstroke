extends RefCounted

const SERVICE = preload("res://scripts/systems/cathedral_service.gd")
const ICON_SIZE := Vector2(44, 44)
static var _textures := {}

static func flavor(record: Dictionary) -> String:
	var id: String = record.id
	if id.begins_with("inherit:"): return id
	return SERVICE.blessing_family(record)


static func texture_for(record: Dictionary) -> Texture2D:
	var key := flavor(record)
	if key.begins_with("inherit:"): return GearIcons.icon_for(SERVICE.inherited_item(key))
	if _textures.has(key): return _textures[key]
	var path := "res://assets/ui/icons/cathedral_%s.png" % key
	var metadata := ConfigFile.new()
	var texture: Texture2D
	if metadata.load(path + ".import") == OK and FileAccess.file_exists(str(metadata.get_value("remap", "path", ""))):
		texture = load(path)
	else:
		var source := Image.load_from_file(ProjectSettings.globalize_path(path))
		if source != null and not source.is_empty(): texture = ImageTexture.create_from_image(source)
	if texture != null: _textures[key] = texture
	return texture


static func group_key(record: Dictionary) -> String:
	return "%s:%d" % [flavor(record), record.attempts]


static func populate(row: Container, entries: Array) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var groups := {}
	for entry: Dictionary in entries:
		if entry.id == "life": continue
		var key := group_key(entry)
		var detail := SERVICE.description(entry)
		if groups.has(key):
			groups[key].tooltip_text += "\n\n" + detail
			continue
		var icon := CardStyle.make_pixel_icon(texture_for(entry), ICON_SIZE)
		icon.name = key.replace(":", "_")
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.tooltip_text = detail
		row.add_child(icon)
		if entry.attempts > 0:
			var count := Label.new()
			count.name = "FightsRemaining"
			count.text = str(entry.attempts)
			count.mouse_filter = Control.MOUSE_FILTER_IGNORE
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			count.add_theme_font_size_override("font_size", 22)
			count.add_theme_color_override("font_color", Color.WHITE)
			var badge := StyleBoxFlat.new()
			badge.bg_color = Color(0.08, 0.06, 0.04)
			badge.border_color = Color(0.67, 0.51, 0.28)
			badge.set_border_width_all(1)
			count.add_theme_stylebox_override("normal", badge)
			icon.add_child(count)
			count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			count.offset_left = -23
			count.offset_top = -23
			count.offset_right = 0
			count.offset_bottom = 0
		groups[key] = icon
	row.visible = row.get_child_count() > 0
