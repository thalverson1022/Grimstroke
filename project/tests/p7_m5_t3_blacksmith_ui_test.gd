extends "res://tests/p7_gear_drag_test.gd"

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated Blacksmith profile")
	var old_preferences := ConfigFile.new()
	old_preferences.set_value("forge", "skip_modify_confirmation", true)
	check(old_preferences.save("user://forge_preferences.cfg") == OK, "seed the retired account-wide Temper preference")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await prepare_town(game, false, false)
		check(not state.skip_temper_confirmation, "fresh Adventure restores the Temper warning")
		await check_forge(game, town, state, str(dimensions.x))
		if failed: break
	game.queue_free()
	await process_frame
	print("Blacksmith UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_forge(game, town, state, width: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 75201
	var basic := GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.WEAPON, rng)
	var unique := GearGenerator.generate(GearItem.Tier.UNIQUE, GearItem.SlotType.TRINKET, rng)
	var chaos := mixed_chaos_gear(rng)
	var cursed := GearGenerator.generate(GearItem.Tier.CURSED, GearItem.SlotType.HELM, rng)
	check(basic != null and unique != null and chaos != null and cursed != null, "service gear fixtures exist")
	if basic == null or unique == null or chaos == null or cursed == null: return
	var candidate = SaveSystem.detached_candidate(state)
	candidate.gold = 2000
	candidate.blacksmith_intro_beat = 3
	candidate.equipped_weapon = basic
	candidate.equipped_helm = cursed
	candidate.inventory = [unique, chaos, basic] as Array[GearItem]
	if not commit_fixture(state, candidate, "owned fixtures commit through the Adventure boundary"): return
	var basic_id: String = state.equipped_weapon.instance_id
	var unique_id: String = state.inventory[0].instance_id
	var chaos_id: String = state.inventory[1].instance_id
	var duplicate_id: String = state.inventory[2].instance_id
	var basic_slot: String = state.equipped_weapon.affixes[0].slot_token
	var cursed_id: String = state.equipped_helm.instance_id
	var drawback_slot := ""
	for affix: StatModifier in state.equipped_helm.affixes:
		if affix.is_drawback: drawback_slot = affix.slot_token
	var gold_before: int = state.gold
	var revision_before: int = state.phase7.revision

	await pointer(town.find_child("BlacksmithDestination", true, false))
	var forge = town.find_child("ForgeInterface", true, false)
	check(is_instance_valid(forge) and town._background.flip_h, "Blacksmith opens with mirrored background")
	if not is_instance_valid(forge): return
	var inventory = game._drawer_layer.inventory
	var gear = game._drawer_layer.gear_panel
	check(inventory.fixed_open and inventory.is_open and town.fixed_inventory_required(), "Inventory is open and fixed")
	check(forge.artwork != null and not forge.slot.has_focus() and forge.slot.size.x == forge.slot.size.y, "Forge keeps its artwork, square slot and unfocused initial state")
	check(forge._actions.reroll.text == "Temper" and forge._actions.forge.text == "Imbue", "main service tabs have exact labels and no prices")
	check(town._title.text.is_empty() and forge.find_child("ForgeGearCaption", true, false) == null and forge.find_child("ClearForgeSelection", true, false) == null, "main interface keeps its minimal layout")
	var layout: Rect2 = town._main_panel.get_global_rect()
	var art := forge.find_child("ForgeAnvilArt", true, false) as TextureRect
	var art_rect := art.get_global_rect()
	check(is_equal_approx(art_rect.position.x - layout.position.x, 2.0) and is_equal_approx(art_rect.position.y - layout.position.y, 2.0) and is_equal_approx(layout.end.x - art_rect.end.x, 2.0), "anvil artwork meets the left, top and right frame edges")
	check_layout(town, forge, inventory, layout)
	await shot("blacksmith_empty_" + width)
	await pointer(forge._actions.reroll)
	check(forge.drawer.visible and forge.transaction_button.disabled and forge._stat_list.get_child_count() == 0, "Temper opens an empty drawer with disabled transaction")
	check(forge.transaction_button.get_node("TransactionIcon").texture != null and forge.transaction_button.find_child("PriceLabel", true, false).text == "—", "empty Temper drawer uses the shop dice and price pill without an actual quote")
	check_layout(town, forge, inventory, layout)
	await shot("blacksmith_modify_empty_" + width)
	await pointer(forge._actions.reroll)
	check(not forge.drawer.visible and forge.find_child("CloseForgeDrawer", true, false) == null, "pressing Temper again slides the drawer closed")
	await pointer(forge._actions.forge)
	check(forge.drawer.visible and forge._drawer_action == "forge" and forge.transaction_button.disabled and forge._stat_list.get_child_count() == 0, "Forge opens the same empty drawer")
	var drawer_starts: Array[float] = []
	var record_open := func():
		if forge.drawer.visible: drawer_starts.append(forge._drawer_panel.position.x)
	forge.drawer.visibility_changed.connect(record_open)
	forge._actions.reroll.pressed.emit()
	check(forge._drawer_title.text == "Imbue" and forge.drawer.visible, "outgoing Forge content stays visible while the drawer retracts")
	await settle()
	forge.drawer.visibility_changed.disconnect(record_open)
	check(drawer_starts.size() == 1 and is_equal_approx(drawer_starts[0], -forge.DRAWER_WIDTH), "Temper starts opening from the fully closed position")
	check(forge.drawer.visible and forge._drawer_action == "reroll" and is_zero_approx(forge._drawer_panel.position.x), "Temper finishes opening after Forge closes")

	await choose_item(forge, gear, state, duplicate_id)
	check(forge.selected_item == state.inventory[2] and forge.drawer.visible and forge._stat_list.get_child_count() == basic.affixes.size(), "equally named carried item fills the open drawer by instance ID")
	var before_drag := ownership_signature(state)
	var ground := root.get_visible_rect().size * Vector2(0.18, 0.23)
	await begin_mouse_drag_to(forge.slot, ground)
	await escape_drag()
	await release_mouse_drag(ground)
	check(forge.selected_item_id == duplicate_id and forge.drawer.visible and ownership_signature(state) == before_drag, "Escape cancels drag without closing the drawer or changing ownership")
	await begin_mouse_drag_to(forge.slot, ground)
	await release_mouse_drag(ground)
	check(forge.selected_item_id == duplicate_id, "background drop keeps the anvil item staged")
	await pointer(forge.slot)
	check(forge.selected_item_id.is_empty() and forge.drawer.visible and forge._stat_list.get_child_count() == 0 and forge.transaction_button.disabled and ownership_signature(state) == before_drag, "click returns the item to its original slot and empties the open drawer")
	await choose_item(forge, gear, state, duplicate_id)
	forge.slot.grab_focus()
	await press_key(KEY_DELETE)
	check(forge.selected_item_id.is_empty() and forge.drawer.visible and ownership_signature(state) == before_drag, "Delete clears the focused slot without closing the drawer or changing ownership")
	await choose_item(forge, gear, state, basic_id)
	check(forge.selected_item == state.equipped_weapon and forge.transaction_button.disabled and forge.transaction_button.find_child("PriceLabel", true, false).text == "17g", "equipped gear fills the Temper drawer with its initial fee and no chosen stat")
	check(forge.slot.tooltip_text.contains(state.equipped_weapon.display_name), "selected item name is available from the slot tooltip")
	await choose_stat(forge, basic_slot)
	check_layout(town, forge, inventory, layout)
	check(not (forge._stat_rows[basic_slot] as Button).text.begins_with("Stat "), "Temper rows show just the stat")
	await shot("blacksmith_modify_target_" + width)
	var dialog: ConfirmationDialog = await open_trade(forge)
	if dialog == null: return
	var copy := dialog.dialog_text
	check(copy == "Only one stat can be rerolled. Are you sure?" and dialog.find_child("SkipTemperConfirmation", true, false) is CheckBox, "Temper confirmation uses short copy and an opt-out checkbox")
	check(dialog.size.y < 240, "Temper confirmation keeps the warning, checkbox and actions within a compact dialog")
	check(dialog.gui_get_focus_owner() == null, "compact confirmation has no unsolicited focus")
	await shot("blacksmith_reroll_" + width)
	dialog.canceled.emit()
	dialog.confirmed.emit()
	await settle()
	check(state.gold == gold_before and state.phase7.revision == revision_before and state.equipped_weapon.selected_affix_slot == "" and forge.drawer.visible, "cancel and late confirmation keep wallet and stat intact")

	dialog = await open_trade(forge)
	if dialog == null: return
	var before_replace: GearItem = forge.selected_item
	candidate = SaveSystem.detached_candidate(state)
	candidate.gold += 1
	var updated: bool = commit_fixture(state, candidate, "unrelated commit replaces detached Resources")
	check(updated and forge.selected_item != before_replace and forge.selected_item == state.equipped_weapon and forge.selected_stat == basic_slot, "detached unrelated commit preserves item and target selection")
	dialog.confirmed.emit()
	await settle()
	check(state.gold == gold_before + 1 and state.equipped_weapon.successful_rerolls == 0 and forge.slot.tooltip_text.contains("no longer current"), "stale confirmation explains rejection without charging")

	dialog = await open_trade(forge)
	if dialog == null: return
	dialog.confirmed.emit()
	dialog.confirmed.emit()
	await settle()
	check(state.gold == gold_before + 1 - 17 and state.equipped_weapon.successful_rerolls == 1 and state.equipped_weapon.selected_affix_slot == basic_slot, "Temper charges, resolves and locks target exactly once")
	var row: Button = forge._stat_rows[basic_slot]
	check(forge.selected_item == state.equipped_weapon and forge.selected_stat == basic_slot and row.text.contains(StatModifierFormatter.format(state.equipped_weapon.affixes[0])) and row.text.contains("locked"), "drawer refreshes the live roll and locked target")
	check(not forge.transaction_button.disabled and forge.transaction_button.find_child("PriceLabel", true, false).text == "35g", "reroll remains enabled for the locked target with its doubled price")
	check_layout(town, forge, inventory, layout)
	await shot("blacksmith_modify_locked_" + width)
	check(not forge.slot.tooltip_text.contains("Modified for") and not forge.slot.tooltip_text.contains("→"), "hover omits the reroll recap")
	await check_tooltip_marker(forge, "RerolledStatIcon", basic_slot, width)
	dialog = await open_trade(forge)
	if dialog == null: return
	check(forge.transaction_button.find_child("PriceLabel", true, false).text == "35g", "repeat action shows the doubled fee")
	dialog.confirmed.emit()
	await settle()
	check(state.gold == gold_before + 1 - 17 - 35 and state.equipped_weapon.successful_rerolls == 2 and forge.transaction_button.find_child("PriceLabel", true, false).text == "70g" and forge.selected_stat == basic_slot, "repeat modifies the locked stat and advances the price again")

	await pointer(forge._actions.forge)
	await choose_stat(forge, basic_slot)
	await shot("blacksmith_forge_target_" + width)
	dialog = await open_trade(forge)
	if dialog == null: return
	check(forge.transaction_button.find_child("PriceLabel", true, false).text == "90g" and forge.transaction_button.text.is_empty() and forge.transaction_button.get_node("TransactionIcon").texture == CardStyle.forged_stat_icon() and dialog.dialog_text.begins_with("Imbue Odds\n100%") and dialog.dialog_text.contains("Permanently locks"), "Forge action shows its fee and confirmation begins with its odds")
	await shot("blacksmith_forge_" + width)
	dialog.confirmed.emit()
	dialog.confirmed.emit()
	await settle()
	check(state.gold == gold_before + 1 - 17 - 35 - 90 and state.equipped_weapon.forge_locked and state.equipped_weapon.forged_affix_slot == basic_slot, "Forge charges and locks exactly once")
	row = forge._stat_rows[basic_slot]
	check(forge.drawer.visible and forge.transaction_button.disabled and row.disabled and forge.selected_stat == basic_slot and row.text.contains("imbued") and row.text.contains(StatModifierFormatter.format(state.equipped_weapon.affixes[0])) and forge.slot.tooltip_text.contains("Permanently locked after imbuing"), "completed Forge stays open and displays the actual locked result")
	check_layout(town, forge, inventory, layout)
	await shot("blacksmith_locked_" + width)
	check(not forge.slot.tooltip_text.contains("Forged for"), "hover omits the forge recap")
	await check_tooltip_marker(forge, "ForgedStatIcon", basic_slot, width)
	await pointer(forge._actions.reroll)
	check(forge.drawer.visible and forge.transaction_button.disabled and forge._stat_rows[basic_slot].disabled, "Temper remains inspectable on a permanently forged item")

	await choose_item(forge, gear, state, unique_id)
	await pointer(forge._actions.forge)
	var special_slots := []
	for stat in forge.selected_item.affixes:
		if stat.category == StatModifier.StatCategory.SPECIAL: special_slots.append(stat.slot_token)
	check(not special_slots.is_empty() and forge._stat_rows[special_slots[0]].disabled and forge._stat_list.get_child_count() == unique.affixes.size(), "Unique drawer displays its special stat but keeps it unavailable")
	check_layout(town, forge, inventory, layout)
	await shot("blacksmith_unique_" + width)

	await choose_item(forge, gear, state, cursed_id)
	await pointer(forge._actions.reroll)
	check(not drawback_slot.is_empty() and not forge._stat_rows[drawback_slot].disabled, "Temper enables the eligible curse stat")
	await pointer(forge._actions.forge)
	check(forge._stat_rows[drawback_slot].disabled, "Forge displays the curse stat as unavailable")
	await pointer(forge._actions.reroll)
	await choose_stat(forge, drawback_slot)
	var cursed_fee: int = state.blacksmith_quote("reroll", cursed_id, drawback_slot).fee
	dialog = await open_trade(forge)
	if dialog == null: return
	dialog.confirmed.emit()
	await settle()
	var locked_count := 0
	for token in forge._stat_rows:
		if forge._stat_rows[token].disabled: locked_count += 1
	check(locked_count == cursed.affixes.size() - 1 and forge.selected_stat == drawback_slot and not forge.transaction_button.disabled, "all other Curse rows stay visible and disabled after choosing the permanent stat")

	await choose_item(forge, gear, state, chaos_id)
	check(forge.drawer.visible and forge.transaction_button.disabled and forge.transaction_button.tooltip_text.contains("cannot be rerolled"), "Chaos stays inspectable but unavailable in Modify")
	await pointer(forge._actions.forge)
	var chaos_targets: Array = state.blacksmith_quote("forge", chaos_id, "").targets
	var preferred: String = chaos_targets[0].slot_token
	await choose_stat(forge, preferred)
	dialog = await open_trade(forge)
	if dialog == null: return
	copy = dialog.dialog_text
	check(forge.transaction_button.find_child("PriceLabel", true, false).text == "220g" and copy.begins_with("Imbue Odds") and copy.contains("80%") and not copy.contains("split 20% evenly") and copy.contains("chance of worsening a Chaos stat") and copy.contains("becomes more harmful"), "Chaos confirmation shows preferred, accidental and harmful odds")
	await shot("blacksmith_chaos_" + width)
	dialog.confirmed.emit()
	await settle()
	check(state.gold == gold_before + 1 - 17 - 35 - 90 - cursed_fee - 220 and state.inventory[1].instance_id == chaos_id and state.inventory[1].forge_locked and forge.selected_item == state.inventory[1], "carried Forge updates the same backpack position and charges its exact fee")

	await press_key(KEY_ESCAPE)
	await settle()
	check(not forge.drawer.visible and town.destination == "Blacksmith" and forge.selected_item_id == chaos_id, "Escape closes the service drawer before Leave and preserves selected gear")
	check_layout(town, forge, inventory, layout)
	await choose_item(forge, gear, state, unique_id)
	await pointer(forge._actions.forge)
	var unique_targets: Array = state.blacksmith_quote("forge", unique_id, "").targets
	await choose_stat(forge, unique_targets[0].slot_token)
	dialog = await open_trade(forge)
	if dialog == null: return
	var pre_leave: int = state.gold
	town.navigate_destination("")
	dialog.confirmed.emit()
	await settle()
	check(town.destination == "" and not town._background.flip_h and state.gold == pre_leave and not state.inventory[0].forge_locked and town.find_child("ForgeServiceDrawer", true, false) == null, "Leave invalidates confirmation and removes the drawer")
	await pointer(town.find_child("BlacksmithDestination", true, false))
	forge = town.find_child("ForgeInterface", true, false)
	check(forge != null and not forge.drawer.visible and town.find_children("ForgeServiceDrawer", "Control", true, false).size() == 1, "returning to the Blacksmith mounts one closed drawer")
	if forge == null: return
	var previous_motion := CombatEffectIcons.reduced_motion
	CombatEffectIcons.reduced_motion = true
	forge._actions.reroll.pressed.emit()
	check(forge.drawer.visible and is_zero_approx(forge._drawer_panel.position.x), "reduced motion opens the drawer immediately")
	forge.dismiss_picker()
	check(not forge.drawer.visible, "reduced motion closes the drawer immediately")
	CombatEffectIcons.reduced_motion = previous_motion
	if width == "1280":
		await choose_item(forge, gear, state, duplicate_id)
		await pointer(forge._actions.reroll)
		var repeat_token: String = forge.selected_item.affixes[0].slot_token
		await choose_stat(forge, repeat_token)
		dialog = await open_trade(forge)
		if dialog == null: return
		var skip := dialog.find_child("SkipTemperConfirmation", true, false) as CheckBox
		skip.button_pressed = true
		dialog.confirmed.emit()
		await settle()
		check(state.skip_temper_confirmation and not state.skip_contract_departure_confirmation,
			"accepting the checkbox remembers only this Adventure's Temper opt-out")
		await pointer(forge.transaction_button)
		check(forge._confirmation == null and forge.selected_item.successful_rerolls == 2, "opted-out repeat reroll resolves once without a confirmation")
		var restored = state.get_script().new()
		check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(restored).status == "loaded"
			and restored.skip_temper_confirmation and not restored.skip_contract_departure_confirmation,
			"Resume retains the Temper opt-out")
		restored.free()


func check_tooltip_marker(forge, expected: String, token: String, width: String) -> void:
	var tooltip: Control = forge.slot._make_custom_tooltip(forge.slot.tooltip_text)
	check(tooltip != null, "anvil uses the shared gear tooltip")
	if tooltip == null: return
	var other := "RerolledStatIcon" if expected == "ForgedStatIcon" else "ForgedStatIcon"
	var marker := tooltip.find_child(expected, true, false) as TextureRect
	check(marker != null and tooltip.find_child(other, true, false) == null, "tooltip shows only the active modification marker")
	if marker != null:
		var label := marker.get_parent().get_child(0) as RichTextLabel
		for affix: StatModifier in forge.selected_item.affixes:
			if affix.slot_token == token:
				check(label != null and label.get_parsed_text() == StatModifierFormatter.format(affix), "marker sits beside the changed stat")
				break
	tooltip.z_index = 2000
	root.add_child(tooltip)
	tooltip.position = forge.slot.get_global_rect().end + Vector2(8, -18)
	await process_frame
	await shot("blacksmith_tooltip_" + expected + "_" + width)
	root.remove_child(tooltip)
	tooltip.queue_free()


func check_layout(town, forge, inventory, initial_rect: Rect2) -> void:
	var panel_rect: Rect2 = town._main_panel.get_global_rect()
	var drawer_rect: Rect2 = forge.drawer.get_global_rect()
	var reserved := panel_rect.merge(drawer_rect)
	var centered := reserved.get_center().distance_to(root.get_visible_rect().get_center()) <= 1.5
	check(panel_rect == initial_rect and centered, "main Forge stays fixed in the centered service area (initial %s, current %s)" % [initial_rect, panel_rect])
	check(drawer_rect.position.x > panel_rect.end.x and drawer_rect.end.x <= inventory.get_global_rect().position.x and panel_rect.size.x < 550 and panel_rect.size.y < 450, "Forge and right drawer fit between the margins and fixed Inventory")
	for control: Control in [forge.slot, forge._actions.reroll, forge._actions.forge]:
		check(panel_rect.grow(1.0).encloses(control.get_global_rect()), str(control.name) + " fits within the main Forge")
	if forge.drawer.visible:
		check(drawer_rect.grow(1.0).encloses(forge.transaction_button.get_global_rect()), "transaction button stays inside the drawer")


func choose_item(forge, gear, state, item_id: String) -> void:
	await mouse_drag(owned_control(gear, state, item_id), forge.slot)
	check(forge.selected_item_id == item_id, "real drag selects owned item " + item_id.get_slice("/", 2))


func choose_stat(forge, token: String) -> void:
	var row: Button = forge._stat_rows.get(token)
	check(forge.drawer.visible and forge._confirmation == null and row != null and not row.disabled, "eligible target appears in the drawer before confirmation")
	if row == null or row.disabled: return
	forge._drawer_scroll.ensure_control_visible(row)
	await process_frame
	await pointer(row)
	check(forge.selected_stat == token and not forge.transaction_button.disabled and forge._confirmation == null, "selecting the stat enables the separate transaction control without confirming")


func open_trade(forge) -> ConfirmationDialog:
	await pointer(forge.transaction_button)
	var dialog: ConfirmationDialog = forge._confirmation
	check(is_instance_valid(dialog) and dialog.visible, "transaction control opens compact confirmation")
	return dialog


func mixed_chaos_gear(rng: RandomNumberGenerator) -> GearItem:
	for attempt in 50:
		var gear := GearGenerator.generate(GearItem.Tier.CHAOS, GearItem.SlotType.WEAPON, rng)
		var good := 0
		var bad := 0
		for stat in gear.affixes:
			if stat.is_drawback: bad += 1
			else: good += 1
		if good > 0 and bad > 0: return gear
	return null
