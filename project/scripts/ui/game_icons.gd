class_name GameIcons
extends RefCounted
## Presentation-only lookup. Stable IDs never imply content is playable.
const DATA = preload("res://scripts/ui/assigned_icon_data.gd")

static func icon_for(entity_id: String, fallback: Texture2D = null) -> Texture2D:
	var source: String = DATA.BUFF_SOURCES.get(entity_id, entity_id)
	return DATA.TEXTURES.get(source, fallback)


static func load_texture(path: String) -> Texture2D:
	# A source checkout may have the import record before the generated texture.
	# Exports use the packed resource when the source image is absent.
	var import_path := path + ".import"
	var config := ConfigFile.new()
	var import_ready := true
	if FileAccess.file_exists(import_path) and config.load(import_path) == OK:
		var remap := String(config.get_value("remap", "path", ""))
		import_ready = remap.is_empty() or FileAccess.file_exists(remap)
	if import_ready and ResourceLoader.exists(path):
		var texture := load(path) as Texture2D
		if texture != null: return texture
	if FileAccess.file_exists(path):
		var source := Image.load_from_file(ProjectSettings.globalize_path(path))
		if source != null and not source.is_empty():
			return ImageTexture.create_from_image(source)
	return null
