extends "res://tests/p7_m4_t5_potions_test.gd"

const UPGRADES = preload("res://scripts/systems/town_upgrade_catalog.gd")
const SAVE_FIELDS := [
	"gold", "inventory", "shop_offers", "town_shop_slots", "town_potion_offers", "town_upgrade_offers",
	"town_services", "relic_purchase_order", "carried_potions", "applied_fight_potions",
	"shop_round_index", "shop_reroll_count", "shop_reroll_cost",
]

func offer_index(offers: Array, id: String) -> int:
	for index in offers.size():
		if offers[index].id == id: return index
	return -1


func journey_seed() -> int:
	var services := UPGRADES.fresh()
	services.initialized = true
	# Choose a reproducible Adventure with both upgrades and Chrono in natural stock.
	for seed_value in range(1, 10000):
		var offers := UPGRADES.generate(seed_value, 0, "fixture", services)
		if offer_index(offers, "gear_offers") < 0 or offer_index(offers, "potion_belt") < 0: continue
		if offer_index(POTIONS.generate(seed_value, 0, "fixture"), "chrono_potion") < 0: continue
		var upgraded := services.duplicate(true)
		upgraded.levels.gear_offers = 1
		upgraded.levels.potion_belt = 1
		if offer_index(UPGRADES.generate(seed_value, 1, "fixture", upgraded), "gear_offers") >= 0: return seed_value
	return -1


func stock_snapshot(state) -> Array:
	return [state.town_shop_slots.duplicate(true), state.town_potion_offers.duplicate(true), state.town_upgrade_offers.duplicate(true)]


func trade_snapshot(state) -> Dictionary:
	var serialized := SaveSystem._serialize(state)
	var result := {}
	for field in SAVE_FIELDS: result[field] = serialized[field]
	return canonical_snapshot(result)


func suspend_and_resume(game, state, scene, label: String) -> bool:
	var expected := trade_snapshot(state)
	game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	var saved: bool = game._current_screen != scene and SaveSystem.has_save()
	check(saved, label + ": Save & Quit parks the Adventure at Title")
	if not saved: return false
	game._on_continue_pressed()
	await screen_settled(game)
	var restored := trade_snapshot(state)
	var difference := first_difference(expected, restored)
	check(no_generations() and difference.is_empty(), label + ": Resume restores exact trading and potion state " + difference)
	return no_generations() and difference.is_empty()


func open_store(town, name_suffix: String) -> void:
	await click(town.find_child(name_suffix + "Destination", true, false))
	if name_suffix == "Shop":
		while town._shop_reveal.active: await process_frame


func buy_relic(town, state, id: String) -> bool:
	var index := offer_index(state.town_upgrade_offers, id)
	check(index >= 0, id + " is offered in natural stock")
	if index < 0: return false
	var offer: Dictionary = state.town_upgrade_offers[index].duplicate()
	var gold_after: int = state.gold - UPGRADES.price(id, offer.level)
	await click(town.find_child("UpgradeStock", true, false).get_child(index))
	var bought: bool = state.gold == gold_after and state.town_services.levels[id] == offer.level and state.town_upgrade_offers[index].sold
	check(bought, id + " purchase charges once and leaves a sold slot")
	check(not state.town_relic_transaction(offer.offer_id, state.phase7.revision) and state.gold == gold_after, id + " duplicate purchase cannot charge")
	return bought


func journey(game, state, seed_value: int) -> void:
	game._on_new_game_pressed(seed_value)
	await screen_settled(game)
	state.introduction_pending = false
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await screen_settled(game)
	var town = game._current_screen
	state.shop_intro_beat = 2
	state.alchemist_intro_beat = 3

	await open_store(town, "Shop")
	check(town._shop_cards.size() == 3, "fresh Shop displays three gear cards")
	await click(town._shop_cards[0].card)
	check(state.town_shop_slots[0].sold, "first gear slot is sold")
	var initial := stock_snapshot(state)
	await click(town._back)
	await open_store(town, "Alchemist")
	if not await buy_relic(town, state, "gear_offers"): return
	check(state.town_shop_slots.size() == 6 and state.town_shop_slots.slice(0, 3) == initial[0] and state.town_potion_offers == initial[1], "Silver Guild Coin appends three slots and preserves sold gear and exact potion stock")
	if not await buy_relic(town, state, "potion_belt"): return
	var chrono_index := offer_index(state.town_potion_offers, "chrono_potion")
	check(chrono_index >= 0, "Chrono is in naturally drawn stock")
	if chrono_index < 0: return
	for index in [chrono_index, (chrono_index + 1) % 3]:
		var offer: Dictionary = state.town_potion_offers[index].duplicate()
		var gold_after: int = state.gold - state.potion_purchase_price(offer)
		await click(town.find_child("PotionStock", true, false).get_child(index))
		check(state.town_potion_offers[index].sold and state.gold == gold_after, "potion purchase charges the displayed price and sells out the exact slot")
		check(not town._potion_transact("buy", offer.offer_id, state.phase7.revision) and state.gold == gold_after, "duplicate potion purchase is inert")
	check(state.carried_potions.size() == 2 and state.carried_potions[0].id == "chrono_potion", "purchases deliver exact copies in belt order")
	if state.carried_potions.size() != 2: return
	var chrono: Dictionary = state.carried_potions[0].duplicate()
	var other: Dictionary = state.carried_potions[1].duplicate()
	await click(town._back)
	await open_store(town, "Shop")
	var before_reroll := stock_snapshot(state)
	var gold_after_reroll: int = state.gold - state.shop_reroll_cost
	await click(town._shop_reroll)
	while town._shop_reveal.active: await process_frame
	check(state.gold == gold_after_reroll and state.shop_reroll_count == 1 and state.shop_reroll_cost > 5, "paid reroll charges once and escalates")
	check(state.town_shop_slots != before_reroll[0] and stock_snapshot(state).slice(1) == before_reroll.slice(1), "paid reroll leaves exact potion and relic stock")
	await click(town._shop_cards[0].card)
	if not await suspend_and_resume(game, state, town, "Town after purchases and paid reroll"): return

	var before_expeditions := stock_snapshot(state)
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "depart for tutorial")
	for index in RunFlow.tavern_encounter_count():
		check(state.choose_current_tavern_encounter(), "enter tutorial encounter " + str(index))
		win_current(state)
		if index + 1 == RunFlow.tavern_encounter_count():
			check(state.complete_expedition_to_town(), "complete tutorial")
		else:
			check(state.continue_after_win(), "continue tutorial")
	check(stock_snapshot(state) == before_expeditions, "tutorial preserves exact paid and sold stock")
	check(state.acknowledge_ghit_introduction(), "unlock contract selection")
	var first_offer: ContractDef = state.pending_contract_offers[0]
	check(state.reserve_adventure_offer(state.contract_offer_key(first_offer), state.phase7.revision, state.next_adventure_action_id()), "reserve first contract")
	check(state.depart_adventure("contract", state.phase7.revision, state.next_adventure_action_id()), "depart to first contract map")
	game._show_adventure_destination()
	await screen_settled(game)
	var screen = game._current_screen
	var lives: int = state.phase7.lives
	var fee: int = state.shop_reroll_cost
	screen._on_contract_abandon_requested()
	var dialog = screen.get_node_or_null("AbandonContractConfirmation")
	check(dialog != null, "contract abandonment uses its confirmation")
	if dialog == null: return
	dialog.confirmed.emit()
	dialog.confirmed.emit()
	await screen_settled(game)
	check(state.can_visit_town() and state.pending_contract_offers.size() == 2 and state.phase7.lives == lives, "repeated pre-entry abandonment confirmation removes one contract and spends no life")
	check(stock_snapshot(state) == before_expeditions and state.shop_reroll_cost == fee and state.shop_reroll_count == 1, "abandonment preserves exact offers, sold slots and escalation")

	var offer: ContractDef = state.pending_contract_offers[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer), offer.offer_node.next_nodes[0].id, state.phase7.revision, state.next_adventure_action_id()), "enter encounter on remaining contract")
	state.rotation.assign(state.unlocked_skills().slice(0, 1))
	state.set_locked(true)
	game._show_adventure_destination()
	await screen_settled(game)
	screen = game._current_screen
	var drawer = screen.shared_drawers
	if not drawer.inventory.is_open: drawer.toggle_inventory()
	await settle()
	var slot = drawer.gear_panel._potion_belt.get_child(0)
	drawer.inventory_scroll.ensure_control_visible(slot)
	await settle()
	var base_duration: int = state.current_target_duration_ms()
	await open_potion_menu(slot)
	var menu: PopupMenu = drawer.gear_panel._potion_use_menu
	check(menu.visible and not menu.is_item_disabled(0) and menu.is_item_disabled(1), "purchased potion has combat-only Use from the belt")
	menu.id_pressed.emit(menu.get_item_id(0))
	var cue = screen.find_child("PotionUseCue", true, false)
	check(cue != null and not cue.thrown, "purchased Chrono plays drink animation")
	check(state.carried_potions == [other] and state.applied_fight_potions == [chrono], "Use spends the purchased copy exactly once")
	var extra_ms: int = POTIONS.attempt_effects([chrono]).extra_ms
	var duration_ms := base_duration + extra_ms
	check(screen._fight_timer_label.text == screen._format_fight_timer_ms(duration_ms, false) and not screen._playback_active, "Chrono applies to the static timer without starting combat")
	await shot("purchased_chrono")
	if not await suspend_and_resume(game, state, screen, "Combat with carried and applied potions"): return
	screen = game._current_screen
	state.set_locked(true)
	screen._set_playback_speed(1.0)
	await click(screen._enemy_panel.fight_button())
	check(screen._playback_active and state.applied_fight_potions.is_empty() and state.carried_potions == [other], "Fight starts playback, retires the applied effect, and preserves the other copy")
	screen._skip_playback()
	await settle()
	if state.last_fight_won:
		check(state.claim_current_reward(), "claim the resolved fight reward")
		while state.has_pending_reward_choice():
			if not state.skip_pending_reward_gear(): break
	else:
		check(state.retry_current_encounter(), "retry the resolved fight without a potion")
		win_current(state)
	var initial_cycle: int = state.shop_round_index
	var services: Dictionary = state.town_services.duplicate(true)
	var finished := false
	for index in 20:
		if state.current_route_node.next_nodes.is_empty():
			finished = state.complete_expedition_to_town()
			break
		if not state.continue_after_win() or not state.choose_contract_route_node(state.current_route_node.next_nodes[0]): break
		win_current(state)
	check(finished and state.completed_contract_count == 1 and state.shop_round_index == initial_cycle + 1, "finish actual generated contract and advance stock cycle once")
	if not finished: return
	var refreshed := stock_snapshot(state)
	for index in refreshed.size():
		check(refreshed[index] != before_expeditions[index] and refreshed[index].all(func(entry): return not entry.sold), "contract refreshes stock set " + str(index))
	check(state.town_potion_offers == POTIONS.generate(seed_value, state.shop_round_index, state.phase7.run_id), "refreshed potion stock matches the weighted distinct draw")
	check(state.town_services == services and state.shop_reroll_count == 0 and state.shop_reroll_cost == 5, "completion retains relic levels and resets gear reroll escalation")
	check(not state.complete_expedition_to_town() and stock_snapshot(state) == refreshed, "duplicate completion cannot refresh stock again")
	game._show_adventure_destination()
	await screen_settled(game)
	town = game._current_screen
	await open_store(town, "Shop")
	check(town._shop_cards.size() == 6, "refresh preserves six-offer upgrade")
	if not state.can_add_inventory_item():
		check(town.inventory_sale_commit(state.inventory[0]), "sell one carried item to free a backpack slot")
		await settle()
	var purchased_gear_id: String = town._shop_cards[0].offer.instance_id
	await click(town._shop_cards[0].card)
	check(state.town_shop_slots.any(func(entry): return entry.instance_id == purchased_gear_id and entry.sold), "sell out one slot before second expansion")
	var six_offer_stock := stock_snapshot(state)
	await click(town._back)
	await open_store(town, "Alchemist")
	if not await buy_relic(town, state, "gear_offers"): return
	check(state.town_shop_slots.size() == 9 and state.town_shop_slots.slice(0, 6) == six_offer_stock[0] and state.town_potion_offers == six_offer_stock[1], "Golden Guild Coin appends three gear slots and preserves six exact slots")
	check(state.relic_purchase_order == ["potion_belt", "gear_offers"], "Golden Coin replaces Silver at the newest ownership position")
	await click(town._back)
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await open_store(town, "Shop")
		var gear_grid: GridContainer = town._shop_cards[0].card.get_parent()
		check(gear_grid.get_child_count() == 9 and town._shop_cards.size() == 8, "nine gear cells including the sold slot")
		for card in gear_grid.get_children(): fits(card, "gear cell")
		fits(town._shop_reroll, "reroll control")
		await shot("nine_gear_offers_%d" % dimensions.x)
		await click(town._back)
		await open_store(town, "Alchemist")
		var potions = town.find_child("PotionStock", true, false)
		var relics = town.find_child("UpgradeStock", true, false)
		check(potions.get_child_count() == 3, "Alchemist still shows three potion offers")
		for card in potions.get_children(): fits(card, "potion card")
		for card in relics.get_children():
			fits(card, "relic card")
			check(is_equal_approx(card.size.x, card.size.y), "relic card stays square")
		await shot("three_potion_offers_%d" % dimensions.x)
		await click(town._back)
	await suspend_and_resume(game, state, town, "Town after the contract refresh and Golden Coin")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated T6 profile")
	var seed_value := journey_seed()
	check(seed_value > 0, "found natural stock for the journey")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	await size_to(Vector2i(1280, 720))
	if seed_value > 0: await journey(game, root.get_node("BuildState"), seed_value)
	print("M4 T6 integration: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
