extends "res://tests/p7_m6_t8_contract_test.gd"

const OFFER_CARD = preload("res://scripts/ui/contract_offer_card.gd")
const ENCOUNTER_TIP = preload("res://scripts/ui/contract_encounter_tip.gd")


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var state = fresh_mountain_fixture(true)
		check(depart(state), "enter a generated contract")
		reach_boss(state)
		if failed: break
		var reward: EncounterReward = state.current_reward()
		check(reward.generated_gear_choice_count > 0,
			"real contract boss offers generated gear choices")
		var expected := OFFER_CARD.gear_reward_badge(reward)
		game._show_adventure_destination()
		await screen_settled(game)
		var screen = game._current_screen
		screen.instant_playback = true
		var base: PlayerStats = state.selected_class.base_stats
		var multiplier := base.physical_damage_multiplier
		base.physical_damage_multiplier = 10000000.0
		prepare_boss(state)
		await click(screen._enemy_panel.fight_button())
		base.physical_damage_multiplier = multiplier
		check(state.last_fight_won and screen._victory_reward_row.is_visible_in_tree(), "real victory presents the reward row")
		var icon := screen._victory_reward_row.get_node_or_null("ContractGearRewardIcon") as TextureRect
		var amount := screen._victory_reward_row.get_node_or_null("ContractGearRewardCount") as Label
		check(icon != null and icon.texture == expected["icon"], "Victory uses the same rarity helmet as the contract card and map")
		check(amount != null and amount.text == expected["text"]
			and amount.get_theme_color("font_color") == expected["color"], "Victory uses the same count and tier color")
		var labels: Array[Node] = screen._victory_reward_row.find_children("*", "Label", true, false)
		check(not labels.any(func(label: Label) -> bool: return "Choice of" in label.text), "gear choice prose is absent")
		check(screen._reward_talent_icon != null and screen._reward_gold_icon != null, "talent and gold rewards still have their icons")
		fits(screen._victory_reward_row, "contract boss reward row")
		await shot("boss_victory_%d" % dimensions.x)
		_check_reward_palette(screen, state.current_route_node)
	game.queue_free()
	await process_frame
	print("Contract boss victory badge: %s (%d checks)" % ["FAIL" if failed else "PASS", checks])
	quit(1 if failed else 0)


func _check_reward_palette(screen, node: ContractRouteNode) -> void:
	var initial_tier := node.reward.generated_gear_tier
	var basic := OFFER_CARD._gear_drop_icon_for_tier(GearItem.Tier.BASIC).get_image()
	for tier in [GearItem.Tier.EPIC, GearItem.Tier.CHAOS, GearItem.Tier.UNIQUE]:
		node.reward.generated_gear_tier = tier
		var badge := OFFER_CARD.gear_reward_badge(node.reward)
		var texture: Texture2D = badge["icon"]
		var pixels := texture.get_image()
		var color := GearGenerator.tier_color(tier)
		var matching_pixels := 0
		var same_mask := true
		for y in pixels.get_height():
			for x in pixels.get_width():
				var pixel := pixels.get_pixel(x, y)
				same_mask = same_mask and pixel.a8 == basic.get_pixel(x, y).a8
				if pixel.a8 == 255 and pixel.r8 == color.r8 and pixel.g8 == color.g8 and pixel.b8 == color.b8:
					matching_pixels += 1
		var rarity := GearGenerator.tier_name(tier)
		check(same_mask and matching_pixels > 0, rarity + " helmet preserves its silhouette and matches the rarity palette")

		var card_row := OFFER_CARD._make_contract_reward_row(badge)
		var card_icon := card_row.find_child("ContractRewardIcon", true, false) as TextureRect
		var card_amount := card_row.find_child("ContractRewardAmount", true, false) as Label
		check(card_icon.texture == texture and card_amount.get_theme_color("font_color") == color, rarity + " contract card uses the shared palette")
		card_row.free()

		var tip := ENCOUNTER_TIP.build(screen, node, Color.WHITE)
		var tip_row := tip.find_child("ContractGearReward", true, false)
		var tip_icon := tip_row.get_child(0) as TextureRect
		var tip_amount := tip_row.get_child(1) as Label
		check(tip_icon.texture == texture and tip_amount.get_theme_color("font_color") == color, rarity + " map tip uses the shared palette")
		check(screen._map_overlay._gear_drop_icon_for_tier(tier) == texture, rarity + " map marker uses the same helmet")
		tip.free()

		screen._populate_reward_row()
		var victory_icon := screen._victory_reward_row.get_node("ContractGearRewardIcon") as TextureRect
		var victory_amount := screen._victory_reward_row.get_node("ContractGearRewardCount") as Label
		check(victory_icon.texture == texture and victory_amount.get_theme_color("font_color") == color, rarity + " victory uses the shared palette")
	node.reward.generated_gear_tier = initial_tier
	screen._populate_reward_row()
