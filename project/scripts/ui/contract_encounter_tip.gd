extends RefCounted
## Shared content for pointer and keyboard inspection of a contract encounter.

const OFFER_CARD = preload("res://scripts/ui/contract_offer_card.gd")


static func build(owner: Control, node: ContractRouteNode, name_color: Color) -> PanelContainer:
	var tip := PanelContainer.new()
	tip.name = "EncounterOvertip"
	tip.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var style := owner.get_theme_stylebox("panel", "TooltipPanel").duplicate() as StyleBox
	if style is StyleBoxFlat:
		style.bg_color = Color(0.025, 0.025, 0.025, 0.84)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 7
	style.content_margin_bottom = 8
	tip.add_theme_stylebox_override("panel", style)

	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 226
	content.add_theme_constant_override("separation", 4)
	tip.add_child(content)
	content.add_child(_label("EncounterName", node.display_name, 24, name_color, true))
	var tags := _archetype_tags(node)
	if not tags.is_empty():
		content.add_child(_label("ArchetypeTags", " / ".join(tags), 19, UIColors.TEXT_NORMAL, true))

	var rewards := OFFER_CARD._contract_reward_icon_entries(node.reward)
	if not rewards.is_empty():
		var row := HBoxContainer.new()
		row.name = "EncounterRewards"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		content.add_child(row)
		for entry in rewards:
			var item := HBoxContainer.new()
			item.name = entry["name"]
			item.alignment = BoxContainer.ALIGNMENT_CENTER
			item.add_theme_constant_override("separation", 4)
			row.add_child(item)
			item.add_child(CardStyle.make_pixel_icon(entry["icon"], Vector2(22, 22)))
			var caption := String(entry["text"])
			if entry["name"] == "ContractGearReward" and node.reward.generated_gear_choice_count > 0:
				caption = "%s %s" % [GearGenerator.tier_name(node.reward.generated_gear_tier), caption]
			item.add_child(_label("Amount", caption, 19, entry["color"]))
	return tip


static func _archetype_tags(node: ContractRouteNode) -> PackedStringArray:
	var tags := PackedStringArray()
	var saved: Variant = node.route_preview.get("archetype_tags", [])
	if saved is Array or saved is PackedStringArray:
		for entry in saved:
			var tag := String(entry).strip_edges()
			if not tag.is_empty():
				tags.append(tag)
	return tags


static func _label(label_name: String, caption: String, font_size: int,
		color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", CardStyle.DATA_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
