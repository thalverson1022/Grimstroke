extends "res://tests/p7_subclass_pointer_test.gd"


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated gear drag profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await prepare_town(game, false, false)
		await exercise_drag_locations(town, state, str(dimensions.x))
		if failed: break
	game.queue_free()
	await process_frame
	print("Gear drag: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func exercise_drag_locations(town, state, width: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 86735
	var candidate = SaveSystem.detached_candidate(state)
	candidate.gold = 2000
	candidate.blacksmith_intro_beat = 3
	candidate.shop_intro_beat = 2
	candidate.equipped_weapon = GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.WEAPON, rng)
	candidate.inventory = [
		GearGenerator.generate(GearItem.Tier.MASTER, GearItem.SlotType.WEAPON, rng),
		GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.HELM, rng),
		GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.TRINKET, rng),
	] as Array[GearItem]
	if not commit_fixture(state, candidate, "detached fixture produces owned Adventure item IDs"): return
	var original_id: String = state.equipped_weapon.instance_id
	var swap_id: String = state.inventory[0].instance_id
	var helm_id: String = state.inventory[1].instance_id
	var ring_id: String = state.inventory[2].instance_id
	var gear = town.shared_drawers.gear_panel

	await pointer(town.find_child("BlacksmithDestination", true, false))
	var forge = town.find_child("ForgeInterface", true, false)
	check(is_instance_valid(forge) and town.shared_drawers.inventory.fixed_open, "Forge opens with fixed Inventory")
	if not is_instance_valid(forge): return
	var weapon_target := equipped_control(gear, GearItem.SlotType.WEAPON)
	var helm_target := equipped_control(gear, GearItem.SlotType.HELM)
	var before := ownership_signature(state)

	var ground := root.get_visible_rect().size * Vector2(0.49, 0.15)
	await begin_mouse_drag_to(owned_control(gear, state, swap_id), ground)
	var drag_card := root.find_child("GearDragPreviewCard", true, false) as Panel
	check(drag_card != null and drag_card.get_global_rect().get_center().distance_to(ground) < 3.0, "floating drag centers the full item card under the pointer")
	if drag_card != null:
		var expected_style := CardStyle.make_gear_item_stylebox(state.blacksmith_owned_item(swap_id))
		check(drag_card.get_theme_stylebox("panel").bg_color == expected_style.bg_color, "drag retains the item rarity background color")
		await shot("gear_drag_floating_" + width)
	check_no_glow(helm_target, "background hover")
	await release_mouse_drag(ground)
	check(ownership_signature(state) == before and forge.selected_item_id.is_empty(), "dropping on the background changes neither ownership nor Forge selection")

	var point := await begin_mouse_drag(owned_control(gear, state, swap_id), helm_target)
	check_no_glow(helm_target, "mismatched equipment slot")
	await release_mouse_drag(point)
	check(ownership_signature(state) == before and state.equipped_weapon.instance_id == original_id, "wrong slot drop keeps both items and gold")

	point = await begin_mouse_drag(weapon_target, gear._inventory_grid.get_child(3))
	check_no_glow(gear._inventory_grid.get_child(3), "locked backpack slot")
	await release_mouse_drag(point)
	check(ownership_signature(state) == before and state.inventory.size() == state.backpack_capacity(), "full backpack rejects unequip without cascading source click")

	point = await begin_mouse_drag(owned_control(gear, state, swap_id), weapon_target)
	if check_snap(weapon_target, point, "matching equipped slot"):
		await shot("gear_drag_equipment_" + width)
	var wrong_point := helm_target.get_global_rect().get_center()
	send_mouse_motion(wrong_point, wrong_point - point, true)
	await process_frame
	await process_frame
	check_no_glow(weapon_target, "previous target after leaving its hit area")
	check_no_glow(helm_target, "wrong slot after leaving a matching slot")
	send_mouse_motion(point, point - wrong_point, true)
	await process_frame
	await escape_drag()
	await release_mouse_drag(point)
	check(not root.gui_is_dragging() and town.destination == "Blacksmith" and ownership_signature(state) == before, "Escape cancels drag and suppresses source click and Leave")
	check_no_glow(weapon_target, "matching slot after cancellation")
	check(root.find_child("GearDragPreviewIcon", true, false) == null, "cancellation removes the drag preview")

	point = await begin_mouse_drag(owned_control(gear, state, swap_id), weapon_target)
	candidate = SaveSystem.detached_candidate(state)
	candidate.gold += 1
	if not commit_fixture(state, candidate, "revision changes during held gesture"):
		await release_mouse_drag(point)
		return
	await process_frame
	before = ownership_signature(state)
	await release_mouse_drag(point)
	check(ownership_signature(state) == before and state.equipped_weapon.instance_id == original_id, "stale carried drag cannot equip after detached replacement")

	var start_gold: int = state.gold
	point = await begin_mouse_drag(owned_control(gear, state, swap_id), owned_control(gear, state, ring_id))
	if check_snap(owned_control(gear, state, ring_id), point, "occupied backpack slot"):
		await shot("gear_drag_backpack_swap_" + width)
	await release_mouse_drag(point)
	check(state.backpack_item_at(2).instance_id == swap_id and state.backpack_item_at(0).instance_id == ring_id and state.inventory.size() == 3 and state.gold == start_gold, "full backpack drop swaps the exact slots")
	await mouse_drag(owned_control(gear, state, ring_id), owned_control(gear, state, swap_id))
	check(state.backpack_item_at(0).instance_id == swap_id and state.backpack_item_at(2).instance_id == ring_id, "reverse swap restores positions")
	await mouse_drag(owned_control(gear, state, swap_id), weapon_target)
	check(state.equipped_weapon != null and state.equipped_weapon.instance_id == swap_id and state.inventory.size() == state.backpack_capacity() and owned_control(gear, state, original_id) != null and state.gold == start_gold, "matching drop swaps exact weapons at full capacity")
	await mouse_drag(owned_control(gear, state, helm_id), helm_target)
	check(state.equipped_helm != null and state.equipped_helm.instance_id == helm_id and state.inventory.size() == 2, "matching empty equipment slot accepts gear")
	check(state.backpack_item_at(1) == null and state.backpack_item_at(2).instance_id == ring_id, "equipping leaves a gap and keeps other slot positions")
	var empty: Control = gear._inventory_grid.get_child(1)
	await mouse_drag(owned_control(gear, state, ring_id), empty)
	check(state.backpack_item_at(1).instance_id == ring_id and state.backpack_item_at(2) == null, "moving into a gap preserves the source gap")
	var moved := ownership_signature(state)
	point = await begin_mouse_drag(owned_control(gear, state, ring_id), gear._inventory_grid.get_child(2))
	await escape_drag()
	await release_mouse_drag(point)
	check(ownership_signature(state) == moved, "Escape preserves the backpack arrangement")
	empty = gear._inventory_grid.get_child(2)
	point = await begin_mouse_drag(weapon_target, empty)
	check_snap(empty, point, "open backpack slot")
	await release_mouse_drag(point)
	check(state.equipped_weapon == null and state.blacksmith_owned_item(swap_id) != null and state.inventory.size() == 3 and state.backpack_item_at(2).instance_id == swap_id, "equipment drops into the chosen empty backpack slot")

	await pointer(owned_control(gear, state, original_id))
	check(state.equipped_weapon != null and state.equipped_weapon.instance_id == original_id, "ordinary backpack click still equips")
	await open_action_menu(owned_control(gear, state, ring_id), gear._inventory_action_menu)
	check(gear._inventory_action_menu.is_item_disabled(gear._inventory_action_menu.get_item_index(gear.ACTION_SELL_ID)), "right-click gear actions remain available outside Shop with sale gated")
	gear._inventory_action_menu.hide()
	await settle()

	before = ownership_signature(state)
	point = await begin_mouse_drag(weapon_target, forge.slot)
	if check_snap(forge.slot, point, "Forge gear receptacle"):
		await shot("gear_drag_forge_" + width)
	await release_mouse_drag(point)
	check(forge.selected_item_id == original_id and forge.selected_item == state.equipped_weapon and ownership_signature(state) == before, "Forge drop selects equipped gear by identity and keeps its ownership")
	check((weapon_target.get_node("Icon") as TextureRect).texture == null, "equipped item appears only on the anvil")
	await mouse_drag(owned_control(gear, state, ring_id), forge.slot)
	check(forge.selected_item_id == ring_id and ownership_signature(state) == before, "Forge drop previews carried gear without moving or spending it")
	point = Vector2(180, 200)
	await begin_mouse_drag_to(forge.slot, point)
	await escape_drag()
	await release_mouse_drag(point)
	check(forge.selected_item_id == ring_id and ownership_signature(state) == before, "Escape during Forge drag-out keeps selection and ownership")
	check(not owned_control(gear, state, ring_id).has_meta("gear_item"), "carried item appears only on the anvil")
	await mouse_drag(forge.slot, owned_control(gear, state, ring_id))
	check(forge.selected_item_id == "" and ownership_signature(state) == before, "dragging out clears Forge selection without moving or selling gear")
	var ring_position: int = state.backpack_position_of(state.blacksmith_owned_item(ring_id))
	await pointer(owned_control(gear, state, ring_id))
	check(state.backpack_item_at(ring_position) == null, "equipping the ring opens a backpack slot")
	await mouse_drag(weapon_target, forge.slot)
	var backpack_target: Control = gear._inventory_grid.get_child(ring_position)
	point = await begin_mouse_drag(forge.slot, backpack_target)
	check_snap(backpack_target, point, "open backpack slot from anvil")
	await release_mouse_drag(point)
	check(forge.selected_item_id.is_empty() and state.equipped_weapon == null and state.backpack_item_at(ring_position).instance_id == original_id, "anvil drop moves equipped gear to the chosen backpack slot")
	await mouse_drag(owned_control(gear, state, original_id), forge.slot)
	point = await begin_mouse_drag(forge.slot, helm_target)
	check_no_glow(helm_target, "wrong equipment slot from anvil")
	await release_mouse_drag(point)
	check(forge.selected_item_id == original_id, "rejected anvil drop keeps the item staged")
	point = await begin_mouse_drag(forge.slot, weapon_target)
	check_snap(weapon_target, point, "matching empty equipment slot from anvil")
	await release_mouse_drag(point)
	check(forge.selected_item_id.is_empty() and state.equipped_weapon.instance_id == original_id and state.backpack_item_at(ring_position) == null, "anvil drop equips carried gear into its matching open slot")
	await mouse_drag(equipped_control(gear, GearItem.SlotType.TRINKET), gear._inventory_grid.get_child(ring_position))
	check(state.backpack_item_at(ring_position).instance_id == ring_id, "restore ring for Cathedral and Shop checks")
	before = ownership_signature(state)
	check(forge.find_child("ClearForgeSelection", true, false) == null, "Forge no longer needs a clear-selection button")
	await select_service_with_keyboard(owned_control(gear, state, ring_id), gear._inventory_action_menu, gear.ACTION_SERVICE_ID)
	check(forge.selected_item_id == ring_id and ownership_signature(state) == before, "keyboard backpack action selects into the Forge without transferring")

	await pointer(town._back)
	await pointer(town.find_child("CathedralDestination", true, false))
	var story: Control = town.find_child("CathedralIntroduction", true, false)
	check(story != null and story.visible and not town._main_panel.visible and not town.shared_drawers.inventory.is_open, "Cathedral introduction precedes the altar and Inventory")
	if story == null: return
	check(state.cathedral_intro_beat == 0 and story._story_label.text == town.CATHEDRAL_STORIES[0], "Cathedral opens with the quiet reflection beat")
	await shot("cathedral_story_first_" + width)
	await pointer(story._proceed_button)
	check(state.cathedral_intro_beat == 1 and story.visible and story._story_label.text == town.CATHEDRAL_STORIES[1], "Proceed reveals the Arengesus beat")
	var mid_intro_state = state.get_script().new()
	check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(mid_intro_state).status == "loaded" and mid_intro_state.cathedral_intro_beat == 1, "Save and Quit and Resume retain the next unread Cathedral beat")
	mid_intro_state.free()
	await pointer(town._back)
	await pointer(town.find_child("CathedralDestination", true, false))
	check(story.visible and story._story_label.text == town.CATHEDRAL_STORIES[1], "returning to the Cathedral resumes the unread beat")
	await shot("cathedral_story_second_" + width)
	await pointer(story._proceed_button)
	check(state.cathedral_intro_beat == 2 and not story.visible and town._main_panel.visible, "the last beat reveals the altar")
	await pointer(town._back)
	await pointer(town.find_child("CathedralDestination", true, false))
	check(not story.visible, "completed Cathedral introduction does not replay")
	var altar := town.find_child("CathedralOfferingSlot", true, false) as Control
	check(altar != null and town.shared_drawers.inventory.fixed_open, "Cathedral offering receptacle and fixed Inventory are visible")
	if altar == null: return
	var panel_rect: Rect2 = town._main_panel.get_global_rect()
	check(panel_rect.get_center().distance_to(town.get_global_rect().get_center()) <= 1, "altar panel centers on the screen")
	check(town.find_child("ClearCathedralSelection", true, false) == null
		and town.find_child("CathedralOfferingCaption", true, false) == null
		and town.find_child("CathedralRitualStatus", true, false) == null, "altar removes the clear button and inline status text")
	before = ownership_signature(state)
	point = await begin_mouse_drag(owned_control(gear, state, ring_id), altar)
	if check_snap(altar, point, "Cathedral offering receptacle"):
		await shot("gear_drag_cathedral_" + width)
	await release_mouse_drag(point)
	check(town._cathedral_panel.selected_item_id == ring_id and ownership_signature(state) == before, "Cathedral offering drop selects the exact item without consuming it")
	check(not owned_control(gear, state, ring_id).has_meta("gear_item"), "offering appears only in the Cathedral slot")
	await mouse_drag(altar, owned_control(gear, state, ring_id))
	check(town._cathedral_panel.selected_item_id.is_empty() and owned_control(gear, state, ring_id).has_meta("gear_item"), "dragging an offering out restores its Inventory icon")
	check(town._cathedral_panel._ritual.disabled, "an empty altar disables the ritual")
	await select_service_with_keyboard(weapon_target, gear._equipped_action_menu, gear.ACTION_SERVICE_ID)
	check(town._cathedral_panel.selected_item_id == original_id and ownership_signature(state) == before, "keyboard equipment action selects the Cathedral offering without consuming it")
	var cathedral = town._cathedral_panel
	await pointer(altar)
	check(cathedral.selected_item_id.is_empty() and weapon_target.get_node("Icon").texture != null, "clicking the staged offering returns it to its original slot")
	town.inventory_service_select(original_id)
	for level in 3:
		var button: Button = cathedral._tithe_buttons[level]
		check(button.find_child("PriceLabel", true, false).text == str([10, 20, 40][level])
			and button.find_child("GoldIcon", true, false).texture != null, "each tithe displays its price in a gold pill")
		var tier := button.get_node("TierLabel") as Label
		var pips := button.get_node("PremiumChancePips") as HBoxContainer
		var pill := button.get_node("PriceBadge") as PanelContainer
		check(tier.text == ["Tribute", "Payoff", "Bribe"][level]
			and tier.get_global_rect().end.y <= pips.get_global_rect().position.y
			and pips.get_global_rect().end.y < pill.get_global_rect().position.y
			and button.tooltip_text.contains("premium outcome"), "named tithe shows its odds cue above the total price")
		var lit := pips.get_children().filter(func(pip): return pip.get_theme_stylebox("panel").bg_color == UIColors.TEXT_GOLD)
		check(pips.get_child_count() == 3 and lit.size() == level + 1, "higher tithe tiers light more gold pips")
	await pointer(cathedral._tithe_buttons[2])
	check(not cathedral._ritual.disabled, "eligible Bribe enables the ritual")
	for level in 3:
		var button: Button = cathedral._tithe_buttons[level]
		var raised := button.get_theme_stylebox("pressed") as StyleBoxFlat
		var recessed := button.get_theme_stylebox("normal") as StyleBoxFlat
		check(button.button_pressed == (level == 2) and raised.shadow_size > recessed.shadow_size
			and button.get_theme_stylebox("hover") == recessed, "selected tithe is raised and other choices stay recessed")
	await shot("cathedral_tithes_" + width)
	await pointer(cathedral._ritual)
	var confirmation: ConfirmationDialog = cathedral._confirmation
	check(confirmation != null and confirmation.title.contains(state.equipped_weapon.display_name)
		and confirmation.title.contains("40g") and confirmation.dialog_text == cathedral.RITUAL_WARNING, "confirmation displays the selected offering, cost and Arengesus text")
	if confirmation != null:
		await shot("cathedral_confirmation_" + width)
		confirmation.get_cancel_button().pressed.emit()
		await settle()
	check(cathedral._confirmation == null and ownership_signature(state) == before, "cancel preserves the offering and wallet")

	await pointer(town._back)
	await pointer(town.find_child("ShopDestination", true, false))
	for frame in 360:
		if town._shop_reveal == null or not town._shop_reveal.active: break
		await process_frame
	var sell_target := town.find_child("ShopSellTarget", true, false) as Button
	check(is_instance_valid(sell_target) and sell_target.is_visible_in_tree(), "Shop shows a distinct sale drop target")
	if not is_instance_valid(sell_target): return
	var sell_rect := sell_target.get_global_rect()
	check(not town._main_panel.is_ancestor_of(sell_target) and sell_rect.position.x > town._main_panel.get_global_rect().end.x and is_equal_approx(sell_rect.size.x, sell_rect.size.y), "Shop has a square sell slot outside and right of its window")
	check(sell_target.text == "+" and town.find_child("ShopSellLabel", true, false).text == "drag to sell", "gray sell slot has a plus and label below")
	check(sell_target.get_theme_stylebox("normal").bg_color == CardStyle.SHOP_EMPTY_FILL, "sell slot uses the gray empty-inventory fill")
	var dialog: ConfirmationDialog = gear._sell_dialog
	var ring: GearItem = state.blacksmith_owned_item(ring_id)
	var sale_value: int = state.sell_value_for(ring)
	before = ownership_signature(state)
	point = await begin_mouse_drag(owned_control(gear, state, ring_id), sell_target)
	if check_snap(sell_target, point, "Shop sale receptacle"):
		await shot("gear_drag_shop_" + width)
	await release_mouse_drag(point)
	check(dialog.visible and dialog.dialog_text.contains(ring.display_name) and dialog.dialog_text.contains("%dg" % sale_value) and ownership_signature(state) == before, "Shop drop quotes the exact item and value before any sale")
	dialog.get_cancel_button().pressed.emit()
	dialog.confirmed.emit()
	await settle()
	check(not dialog.visible and ownership_signature(state) == before, "canceling Shop sale invalidates a late confirmation")

	await mouse_drag(owned_control(gear, state, ring_id), sell_target)
	check(dialog.visible, "second drop can reopen sale confirmation")
	start_gold = state.gold
	dialog.get_ok_button().pressed.emit()
	dialog.confirmed.emit()
	await settle()
	check(state.blacksmith_owned_item(ring_id) == null and state.gold == start_gold + sale_value, "confirmed sale removes the quoted carried item and credits exactly once")

	sell_target = town.find_child("ShopSellTarget", true, false) as Button
	await mouse_drag(weapon_target, sell_target)
	check(dialog.visible and dialog.dialog_text.contains(state.equipped_weapon.display_name), "equipped gear also opens an exact sale confirmation")
	candidate = SaveSystem.detached_candidate(state)
	candidate.inventory.append(candidate.equipped_weapon)
	candidate.equipped_weapon = GearGenerator.generate(GearItem.Tier.EPIC, GearItem.SlotType.WEAPON, rng)
	if not commit_fixture(state, candidate, "equipped slot gets a new instance while the sale is open"): return
	var replacement_id: String = state.equipped_weapon.instance_id
	before = ownership_signature(state)
	dialog.get_ok_button().pressed.emit()
	await settle()
	check(ownership_signature(state) == before and state.equipped_weapon.instance_id == replacement_id and state.blacksmith_owned_item(original_id) != null, "stale equipped sale cannot sell its original or the replacement")
	if dialog.visible: dialog.get_cancel_button().pressed.emit()
	await settle()

	sell_target = town.find_child("ShopSellTarget", true, false) as Button
	await mouse_drag(weapon_target, sell_target)
	check(dialog.visible, "fresh drop still quotes current equipped gear")
	start_gold = state.gold
	sale_value = state.sell_value_for(state.equipped_weapon)
	dialog.get_ok_button().pressed.emit()
	await settle()
	check(state.equipped_weapon == null and state.blacksmith_owned_item(replacement_id) == null and state.gold == start_gold + sale_value, "fresh equipped sale credits the quoted value once")
	before = ownership_signature(state, false)
	var saved_layout := SaveSystem._serialize(state)
	var positions: Array = saved_layout.backpack_positions
	check(positions == [2, 0] and state.backpack_item_at(1) == null, "sales leave a gap between the remaining items")
	var malformed := saved_layout.duplicate(true)
	malformed.backpack_positions = [3, 0]
	check(SaveSystem._full_data_error(malformed) != "", "a saved position in a locked slot is rejected")
	malformed.backpack_positions = [2, 2]
	check(SaveSystem._full_data_error(malformed) != "", "two saved items cannot claim the same slot")
	var legacy := saved_layout.duplicate(true)
	legacy.erase("backpack_positions")
	var legacy_state = state.get_script().new()
	check(SaveSystem._deserialize(legacy, legacy_state) and legacy_state.backpack_item_at(0).instance_id == swap_id and legacy_state.backpack_item_at(2) == null, "older snapshots without positions open in packed order")
	legacy_state.free()
	var suspended_revision: int = state.phase7.revision + 1
	check(not SaveSystem.has_save(), "gear movements and sales leave no suspension")
	var suspended := SaveSystem.suspend_run(state)
	check(suspended and state.phase7.revision == suspended_revision, "explicit suspension saves moved gear and settled sales at a new revision")
	if suspended:
		# Title resumes before Town mounts its edit listener.
		var resumed_state = state.get_script().new()
		var resumed: Dictionary = SaveSystem.resume_run_result(resumed_state)
		var restored: String = ownership_signature(resumed_state, false)
		var matches: bool = resumed.status == "loaded" and resumed_state.phase7.revision == suspended_revision and restored == before
		if not matches:
			print("DRAG RESUME result=", resumed, " expected_revision=", suspended_revision, " actual_revision=", resumed_state.phase7.revision,
				" expected_ownership=", before, " actual_ownership=", restored)
		check(matches, "consuming Resume restores exact gear positions, suspension revision and sale gold")
		check(resumed_state.cathedral_intro_beat == 2, "completed Cathedral introduction survives Resume")
		resumed_state.free()
		check(not SaveSystem.has_save(), "Resume consumes the suspension")
	await exercise_cathedral_rewards(town, state, width)


func exercise_cathedral_rewards(town, state, width: String) -> void:
	var service = preload("res://scripts/systems/cathedral_service.gd")
	var candidate = SaveSystem.detached_candidate(state)
	candidate.equipped_weapon = candidate._detach_catalog_gear(load("res://data/gear/wyvern_kriss.tres"))
	for index in candidate.potion_capacity():
		candidate.carried_potions.append({"id": "poison_potion", "rarity": "Basic",
			"instance_id": Phase7AdventureState.allocate(candidate.phase7, "instance")})
	Phase7AdventureState.prepare_items(candidate)
	var id: String = candidate.equipped_weapon.instance_id
	for seed in 1000:
		var rng := RunRng.rng_for_context(seed, "cathedral_ritual", [state.phase7.next_action + 1, id.get_slice("/", 2)])
		if service.draw(GearItem.Tier.LEGENDARY, 0, rng) == "two_potions":
			candidate.adventure_seed = seed
			break
	if not commit_fixture(state, candidate, "prepare equipped Legendary and a full belt"): return
	await pointer(town._back)
	await pointer(town.find_child("CathedralDestination", true, false))
	var altar = town._cathedral_panel
	town.inventory_service_select(id)
	await pointer(altar._ritual)
	var dialog: ConfirmationDialog = altar._confirmation
	check(dialog != null and dialog.title.contains("60g"), "Legendary confirmation quotes the selected tithe")
	if dialog == null: return
	var before: int = state.gold
	dialog.get_ok_button().pressed.emit()
	check(altar._revealing and altar.slot.disabled and altar._icon.material is ShaderMaterial, "Offer closes into a locked bottom-up burn")
	altar.slot.pressed.emit()
	altar._ritual.pressed.emit()
	check(state.gold == before - 60 and state.cathedral_pending_potions.size() == 2, "rapid input during the reveal cannot charge or collect twice")
	await create_timer(0.21).timeout
	await shot("cathedral_burn_" + width)
	await wait_for_altar(altar)
	check(state.gold == before - 60 and state.equipped_weapon == null and state.cathedral_pending_potions.size() == 2, "accepted ritual commits the exact charge and both overflow rewards")
	if state.cathedral_pending_potions.size() != 2: return
	check(altar._confirmation == null and altar._altar_reward().id == state.cathedral_pending_potions[0].instance_id,
		"confirmation closes and the first exact potion appears in the altar slot")
	await shot("cathedral_outcome_" + width)
	check(altar._ritual.disabled and altar.slot.tooltip_text.contains("Make room"), "full belt shows capacity guidance and keeps rituals disabled")
	await shot("cathedral_pending_" + width)
	await pointer(town._back)
	check(town.destination == "" and state.has_pending_cathedral_rewards(), "Leave preserves the pending rewards and allows returning to town")
	var gold: int = state.gold
	check(state.town_potion_transaction("destroy", state.carried_potions[0].instance_id, state.phase7.revision)
		and gold == state.gold, "destroy a carried potion without gaining gold")
	await pointer(town.find_child("CathedralDestination", true, false))
	altar = town._cathedral_panel
	var claimed: Dictionary = state.cathedral_pending_potions[0]
	await pointer(altar.slot)
	check(state.carried_potions.has(claimed) and state.cathedral_pending_potions.size() == 1, "Claim moves the exact potion")
	var right_click := InputEventMouseButton.new()
	right_click.position = altar.slot.get_global_rect().get_center()
	right_click.global_position = right_click.position
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	root.push_input(right_click, true)
	await settle()
	dialog = altar._confirmation
	check(dialog != null and dialog.title == "Destroy reward", "right-click asks before destroying a reward")
	right_click.pressed = false
	root.push_input(right_click, true)
	if dialog != null:
		dialog.get_ok_button().pressed.emit()
		await settle()
	check(not state.has_pending_cathedral_rewards() and state.gold == before - 60, "confirmed destroy removes only the remaining reward")
	var blessing_fixture = SaveSystem.detached_candidate(state)
	blessing_fixture.cathedral_pending_blessing = service.blessing_record("damage_10", GearItem.Tier.EPIC)
	if not commit_fixture(state, blessing_fixture, "display an Epic blessing at the altar"): return
	await settle()
	var damage_tooltip := "Angelic Blessing x 10\n+5 Base Physical Damage\n+5 Base Elemental Damage"
	check(altar._attempts.text == "10" and altar._icon.texture != null and altar.slot.tooltip_text == damage_tooltip,
		"temporary blessing shows its icon, attempt count and exact effect")
	await shot("cathedral_blessing_" + width)
	await pointer(altar.slot)
	var blessing_bar: HFlowContainer = town.shared_drawers.blessing_bar
	check(state.cathedral_pending_blessing.is_empty() and state.cathedral_blessings.size() == 1 and blessing_bar.visible,
		"clicking a blessing activates it in the upper-left Adventure bar")
	check(blessing_bar.get_child(0).tooltip_text == damage_tooltip
		and blessing_bar.get_child(0).get_node("FightsRemaining").text == "10",
		"the collected blessing keeps its tooltip and displays remaining fights")
	await shot("cathedral_blessing_collected_" + width)
	await exercise_cathedral_reveal_variants(town, state, width)
	town.show_destination("")
	await settle()
	check(blessing_bar.is_visible_in_tree() and blessing_bar.global_position == Vector2(16, 82),
		"Town keeps the active blessing row in the upper-left")
	await shot("town_blessings_" + width)
	town.show_destination("Shop")
	await settle()
	check(blessing_bar.is_visible_in_tree() and blessing_bar.get_child(0).get_node("FightsRemaining").text == "10",
		"Shop keeps the same blessing row and remaining fights")
	await shot("shop_blessings_" + width)


func exercise_cathedral_reveal_variants(town, state, width: String) -> void:
	# The two-potion cases above exercise the full-speed burn at both sizes.
	var service = preload("res://scripts/systems/cathedral_service.gd")
	for outcome in ["upgrade_master", "gear_basic", "damage_3", "dud"]:
		var candidate = SaveSystem.detached_candidate(state)
		var gear_rng := RandomNumberGenerator.new()
		gear_rng.seed = 41
		candidate.equipped_charm = GearGenerator.generate(GearItem.Tier.BASIC, GearItem.SlotType.CHARM, gear_rng)
		Phase7AdventureState.prepare_items(candidate)
		var id: String = candidate.equipped_charm.instance_id
		for seed in 10000:
			var rng := RunRng.rng_for_context(seed, "cathedral_ritual", [state.phase7.next_action + 1, id.get_slice("/", 2)])
			if service.draw(GearItem.Tier.BASIC, 0, rng) != outcome: continue
			candidate.adventure_seed = seed
			break
		if not commit_fixture(state, candidate, "prepare a %s reveal" % outcome): return
		var altar = town._cathedral_panel
		town.inventory_service_select(id)
		await pointer(altar._ritual)
		var dialog: ConfirmationDialog = altar._confirmation
		check(dialog != null, "open confirmation for " + outcome)
		if dialog == null: return
		var reduced: bool = CombatEffectIcons.reduced_motion
		CombatEffectIcons.reduced_motion = width == "960" and outcome == "damage_3"
		dialog.get_ok_button().pressed.emit()
		check(altar._revealing and altar.slot.disabled, "slot stays locked during " + outcome)
		if CombatEffectIcons.reduced_motion:
			check(altar._icon.material == null and altar.slot.get_parent().get_node_or_null("CathedralRitualEffect") == null,
				"reduced motion fades without a shader or particles")
		elif outcome == "gear_basic":
			var reward_id: String = state.cathedral_pending_gear[0].instance_id
			var restored = state.get_script().new()
			check(SaveSystem.suspend_run(state) and SaveSystem.resume_run_result(restored).status == "loaded"
				and restored.cathedral_pending_gear[0].instance_id == reward_id, "saving during the burn preserves the exact gear reward")
			restored.free()
			town.show_destination("")
			await settle()
			town.show_destination("Cathedral")
			await settle()
			altar = town._cathedral_panel
			check(not altar._revealing and altar._altar_reward().id == reward_id and altar._icon.texture != null,
				"returning after leaving the burn shows the same collectible reward")
		else:
			await create_timer(0.61).timeout
			await shot("cathedral_" + outcome + "_reveal_" + width)
		await wait_for_altar(altar)
		CombatEffectIcons.reduced_motion = reduced
		var reward: Dictionary = altar._altar_reward()
		match outcome:
			"upgrade_master":
				check(not reward.is_empty() and reward.id == id and reward.gear.tier == GearItem.Tier.MASTER, "transformation reveals the same item at its new rarity")
			"gear_basic":
				check(reward.has("gear") and reward.id != id, "new gear reveal displays a distinct reward")
			"damage_3":
				check(reward.has("blessing") and altar._attempts.text == "3", "blessing reveal keeps its badge and duration")
			"dud":
				check(reward.is_empty() and altar._dud and altar._icon.texture == null, "dud finishes with an empty altar")
		if not reward.is_empty(): await pointer(altar.slot)
		check(not state.has_pending_cathedral_rewards(), "result can be collected once the reveal finishes")


func wait_for_altar(altar: Control) -> void:
	var deadline := Time.get_ticks_msec() + 2000
	while altar.get("_revealing") and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not altar.get("_revealing") and not altar.get("slot").disabled, "ritual reveal releases the altar")


func commit_fixture(state, candidate, label: String) -> bool:
	var committed: bool = SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id())
	candidate.free()
	check(committed, label + " " + SaveSystem.last_error)
	return committed


func ownership_signature(state, include_revision := true) -> String:
	var ids := PackedStringArray([str(state.gold)])
	if include_revision: ids.append(str(state.phase7.revision))
	for gear in state.inventory:
		ids.append("%s:%d" % [gear.instance_id, state.backpack_position_of(gear)])
	for field in Phase7AdventureState.EQUIPMENT:
		var equipped: GearItem = state.get(field)
		ids.append(equipped.instance_id if equipped != null else "-")
	return "|".join(ids)


func owned_control(gear, state, item_id: String) -> Control:
	for index in state.inventory.size():
		if state.inventory[index].instance_id == item_id:
			return gear._inventory_grid.get_child(state.backpack_position_of(state.inventory[index])) as Control
	for item in state.equipped_gear():
		if item.instance_id == item_id: return equipped_control(gear, item.slot)
	return null


func equipped_control(gear, slot: GearItem.SlotType) -> Control:
	return gear._equipped_panel_for_slot(slot) as Control


func mouse_drag(source: Control, target: Control) -> void:
	var point := await begin_mouse_drag(source, target)
	await release_mouse_drag(point)


func begin_mouse_drag(source: Control, target: Control) -> Vector2:
	check(is_instance_valid(source) and is_instance_valid(target), "real drag source and target exist")
	if not is_instance_valid(source) or not is_instance_valid(target): return Vector2.ZERO
	var target_rect := target.get_global_rect()
	var finish := target_rect.get_center() + Vector2(target_rect.size.x * 0.29, 0)
	await begin_mouse_drag_to(source, finish)
	return finish


func begin_mouse_drag_to(source: Control, finish: Vector2) -> void:
	var start := source.get_global_rect().get_center()
	send_mouse_motion(start, Vector2.ZERO, false)
	send_mouse_button(start, MOUSE_BUTTON_LEFT, true)
	await process_frame
	var approach := start.lerp(finish, 0.5)
	send_mouse_motion(approach, approach - start, true)
	await process_frame
	check(root.gui_is_dragging(), "mouse press and travel start native gear drag")
	send_mouse_motion(finish, finish - approach, true)
	await process_frame
	await process_frame


func release_mouse_drag(point: Vector2) -> void:
	send_mouse_button(point, MOUSE_BUTTON_LEFT, false)
	await settle()


func send_mouse_motion(point: Vector2, travel: Vector2, dragging: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = travel
	event.screen_relative = travel
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if dragging else 0
	root.push_input(event, true)


func send_mouse_button(point: Vector2, mouse_button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = mouse_button
	event.pressed = down
	if mouse_button == MOUSE_BUTTON_LEFT:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func escape_drag() -> void:
	await press_key(KEY_ESCAPE)
	check(not root.gui_is_dragging(), "real Escape ends native drag before release")


func press_key(code: Key, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = down
		# The embedder forwards input to the active PopupMenu's Window handler.
		# Pushing directly into the menu viewport bypasses native key handling.
		root.push_input(event, true)
		await process_frame


func open_action_menu(source: Control, menu: PopupMenu) -> void:
	var point := source.get_global_rect().get_center()
	send_mouse_motion(point, Vector2.ZERO, false)
	send_mouse_button(point, MOUSE_BUTTON_RIGHT, true)
	await process_frame
	send_mouse_button(point, MOUSE_BUTTON_RIGHT, false)
	await process_frame
	check(menu.visible, "right click still opens gear action menu")


func select_service_with_keyboard(source: Control, menu: PopupMenu, action_id: int) -> void:
	source.grab_focus()
	await press_key(KEY_F10, true)
	var index := menu.get_item_index(action_id)
	check(menu.visible and index >= 0 and not menu.is_item_disabled(index), "Shift+F10 opens an enabled service action for focused gear")
	if not menu.visible or index < 0: return
	for count in menu.item_count:
		if menu.get_focused_item() == index: break
		await press_key(KEY_DOWN)
	check(menu.get_focused_item() == index, "arrow keys navigate to the service action")
	if menu.get_focused_item() == index: await press_key(KEY_ENTER)
	else: menu.hide()
	await settle()


func check_no_glow(target: Control, label: String) -> void:
	var glow := target.get_node_or_null("GearDropGlow") as CanvasItem
	check(glow == null or not glow.is_visible_in_tree(), label + " does not glow")


func check_snap(target: Control, pointer_point: Vector2, label: String) -> bool:
	var glow := target.get_node_or_null("GearDropGlow") as CanvasItem
	var icon := root.find_child("GearDragPreviewIcon", true, false) as Control
	var glowing := glow != null and glow.is_visible_in_tree()
	if not glowing:
		var hovered := root.gui_get_hovered_control()
		var data: Variant = root.gui_get_drag_data()
		var binding: Variant = data.get("_source") if data is Dictionary else null
		print("DRAG HOVER target=", target.get_path(), " target_rect=", target.get_global_rect(),
			" expected_mouse=", pointer_point,
			" hovered=", hovered.get_path() if hovered != null else "<none>",
			" current=", binding.matches(data) if is_instance_valid(binding) else false,
			" origin=", data.get("origin", "") if data is Dictionary else "",
			" bound_target=", binding._target if is_instance_valid(binding) else "<none>")
	check(glowing, label + " glows during valid hover")
	check(icon != null and icon.is_visible_in_tree(), label + " displays gear drag preview")
	if icon == null: return false
	var center := icon.get_global_rect().get_center()
	var target_center := target.get_global_rect().get_center()
	var snapped := center.distance_to(target_center) <= 4.0 and center.distance_to(pointer_point) > 7.0
	check(snapped, label + " snaps the preview to the target center")
	return glowing and snapped
