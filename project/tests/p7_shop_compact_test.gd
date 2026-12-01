extends "res://tests/p7_subclass_pointer_test.gd"
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated shop profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town = await prepare_town(game, false, false)
	var state = root.get_node("BuildState")
	state.gold = 1000
	state.build_changed.emit()
	await settle()
	town.navigate_destination("Shop")
	await settle()
	await wait_reveal(town)
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var grid = town._body.get_child(0).get_child(0)
		check(grid.get_child_count() == 6, "six offers")
		for card in grid.get_children():
			check(absf(card.size.x - card.size.y) < 1, "square stock card: " + str(card.size))
			var frame = card.get_theme_stylebox("normal")
			check(frame.border_width_bottom > frame.border_width_top, "gear uses shared beveled frame")
			check(card.get_node("Icon").size == Vector2(80, 80), "smaller gear art exposes bevel")
		check(town._body.get_child_count() == 2 and town._shop_skip != null, "stock and compact skip preference")
		check(town._shop_reroll.get_parent() == town._layout_row and town._shop_reroll.text.is_empty(), "separate icon reroll")
		check(town._shop_reroll.size == Vector2(88, 80), "compact reroll retains price pill")
		check(town._shop_reroll.position.x < town._main_panel.position.x and town._shop_potions.position.x > town._main_panel.position.x, "reroll left and potions right")
		check(town._shop_reroll.find_child("PriceLabel", true, false).get_theme_font_size("font_size") == 18, "cost font unchanged")
		check(town._shop_potions.get_child(0).get_child_count() == 3, "three saved potion offers")
		for slot in town._shop_potions.get_child(0).get_children():
			check(slot.disabled and slot.size == Vector2(56, 56) and slot.get_node("PotionIcon").texture != null, "half-size potion card with artwork")
		var inventory = town.shared_drawers.inventory
		check(inventory.size.x == 350 and inventory.get_global_rect().end.x <= game.size.x, "narrow inventory remains onscreen")
		check(town.shared_drawers.gear_panel._inventory_grid.get_global_rect().end.x <= inventory.get_global_rect().end.x, "backpack fits narrower drawer")
		check(town._shop_reroll.get_node("RerollDice").size == Vector2(40, 40), "larger dice artwork")
		for slot in town._shop_potions.get_child(0).get_children():
			var frame = slot.get_theme_stylebox("disabled")
			check(frame.border_width_bottom > frame.border_width_top, "unavailable potion retains beveled frame")
		await shot("shop_square_" + str(dimensions.x))
	var potion_snapshot: Array = state.town_potion_offers.duplicate(true)
	var old_gold: int = state.gold
	var cost: int = state.shop_reroll_cost
	await pointer(town._shop_reroll)
	check(state.gold == old_gold - cost, "actual side reroll click charged once")
	check(state.town_potion_offers == potion_snapshot, "gear reroll preserves exact potion stock")
	await wait_reveal(town)
	var grid = town._body.get_child(0).get_child(0)
	await pointer(grid.get_child(0))
	check(state.inventory.size() == 1, "actual purchase click")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var sold = town._body.get_child(0).get_child(0).get_child(0)
		check(sold.disabled and sold.text.is_empty() and sold.get_child_count() == 1 and sold.get_child(0).name == "SlotBevel" and sold.tooltip_text.is_empty(), "purchased offer becomes blank slot without text or silhouette")
		check(sold.get_theme_stylebox("disabled").bg_color == CardStyle.SHOP_EMPTY_FILL, "sold slot matches gray empty equipment frame")
		await shot("shop_sold_" + str(dimensions.x))
	var stocked = town._body.get_child(0).get_child(0).get_child(1)
	var tooltip = stocked._make_custom_tooltip(stocked.tooltip_text)
	check(tooltip != null and stocked.tooltip_text.contains("Buy:"), "remaining offer retains detailed purchase tooltip")
	root.add_child(tooltip)
	tooltip.position = Vector2(40, 100)
	await settle()
	await shot("shop_tooltip_960")
	tooltip.queue_free()
	var gear = town.shared_drawers.gear_panel
	var item = state.inventory[0]
	var value: int = state.sell_value_for(item)
	await right_pointer(gear._inventory_button_for_item(item))
	check(gear._inventory_action_menu.visible, "actual right click opens item actions")
	check(not gear._inventory_action_menu.is_item_disabled(gear._inventory_action_menu.get_item_index(gear.ACTION_SELL_ID)), "context Sell enabled in Shop")
	gear._inventory_action_menu.hide()
	gear._on_inventory_action_selected(gear.ACTION_SELL_ID)
	old_gold = state.gold
	SaveSystem.write_fault = func(stage): return stage == "write"
	gear._on_sell_confirmed()
	await settle()
	check(state.inventory.has(item) and state.gold == old_gold, "failed context sale retains item and gold")
	SaveSystem.write_fault = Callable()
	gear._on_sell_confirmed()
	await settle()
	check(state.inventory.is_empty() and state.gold == old_gold + value, "context sale retry commits once")
	gear._sell_dialog.hide()
	old_gold = state.gold
	gear._on_sell_confirmed()
	check(state.gold == old_gold and not gear._sell_dialog.visible, "duplicate confirmation is inert")
	gear._show_equipped_action_menu(state.equipped_weapon.slot)
	check(not gear._equipped_action_menu.is_item_disabled(gear._equipped_action_menu.get_item_index(gear.ACTION_SELL_ID)), "equipped context Sell enabled")
	gear._equipped_action_menu.hide()
	gear._on_equipped_action_selected(gear.ACTION_SELL_ID)
	value = state.sell_value_for(state.equipped_weapon)
	gear._on_sell_confirmed()
	await settle()
	check(state.equipped_weapon == null and state.gold == old_gold + value, "equipped context sale commits")
	var loaded = state.get_script().new()
	check(SaveSystem.load_run_result(loaded).status == "loaded" and loaded.inventory.is_empty() and loaded.gold == state.gold, "sale survives reload")
	loaded.free()
	town.navigate_destination("")
	await settle()
	check(not gear._selling_available(), "selling unavailable outside Shop")
	check(state.town_potion_offers == potion_snapshot, "sales and navigation preserve potion offers")
	check(not is_instance_valid(town._shop_potions) and not is_instance_valid(town._shop_reroll), "shop side controls removed on return")
	town.navigate_destination("Tavern")
	await settle()
	town._on_tavern_enter()
	await settle()
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await settle()
	game._drawer_layer.inventory.open_drawer()
	await settle()
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var macro_right: float = combat._skill_cluster.get_global_rect().end.x
		var inventory_left: float = game._drawer_layer.inventory.get_global_rect().position.x
		check(inventory_left >= macro_right - 1, "350px inventory clears combat Skill Build")
		await shot("inventory_macro_" + str(dimensions.x))
	game.queue_free()
	await process_frame
	print("Shop compact controls: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func right_pointer(control: Control) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = control.get_global_rect().get_center()
	motion.global_position = motion.position
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = motion.position
		event.global_position = motion.position
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await settle()

func wait_reveal(town) -> void:
	var frames := 0
	while town._shop_reveal != null and town._shop_reveal.active and frames < 1800:
		await process_frame
		frames += 1
	check(not town._shop_reveal.active, "sequential reveal settles")
