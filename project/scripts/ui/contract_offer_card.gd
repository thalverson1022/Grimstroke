extends RefCounted
## Shared pure contract-card presentation; callers own selection/reservation.

const CONTRACT_OPTION_ICON_SIZE := Vector2(64, 64)
const CONTRACT_REWARD_ICON_SIZE := Vector2(20, 20)
const CONTRACT_REWARD_PILL_MIN_SIZE := Vector2(70, 28)
const CONTRACT_OPTION_BOSS_FONT_SIZE := 24
const CONTRACT_OPTION_DETAIL_FONT_SIZE := 18
const OFFER_CARD_SIZE := Vector2(360, 110)
const CONTRACT_ICON := preload("res://assets/ui/icons/contract.png")
const GOLD_ICON := preload("res://assets/ui/icons/gold.png")
const VYRA_ROUTE_NODE_ID := "route.gilded_serpent.vyra"
const GEAR_DROP_ICON_PATHS := {
	GearItem.Tier.CRUDE: "res://assets/ui/icons/gear_drop_helm_basic.png",
	GearItem.Tier.BASIC: "res://assets/ui/icons/gear_drop_helm_basic.png",
	GearItem.Tier.MASTER: "res://assets/ui/icons/gear_drop_helm_master.png",
	GearItem.Tier.CURSED: "res://assets/ui/icons/gear_drop_helm_cursed.png",
	GearItem.Tier.LEGENDARY: "res://assets/ui/icons/gear_drop_helm_legendary.png",
}

const PALETTE_HELM_TIERS := [GearItem.Tier.EPIC, GearItem.Tier.CHAOS, GearItem.Tier.UNIQUE]
# The Basic helm's main green tone provides the reference for its pixel shading.
const HELM_MIDTONE_GREEN := 172.0

static var _gear_drop_icon_cache: Dictionary = {}

static func _add_contract_offer_card_content(card: Button, boss_name: String, location_text: String, reward: EncounterReward) -> void:
	var row := HBoxContainer.new()
	row.name = "ContractOfferContent"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 26.0
	row.offset_top = 12.0
	row.offset_right = -18.0
	row.offset_bottom = -12.0
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)

	row.add_child(CardStyle.make_pixel_icon(CONTRACT_ICON, CONTRACT_OPTION_ICON_SIZE))

	var text_box := VBoxContainer.new()
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_box.add_theme_constant_override("separation", 2)
	row.add_child(text_box)

	text_box.add_child(_make_contract_offer_label("ContractBossNameLabel", boss_name, CONTRACT_OPTION_BOSS_FONT_SIZE, CardStyle.ACCENT_COLOR))
	text_box.add_child(_make_contract_offer_label("ContractLocationLabel", location_text, CONTRACT_OPTION_DETAIL_FONT_SIZE, UIColors.TEXT_NORMAL))
	text_box.add_child(_make_contract_reward_stack(reward))


static func _make_contract_offer_label(label_name: String, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", CardStyle.DATA_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", UIColors.TEXT_OUTLINE_STRONG)
	label.add_theme_constant_override("outline_size", 2)
	return label


static func _contract_offer_boss_name(contract: ContractDef) -> String:
	if contract == null:
		return "Unknown Boss"
	if contract.target_display_name != "":
		return contract.target_display_name
	if contract.target_monster != null and contract.target_monster.display_name != "":
		return contract.target_monster.display_name
	return "Unknown Boss"


static func _contract_biome_label_from_contract(contract: ContractDef) -> String:
	var biome := "Unknown"
	if contract != null:
		if contract.selected_biome != "":
			biome = contract.selected_biome
		elif contract.display_name.ends_with(" Contract"):
			biome = contract.display_name.trim_suffix(" Contract")
	return "Location: %s" % biome


static func _contract_offer_reward(contract: ContractDef) -> EncounterReward:
	if contract == null:
		return null
	if contract.has_generated_route_state():
		var boss := _contract_offer_boss_node(contract)
		return boss.reward if boss != null else null
	if contract.offer_node != null:
		var vyra_node := ContractRouteNode.find_by_id(contract.offer_node, VYRA_ROUTE_NODE_ID)
		return vyra_node.reward if vyra_node != null else null
	return null


static func _make_contract_reward_stack(reward: EncounterReward) -> HBoxContainer:
	var stack := HBoxContainer.new()
	stack.name = "ContractRewardStack"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	stack.add_theme_constant_override("separation", 5)
	for entry in _contract_reward_icon_entries(reward):
		stack.add_child(_make_contract_reward_row(entry))
	if stack.get_child_count() == 0:
		stack.add_child(_make_contract_offer_label("ContractRewardEmptyLabel", "Reward unknown", CONTRACT_OPTION_DETAIL_FONT_SIZE, UIColors.TEXT_DISABLED))
	return stack


static func _contract_reward_icon_entries(reward: EncounterReward) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if reward == null:
		return entries
	var gear := gear_reward_badge(reward)
	if not gear.is_empty():
		entries.append(gear)
	if reward.talent_points > 0:
		entries.append({
			"icon": CardStyle.talent_point_icon(),
			"text": "x %d" % reward.talent_points,
			"color": UIColors.TEXT_POISON,
			"name": "ContractTalentReward",
		})
	if reward.gold_amount > 0:
		entries.append({
			"icon": GOLD_ICON,
			"text": "%dg" % reward.gold_amount,
			"color": UIColors.TEXT_GOLD,
			"name": "ContractGoldReward",
		})
	return entries


static func gear_reward_badge(reward: EncounterReward) -> Dictionary:
	var tier := _contract_reward_gear_tier(reward)
	if tier < 0:
		return {}
	return {
		"icon": _gear_drop_icon_for_tier(tier),
		"text": "x %d" % _contract_reward_gear_count(reward),
		"color": _tier_color_for_contract_reward(tier),
		"name": "ContractGearReward",
	}


static func _contract_reward_summary_text(reward: EncounterReward) -> String:
	var parts := PackedStringArray()
	for entry in _contract_reward_icon_entries(reward):
		parts.append(String(entry.get("text", "")))
	return " + ".join(parts) if not parts.is_empty() else "Reward unknown"


static func _make_contract_reward_row(entry: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = String(entry.get("name", "ContractReward"))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 4)
	row.custom_minimum_size = CONTRACT_REWARD_PILL_MIN_SIZE

	var backing := PanelContainer.new()
	backing.name = "ContractRewardBacking"
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.custom_minimum_size = CONTRACT_REWARD_PILL_MIN_SIZE
	var backing_style := StyleBoxFlat.new()
	backing_style.bg_color = Color(0.035, 0.026, 0.020, 0.86)
	backing_style.border_color = Color(0.90, 0.78, 0.52, 0.48)
	backing_style.set_border_width_all(1)
	backing_style.set_corner_radius_all(4)
	backing.add_theme_stylebox_override("panel", backing_style)
	row.add_child(backing)

	var backing_content := HBoxContainer.new()
	backing_content.name = "ContractRewardBackingContent"
	backing_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing_content.alignment = BoxContainer.ALIGNMENT_CENTER
	backing_content.add_theme_constant_override("separation", 4)
	backing.add_child(backing_content)

	var icon := CardStyle.make_pixel_icon(entry.get("icon", null), CONTRACT_REWARD_ICON_SIZE)
	icon.name = "ContractRewardIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing_content.add_child(icon)

	var amount := Label.new()
	amount.name = "ContractRewardAmount"
	amount.text = String(entry.get("text", ""))
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	amount.add_theme_font_override("font", CardStyle.DATA_FONT)
	amount.add_theme_font_size_override("font_size", CONTRACT_OPTION_DETAIL_FONT_SIZE)
	amount.add_theme_color_override("font_color", entry.get("color", UIColors.TEXT_GOLD))
	amount.add_theme_color_override("font_outline_color", UIColors.TEXT_OUTLINE_STRONG)
	amount.add_theme_constant_override("outline_size", 2)
	backing_content.add_child(amount)
	return row


static func _contract_reward_gear_tier(reward: EncounterReward) -> int:
	if reward == null:
		return -1
	if reward.generated_gear_choice_count > 0 or not reward.generated_gear_slots.is_empty():
		return int(reward.generated_gear_tier)
	if not reward.gear_choice_rewards.is_empty() and reward.gear_choice_rewards[0] != null:
		return int(reward.gear_choice_rewards[0].tier)
	if not reward.fixed_gear_rewards.is_empty() and reward.fixed_gear_rewards[0] != null:
		return int(reward.fixed_gear_rewards[0].tier)
	return -1


static func _contract_reward_gear_count(reward: EncounterReward) -> int:
	if reward == null:
		return 0
	if reward.generated_gear_choice_count > 0:
		return reward.generated_gear_choice_count
	if not reward.gear_choice_rewards.is_empty():
		return reward.gear_choice_rewards.size()
	if not reward.fixed_gear_rewards.is_empty():
		return reward.fixed_gear_rewards.size()
	return 1


static func _gear_drop_icon_for_tier(tier: int) -> Texture2D:
	var use_palette := tier in PALETTE_HELM_TIERS
	var normalized_tier := tier if use_palette or GEAR_DROP_ICON_PATHS.has(tier) else GearItem.Tier.BASIC
	if _gear_drop_icon_cache.has(normalized_tier):
		return _gear_drop_icon_cache[normalized_tier]
	var path: String = GEAR_DROP_ICON_PATHS[GearItem.Tier.BASIC if use_palette else normalized_tier]
	var texture := load(path) as Texture2D
	if texture == null:
		return null
	if use_palette:
		var pixels := texture.get_image()
		var color := GearGenerator.tier_color(normalized_tier)
		for y in pixels.get_height():
			for x in pixels.get_width():
				var pixel := pixels.get_pixel(x, y)
				var shade := pixel.g8 / HELM_MIDTONE_GREEN
				var shaded := color.darkened(1.0 - shade) if shade <= 1.0 else color.lightened((shade - 1.0) * 0.5)
				shaded.a = pixel.a
				pixels.set_pixel(x, y, shaded)
		texture = ImageTexture.create_from_image(pixels)
		texture.resource_name = "%s reward helmet" % GearGenerator.tier_name(normalized_tier)
	else:
		texture.resource_name = path
	_gear_drop_icon_cache[normalized_tier] = texture
	return texture


static func _tier_color_for_contract_reward(tier: int) -> Color:
	return GearGenerator.tier_color(tier)


static func _contract_offer_boss_node(contract: ContractDef) -> ContractRouteNode:
	if contract == null or contract.offer_node == null:
		return null
	return _find_boss_node(contract.offer_node)


static func _find_boss_node(node: ContractRouteNode, visited: Array[String] = []) -> ContractRouteNode:
	if node == null or visited.has(node.id):
		return null
	if node.node_type == ContractRouteNode.NodeType.BOSS:
		return node
	visited.append(node.id)
	for next_node in node.next_nodes:
		var found := _find_boss_node(next_node, visited)
		if found != null:
			return found
	return null


static func _style_contract_choice_available(card: Button) -> void:
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := CardStyle.make_stylebox()
		style.bg_color = UIColors.PANEL
		style.border_color = UIColors.STRUCTURE_LINE_LIGHT
		style.set_border_width_all(3)
		card.add_theme_stylebox_override(state_name, style)


static func _style_contract_choice_selected(card: Button) -> void:
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := CardStyle.make_stylebox()
		style.bg_color = UIColors.MAP_NODE_CURRENT
		style.border_color = CardStyle.ACCENT_COLOR
		style.set_border_width_all(5)
		card.add_theme_stylebox_override(state_name, style)



static func build_offer(contract: ContractDef, reserved: bool = false) -> Button:
	var card := Button.new()
	card.name = "ContractOfferCard"
	var release_pointer_focus := func():
		if is_instance_valid(card) and card.is_inside_tree(): card.release_focus()
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and not event.pressed: release_pointer_focus.call_deferred())
	card.custom_minimum_size = OFFER_CARD_SIZE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_text = true
	_add_contract_offer_card_content(card, _contract_offer_boss_name(contract), _contract_biome_label_from_contract(contract), _contract_offer_reward(contract))
	if reserved:
		_style_contract_choice_selected(card)
		var marker := _make_contract_offer_label("ContractReservedLabel", "Reserved", 18, UIColors.TEXT_GOLD)
		card.add_child(marker)
		marker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		marker.offset_left = -120
		marker.offset_top = -36
		marker.offset_right = -16
		marker.offset_bottom = -8
	else:
		_style_contract_choice_available(card)
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := card.get_theme_stylebox(state_name).duplicate() as StyleBoxFlat
		style.border_color = CardStyle.ACCENT_COLOR
		style.set_border_width_all(5)
		if state_name == "hover": style.bg_color = style.bg_color.lightened(0.10)
		if state_name == "pressed": style.bg_color = style.bg_color.darkened(0.15)
		if state_name == "focus":
			# Focus is an inset cue; a full opaque focus box used to cover the
			# hover fill of the automatically focused first offer.
			style.bg_color = Color.TRANSPARENT
			style.border_color = UIColors.TEXT_NORMAL
			style.set_border_width_all(2)
			style.expand_margin_left = -7
			style.expand_margin_top = -7
			style.expand_margin_right = -7
			style.expand_margin_bottom = -7
		card.add_theme_stylebox_override(state_name, style)
	card.accessibility_name = ("Preview reserved contract: " if reserved else "Preview contract: ") + _contract_offer_boss_name(contract)
	card.accessibility_description = _contract_biome_label_from_contract(contract) + ". " + _contract_reward_summary_text(_contract_offer_reward(contract)) + ". Preview the route, select a starting encounter, then accept."
	return card
