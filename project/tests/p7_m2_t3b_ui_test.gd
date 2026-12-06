extends SceneTree

const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
## Run only through tools/p7/run_foundation_checks.py in its disposable copy.
## Synthetic state deliberately exercises view reconstruction, never player saves.
var failed := false
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	print("CHECK ", checks, ": ", label)
	if not ok:
		failed = true
		push_error("FAILED: " + label)

func settle() -> void:
	await process_frame
	await process_frame
	await create_timer(0.25).timeout
	for i in 360:
		var moving := false
		if SaveSystem.town_save_status().pending: moving = true
		var game = root.get_node_or_null("GameRoot")
		if game != null:
			if game._transition_input_blocker != null and game._transition_input_blocker.visible: moving = true
			var screen = game._current_screen
			if is_instance_valid(screen) and screen.has_method("navigate_destination"):
				if screen._navigation_busy or screen._introduction_fading: moving = true
			if is_instance_valid(screen) and screen.has_method("_on_tavern_arrival_proceed") and screen._tavern_arrival_transitioning: moving = true
			if game._drawer_layer != null:
				for drawer in [game._drawer_layer.character, game._drawer_layer.inventory]:
					if drawer._tween != null and drawer._tween.is_running(): moving = true
		for control in root.find_children("*", "Control", true, false):
			if UI_MOTION.active(control): moving = true
		if not moving: return
		await process_frame
	check(false, "UI transitions settle within bounded frame budget")

func key(action: String) -> void:
	var mounted_game = root.get_node_or_null("GameRoot")
	if mounted_game != null:
		while mounted_game._transition_input_blocker != null and mounted_game._transition_input_blocker.visible: await process_frame
	for pressed in [true, false]:
		var event: InputEvent
		if action == "ui_cancel":
			var physical := InputEventKey.new()
			physical.keycode = KEY_ESCAPE
			physical.physical_keycode = KEY_ESCAPE
			physical.pressed = pressed
			event = physical
		else:
			var synthetic := InputEventAction.new()
			synthetic.action = action
			synthetic.pressed = pressed
			event = synthetic
		Input.parse_input_event(event)
		await process_frame
	await settle()
	var game = root.get_node_or_null("GameRoot")
	if game != null:
		var screen = game._current_screen
		if is_instance_valid(screen) and screen.has_method("navigate_destination"):
			while screen._navigation_busy: await process_frame
			await process_frame

func size_to(value: Vector2i) -> void:
	DisplayServer.window_set_size(value)
	root.size = value
	await settle()

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(SaveSystem.save_path.get_base_dir().path_join(label + ".png")) == OK, "saved " + label)

func fits(control: Control, label: String) -> void:
	var rect := control.get_global_rect()
	var viewport := root.get_visible_rect()
	check(control.is_visible_in_tree() and rect.size.x > 0 and rect.size.y > 0 and rect.position.x >= -1 and rect.position.y >= -1 and rect.end.x <= viewport.end.x + 1 and rect.end.y <= viewport.end.y + 1, label + " is visible within viewport")

func named_button(screen: Node, name_value: String) -> Button:
	var result := screen.find_child(name_value, true, false) as Button
	if result == null:
		var canonical: String = {"TownCharacterButton": "CharacterDrawerButton", "TownInventoryButton": "EquipmentDrawerButton"}.get(name_value, name_value)
		result = root.find_child(canonical, true, false) as Button
	check(result != null, name_value + " exists")
	return result

func press(screen: Node, name_value: String) -> void:
	var button := named_button(screen, name_value)
	if button == null:
		return
	check(button.is_visible_in_tree() and not button.disabled, name_value + " is available")
	button.grab_focus()
	await key("ui_accept")

func text_button(screen: Node, prefix: String) -> Button:
	for button in screen.find_children("*", "Button", true, false):
		if button.text.begins_with(prefix) and button.is_visible_in_tree():
			return button
	return null

func stock_signature(state) -> String:
	var result: Array[String] = []
	for slot in state.town_shop_slots:
		result.append(str(slot))
	return "|".join(result)

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated UI paths")
	if failed:
		quit(1)
		return
	check(SaveSystem.delete_save(), "fresh synthetic UI profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	await check_entry_chrome(game)
	var state = root.get_node("BuildState")
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	game._show_subclass_select()
	await settle()
	await check_chrome(game, "subclass")

	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	var town = game._current_screen
	check(state.can_visit_town() and town.get_script().resource_path == "res://scenes/town/town_screen.gd", "fresh Adventure reaches town")
	state.gold = 10000
	check(SaveSystem.save_run(state), "fund synthetic Shop fixture")
	await check_town(game, town, state)
	await check_combat(game, state)
	await check_practice(game, state)
	game.queue_free()
	await process_frame
	print("Phase7 M2 T3B UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

func check_chrome(game, label: String) -> void:
	var bar: HBoxContainer = game._settings_menu_layer._action_bar
	check(bar.get_child_count() == 6, label + " has single persistent six-icon bar")
	var order := ["TalentsButton", "MapButton", "MonsterManualButton", "SaveQuitButton", "AbandonRunButton", "SettingsButton"]
	for i in order.size():
		var button := bar.get_child(i) as Button
		check(button.name == order[i] and button.icon != null and button.text == "", label + " icon order " + order[i])
		fits(button, label + " " + order[i])
	await shot("t3b_" + label + "_chrome_" + str(root.size.x))

func check_entry_chrome(game) -> void:
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await check_chrome(game, "title")
		for button in game._settings_menu_layer._navigation_buttons.values():
			check(button.disabled, "title unavailable actions are disabled")
		game._show_class_select()
		await settle()
		await check_chrome(game, "class")
		game._show_title()
		await settle()

func check_town(game, town, state) -> void:
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		town.show_destination("")
		await settle()
		await check_destination_transition(game, town, state)
		town.show_destination("")
		await settle()
		check(town.find_children("*Destination", "Button", true, false).size() == 7, "seven town destinations at " + str(dimensions))
		await check_chrome(game, "town")
		check(town._title.text == "" and not town._back.visible, "town removes duplicate heading and title-return action")
		fits(town._stats_button, "town middle-left stats arrow")
		fits(town._inventory_button, "town middle-right inventory arrow")
		check(town._stats_button.text == ">" and town._inventory_button.text == "<", "town toggles use arrows only")
		check(town.find_child("CloseTownStats", true, false) == null, "town stats has no duplicate Close character button")
		var lives := town._stats_drawer.find_child("AdventureLivesLabel", true, false) as Label
		var contract := town._stats_drawer.find_child("ContractNumberBadge", true, false) as Control
		var lives_badge := town._stats_drawer.find_child("AdventureLivesBadge", true, false) as Control
		check(lives != null and lives.text == "3/3", "town lives pill displays current and maximum lives")
		await check_town_drawer_motion(town, town._stats_drawer, true)
		await check_town_drawer_motion(town, town._inventory_drawer, false)
		await press(town, "TownCharacterButton")
		await press(town, "TownInventoryButton")
		check(town._stats_drawer.visible and town._inventory_drawer.visible, "town supports both independent drawers")
		await check_town_polish(game, town)
		check(lives_badge.get_global_rect().position.y >= contract.get_global_rect().end.y, "lives pill sits directly below contract counter")
		check(is_equal_approx(lives_badge.get_global_rect().end.x, contract.get_global_rect().end.x), "lives and contract pills align at right")
		fits(lives_badge, "town lives pill")
		var lives_icon := town._stats_drawer.find_child("AdventureLivesIcon", true, false) as TextureRect
		check(lives_icon.texture == load("res://assets/ui/icons/rogue_lives.tres"), "town lives uses the rogue head crop")

		await shot("t3b_town_drawers_" + str(dimensions.x))
		await key("ui_cancel")
		check(town._stats_drawer.visible and not town._inventory_drawer.visible, "Escape dismisses newest town drawer")
		await key("ui_cancel")
		await shot("t3b_town_" + str(dimensions.x))
		for destination in ["Tavern", "Shop", "Blacksmith", "Alchemist", "Cathedral", "Weapon Master", "Road"]:
			await press(town, destination.replace(" ", "") + "Destination")
			check(town.destination == destination, destination + " keyboard entry")
			fits(town._back, destination + " Back to Town")
			check(town.find_children("*", "Label", true, false).filter(func(label): return label.text.contains("lives")).is_empty(), destination + " has no town footer wallet")
			if destination in ["Shop", "Blacksmith", "Cathedral"]:
				check(town._gear_scroll.visible, destination + " automatically fixes inventory open")
				fits(town._gear_scroll, destination + " integrated inventory")
				await press(town, "TownCharacterButton")
				check(town._stats_drawer.visible and town._gear_scroll.visible, destination + " stats overlays fixed inventory")
				await key("ui_cancel")
				check(not town._stats_drawer.visible and town._gear_scroll.visible and town.destination == destination, "Escape closes stats without collapsing inventory or leaving " + destination)
				check(root.gui_get_focus_owner() == town._stats_button, "stats dismissal restores opener focus")
				await shot("t3b_" + destination.to_lower() + "_" + str(dimensions.x))
			if destination == "Shop":
				var stock := stock_signature(state)
				var gold: int = state.gold
				await press(town, "TalentsButton")
				check(town._talents.visible and town._talents.size.is_equal_approx(town.size), "Shop Talents uses whole screen")
				await check_chrome(game, "talents")
				check(town._talents.find_child("BackButton", true, false) == null, "Talents uses star return")
				await shot("t3b_talents_" + str(dimensions.x))
				game._settings_menu_layer._show_overlay()
				await settle()
				await key("ui_cancel")
				check(not game._settings_menu_layer._overlay.visible and town._talents.visible and town.destination == "Shop", "physical Escape closes Settings only above Talents")
				await key("ui_cancel")
				check(not town._talents.visible and town.destination == "Shop" and town._gear_scroll.visible, "Talents Escape returns only to Shop")
				check(state.gold == gold and stock_signature(state) == stock, "Talents round trip preserves wallet and exact stock")
				check(root.gui_get_focus_owner() == town._talents_button, "Talents restores Shop opener focus")
			await key("ui_cancel")
			check(town.destination == "", destination + " Escape returns to town once")
			check(root.gui_get_focus_owner() == town.find_child(destination.replace(" ", "") + "Destination", true, false), destination + " return restores destination focus")
	# A failed detached trade retains the rendered activity and committed stock.
	town.show_destination("Shop")
	await settle()
	var reroll := text_button(town, "Reroll gear")
	check(reroll != null, "Shop has reroll control")
	if reroll != null:
		var stock := stock_signature(state)
		var gold: int = state.gold
		SaveSystem.write_fault = func(stage): return stage == "write"
		reroll.pressed.emit()
		await settle()
		check(state.gold == gold and stock_signature(state) == stock and town.destination == "Shop", "failed Shop reroll preserves wallet stock and location")
		check(not town._status.text.is_empty(), "failed Shop save has visible reason")
		await shot("t3b_shop_save_failure_960")
		SaveSystem.write_fault = Callable()
		if FileAccess.file_exists(SaveSystem.save_path + ".tmp"):
			DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
		reroll.pressed.emit()
		var after_gold: int = state.gold
		reroll.pressed.emit()
		check(after_gold < gold and state.gold == after_gold, "retry succeeds and duplicate stale reroll cannot charge twice")
		await settle()
	# An editable build change which fails to save must remain retryable in place.
	var spare: GearItem = load("res://data/gear/bandit_blade.tres").duplicate(true)
	check(state.add_inventory_item(spare), "synthetic town gear edit fixture")
	spare = state.inventory.back()
	state.set_locked(false)
	SaveSystem.write_fault = func(stage): return stage == "write"
	town._gear_panel._on_inventory_slot_pressed(spare)
	await settle()
	check(town._save_dirty and town._retry_save.visible, "failed gear edit save exposes retry")
	town._go_back()
	check(town.destination == "Shop", "unsaved build blocks Back to Town")
	game.activate_navigation("save", named_button(game, "SaveQuitButton"))
	check(game._current_screen == town and town._save_dirty, "global Save and Quit cannot bypass failed town build save")

	var blocked_gold: int = state.gold
	var blocked_stock := stock_signature(state)
	reroll = text_button(town, "Reroll gear")
	if reroll != null: reroll.pressed.emit()
	check(state.gold == blocked_gold and stock_signature(state) == blocked_stock, "unsaved build blocks Shop transactions")
	SaveSystem.write_fault = Callable()
	if FileAccess.file_exists(SaveSystem.save_path + ".tmp"):
		DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
	town._retry_pending_save()
	await settle()
	check(not town._save_dirty and not town._retry_save.visible, "gear edit save retry clears navigation block")
	town.show_destination("")

func check_destination_transition(game, town, state) -> void:
	var stock := stock_signature(state)
	var gold: int = state.gold
	var revision: int = state.phase7.revision
	town._toggle_stats()
	town._toggle_inventory()
	await settle()
	var stats_rect: Rect2 = town._stats_drawer.get_global_rect()
	var background = town._background.texture
	town.navigate_destination("Shop")
	town.navigate_destination("Tavern")
	check(town._navigation_busy and town._transition_target == "Shop", "rapid destination input cannot replace active navigation")
	town._activity_tween.pause()
	town._activity_tween.custom_step(0.07)
	check(town._main_panel.modulate.a > 0 and town._main_panel.modulate.a < 1 and not town._background_blend.visible and town._background.texture == background, "destination card fades before background starts")
	await shot("t3b_destination_card_fade_" + str(root.size.x))
	town._activity_tween.custom_step(0.15)
	check(town._main_panel.modulate.a < 0.01 and town._background_blend.visible and town._background_blend.modulate.a > 0 and town._background_blend.modulate.a < 1, "background crossfades only after card is gone")
	check(town.destination == "" and town._inventory_drawer.visible and town._stats_drawer.get_global_rect().is_equal_approx(stats_rect), "drawers stay mounted through background crossfade")
	check(town._stats_button.visible and town._inventory_button.visible and not game._settings_menu_layer._navigation_buttons["talents"].disabled, "drawer handles and topbar stay visible and unchanged")
	await shot("t3b_destination_background_crossfade_" + str(root.size.x))
	town._activity_tween.play()
	await create_timer(0.4).timeout
	await settle()
	check(town.destination == "Shop" and not town._navigation_busy and is_equal_approx(town._main_panel.modulate.a, 1), "destination content fades in after background completes")
	check(town._gear_scroll.visible and town._gear_scroll.get_parent() == town._layout_row and town._stats_open, "Shop reconciles fixed inventory while retaining character drawer")
	check(town._inventory_button.visible and town._inventory_button.disabled, "fixed inventory retains visible noncollapsing edge handle")
	check(state.gold == gold and stock_signature(state) == stock and state.phase7.revision == revision, "cosmetic transition preserves gold stock and committed revision")
	town.show_destination("Shop", false)
	check(not town._navigation_busy and town._main_panel.modulate.a == 1, "same destination refresh remains immediate")
	town._toggle_stats()
	await settle()
	town._go_back()
	await create_timer(0.07).timeout
	check(town._navigation_busy and town._main_panel.modulate.a < 1, "Back to Town uses reverse staged transition")
	await create_timer(0.6).timeout
	await settle()
	check(town.destination == "" and root.gui_get_focus_owner() == town.find_child("ShopDestination", true, false), "Back transition restores exact destination opener")
	town._toggle_stats()
	town._toggle_inventory()
	await settle()
	town.navigate_destination("Tavern")
	town.activate_navigation("talents", game._settings_menu_layer._navigation_buttons["talents"])
	check(town.destination == "Tavern" and not town._navigation_busy and town._talents.visible and town._talents._origin == "Tavern", "Talents finishes destination transition and records correct origin")
	town._talents.close_overlay()
	await create_timer(0.65).timeout
	check(town.destination == "Tavern" and town._stats_open and town._inventory_open and town._main_panel.modulate.a == 1, "no late fade leaks after Talents; compatible drawers remain open")
	town._toggle_stats()
	town._toggle_inventory()
	await settle()
	town.show_destination("")

func check_town_polish(game, town) -> void:
	check(town._main_panel.custom_minimum_size.x == 420, "town menu uses compact420 width")
	check(is_equal_approx(town._main_panel.get_theme_stylebox("panel").bg_color.a, 0.85), "town menu leaves artwork visible through panel")
	for button in town.find_children("*Destination", "Button", true, false):
		check(not button.disabled, "destination remains enabled with both drawers: " + button.text)
	for action in ["talents", "save", "abandon"]:
		check(not game._settings_menu_layer._navigation_buttons[action].disabled, "global " + action + " remains enabled with gear drawer")
	var gear = town._gear_panel
	var stats = town._stats_drawer.find_child("CharacterStatsReadout", true, false).get_parent().get_parent()
	check(gear.get_theme_stylebox("panel") is StyleBoxEmpty and stats.get_theme_stylebox("panel") is StyleBoxEmpty, "town drawers have single outer frame")
	check(stats._stats_label.get_theme_font_size("normal_font_size") == 18 and stats._stats_label.text.contains("[font_size=22]"), "town stat body18 and distinct category22 typography")
	check(stats._stats_label.scroll_active, "larger town stats retain scrolling")
	for slot in gear._inventory_grid.get_children():
		check(is_equal_approx(slot.size.x, slot.size.y), "town inventory slot remains exactly square")
	var inventory_end: float = gear._inventory_grid.get_global_rect().end.y
	var drawer_end: float = town._inventory_drawer.get_global_rect().end.y
	check(drawer_end - inventory_end >= 0 and drawer_end - inventory_end <= 24, "inventory anchors to bottom of town gear drawer")
	check(gear._gold_badge.is_visible_in_tree(), "gold remains visible in gear")
	check(gear._potion_belt.get_child_count() == 3, "potion belt shows baseline and two upgrade positions")
	for i in 3:
		var slot: Button = gear._potion_belt.get_child(i)
		check(slot.disabled and slot.focus_mode == Control.FOCUS_NONE, "potion display cannot consume or select items")
		check(bool(slot.get_meta("capacity_locked")) == (i > 0), "potion belt distinguishes baseline from locked capacity")
		check(slot.tooltip_text.contains("not yet available"), "potion placeholder explains unavailable feature")
	check(gear._potion_belt.get_global_rect().end.y < gear._inventory_grid.get_global_rect().position.y, "potion belt sits immediately above inventory")
	# Nonmodal tooltip windows must not impersonate confirmation dialogs.
	var tooltip := PopupPanel.new()
	tooltip.exclusive = false
	game.add_child(tooltip)
	tooltip.popup(Rect2i(10, 100, 80, 40))
	await settle()
	check(game.navigation_capabilities().get("talents", false), "nonmodal tooltip Window leaves global navigation enabled")
	tooltip.hide()
	tooltip.queue_free()
	var modal := AcceptDialog.new()
	game.add_child(modal)
	modal.popup_centered()
	await settle()
	check(game.navigation_capabilities().is_empty(), "genuine modal still blocks global activity actions")
	modal.hide()
	modal.queue_free()
	await settle()
	var motion := InputEventMouseMotion.new()
	motion.position = gear._weapon_slot.get_global_rect().get_center()
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await create_timer(0.7).timeout
	check(game.navigation_capabilities().get("talents", false), "hovering equipped gear preserves global menu availability")
	await shot("t3b_town_gear_hover_" + str(root.size.x))
	motion = InputEventMouseMotion.new()
	motion.position = Vector2(500, 500)
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await settle()

func check_town_drawer_motion(town, drawer: Control, stats: bool) -> void:
	var toggle: Callable = town._toggle_stats if stats else town._toggle_inventory
	var label := "stats" if stats else "inventory"
	toggle.call()
	await settle()
	var open_x := drawer.position.x
	toggle.call()
	check(drawer.visible and is_equal_approx(drawer.position.x, open_x), label + " close begins visibly without snapping")
	await create_timer(0.07).timeout
	var closing_x := drawer.position.x
	check(drawer.visible and (closing_x < open_x if stats else closing_x > open_x), label + " slides during closing animation")
	toggle.call()
	check(is_equal_approx(drawer.position.x, closing_x), label + " rapid reversal preserves current position")
	await settle()
	check(drawer.visible and is_equal_approx(drawer.position.x, open_x), label + " reversal returns smoothly to open position")
	for i in 4: toggle.call()
	await settle()
	check(drawer.visible and is_equal_approx(drawer.position.x, open_x), label + " rapid repeated toggles preserve open state")
	toggle.call()
	await settle()
	check(not drawer.visible, label + " closes after slide finishes")
	check(root.gui_get_focus_owner() == (town._stats_button if stats else town._inventory_button), label + " close restores arrow focus")

func check_combat(game, state) -> void:
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "synthetic tutorial departure")
	game._show_town()
	await settle()
	var combat = game._current_screen
	check(combat.get_script().resource_path == "res://scenes/combat/combat_screen.gd" and not state.can_visit_town(), "active expedition routes to combat")
	check(not combat._story_overlay.visible and not combat._map_overlay.visible and combat._tavern_arrival.visible, "Adventure Tavern opens full-screen first-opponent story without old overlays")
	SaveSystem.write_fault = func(stage): return stage == "write"
	combat._on_save_and_quit_pressed()
	check(game._current_screen == combat, "failed global combat save preserves current activity")
	SaveSystem.write_fault = Callable()
	if FileAccess.file_exists(SaveSystem.save_path + ".tmp"):
		DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
	var adventure_path: String = SaveSystem.save_path
	SaveSystem.save_path = PracticeSaveSystem.core_save_path
	combat._on_abandon_confirmed()
	check(game._current_screen == combat, "failed Adventure delete preserves current activity")
	SaveSystem.save_path = adventure_path
	combat._on_map_button_pressed()
	await settle()
	check(combat._map_overlay.visible and not state.tavern_map_choice_made, "manual Map inspection precedes committed encounter entry")
	await press(combat, "TalentsButton")
	check(not combat._map_overlay.visible and combat._talent_overlay.visible, "full-screen Talents suspends Map presentation")
	await key("ui_cancel")
	check(combat._map_overlay.visible and not state.tavern_map_choice_made, "Talents Back restores inspected Map without entering encounter")
	await key("ui_cancel")
	check(not combat._map_overlay.visible and not state.tavern_map_choice_made, "physical Escape closes manually inspected Map despite required encounter choice")
	combat._show_map_overlay(false)
	combat._on_tavern_proceed_pressed()
	check(state.tavern_map_choice_made and not combat._story_overlay.visible and not combat._map_overlay.visible, "explicit tutorial encounter entry clears story and map")
	var rotation: Array[Skill] = [load("res://data/skills/stab.tres")]
	state.set_rotation(rotation)
	check(state.rotation.size() == 1 and state.rotation[0].id == "skill.stab", "legal base skill normalizes into current registry")
	rotation = state.rotation.duplicate()
	state.set_locked(false)
	await settle()
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var stage_rect: Rect2 = combat._combat_stage.get_global_rect()
		await shot("t3b_combat_" + str(dimensions.x))
		await press(combat, "CharacterDrawerButton")
		await press(combat, "EquipmentDrawerButton")
		check(combat._character_drawer.is_open and combat._equipment_drawer.is_open, "both combat drawers remain open at " + str(dimensions))
		check(combat._combat_stage.get_global_rect().is_equal_approx(stage_rect), "drawers overlay without reflowing combat")
		fits(combat._character_drawer, "character drawer")
		fits(combat._equipment_drawer, "equipment drawer")
		fits(combat._character_drawer.find_child("CloseDrawerButton", true, false), "character close")
		fits(combat._equipment_drawer.find_child("CloseDrawerButton", true, false), "equipment close")
		await shot("t3b_combat_drawers_" + str(dimensions.x))
		await key("ui_cancel")
		check(combat._character_drawer.is_open and not combat._equipment_drawer.is_open, "Escape closes only newest drawer")
		check(root.gui_get_focus_owner() == combat._inventory_button, "equipment close restores opener")
		await key("ui_cancel")
		check(not combat._character_drawer.is_open and not state.can_visit_town(), "second Escape closes character without leaving expedition")
		var encounter: int = state.current_encounter_index
		await press(combat, "TalentsButton")
		check(combat._talent_overlay.visible and combat._talent_overlay.size.is_equal_approx(combat.size), "combat Talents full-screen activity")
		await shot("t3b_combat_talents_" + str(dimensions.x))
		await key("ui_cancel")
		check(not combat._talent_overlay.visible and game._current_screen == combat and state.rotation == rotation and state.current_encounter_index == encounter, "Talents Back preserves combat preparation and encounter")
		check(root.gui_get_focus_owner() == combat._talents_button, "Talents Back restores combat opener")
	state.add_talent_points(1)
	state.set_locked(true)
	await press(combat, "TalentsButton")
	var registry := BuildContentRegistry.adventure()
	check(state.select_talent(registry.talents["talent.bladedancer.wet_stone"]), "legitimate first-point talent edit in planning")
	await key("ui_cancel")
	check(not state.build_locked, "Talents edits require build reconfirmation")
	check(combat._available_skills_panel._shown_ids.has("skill.quick_cut"), "Talents edit refreshes new Quick Cut in available skills")
	check(state.rotation.map(func(skill): return skill.id) == rotation.map(func(skill): return skill.id), "Talents edit preserves legal preparation sequence after normalization")
	rotation = state.rotation.duplicate()
	# Start an actual fight: immediate synchronous assertions occur before its timeline advances.
	var spare: GearItem = load("res://data/gear/crude_dagger.tres").duplicate(true)
	check(state.add_inventory_item(spare), "synthetic inspectable inventory item")
	spare = state.inventory.back()
	state.set_locked(true)
	combat.instant_playback = false
	combat._enemy_panel.monster().hp = 1
	combat._on_fight_pressed()
	check(combat._playback_active, "actual fight starts playback")
	await settle()
	check(combat._talents_button.disabled and combat._skill_build_panel._combat_interaction_locked and combat._gear_panel._combat_interaction_locked, "playback locks Talents sequence and gear edits")
	var equipped: GearItem = state.equipped_weapon
	combat._gear_panel._on_inventory_slot_pressed(spare)
	combat._skill_build_panel._on_lock_pressed()
	combat._show_talent_overlay()
	check(state.equipped_weapon == equipped and state.inventory.has(spare) and state.build_locked and state.rotation == rotation and not combat._talent_overlay.visible, "stale edit callbacks cannot alter playing build")
	# A terminal loss may unlock the model before its presentation has finished.
	# Probe callbacks in that state so the UI lock, rather than model lock, is tested.
	state.build_locked = false
	combat._available_skills_panel._on_skill_pressed(rotation[0])
	combat._gear_panel._on_inventory_slot_pressed(spare)
	combat._skill_build_panel._selected_index = 0
	combat._skill_build_panel._remove_selected()
	check(state.rotation == rotation and state.equipped_weapon == equipped and state.inventory.has(spare), "playback lock blocks callbacks even when resolved model is unlocked")
	state.build_locked = true
	combat._character_drawer.open_drawer()
	combat._equipment_drawer.open_drawer()
	check(combat._character_drawer.is_open and combat._equipment_drawer.is_open, "inspection drawers remain available during playback")
	await settle()
	await shot("t3b_playback_inspection_960")
	combat._skip_playback()
	await create_timer(1.5).timeout
	await settle()
	check(not combat._playback_active and not combat._talents_button.disabled, "result re-enables Talents after playback")
	combat._character_drawer.close_drawer()
	combat._equipment_drawer.close_drawer()
	await check_pending_result(game, state)

func check_pending_result(game, state) -> void:
	# Reconstruct a terminal result with its exact required reward still outstanding.
	state.run_phase = state.RunPhase.RESULT
	state.run_outcome = state.RunOutcome.FIGHT_WIN
	state.last_fight_won = true
	state.current_encounter_index = RunFlow.tavern_encounter_count() - 1
	state.claimed_reward_encounter_indices.append(state.current_encounter_index)
	state.pending_reward_choices.append(load("res://data/gear/crude_dagger.tres").duplicate(true))
	check(SaveSystem.save_run(state), "save synthetic pending result")
	game._on_continue_pressed()
	await settle()
	var combat = game._current_screen
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		combat._equipment_drawer.open_drawer()
		await settle()
		check(combat._reward_choice_overlay.visible and combat._equipment_drawer.is_open, "pending reward and inventory coexist")
		fits(combat._reward_choice_overlay.options_container(), "pending reward options")
		await shot("t3b_pending_reward_" + str(dimensions.x))
		await key("ui_cancel")
		check(not combat._equipment_drawer.is_open and combat._reward_choice_overlay.visible and state.pending_reward_choices.size() == 1, "Escape dismisses inventory without declining required reward")
		await press(combat, "TalentsButton")
		await key("ui_cancel")
		check(not combat._talent_overlay.visible and combat._reward_choice_overlay.visible and state.pending_reward_choices.size() == 1, "Talents round trip retains exact pending obligation")
		await key("ui_cancel")
		check(combat._reward_choice_overlay.visible and not state.can_visit_town(), "Escape cannot leave unresolved result")
	state.pending_reward_choices.clear()
	check(SaveSystem.save_run(state), "save settled result fixture")
	game._on_continue_pressed()
	await settle()
	combat = game._current_screen
	check(combat._victory_overlay.visible and combat._continue_button.text == "Return to town", "resumed settled result exposes return")
	SaveSystem.write_fault = func(stage): return stage == "write"
	combat._continue_button.pressed.emit()
	await settle()
	check(combat._victory_overlay.visible and not combat._continue_button.disabled and not state.phase7.expedition.is_empty(), "failed completion retains retry and expedition")
	check(combat._victory_recap_label.text.begins_with("Could not save your return to town"), "completion failure reason remains visible")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		fits(combat._continue_button, "completion retry")
		await shot("t3b_completion_failure_" + str(dimensions.x))
	await key("ui_cancel")
	check(game._current_screen == combat and not state.can_visit_town(), "Escape cannot bypass completion failure")
	SaveSystem.write_fault = Callable()
	if FileAccess.file_exists(SaveSystem.save_path + ".tmp"):
		DirAccess.remove_absolute(SaveSystem.save_path + ".tmp")
	combat._continue_button.pressed.emit()
	await settle()
	check(state.can_visit_town() and game._current_screen.get_script().resource_path == "res://scenes/town/town_screen.gd", "completion retry returns to town")

func check_practice(game, state) -> void:
	var adventure_gold: int = state.gold
	var adventure_weapon: GearItem = state.equipped_weapon
	game._show_training_room()
	await settle()
	var practice = game._current_screen
	var practice_state = practice._state
	check(practice.find_child("AdventureLivesBadge", true, false) == null, "Practice stats does not inherit Adventure lives pill")
	var available
	for panel in practice.find_children("*", "PanelContainer", true, false):
		if panel.get_script() != null and panel.get_script().resource_path == "res://scenes/combat/available_skills_panel.gd":
			available = panel
	check(available != null, "Practice uses shared available skill presenter")
	if available == null: return
	practice_state.allocation_locked = false
	practice_state.set_locked(false)
	var empty: Array[Skill] = []
	practice_state.set_rotation(empty)
	var skill: Skill = practice_state.unlocked_skills()[0]
	available._on_skill_pressed(skill)
	check(practice_state.rotation.size() == 1, "Practice can add skills with default presentation lock off")
	practice._skill_build_panel._on_lock_pressed()
	available._on_skill_pressed(skill)
	check(practice_state.build_locked and practice_state.rotation.size() == 1, "Practice build lock still prevents additions")
	practice._skill_build_panel._on_lock_pressed()
	available._on_skill_pressed(skill)
	check(not practice_state.build_locked and practice_state.rotation.size() == 2, "Practice unlock restores skill editing")
	check(state.gold == adventure_gold and state.equipped_weapon == adventure_weapon and state.can_visit_town(), "shared presenter checks preserve isolated Adventure state")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await check_chrome(game, "practice")
		fits(practice.find_child("BackButton", true, false), "Practice Back beside persistent bar")
	await press(game, "SaveQuitButton")
	check(game._current_screen.get_script().resource_path == "res://scenes/title/title.gd", "Practice global Save and Quit returns to title")
	check(state.gold == adventure_gold and state.equipped_weapon == adventure_weapon, "Practice global Save and Quit preserves Adventure state")

