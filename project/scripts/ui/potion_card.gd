extends RefCounted
## Card presentation for the shared catalog; pricing, ownership and effects are separate.
const CATALOG = preload("res://scripts/systems/potion_catalog.gd")
const ENTRIES = CATALOG.ENTRIES
const RARITY_COLORS := {
	"Basic": UIColors.TIER_BASIC,
	"Master": UIColors.TIER_MASTER,
	"Epic": UIColors.TIER_EPIC,
	"Legendary": UIColors.TIER_LEGENDARY,
}
static var _textures: Dictionary = {}

static func icon_path(id: String) -> String:
	return "res://assets/ui/potions/" + id + ".png" if ENTRIES.has(id) else ""

static func icon_texture(id: String) -> Texture2D:
	if not ENTRIES.has(id): return null
	if _textures.has(id): return _textures[id]
	# Raw-image loading also works before the editor imports newly supplied art.
	var image := Image.load_from_file(ProjectSettings.globalize_path(icon_path(id)))
	if image == null or image.is_empty(): return null
	var texture := ImageTexture.create_from_image(image)
	_textures[id] = texture
	return texture

static func make_card(id: String, rarity: String) -> Button:
	if not ENTRIES.has(id) or rarity not in ENTRIES[id].rarities: return null
	var card := Button.new()
	card.custom_minimum_size = Vector2(112, 112)
	card.tooltip_text = ENTRIES[id].name + " — " + rarity
	card.tooltip_text += "\n" + CATALOG.description(id, rarity)
	style_card_rarity(card, rarity)
	CardStyle.add_shop_slot_bevel(card)
	var icon := TextureRect.new()
	icon.name = "PotionIcon"
	icon.texture = icon_texture(id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 8
	icon.offset_top = 8
	icon.offset_right = -8
	icon.offset_bottom = -8
	return card


static func style_card_rarity(card: Button, rarity: String) -> void:
	var fill: Color = RARITY_COLORS.get(rarity, UIColors.PANEL_DEEP)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		# Availability is conveyed by the tooltip; keep the catalog rarity visible.
		var style := CardStyle.make_slot_stylebox(fill, UIColors.SLOT_BORDER, 2, "normal" if state == "disabled" else state)
		style.bg_color = fill
		card.add_theme_stylebox_override(state, style)
