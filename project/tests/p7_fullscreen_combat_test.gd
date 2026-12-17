extends "res://tests/p7_persistent_drawers_test.gd"
## Focused rendered/input regression, run only through the isolated P7 runner.
func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "fullscreen paths isolated")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	await process_frame
	await process_frame
	var menu = game._settings_menu_layer
	var log_button: Button = menu.find_child("CombatLogButton", true, false)
	var manual_button: Button = menu.find_child("MonsterManualButton", true, false)
	var navigation := [&"TalentsButton", &"CombatLogButton", &"MapButton", &"MonsterManualButton"]
	check(menu._action_bar.get_children().slice(0, 4).map(func(button): return button.name) == navigation,
		"toolbar order is Talents, Combat Log, Map, Monster Manual")
	var settings := menu.find_child("SettingsButton", true, false) as Button
	check(not settings.disabled and menu._navigation_buttons.values().all(func(button): return button.disabled),
		"only Settings is available on Title")
	await click(manual_button)
	check(not menu._manual.visible and not menu._manual_attention.visible, "the locked Manual neither opens nor glows")
	var state = root.get_node("BuildState")
	game._on_new_game_pressed(445566)
	await settle()
	check(not settings.disabled and menu._navigation_buttons.values().all(func(button): return button.disabled),
		"only Settings is available before reaching Ponesville")
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	await process_frame
	await process_frame
	var town = game._current_screen
	var layer = game._drawer_layer
	check(manual_button.disabled and not menu._navigation_buttons["talents"].disabled, "Town enables Talents and keeps the Manual locked")
	await click(layer.stats_button)
	await _check_character_sheet_click(layer)
	await click(layer.stats_button)
	town.navigate_destination("Tavern")
	await settle()
	town._on_tavern_enter()
	await settle()
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await create_timer(UI_MOTION.CONTENT * 0.5).timeout
	await shot("fullscreen_story_fade")
	await settle()
	var talents_button: Button = menu._navigation_buttons["talents"]
	await click(talents_button)
	check(talents_button.button_pressed and combat._talent_overlay._points_label.text == ": 0", "open Talents stays inset and shows only unspent points")
	await click(talents_button)
	check(not talents_button.button_pressed and not combat._talent_overlay.visible, "a second Talents press returns to combat")
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		var playback = combat._playback_controls
		var buttons: Rect2 = playback._button_group.get_global_rect()
		check(playback._button_group.get_child_count() == 4
			and absf(buttons.get_center().x - combat.get_global_rect().get_center().x) < 1.0
			and playback._playback_label.get_global_rect().end.x < buttons.position.x,
			"Tavern playback centers its four buttons and puts the caption to their left")
		fits(combat._tavern_background, "full backdrop")
		check(combat._tavern_background.get_global_rect().size.is_equal_approx(combat.get_global_rect().size), "art fills viewport")
		fits(combat._skill_cluster, "centered compact preparation")
		check(combat._skill_cluster.get_global_rect().size.x < combat.size.x * 0.7, "skill cluster leaves background visible")
		var fight: Button = combat._enemy_panel.fight_button()
		var flee: Button = combat._flee_button
		check(combat._fight_button_row.get_child_count() == 2 and flee.icon != null, "Fight and illustrated Flee are the only combat actions")
		check(fight.size.is_equal_approx(flee.size) and fight.size.x <= 122 and fight.size.y < 53,
			"both actions have the same compact size: %s and %s" % [fight.size, flee.size])
		check(absf(fight.get_global_rect().merge(flee.get_global_rect()).get_center().x - combat.get_global_rect().get_center().x) < 2,
			"Fight and Flee are centered as a pair")
		check(log_button.disabled and manual_button.disabled, "fresh Tavern has neither combat log nor Manual")
		var mechanics: Array[Node] = combat._hud_effect_row.get_children() + combat._hud_control_row.get_children()
		var inactive := CombatStatusIcons.INACTIVE_MATERIAL
		check(mechanics.size() == 9 and mechanics.all(func(chip): return chip.get_node("Icon").material == inactive),
			"all nine absent enemy mechanics are visible in gray")
		var status: Control = combat._hud_status_row
		var effects: Control = combat._hud_effect_row
		var controls: Control = combat._hud_control_row
		check(controls.get_global_rect().position.y - effects.get_global_rect().end.y >= 5.0
			and status.get_global_rect().position.y - controls.get_global_rect().end.y >= 5.0,
			"Adventure has a gap between each defense row")
		check(_row_has_icons(effects, ["defense.block", "defense.dodge", "defense.crit_negation", "defense.absorb", "defense.suppress"])
			and _row_has_icons(controls, ["defense.slow", "defense.cleanse", "defense.stun", "defense.interrupt"])
			and _row_has_icons(status, ["status.poison", "status.shred", "status.penetration", "status.decay", "status.potency"]),
			"Adventure places the defenses, control effects, and debuffs in order")
		check(combat._hud_status_chips.size() == 6
			and combat._hud_status_chips.values().all(func(chip): return chip.get_node("Icon").material == inactive),
			"all six inactive status counters are visible in gray during preparation")
		var enemy_with_block := Monster.new()
		enemy_with_block.block = 5
		combat._refresh_enemy_effect_chips(enemy_with_block)
		var block := effects.get_children().filter(func(chip): return chip.get_meta("effect_id") == "block")[0] as Control
		check(block.get_node("Text").text == "5" and block.get_node("Icon").material == null,
			"an active mechanic shows its ordinary icon and value")
		combat._set_enemy_hud_display("Defense readouts", 100, 100, 200, 0.84722)
		check(combat._hud_armor_icon.tooltip_text == "Reduces physical damage by 50.0%"
			and combat._hud_info_label.tooltip_text == combat._hud_armor_icon.tooltip_text,
			"Adventure armor tooltip uses the physical mitigation curve")
		check(combat._hud_resist_icon.tooltip_text == "Reduces elemental damage by 84.7%"
			and combat._hud_resist_label.tooltip_text == combat._hud_resist_icon.tooltip_text,
			"Adventure resistance tooltip rounds to one decimal place")
		var interrupt_key := GameIcons.icon_for("defense.interrupt").get_instance_id()
		check(combat._hud_status_chips[interrupt_key].get_node("Text").text == "0/3:0",
			"Inactive Interrupt shows zero strength")
		enemy_with_block.interrupt_skip_count = 2
		var presenter = combat._playback_presenter
		presenter._monster = enemy_with_block
		presenter._armor = -50
		presenter._resist = 0.125
		presenter._interrupt_repeat_count = 2
		presenter._update_hud_readout()
		var interrupt: Control = combat._hud_status_chips[interrupt_key]
		check(interrupt.get_node("Text").text == "2/3:2"
			and interrupt.tooltip_text == "Casting a skill 3 times in a row disables that skill for 2 casts",
			"Playback shows the current streak and Interrupt strength")
		check(interrupt.get_parent() == controls and interrupt.get_index() == 3
			and _row_has_icons(status, ["status.poison", "status.shred", "status.penetration", "status.decay", "status.potency"]),
			"Playback keeps Interrupt and all five debuffs in their designated order")
		check(combat._hud_armor_icon.tooltip_text == "Increases physical damage by 25.0%"
			and combat._hud_resist_icon.tooltip_text == "Reduces elemental damage by 12.5%",
			"Playback updates tooltips for negative armor and the current resistance")
		presenter._monster = null
		combat._refresh_enemy_hud()
		await shot("fullscreen_preparing_" + str(dimensions.x))
		await click(layer.stats_button)
		await click(layer.inventory_button)
		check(layer.character.is_open and layer.inventory.is_open, "pointer opens both drawers")
		await _check_character_sheet_click(layer)
		await shot("fullscreen_drawers_" + str(dimensions.x))
		await click(layer.stats_button)
		await click(layer.inventory_button)
	var palette = combat._available_skills_panel._skills_box
	check(palette.get_child_count() > 0, "available skills present")
	var before: int = state.rotation.size()
	await click(palette.get_child(0))
	check(state.rotation.size() == before + 1, "actual palette click edits macro")
	await click(combat._skill_build_panel._lock_button)
	check(state.build_locked, "actual lock click locks build")
	await click(combat._skill_build_panel._lock_button)
	check(not state.build_locked, "actual lock click unlocks build")
	# Fill ten slots through real inputs to exercise the compact full row.
	for i in 10 - state.rotation.size(): await click(palette.get_child(0))
	check(state.rotation.size() == 10, "ten slots reachable through palette")
	await shot("fullscreen_ten_slots_960")
	await click(combat._skill_build_panel._lock_button)
	check(state.build_locked and state.can_start_current_fight(), "locked macro is fight-ready")
	combat.instant_playback = false
	await click(combat._enemy_panel.fight_button())
	check(combat._playback_active, "actual Fight click begins playback")
	var during = state.rotation.duplicate()
	var locked_during: bool = state.build_locked
	await click(palette.get_child(0))
	await click(combat._skill_build_panel._lock_button)
	check(state.rotation == during and state.build_locked == locked_during, "playback blocks macro and lock edits")
	await shot("fullscreen_playback_960")
	await click(layer.stats_button)
	await click(layer.inventory_button)
	check(layer.character.is_open and layer.inventory.is_open, "playback retains pointer drawer inspection")
	await shot("fullscreen_playback_drawers_960")
	await click(layer.stats_button)
	await click(layer.inventory_button)
	await click(combat._playback_controls._skip_button)
	# Skip preserves the existing authored defeat pose and outcome reveal beat.
	for frame in 600:
		if not combat._playback_active: break
		await process_frame
	await settle()
	check(not combat._playback_active and combat._victory_overlay.visible, "actual Skip reveals result")
	await shot("fullscreen_result_960")
	check(not log_button.disabled and menu._new_log, "first settled Tavern fight enables the log with attention")
	await click(log_button)
	check(menu._adventure_log.visible and log_button.button_pressed and not menu._new_log, "toolbar opens the log, stays inset and clears attention")
	var log = menu._adventure_log
	check(log.find_child("CombatLogClose", true, false) == null, "Combat Log uses the toolbar toggle")
	for dimensions in [Vector2i(960,540), Vector2i(1280,720)]:
		await size_to(dimensions)
		var panel: Rect2 = menu._adventure_log._panel.get_global_rect()
		check(panel.position.y > log_button.get_global_rect().end.y, "log panel clears the toolbar")
		check(absf(panel.get_center().y - combat.get_global_rect().get_center().y) < 2, "log panel is vertically centered")
		check(panel.size.y <= 550, "log panel stays at its shorter height")
		var pill := log._inspector._summary_row.get_child(0) as PanelContainer
		var pill_content := pill.get_child(0) as HBoxContainer
		var value := pill_content.get_child(1) as Label
		check(pill.size.x < log._inspector._summary_row.size.x / 3 and value.get_theme_font_size("font_size") == 24,
			"summary pills fit their contents and use larger value text")
		await shot("fullscreen_log_" + str(dimensions.x))
	log._details.text += "\n" + "Extra breakdown detail\n".repeat(40)
	log._log_label.append_text("\n" + "Extra combat event\n".repeat(60))
	var history: Array[Dictionary] = []
	check(state.run_encounter_history[0].has("overkill_damage"), "a completed fight records the resolver's overkill")
	for index in 24:
		var entry: Dictionary = state.run_encounter_history[0].duplicate()
		entry["fight_number"] = index + 1
		history.append(entry)
	history[0].merge({"contract_name": "Swamp Contract", "enemy_hp": 100, "total_damage": 150.0,
		"overkill_damage": 125.0, "is_win": true}, true)
	history[1] = history[0].duplicate()
	history[1].erase("overkill_damage")
	history[2].is_win = false
	var restored := SaveSystem._run_encounter_history_from_data(SaveSystem._run_encounter_history_to_data(history))
	check(restored[0].overkill_damage == 125.0 and not restored[1].has("overkill_damage"),
		"run-history saves preserve exact overkill and accept older entries")
	log.set_run_history(restored)
	log.show_run_history()
	for dimensions in [Vector2i(960,540), Vector2i(1280,720)]:
		await size_to(dimensions)
		var header: HBoxContainer = log._run_list.get_child(0)
		var first: HBoxContainer = log._run_list.get_child(1)
		check(header.get_child(4).text == "DPS" and header.get_child(5).text == "Overkill %"
			and header.get_child(6).text == "Result", "Overkill sits between DPS and Result")
		check(first.get_child(2).text == "Swamp" and first.get_child(5).text == "125.0%"
			and log._run_list.get_child(2).get_child(5).text == "~50.0%"
			and log._run_list.get_child(3).get_child(5).text == "0.0%",
			"the Run Log shortens names and shows exact, legacy, and defeat percentages")
		var last_cell := first.get_child(6) as Control
		check(last_cell.get_global_rect().end.x <= log._run_scroll.get_global_rect().end.x,
			"Result stays inside the Run Log at this resolution")
		await shot("fullscreen_run_overkill_" + str(dimensions.x))
	for index in log._tabs.get_tab_count():
		log._tabs.current_tab = index
		await process_frame
		await process_frame
		var page: Control = log._tabs.get_tab_control(index)
		var scrollbar: VScrollBar = page.get_v_scroll_bar()
		check(scrollbar.visible and scrollbar.max_value > scrollbar.page, "%s scrolls when content exceeds the panel" % page.name)
		scrollbar.value = scrollbar.max_value
		check(scrollbar.value > 0, "%s reaches the bottom of its overflow" % page.name)
	await click(log_button)
	check(not menu._adventure_log.visible and not log_button.button_pressed, "toolbar closes the log")
	await click(log_button)
	await physical(KEY_ESCAPE)
	check(manual_button.disabled and not menu._adventure_log.visible and not log_button.button_pressed,
		"Escape closes the combat log while the Manual is still locked")
	game.queue_free()
	await process_frame
	print("Phase7 fullscreen combat: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func _row_has_icons(row: Control, ids: Array) -> bool:
	return row.get_children().map(func(chip: Node): return chip.get_node("Icon").texture) == ids.map(GameIcons.icon_for)

func _check_character_sheet_click(layer) -> void:
	await click(layer.stats_panel._stats_label)
	check(layer.character.is_open and layer.stats_panel._stats_label.scroll_active
		and root.get_node_or_null("StatDetailsOverlay") == null,
		"clicking the Character Sheet keeps the scrollable readout open without a diagnostics window")
