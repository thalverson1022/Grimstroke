extends RefCounted

const SERVICE = preload("res://scripts/systems/cathedral_service.gd")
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


static func populate(row: Container, entries: Array) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var groups := {}
	for entry: Dictionary in entries:
		if entry.id == "life": continue
		var key := flavor(entry)
		var detail := SERVICE.description(entry)
		if groups.has(key):
			groups[key].tooltip_text += "\n\n" + detail
			continue
		var icon := CardStyle.make_pixel_icon(texture_for(entry), Vector2(28, 28))
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.tooltip_text = detail
		row.add_child(icon)
		groups[key] = icon
	row.visible = row.get_child_count() > 0
