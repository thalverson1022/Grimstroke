class_name CombatStatusIcons
extends RefCounted

const ICON_SIZE := Vector2(22, 22)
const VALUE_FONT_SIZE := 24
## Numeric warnings need readable foregrounds; blood-red fills and artwork stay unchanged.
const WARNING_TEXT := Color("F28E86")
const ROW_GAP := 6
const CONTROL_MECHANICS := ["slow", "cleanse_threshold", "stun_duration_ms"]
const INACTIVE_TEXT := Color(0.58, 0.58, 0.58)
const HEALTH_ICON := preload("res://assets/combat_ui_icons/enemy_health.png")
static var ARMOR_ICON: Texture2D = GameIcons.icon_for("defense.armor")
static var RESISTANCE_ICON: Texture2D = GameIcons.icon_for("defense.resistance")
static var POISON_ICON: Texture2D = GameIcons.icon_for("status.poison")
static var SHRED_ICON: Texture2D = GameIcons.icon_for("status.shred")
static var INACTIVE_MATERIAL: ShaderMaterial
static var DECAY_ICON: Texture2D = GameIcons.icon_for("status.decay")
static var DEBUFF_ORDER: Array[Texture2D] = [POISON_ICON, SHRED_ICON,
	GameIcons.icon_for("status.penetration"), DECAY_ICON, GameIcons.icon_for("status.potency")]


class IconOnlyChip extends HBoxContainer:
	func _make_custom_tooltip(for_text: String) -> Object:
		var lines := for_text.split("\n", true, 1)
		return CardStyle.build_text_tooltip(self, lines[1] if lines.size() > 1 else "", lines[0])


static func add_icon_label(parent: Container, icon: Texture2D, text: String, color: Color, node_name: String = "", countdown: float = -1.0) -> HBoxContainer:
	var row: HBoxContainer = IconOnlyChip.new() if text.is_empty() else HBoxContainer.new()
	if node_name != "":
		row.name = node_name
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.texture = icon
	icon_rect.custom_minimum_size = ICON_SIZE
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon_rect)
	if text.is_empty():
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		return row
	var timed_defense := icon == GameIcons.icon_for("status.potency") or icon == GameIcons.icon_for("status.penetration")
	if countdown >= 0.0:
		icon_rect.clip_contents = true
		var clock := preload("res://scripts/ui/combat_radial_countdown.gd").new()
		clock.name = "Countdown"
		clock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		clock.progress = countdown
		icon_rect.add_child(clock)

	var label := Label.new()
	label.name = "Text"
	label.text = text
	label.add_theme_font_size_override("font_size", VALUE_FONT_SIZE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	set_chip_activity(row, color, true)
	if timed_defense:
		# Reserve the maximum counter width even while inactive, preventing row movement.
		label.custom_minimum_size.x = label.get_theme_font("font").get_string_size("x100", HORIZONTAL_ALIGNMENT_LEFT, -1, VALUE_FONT_SIZE).x
	return row


static func set_chip_activity(chip: HBoxContainer, color: Color, active: bool) -> void:
	var label := chip.get_node_or_null("Text") as Label
	if label != null:
		var foreground := (WARNING_TEXT if color == UIColors.TEXT_WARNING else color) if active else INACTIVE_TEXT
		if label.get_theme_color("font_color") != foreground:
			label.add_theme_color_override("font_color", foreground)
	if not active and INACTIVE_MATERIAL == null:
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; void fragment() { vec4 c = texture(TEXTURE, UV) * COLOR; float grey = dot(c.rgb, vec3(0.299, 0.587, 0.114)); COLOR = vec4(vec3(grey * 0.6), c.a); }"
		INACTIVE_MATERIAL = ShaderMaterial.new()
		INACTIVE_MATERIAL.shader = shader
	var art := chip.get_node("Icon") as TextureRect
	art.material = null if active else INACTIVE_MATERIAL


static func interrupt_counter(repeat_count: int, strength: int) -> String:
	return "%d/%d:%d" % [repeat_count if strength > 0 else 0, CombatResolver.INTERRUPT_REPEAT_THRESHOLD, strength]


static func interrupt_tooltip(strength: int) -> String:
	return "Casting a skill %d times in a row disables that skill for %d casts" % [CombatResolver.INTERRUPT_REPEAT_THRESHOLD, strength]


static func armor_tooltip(armor: int) -> String:
	var reduction := (1.0 - DamageCalculator.physical_mitigation_multiplier(armor)) * 100.0
	if armor < 0:
		return "Increases physical damage by %.1f%%" % absf(reduction)
	return "Reduces physical damage by %.1f%%" % reduction


static func resistance_tooltip(resistance: float) -> String:
	var reduction := (1.0 - DamageCalculator.magical_mitigation_multiplier(resistance)) * 100.0
	return "Reduces elemental damage by %.1f%%" % reduction


static func update_status_chip(chip: HBoxContainer, text: String, color: Color) -> void:
	chip.get_node("Text").text = text
	set_chip_activity(chip, color, text not in ["x0", "0/0", interrupt_counter(0, 0)])


static func add_timed_defense_chips(model, add_chip: Callable) -> void:
	for id in ["status.penetration", "status.potency"]:
		var count: int = model.units(id) if model != null else 0
		var progress := -1.0
		var tooltip := "Potency: each stack reduces absorb by 1 (max 50 stacks). Each point of absorb below zero adds 0.1 elemental base damage." if id == "status.potency" else "Penetration: each stack reduces block by 1 (max 50 stacks). Each point of block below zero adds 0.1 physical base damage."
		if count > 0:
			for value in model.active.values():
				if value.id != id:
					continue
				var deadline := int(value.state.get("expires_at_ms", -1))
				var duration := deadline - int(value.get("timer_started_ms", model.time_ms))
				var remaining := maxi(0, deadline - model.time_ms)
				progress = clampf(float(remaining) / duration, 0.0, 1.0) if duration > 0 else -1.0
				tooltip += "\n%.1fs remaining" % (remaining / 1000.0)
				break
		add_chip.call("x%d" % count, UIColors.TEXT_MAGIC if count > 0 else Color(0.55, 0.55, 0.55), GameIcons.icon_for(id), tooltip, progress)


static func add_status_icon_label(parent: Container, icon: Texture2D, text: String, color: Color, countdown: float = -1.0) -> HBoxContainer:
	var chip := add_icon_label(parent, icon, text, color, "StatusChip", countdown)
	update_status_chip(chip, text, color)
	chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var rank := DEBUFF_ORDER.find(icon)
	if rank >= 0:
		for index in chip.get_index():
			var art := parent.get_child(index).get_node_or_null("Icon") as TextureRect
			if art != null and DEBUFF_ORDER.find(art.texture) > rank:
				parent.move_child(chip, index)
				break
	return chip


static func add_enemy_control_row(parent: Container) -> FlowContainer:
	var row := FlowContainer.new()
	row.name = "EnemyControlRow"
	row.alignment = FlowContainer.ALIGNMENT_END
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", ROW_GAP)
	parent.add_child(row)
	return row
