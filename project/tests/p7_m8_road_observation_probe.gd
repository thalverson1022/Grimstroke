extends "res://tests/p7_m8_observation_probe.gd"
## Render the real Road departure, Boarceratops preparation, and one earned attempt.

const ROAD_COUNTERS := ["smoke_bomb", "shatter_bomb", "blood_vile", "vile_of_ichor", "fallen_angel"]


func run() -> void:
	var actual := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path()
	if SaveSystem.save_path == SaveSystem.SAVE_PATH or not Phase7AdventureBoundary.paths_valid() \
			or actual.to_lower() != (appdata + "/Grimstroke").to_lower() \
			or not SaveSystem.save_path.begins_with("res://reports/"):
		push_error("Run the Road observation in an isolated Phase 7 project.")
		quit(2)
		return
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(CHECKPOINT):
		_finish("blocked", "A rendered run and earned C8 or C15 town checkpoint are required.")
		return
	var checkpoint_error := _stage_earned_suspension()
	if not checkpoint_error.is_empty():
		_finish("failed", checkpoint_error)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	await size_to(Vector2i(1280, 720))
	var started := Time.get_ticks_msec()
	game._on_continue_pressed()
	await screen_settled(game)
	observation.navigation_ms.resume = Time.get_ticks_msec() - started
	measured_state = root.get_node("BuildState")
	if FileAccess.file_exists(SaveSystem.save_path) or not measured_state.can_begin_mountain_ascent() \
			or measured_state.completed_contract_count not in [8, 15]:
		_finish("blocked", "Resume did not reach an earned C8 or C15 town checkpoint eligible for Road departure. " + SaveSystem.last_error)
		return
	observation.scope = "One Boarceratops attempt from an earned checkpoint. A counter may be bought from current stock. A defeat counts as an observed outcome."
	observation.checkpoint = {"seed": measured_state.adventure_seed, "run_id": measured_state.phase7.run_id,
		"completed_contracts": measured_state.completed_contract_count, "wallet": measured_state.gold,
		"points": measured_state.earned_talent_points, "lives": measured_state.phase7.lives,
		"primary": measured_state.selected_trees[0].id, "carried_potions": measured_state.carried_potions.duplicate(true)}
	var town = game._current_screen
	var counter := await _obtain_visible_counter(town)
	var combat = await _depart_for_road(game, town)
	if combat == null:
		_finish("failed" if failed else "blocked", "The production Road preparation screen was not reached.")
		return
	await _inspect_road_map(game, combat)
	observation.preparation_before = _visible_defenses(combat)
	await _capture("05_road_defenses_before")
	await _prepare_counter(game, combat, counter)
	observation.preparation_after = _visible_defenses(combat)
	await _capture("07_road_defenses_prepared")
	await _observe_rendered_fight(game, combat)
	observation.road_result = measured_state.phase7.result.duplicate(true)
	observation.lives_after = measured_state.phase7.lives
	observation.unspent_potions = measured_state.carried_potions.duplicate(true)
	check(FileAccess.get_sha256(CHECKPOINT) == observation.checkpoint_sha256, "source Road checkpoint bytes remain unchanged")
	var settled_fight: bool = observation.get("combat", {}).get("status") == "settled"
	_finish("failed" if failed else ("observed" if settled_fight else "blocked"), "Road journey used real Town controls, owned resources and the native Fight and Skip flow.")


func _obtain_visible_counter(town) -> Dictionary:
	for id: String in ROAD_COUNTERS:
		for potion: Dictionary in measured_state.carried_potions:
			if potion.id == id:
				observation.potion_acquisition = {"status": "already_owned", "item": potion.duplicate(true)}
				return potion.duplicate(true)
	if measured_state.carried_potions.size() >= measured_state.potion_capacity():
		observation.potion_acquisition = {"status": "blocked", "reason": "The earned belt is full and contains no defense counter."}
		return {}
	await click(town.find_child("AlchemistDestination", true, false))
	for beat in range(3):
		if not town._alchemist_story.visible or not town._alchemist_story._proceed_button.is_visible_in_tree(): break
		await click(town._alchemist_story._proceed_button)
	var reveal_started := Time.get_ticks_msec()
	while town._shop_reveal != null and town._shop_reveal.active and Time.get_ticks_msec() - reveal_started < 15000:
		await process_frame
	var selected_index := -1
	for id: String in ROAD_COUNTERS:
		for index in measured_state.town_potion_offers.size():
			var offer: Dictionary = measured_state.town_potion_offers[index]
			if offer.id == id and measured_state.potion_purchase_error(offer).is_empty():
				selected_index = index
				break
		if selected_index >= 0: break
	var counter := {}
	var stock = town.find_child("PotionStock", true, false)
	if stock != null and selected_index >= 0 and selected_index < stock.get_child_count():
		var card := stock.get_child(selected_index) as Button
		var offer: Dictionary = measured_state.town_potion_offers[selected_index].duplicate(true)
		if card != null and card.is_visible_in_tree() and not card.disabled:
			var wallet: int = measured_state.gold
			var price: int = measured_state.potion_purchase_price(offer)
			await _move_to(card)
			await _capture("01_road_counter_at_alchemist")
			await click(card)
			if measured_state.town_potion_offers[selected_index].sold and measured_state.gold == wallet - price:
				counter = measured_state.carried_potions.back().duplicate(true)
				observation.potion_acquisition = {"status": "bought", "price": price, "item": counter}
	if counter.is_empty():
		observation.potion_acquisition = {"status": "blocked", "reason": "No enabled, affordable defense-counter card was bought from committed stock."}
	await click(town._back)
	return counter


func _depart_for_road(game, town):
	var started := Time.get_ticks_msec()
	await click(town.find_child("RoadDestination", true, false))
	var preview = town._road_preview
	if preview == null or not preview.is_visible_in_tree(): return null
	observation.navigation_ms.town_to_road_preview = Time.get_ticks_msec() - started
	var marker: Control = preview.node_buttons["boarceratops"]
	await _click_now(marker)
	await _move_to(marker)
	await _capture("02_road_preview_boarceratops")
	if preview.depart_button.disabled: return null
	await _click_now(preview.depart_button)
	var dialog = town.get_node_or_null("MountainDepartureConfirmation")
	if dialog == null: return null
	started = Time.get_ticks_msec()
	await dialog_click(dialog, dialog.get_ok_button())
	await screen_settled(game)
	var combat = game._current_screen
	if not measured_state.is_mountain_ascent() or not combat.has_method("_on_fight_pressed"): return null
	var intro_deadline := Time.get_ticks_msec() + 20000
	var photographed_intro := false
	while combat._road_intro != null and Time.get_ticks_msec() < intro_deadline:
		var story: Control = combat._road_intro._story
		if story != null and story.is_visible_in_tree() and story._proceed_button.is_visible_in_tree() \
				and not story._proceed_button.disabled:
			if not photographed_intro:
				await _capture("03_road_story")
				photographed_intro = true
			await _click_now(story._proceed_button)
		await process_frame
	if combat._road_intro != null: return null
	await settle()
	observation.navigation_ms.departure_and_story = Time.get_ticks_msec() - started
	return combat


func _inspect_road_map(game, combat) -> void:
	var map_button: Button = game._settings_menu_layer._navigation_buttons["map"]
	if not map_button.is_visible_in_tree() or map_button.disabled: return
	await click(map_button)
	if not combat._mountain_overlay.is_visible_in_tree(): return
	var marker: Control = combat._mountain_map.node_buttons["boarceratops"]
	await _move_to(marker)
	await _capture("04_road_active_map")
	await click(map_button)
	if combat._mountain_overlay.is_visible_in_tree(): await _physical_key(KEY_ESCAPE)
	await settle()


func _prepare_counter(game, combat, counter: Dictionary) -> void:
	if counter.is_empty():
		observation.counter = {"status": "blocked", "reason": "No earned defense counter was available for this attempt."}
		return
	var drawers = game._drawer_layer
	if not drawers.inventory.is_open: await click(drawers.inventory_button)
	var index := -1
	for position in measured_state.carried_potions.size():
		if measured_state.carried_potions[position].instance_id == counter.instance_id:
			index = position
			break
	var slot := drawers.gear_panel.find_child("PotionBeltSlot%d" % index, true, false) as Button
	if index < 0 or slot == null:
		observation.counter = {"status": "blocked", "reason": "Owned item did not appear in the potion belt."}
		return
	drawers.inventory_scroll.ensure_control_visible(slot)
	await settle()
	await _click_now(slot)
	var menu: PopupMenu = drawers.gear_panel._potion_use_menu
	var can_use := menu.visible and menu.item_count > 0 and menu.get_item_text(0) == "Use" and not menu.is_item_disabled(0)
	observation.counter = {"status": "menu_blocked", "item": counter, "can_use": can_use}
	if can_use:
		await _capture("06_road_potion_use_menu")
		# The same visible Use action and signal as the ordinary potion UI.
		menu.id_pressed.emit(menu.get_item_id(0))
		await settle()
		var applied: bool = measured_state.applied_fight_potions.any(func(potion: Dictionary) -> bool:
			return potion.instance_id == counter.instance_id)
		observation.counter.status = "prepared" if applied else "not_applied"
		observation.counter.attempt_effects = measured_state.POTION_CATALOG.attempt_effects(measured_state.applied_fight_potions)
	if menu.visible: menu.hide()
	if drawers.inventory.is_open and not drawers.inventory_button.disabled: await click(drawers.inventory_button)


func _visible_defenses(combat) -> Dictionary:
	var target: Monster = measured_state.current_target_monster()
	var chips := {}
	for chip: Control in combat._hud_effect_row.get_children():
		if chip.is_visible_in_tree(): chips[chip.get_meta("effect_id", chip.name)] = chip.tooltip_text
	return {"target": target.display_name, "hp": target.hp, "base_armor": target.armor, "base_block": target.block,
		"base_absorb": target.absorb, "base_poison_resistance": target.poison_resistance,
		"armor_tooltip": combat._hud_armor_icon.tooltip_text, "effects": chips, "timer_label": combat._fight_timer_label.text}
