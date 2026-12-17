extends "res://tests/p7_explicit_suspend_test.gd"

func stock_types(state, ids: Array) -> void:
	state.town_upgrade_offers = []
	for id in ids:
		state.town_upgrade_offers.append({"offer_id": "%s/upgrade/%d/%d" % [state.phase7.run_id, state.shop_round_index, state.town_upgrade_offers.size()], "id": id, "level": state.town_services.levels[id] + 1, "sold": false})
	state.build_changed.emit()

func remove_test_imports() -> bool:
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not ProjectSettings.globalize_path("res://").contains("grimstroke_p7_"):
		return false
	var catalog = root.get_node("BuildState").UPGRADE_CATALOG
	var path: String = catalog.icon_path("purchase_discount", 1)
	if DirAccess.remove_absolute(path + ".import") != OK: return false
	for id in ["gear_offers", "reroll_discount"]:
		path = catalog.icon_path(id, 1)
		var metadata := ConfigFile.new()
		if metadata.load(path + ".import") != OK: return false
		var generated: String = metadata.get_value("remap", "path", "")
		if not generated.begins_with("res://.godot/imported/") or not generated.ends_with(".ctex"):
			return false
		if DirAccess.remove_absolute(generated) != OK: return false
	return true

func run() -> void:
	if not remove_test_imports():
		push_error("Missing relic import fixture requires a disposable project and profile.")
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await fresh_town(game)
		state.alchemist_intro_beat = 3
		state.gold = 5000
		stock_types(state, ["potion_belt", "backpack", "maximum_lives"])
		await settle()
		await click(town.find_child("AlchemistDestination", true, false))
		var relics = town.find_child("RelicWindow", true, false)
		var potions = town.find_child("PotionWindow", true, false)
		check(relics != potions and relics.get_global_rect().end.y < potions.get_global_rect().position.y, "two separated windows")
		fits(relics, "relic window")
		fits(potions, "potion window")
		var grid = town.find_child("UpgradeStock", true, false)
		for card in grid.get_children():
			check(is_equal_approx(card.size.x, card.size.y) and card.text.is_empty() and card.get_children().all(func(child): return not child is Label), "relic card is square with no visible name")
		check(grid.get_child(0).tooltip_text.begins_with("Demonhide Sash\n"), "relic name remains in tooltip")
		check(grid.get_child(0).get_node("RelicIcon").texture.resource_path.ends_with("demonhide_sash.png"), "supplied sash icon")
		var gear_panel = town.shared_drawers.gear_panel
		var belt_style: StyleBoxFlat = gear_panel._potion_belt.get_child(0).get_theme_stylebox("disabled")
		for slot in gear_panel._inventory_grid.get_children():
			if slot.get_meta("capacity_locked", false):
				check(slot.has_node("CapacityLockOverlay"), "locked backpack slot retains its lock overlay")
			elif slot.get_meta("gear_item", null) == null:
				var backpack_style: StyleBoxFlat = slot.get_theme_stylebox("disabled")
				check(backpack_style.bg_color == belt_style.bg_color, "empty backpack slot matches the Potion Belt")
		await shot("relic_windows_%d" % dimensions.x)
		stock_types(state, ["gear_offers", "reroll_discount", "purchase_discount"])
		await settle()
		grid = town.find_child("UpgradeStock", true, false)
		for card in grid.get_children():
			check(card.get_node("RelicIcon").texture is ImageTexture, "source artwork visible without importer output")
		await shot("relic_icons_without_imports_%d" % dimensions.x)
		await click(grid.get_child(0))
		var recovered_bar = town.shared_drawers.relic_bar
		check(recovered_bar.get_node("OtherRelics/OwnedRelic_gear_offers/Icon").texture is ImageTexture, "owned icon uses source artwork too")
		# Start another run for the existing purchase-order fixture.
		town = await fresh_town(game)
		state.alchemist_intro_beat = 3
		state.gold = 5000
		stock_types(state, ["potion_belt", "backpack", "maximum_lives"])
		await settle()
		await click(town.find_child("AlchemistDestination", true, false))
		grid = town.find_child("UpgradeStock", true, false)
		await click(grid.get_child(0))
		check(state.potion_capacity() == 2 and state.relic_purchase_order == ["potion_belt"], "pointer buys sash")
		grid = town.find_child("UpgradeStock", true, false)
		var before_bag: int = state.gold
		check(grid.get_child(1).tooltip_text.contains("Buy: 150 gold"), "Bag of Holding displays 150 gold")
		await click(grid.get_child(1))
		check(state.gold == before_bag - 150, "Bag of Holding charges 150 gold")
		check(state.backpack_capacity() == 6 and state.relic_purchase_order == ["potion_belt", "backpack"], "pointer buys bag and keeps purchase order")
		check(town.shared_drawers.gear_panel._inventory_grid.get_child_count() == 6 and town.shared_drawers.gear_panel._inventory_grid.get_children().all(func(c): return not c.get_meta("capacity_locked", false)), "all six backpack slots unlocked")
		grid = town.find_child("UpgradeStock", true, false)
		await click(grid.get_child(2))
		stock_types(state, ["potion_belt", "maximum_lives", "restore_life"])
		await settle()
		grid = town.find_child("UpgradeStock", true, false)
		check(grid.get_child(0).get_node("RelicIcon").texture.resource_path.ends_with("belt_of_the_giants.png") and grid.get_child(2).disabled, "next belt icon and full-life Ruby guard")
		await click(grid.get_child(0))
		check(state.relic_purchase_order == ["backpack", "maximum_lives", "potion_belt"], "upgraded belt replaces old at newest position")
		grid = town.find_child("UpgradeStock", true, false)
		await click(grid.get_child(1))
		state.phase7.lives -= 1
		state.build_changed.emit()
		await settle()
		grid = town.find_child("UpgradeStock", true, false)
		await click(grid.get_child(2))
		var bar = town.shared_drawers.relic_bar
		var life_row := bar.get_node("LifeRelics") as HBoxContainer
		var other_row := bar.get_node("OtherRelics") as HBoxContainer
		check(life_row.get_child(0).name == &"OwnedRelic_restore_life" and life_row.get_child(0).get_node("Count").text == "× 1"
			and life_row.get_child(1).name == &"OwnedRelic_maximum_lives" and life_row.get_child(1).get_node("Count").text == "× 2", "Blood Ruby and Eagle Feather lead the upper row with their counters")
		check(other_row.get_node("OwnedRelic_potion_belt/Icon").texture.resource_path.ends_with("belt_of_the_giants.png"), "owned display uses upgraded icon")
		stock_types(state, ["gear_offers", "reroll_discount", "purchase_discount"])
		await settle()
		for index in 3:
			await click(town.find_child("UpgradeStock", true, false).get_child(index))
		check(other_row.get_children().map(func(entry): return entry.name) == [&"OwnedRelic_backpack", &"OwnedRelic_potion_belt",
			&"OwnedRelic_gear_offers", &"OwnedRelic_reroll_discount", &"OwnedRelic_purchase_discount"], "all five other relics fill the lower row in purchase order")
		for rank in [1, 2]:
			stock_types(state, ["tithe_discount", "gear_offers", "reroll_discount"])
			await settle()
			var book = town.find_child("UpgradeStock", true, false).get_child(0)
			var caption := "The Seraphimiun\nTithing cost is halved" if rank == 1 else "The Necronomicon\nTithing cost is quartered"
			var artwork := "the_seraphimiun.png" if rank == 1 else "the_necronomicon.png"
			check(book.tooltip_text.begins_with(caption) and book.get_node("RelicIcon").texture.resource_path.ends_with(artwork), "tithe relic shows its book and tooltip")
			await shot("tithe_book_%d_%d" % [rank, dimensions.x])
			await click(book)
			check(state.town_services.levels.tithe_discount == rank and other_row.get_child_count() == 6
				and other_row.get_node("OwnedRelic_tithe_discount/Icon").texture.resource_path.ends_with(artwork), "the current book occupies one spot in the relic bar")
		check(life_row.get_global_rect().end.y < other_row.get_global_rect().position.y, "life relics sit above other relics")
		fits(bar, "owned relic display")
		await shot("relic_owned_%d" % dimensions.x)
		await click(town._back)
		check(bar.is_visible_in_tree() and life_row.get_child_count() == 2 and other_row.get_child_count() == 6, "both rows persist outside the store")
		await shot("relic_town_%d" % dimensions.x)
		check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(state).status == "loaded", "owned relic snapshot restored")
		await settle()
		check(life_row.get_child_count() == 2 and other_row.get_child_count() == 6 and life_row.get_node("OwnedRelic_maximum_lives/Count").text == "× 2",
			"both rows and life counts survive Resume")
		await click(town.find_child("TavernDestination", true, false))
		await click(town._tavern_story._proceed_button)
		await screen_settled(game)
		var combat = game._current_screen
		await click(combat._tavern_arrival_story._proceed_button)
		var relic_rect: Rect2 = bar.get_global_rect()
		check(bar.is_visible_in_tree() and relic_rect.end.x < combat._skill_cluster.get_global_rect().position.x
			and not relic_rect.intersects(combat._fight_button_row.get_global_rect()), "the full relic display clears the combat interface")
		await shot("relic_combat_%d" % dimensions.x)
	print("Relic layout: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
