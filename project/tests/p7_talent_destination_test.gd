extends "res://tests/p7_persistent_drawers_test.gd"
## Frozen focused pointer and rendered acceptance checks, isolated P7 runner only.
func run() -> void:
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	var state = root.get_node("BuildState")
	game._on_new_game_pressed(445566)
	await settle()
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	state.earned_talent_points = 5
	state.ranked_build.set_budget(5)
	state.build_changed.emit()
	var town = game._current_screen
	var star = game._settings_menu_layer.find_child("TalentsButton", true, false)
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		await click(star)
		check(town._talents.visible, "star opens full-screen Talents")
		check(town._talents.find_child("BackButton", true, false) == null, "no Back button")
		check(town._talents._art[0].texture != null and town._talents._art[1].texture == null, "primary image and black unchosen half")
		var panel = town._talents.find_child("PrimaryTreePanel", true, false)
		check(panel.size.x < town.size.x * 0.4, "natural width tree")
		var badge: Control = town._talents.find_child("AvailableTalentPoints", true, false)
		fits(badge, "bottom center points")
		check(absf(badge.get_global_rect().get_center().x - town.get_global_rect().get_center().x) < 2, "talent points centered horizontally")
		check(town.get_global_rect().end.y - badge.get_global_rect().end.y >= 20, "talent points raised clear of screen bottom")
		await shot("talent_primary_" + str(dimensions.x))
		await click(game._drawer_layer.stats_button)
		check(game._drawer_layer.character.is_open, "actual pointer opens drawer over Talents")
		await physical(KEY_ESCAPE)
		check(town._talents.visible and not game._drawer_layer.character.is_open, "Escape closes latest drawer")
		await click(star)
		check(not town._talents.visible and game._current_screen == town, "star returns to same origin")
	await click(star)
	var ranked = town._talents._talent_panel._ranked_view
	var spent: int = state.ranked_build.points_spent()
	for action in ranked.actions:
		if str(action).begins_with("buy:"):
			var talent = RankedBuild._talent(state.ranked_build.primary_tree(), str(action).trim_prefix("buy:"))
			if talent != null and ranked.reason(talent, "buy") == "":
				await click(ranked.actions[action])
				break
	check(state.ranked_build.points_spent() == spent + 1, "actual talent allocation updates model")
	check(town._talents._points_label.text == ": 4/5", "available points badge refreshes after allocation")
	await click(star)
	town.navigate_destination("Shop")
	await settle()
	await click(star)
	if not game._drawer_layer.inventory.is_open: await click(game._drawer_layer.inventory_button)
	check(game._drawer_layer.inventory.is_open, "inventory inspectable over Shop Talents")
	await shot("talent_shop_inventory_960")
	check(town._talents._badge.get_global_rect().end.x <= game._drawer_layer.inventory.get_global_rect().position.x, "points stay clear of inventory")
	await click(star)
	check(not town._talents.visible and town.destination == "Shop" and game._drawer_layer.inventory.is_open and game._drawer_layer.inventory.fixed_open, "star restores Shop and fixed inventory")
	town.navigate_destination("")
	await settle()
	check(not game._drawer_layer.inventory.is_open, "service auto-opened inventory closes on town return")
	# Synthetic second tree exercises presentation without changing claim rules.
	state.ranked_build.configure(state.ranked_build.primary_tree(), registry.trees["tree.shadow"], state.ranked_build.budget(), state.ranked_build.rank_map())
	state.build_changed.emit()
	await settle()
	check(not town._talents.visible, "secondary fixture begins at town origin")
	await click(star)
	check(town._talents.visible and town._talents._destination.visible and is_equal_approx(town._talents.modulate.a, 1) and is_equal_approx(town._talents._destination.modulate.a, 1), "both-tree destination fully visible")
	check(town._talents._art[0].is_visible_in_tree() and town._talents._art[1].is_visible_in_tree() and town._talents._art[0].texture != null and town._talents._art[1].texture != null, "both chosen backgrounds actually visible")
	await shot("talent_both_960")
	await size_to(Vector2i(1280,720))
	await shot("talent_both_1280")
	await physical(KEY_ESCAPE)
	town.navigate_destination("Tavern")
	await settle()
	town._on_tavern_enter()
	await settle()
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await settle()
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		var timer = combat._fight_timer_badge.get_global_rect()
		var controls = combat._playback_controls.get_global_rect()
		check(absf(timer.get_center().x - controls.get_center().x) < 2, "playback centered below timer")
		check(controls.position.y >= timer.end.y, "playback below clock")
		await shot("tavern_spacing_" + str(dimensions.x))
	await pointer_without_settle(star)
	await create_timer(UI_MOTION.CONTENT * 0.5).timeout
	await shot("talent_outgoing_fade")
	await settle()
	check(combat._talent_overlay.visible, "combat star opens Talents")
	var manual = game._settings_menu_layer.find_child("MonsterManualButton", true, false)
	await click(manual)
	check(combat._monster_manual_overlay.visible, "normal Manual action opens over Talents")
	await physical(KEY_TAB)
	check(not combat._talent_overlay.is_ancestor_of(root.gui_get_focus_owner()), "Tab yields to inspection above Talents")
	await physical(KEY_ESCAPE)
	check(combat._talent_overlay.visible and not combat._monster_manual_overlay.visible, "Manual dismiss returns to Talents")
	await pointer_without_settle(star)
	await create_timer(UI_MOTION.CONTENT * 1.5).timeout
	await shot("talent_return_fade")
	await settle()
	check(not combat._talent_overlay.visible, "combat star returns origin")
	game.queue_free()
	await process_frame
	print("Phase7 talent destination: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)

func pointer_without_settle(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame
