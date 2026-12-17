extends "res://tests/p7_explicit_suspend_test.gd"
const REVEAL_PREFS := preload("res://scripts/ui/shop_reveal_preferences.gd")

func open_potion_sale(slot: Control, gear) -> void:
	var event := InputEventMouseButton.new()
	event.position = slot.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	var menu: PopupMenu = gear._potion_use_menu
	check(menu.visible and menu.get_item_text(0) == "Use" and menu.get_item_text(1) == "Sell" and menu.is_item_disabled(0) and not menu.is_item_disabled(1), "Alchemist menu enables Sell only")
	menu.id_pressed.emit(menu.get_item_id(1))
	await settle()


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated storefront profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		state.alchemist_intro_beat = 3
		state.shop_intro_beat = 2 # First-visit story is covered by the Shop presentation suite.
		state.gold = 1000
		state.build_changed.emit()
		await settle()
		await click(town.find_child("ShopDestination", true, false))
		while town._shop_reveal.active: await process_frame
		check(town._shop_cards.size() == 3 and not is_instance_valid(town._shop_potions), "Pwn Shop has three gear offers and no potion panel")
		fits(town._main_panel, "gear store")
		fits(town._shop_reroll, "gear reroll")
		await shot("pwn_shop_" + str(dimensions.x))
		var potions: Array = state.town_potion_offers.duplicate(true)
		var price: int = state.shop_purchase_price_for(town._shop_cards[0].offer)
		var gold: int = state.gold
		await click(town._shop_cards[0].card)
		check(state.inventory.size() == 1 and state.gold == gold - price, "pointer gear purchase remains functional")
		var item: GearItem = state.inventory[0]
		var gear = town.shared_drawers.gear_panel
		gear._confirm_sell_inventory_item(item)
		gear._sell_dialog.confirmed.emit()
		await settle()
		check(state.inventory.is_empty(), "gear sale confirmation still works")
		gold = state.gold
		price = state.shop_reroll_cost
		await click(town._shop_reroll)
		while town._shop_reveal.active: await process_frame
		check(state.gold == gold - price and state.town_potion_offers == potions, "pointer gear reroll preserves potions")
		await click(town._back)
		await click(town.find_child("AlchemistDestination", true, false))
		check(town.destination == "Alchemist" and not town.shared_drawers.inventory.fixed_open and not is_instance_valid(town._shop_reroll), "Potions & Curios auto-opens Inventory without gear reroll")
		var grid = town.find_child("PotionStock", true, false)
		check(grid.get_child_count() == 3 and not grid.get_child(0).disabled, "three purchasable potion cards")
		check(grid.get_child(0).tooltip_text.contains(state.POTION_CATALOG.description(state.town_potion_offers[0].id, state.town_potion_offers[0].rarity)), "potion tooltip shows catalog effect")
		fits(town._main_panel, "potion store")
		for card in grid.get_children(): fits(card, "potion card")
		var potion_die: Button = town._potion_reroll
		var shop_fee: int = state.shop_reroll_cost
		var potion_fee: int = state.potion_reroll_price()
		var fee_text := potion_die.find_child("PriceLabel", true, false) as Label
		check(fee_text.text == "%dg" % potion_fee and potion_die.get_global_rect().end.x < town._shop_potions.get_global_rect().position.x, "potion die sits outside the potion window with the current independent Alchemist fee")
		check(gear._inventory_grid.get_child(0).get_node("SlotTypeBackground").texture == GearIcons.SLOT_EMPTY_BACKGROUND and gear._potion_belt.get_child(0).get_node("SlotTypeBackground").texture == GearIcons.SLOT_EMPTY_BACKGROUND, "empty Backpack and Potion Belt use the paper-doll slot artwork")
		await shot("potions_curios_" + str(dimensions.x))
		gold = state.gold
		price = state.potion_purchase_price(state.town_potion_offers[0])
		await click(grid.get_child(0))
		check(state.carried_potions.size() == 1 and state.gold == gold - price and state.town_potion_offers[0].sold, "pointer potion purchase charges and grants once")
		grid = town.find_child("PotionStock", true, false)
		check(grid.get_child(0).disabled and grid.get_child(0).get_node_or_null("PotionIcon") == null and grid.get_child(1).disabled and not town._status.visible and grid.get_child(1).tooltip_text.contains("full"), "sold slot empty and full-belt tooltip without status text")
		var belt: Button = gear._potion_belt.get_child(0)
		check(belt.get_node("PotionIcon").texture != null and not belt.disabled, "carried potion renders and permits sale")
		fits(belt, "carried potion")
		await shot("potion_belt_full_" + str(dimensions.x))
		await open_potion_sale(belt, gear)
		check(gear._potion_sell_dialog.visible, "pointer opens sale confirmation")
		await shot("potion_sale_" + str(dimensions.x))
		gear._potion_sell_dialog.canceled.emit()
		gear._potion_sell_dialog.hide()
		check(state.carried_potions.size() == 1, "cancel keeps potion")
		await open_potion_sale(gear._potion_belt.get_child(0), gear)
		gold = state.gold
		price = state.potion_sell_value(state.carried_potions[0])
		var stock: Array = state.town_potion_offers.duplicate(true)
		gear._potion_sell_dialog.confirmed.emit()
		await settle()
		check(state.carried_potions.is_empty() and state.gold == gold + price and state.town_potion_offers == stock, "confirmed sale frees belt without replenishing stock")
		gear._confirm_potion_sale()
		check(state.gold == gold + price, "repeated sale confirmation inert")
		state.gold = 0
		state.build_changed.emit()
		await settle()
		grid = town.find_child("PotionStock", true, false)
		check(grid.get_child(1).disabled and grid.get_child(1).tooltip_text.contains("Not enough gold"), "insufficient-gold card feedback")
		check(town._potion_reroll.disabled and not state.town_potion_transaction("reroll", "", state.phase7.revision) and state.town_potion_offers == stock and state.gold == 0, "unaffordable reroll changes nothing")
		await shot("potions_no_gold_" + str(dimensions.x))
		state.gold = 1000
		state.build_changed.emit()
		await settle()
		var gear_stock: Array = state.town_shop_slots.duplicate(true)
		var relic_stock: Array = state.town_upgrade_offers.duplicate(true)
		var reroll_revision: int = state.phase7.revision
		REVEAL_PREFS.save_skip_animations(false)
		await click(town._potion_reroll)
		grid = town.find_child("PotionStock", true, false)
		check(town._shop_reveal.active and town._potion_reroll.disabled and grid.get_child(0).disabled, "potion reveal locks rerolls and potion purchases")
		var committed_stock: Array = state.town_potion_offers.duplicate(true)
		await shot("potion_reroll_spinning_" + str(dimensions.x))
		if dimensions.x == 960:
			await click(town.find_child("PotionSkipAnimations", true, false))
		else:
			while town._shop_reveal.active: await process_frame
		check(not town._shop_reveal.active and not town._potion_reroll.disabled and not grid.get_child(0).disabled and state.town_potion_offers == committed_stock, "natural reveal or Skip settles the exact committed potions")
		await shot("potion_reroll_settled_" + str(dimensions.x))
		REVEAL_PREFS.save_skip_animations(false)
		check(state.gold == 1000 - potion_fee and state.potion_reroll_count == 1 and state.shop_reroll_cost == shop_fee, "potion reroll charges once at the displayed Alchemist fee")
		check(state.town_potion_offers.size() == 3 and not state.town_potion_offers.any(func(offer): return offer.sold) and state.town_potion_offers[0].offer_id != stock[0].offer_id and state.town_shop_slots == gear_stock and state.town_upgrade_offers == relic_stock, "reroll replaces sold potion offers and leaves gear and relic stock alone")
		check(not state.town_potion_transaction("reroll", "", reroll_revision) and state.potion_reroll_count == 1, "stale reroll click cannot charge again")
		grid = town.find_child("PotionStock", true, false)
		await click(grid.get_child(1))
		var carried: Array = state.carried_potions.duplicate(true)
		var rerolled_stock: Array = state.town_potion_offers.duplicate(true)
		check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded" and state.carried_potions == carried and state.potion_reroll_count == 1 and state.town_potion_offers == rerolled_stock, "traded potion and exact rerolled stock survive suspension")
		await click(town._back)
		check(not gear._can_sell_potion() and not town.shared_drawers.inventory.fixed_open, "leaving disables potion sales and releases drawer")
		gold = state.gold
		check(not town._potion_transact("sell", carried[0].instance_id, state.phase7.revision) and state.gold == gold, "outgoing storefront callback cannot sell")
		state.gold = 0
		state.build_changed.emit()
		await settle()
		await click(town.find_child("ShopDestination", true, false))
		while town._shop_reveal.active: await process_frame
		check(town._shop_cards[0].card.disabled and town._shop_cards[0].card.tooltip_text.contains("Not enough gold"), "gear affordability feedback survives store split")
	print("M4 T3 storefront: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
