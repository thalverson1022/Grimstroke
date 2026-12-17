extends "res://tests/p7_m6_t2_fixture.gd"

const ROAD = preload("res://scripts/systems/mountain_encounter_catalog.gd")
const MOUNTAIN = preload("res://scripts/systems/mountain_adventure_state.gd")
const STAB = preload("res://data/skills/stab.tres")
const NIGHTKISS = preload("res://data/gear/nightkiss_kitana.tres")


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var adventure = fresh_mountain_fixture(true)
	check(SaveSystem.suspend_run(adventure), "park an actual isolated Adventure sentinel")
	var saved := FileAccess.get_file_as_string(SaveSystem.save_path)
	var live: Variant = canonical_snapshot(SaveSystem._serialize(adventure))
	# This fixture actually uses the Practice core path rather than its seeded marker.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PracticeSaveSystem.core_save_path))
	check_native_rounds()
	check_other_signature_bosses()
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		if failed: break
		await size_to(dimensions)
		await check_practice_screen(game, dimensions.x)
		if failed: break
		if dimensions.x == 960: await check_boarceratops_cry(game._current_screen)
		var menu: Control = game._settings_menu_layer
		await click(menu._navigation_buttons["abandon"])
		await screen_settled(game)
		check(game._current_screen.has_signal("training_room_pressed") and menu == game._settings_menu_layer
			and enabled_toolbar_buttons(menu) == [&"SettingsButton"], "Abandon Run returns to Title with the same toolbar")
	if not failed:
		var old_setup: Dictionary = StrictSaveJson.read(FileAccess.get_file_as_string(PracticeSaveSystem.core_save_path)).data
		old_setup.setup.mountain_selection = "dragon_round_3"
		old_setup.setup.erase("practice_max_lives")
		put(PracticeSaveSystem.core_save_path, JSON.stringify(old_setup))
		await enter_practice(game)
		var restored: TrainingRoomState = game._current_screen._state
		check(restored.mountain_selection.is_empty() and restored.configured_gold == 271
			and restored.practice_max_lives == 5 and restored.current_practice_lives() == 0,
			"an older setup falls back to the dummy and retains five missing lives")
		await click(game._settings_menu_layer._navigation_buttons["abandon"])
		await screen_settled(game)
		put(PracticeSaveSystem.core_save_path, "invalid Practice fixture")
		await enter_practice(game)
		var room = game._current_screen
		check(room._target_tab.tooltip_text.contains("autosave is paused")
			and room._target_content.get_child(-1).name == "FightSetupPanel"
			and room._target_content.find_children("*", "Button", true, false).all(func(button): return button.text != "Save Setup"),
			"Practice keeps save errors in the Target tooltip and leaves the drawer footer clear")
		room._state.set_practice_gold(63)
		await settle()
		check(FileAccess.get_file_as_string(PracticeSaveSystem.core_save_path) == "invalid Practice fixture",
			"Practice preserves an unreadable setup during local edits")
	check(FileAccess.get_file_as_string(SaveSystem.save_path) == saved
		and snapshot_equal(live, canonical_snapshot(SaveSystem._serialize(adventure))), "Practice leaves parked and live Adventure identical")
	check(FileAccess.get_file_as_string(PracticeSaveSystem.save_path) == "sentinel:practice.json", "core Practice leaves separate Practice profile untouched")
	check(FileAccess.get_file_as_string(SevenSlotSaveBoundary.marker_path) == "sentinel:epoch.json", "Practice leaves release marker untouched")
	var settings := SaveSystem.save_path.get_base_dir().path_join("audio_settings.cfg")
	check(FileAccess.get_file_as_string(settings) == "sentinel:audio_settings.cfg", "Practice leaves settings untouched")
	game.queue_free()
	await process_frame
	print("M6 T9 Practice: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_boarceratops_cry(screen) -> void:
	var cue := root.get_node("AudioManager/RoadEncounterCue") as AudioStreamPlayer
	var state: TrainingRoomState = screen._state
	var rotation: Array[Skill] = [STAB]
	screen._combat_view._instant_playback = false
	check(state.select_mountain_encounter("boarceratops") and not cue.playing, "selecting Practice Boarceratops keeps the cry silent")
	state.set_rotation(rotation)
	state.set_locked(true)
	screen._on_fight_button_pressed()
	check(cue.playing, "the cry also starts with a Practice Fight against Boarceratops")
	screen._combat_view._skip()
	check(not cue.playing, "Practice Skip stops the cry")
	await settle()
	check(state.select_mountain_encounter("gormac"), "choose a different Road encounter after Skip")
	state.set_rotation(rotation)
	state.set_locked(true)
	screen._on_fight_button_pressed()
	check(state.last_result != null and state.last_result.mountain_encounter == "gormac" and not cue.playing,
		"another Road encounter starts without playing the Boarceratops cry")
	screen._combat_view._skip()


func practice_state() -> TrainingRoomState:
	var state := TrainingRoomState.new()
	state.content_registry = BuildContentRegistry.test_mode()
	state.set_class(state.content_registry.classes["class.rogue"])
	state.configure_ranked_build(state.content_registry.trees["tree.bladedancer"])
	var ClassCopy: ClassDef = state.selected_class.duplicate()
	ClassCopy.base_stats = state.selected_class.base_stats.duplicate()
	state.selected_class = ClassCopy
	return state


func fight(state: TrainingRoomState, power: float) -> void:
	state.selected_class.base_stats.physical_damage_multiplier = power
	var rotation: Array[Skill] = [STAB]
	state.set_rotation(rotation)
	state.set_locked(true)
	state.run_fight()


func check_native_rounds() -> void:
	var state := practice_state()
	state.set_duration_ms(11000)
	state.set_target_armor(432)
	for id: String in MOUNTAIN.ROUNDS:
		var profile := ROAD.monster(id)
		check(state.select_mountain_encounter(id) and state.encounter_target().id == id
			and state.encounter_target().hp == profile.hp and state.encounter_target().armor == profile.armor
			and state.encounter_duration_ms() == ROAD.duration_ms(id),
			"select authored profile " + id)
	for round_number in [2, 3]:
		check(state.select_mountain_encounter("dragon_round_%d" % round_number) and state.mountain_entry.round == round_number
			and state.encounter_target().display_name == "White Dragon" and state.encounter_target().armor == 1600
			and state.mountain_choice_pending(),
			"direct Dragon drill " + str(round_number))

	check(state.select_mountain_encounter("mysterious_hermit"), "start the Hermit")
	fight(state, 1000000.0)
	var winning := state.last_result
	check(winning != null and winning.is_win and not winning.mountain_signature.get("hermit_learning", {}).is_empty(),
		"native Hermit records learned damage sources")
	if failed: return
	check(state.advance_mountain_practice() and state.mountain_entry.entry_signature == winning.mountain_signature, "Hermit learning carries to round 2")
	fight(state, 1.0)
	check(state.last_result != null and not state.last_result.is_win, "authored fight can time out")
	var incoming := state.mountain_entry.duplicate(true)
	check(state.retry_mountain_practice() and state.mountain_entry == incoming and state.last_result == null,
		"retry retains incoming counters and discards the last result")
	check(state.replay_mountain_encounter() and state.mountain_entry.round == 1 and state.mountain_entry.entry_signature.is_empty(),
		"restart clears counters")
	check(state.select_mountain_encounter("") and state.encounter_target().armor == 432 and state.encounter_duration_ms() == 11000,
		"return to exact configurable target")
	fight(state, 1.0)
	check(state.last_result != null and state.last_result.mountain_round == 0 and state.last_result.duration_ms == 11000,
		"ordinary Practice retains its fixed full window")

	state.equip_legendary(NIGHTKISS)
	state.set_practice_gold(20)
	check(select_with_offering(state, "finale", "frosted_mirror"), "find a locked Mirror offer with eligible gear")
	var mirror := state.mountain_mirror_items()
	if failed or mirror.is_empty(): return
	var item_id := mirror[0].instance_id
	check(state.preview_practice_mirror(item_id).removed_skills.has("Exsanguinate"), "Mirror previews unavailable skill")
	check(state.choose_practice_offering("frosted_mirror", item_id), "commit exact Practice item")
	check(not state.current_player_stats().special_effects.legendary.get("nightkiss", false) and NIGHTKISS.instance_id.is_empty(),
		"Mirror suppression uses only the Practice item context")
	fight(state, 1000000.0)
	check(state.last_result != null and state.last_result.is_win and state.advance_mountain_practice(), "advance actual Ice Queen victory")
	check(state.mountain_entry.mirror_instance_id == item_id and state.mountain_entry.selected_offerings == ["frosted_mirror"]
		and "frosted_mirror" not in state.mountain_entry.locked_offers, "Mirror persists and cannot be offered twice")
	for round_number in [2, 3]:
		check(state.mountain_choice_pending() and state.choose_practice_offering(state.mountain_entry.locked_offers[0]), "choose a new Dragon burden")
		fight(state, 1000000.0)
		check(state.last_result != null and state.last_result.is_win and state.last_result.mountain_round == round_number,
			"win authored Dragon form " + str(round_number))
		if failed: return
		if round_number == 2: check(state.advance_mountain_practice(), "advance to final Dragon")
	check(not state.can_advance_mountain_practice() and state.replay_mountain_encounter(), "final win completes the Practice encounter only")
	check(state.current_player_stats().special_effects.legendary.get("nightkiss", false), "restart restores the selected Legendary effects")


func check_other_signature_bosses() -> void:
	var state := practice_state()
	var dodges := 0
	for seed_value in range(1, 30):
		state.select_mountain_encounter("pumacorn")
		state.set_fight_seed(seed_value)
		fight(state, 1000000.0)
		if state.last_result != null and state.last_result.is_win:
			dodges = state.last_result.mountain_signature.get("pumacorn_dodges", 0)
			if dodges > 0: break
	check(dodges > 0 and state.last_result.nominal_duration_ms == 58000 and state.advance_mountain_practice(), "native Pumacorn uses the authored timer and carries dodges to round 2")
	check(state.encounter_target().hp == 120442 and state.encounter_duration_ms() == 58000
		and state.encounter_target().armor == dodges * 150
		and is_equal_approx(state.encounter_target().poison_resistance, minf(0.9, 0.02 * dodges))
		and is_zero_approx(state.encounter_target().dodge_chance),
		"Pumacorn derives adapted defenses from successful dodges")
	var pick_pocket := preload("res://scripts/systems/p6_thief_contracts.gd").skill("pick_pocket")
	state.selected_class.base_skills = state.selected_class.base_skills.duplicate()
	state.selected_class.base_skills.append(pick_pocket)
	check(state.select_mountain_encounter("banshee_harpee") and state.encounter_target().hp == 240000,
		"start Harpee practice at the authored HP")
	var sequence: Array[Skill] = [pick_pocket, STAB]
	state.set_rotation(sequence)
	state.set_locked(true)
	state.run_fight()
	check(state.last_result != null and state.last_result.is_win
		and state.last_result.mountain_signature.get("harpee_curses", {}).get(pick_pocket.id, 0) == 1,
		"Harpee records the authored cooldown start")
	check(state.advance_mountain_practice() and state.mountain_entry.entry_signature.harpee_curses[pick_pocket.id] == 1
		and state.encounter_target().hp == 260000 and state.encounter_target().armor == 650,
		"Harpee carries the native curse and its HP bonus into round 2 with the authored Armor")


func select_with_offering(state: TrainingRoomState, selection: String, offering: String) -> bool:
	for seed_value in range(1, 100):
		state.set_fight_seed(seed_value)
		state.select_mountain_encounter(selection)
		if offering in state.mountain_entry.locked_offers: return true
	return false


func check_practice_screen(game, width: int) -> void:
	var menu: Control = game._settings_menu_layer
	await enter_practice(game)
	var screen = game._current_screen
	var state: TrainingRoomState = screen._state
	check(menu == game._settings_menu_layer and enabled_toolbar_buttons(menu) == [&"TalentsButton", &"AbandonRunButton", &"SettingsButton"],
		"Practice starts with Talents, Abandon Run and Settings in the shared toolbar")
	check(screen._combat_view.size == screen.size and screen._fight_button.size == Vector2(118, 40)
		and screen.find_child("ActiveTalentsPanel", true, false) == null, "full-screen stage and compact fight controls replace the dashboard")
	fits(screen._skill_cluster, "centered skill cluster")
	var combat_view: Control = screen._combat_view
	var playback = combat_view._controls_row
	var buttons: Rect2 = playback._button_group.get_global_rect()
	check(playback._button_group.get_child_count() == 4
		and playback._button_group.get_children().all(func(button):
			return is_equal_approx(button.size.y, 22.0) and button.custom_minimum_size == Vector2(42, 22))
		and absf(buttons.get_center().x - screen.get_global_rect().get_center().x) < 1.0
		and playback._playback_label.get_global_rect().end.x < buttons.position.x,
		"Practice centers four compact Tavern-sized buttons with the caption to their left")
	var defenses: Control = combat_view._mechanic_row
	var controls: Control = combat_view._control_row
	var status: Control = combat_view._status_row
	check(controls.get_global_rect().position.y - defenses.get_global_rect().end.y >= 5.0
		and status.get_global_rect().position.y - controls.get_global_rect().end.y >= 5.0,
		"Practice has a gap between each defense row")
	check(_row_has_icons(defenses, ["defense.block", "defense.dodge", "defense.crit_negation", "defense.absorb", "defense.suppress"])
		and _row_has_icons(controls, ["defense.slow", "defense.cleanse", "defense.stun", "defense.interrupt"])
		and _row_has_icons(status, ["status.poison", "status.shred", "status.penetration", "status.decay", "status.potency"]),
		"Practice uses the same three rows and icon order as Adventure")
	var saved_enemy: Monster = combat_view._monster
	var saved_armor: int = combat_view._armor
	var saved_shred: int = combat_view._armor_reduced
	var saved_resistance: float = combat_view._resist
	var preview_enemy := Monster.new()
	preview_enemy.interrupt_skip_count = 3
	combat_view._monster = preview_enemy
	combat_view._armor = 50
	combat_view._armor_reduced = 100
	combat_view._resist = 0.84722
	combat_view._interrupt_repeat_count = 1
	combat_view._update_status_readout()
	var interrupt: Control
	for child in controls.get_children():
		var icon := child.get_node_or_null("Icon") as TextureRect
		if icon != null and icon.texture == GameIcons.icon_for("defense.interrupt"):
			interrupt = child
			break
	check(interrupt != null and interrupt.get_node("Text").text == "1/3:3"
		and interrupt.tooltip_text == "Casting a skill 3 times in a row disables that skill for 3 casts",
		"Practice uses the same Interrupt counter and wording")
	check(combat_view._armor_icon.tooltip_text == "Increases physical damage by 25.0%"
		and combat_view._resist_icon.tooltip_text == "Reduces elemental damage by 84.7%",
		"Practice tooltips use effective armor after Shred and current resistance")
	combat_view._monster = saved_enemy
	combat_view._armor = saved_armor
	combat_view._armor_reduced = saved_shred
	combat_view._resist = saved_resistance
	combat_view._interrupt_repeat_count = 0
	combat_view._update_status_readout()
	await shot("practice_fullscreen_%d" % width)

	await click(screen.find_child("PracticeCharacterButton", true, false))
	check(screen._character_drawer.is_open and not game._drawer_layer.stats_button.visible,
		"Practice owns its left-side character drawer")
	await click(screen._lives_badge)
	var lives_editor: ConfirmationDialog = screen.get_node("PracticeCounterEditor")
	var total: SpinBox = lives_editor.find_child("PracticeTotalLivesSpin", true, false)
	var current: SpinBox = lives_editor.find_child("PracticeCurrentLivesSpin", true, false)
	total.value = 7
	await process_frame
	current.get_line_edit().text = "2"
	await shot("practice_lives_editor_%d" % width)
	await apply_counter(lives_editor)
	check(screen._lives_badge.text == "2/7" and state.legendary_missing_attempts == 5,
		"both lives counters update Practice's simulated missing lives: " + screen._lives_badge.text)
	await click(screen.find_child("PracticeCharacterButton", true, false))
	await click(screen.find_child("PracticeInventoryButton", true, false))
	check(screen._inventory_drawer.is_open and screen._gear_slot_buttons.size() == 7,
		"Practice Inventory opens with its seven equipment slots")
	check(is_equal_approx(screen._inventory_drawer.get_global_rect().get_center().y, screen.size.y * 0.5),
		"Practice Inventory is vertically centered")
	await click(screen._gold_badge)
	var gold_editor: ConfirmationDialog = screen.get_node("PracticeCounterEditor")
	var amount: SpinBox = gold_editor.find_child("PracticeGoldSpin", true, false)
	amount.get_line_edit().text = "271"
	await apply_counter(gold_editor)
	check(screen._gold_badge.text == "271g" and state.configured_gold == 271, "Inventory gold pill edits Practice stash")
	await click(screen._weapon_slot_button)
	check(screen._gear_editor_overlay.visible and screen._editing_gear_is_weapon, "weapon click opens the Practice item editor")
	await click(screen.find_child("PracticeInventoryButton", true, false))
	check(not screen._gear_editor_overlay.visible and screen._inventory_drawer.is_open,
		"clicking the gear editor backdrop dismisses it without closing Inventory")
	await click(screen._helm_slot_button)
	var editor: Control = screen._gear_editor_overlay
	check(editor.visible and is_equal_approx(editor.modulate.a, 1.0) and screen._gear_editor_title.text == "Helm",
		"a different slot reopens the dismissed gear editor at full opacity")
	if failed: return
	var rarity: OptionButton = screen._gear_rarity_option
	await click(rarity)
	var picker := rarity.get_popup()
	check(picker.visible, "the reopened editor receives clicks on its rarity picker")
	var next_tier := GearItem.Tier.MASTER if rarity.get_selected_id() == GearItem.Tier.BASIC else GearItem.Tier.BASIC
	picker.set_focused_item(rarity.get_item_index(next_tier))
	await key("ui_accept")
	check(is_instance_valid(state.equipped_helm) and state.equipped_helm.tier == next_tier,
		"choosing a rarity changes the equipped Practice helm")
	if failed: return
	var done: Button = editor.find_children("*", "Button", true, false).filter(func(button): return button.text == "Done")[0]
	await click(done)
	check(not editor.visible, "Done closes the Practice gear editor")
	await shot("practice_inventory_%d" % width)
	await click(screen.find_child("PracticeInventoryButton", true, false))

	await click(menu._navigation_buttons["talents"])
	check(screen._talent_overlay.visible and menu._navigation_buttons["talents"].button_pressed,
		"toolbar opens the editable Practice trees")
	await click(menu.find_child("SettingsButton", true, false))
	check(menu._overlay.visible, "Settings opens over Practice Talents")
	await click(menu.find_child("CloseSettingsButton", true, false))
	await click(menu._navigation_buttons["talents"])
	check(not screen._talent_overlay.visible, "toolbar closes Practice Talents")

	var target_tab: Button = screen._target_tab
	check(target_tab.size.is_equal_approx(target_tab.get_combined_minimum_size())
		and target_tab.size.x < 130.0 and target_tab.size.y < 48.0
		and is_equal_approx(target_tab.get_global_rect().get_center().x, screen.get_global_rect().get_center().x),
		"the closed Target button fits its label and remains centered")
	await click(target_tab)
	check(screen._target_clip.visible and screen._road_selector.item_count == 5, "target drawer offers dummy and four Road encounters")
	check(target_tab.size.is_equal_approx(target_tab.get_combined_minimum_size()) and target_tab.button_pressed,
		"the open Target button stays compact")
	check(screen._road_selector.get_item_text(0) == "Training Dummy" and screen._target_drawer.size.x <= 540,
		"the narrow Target drawer labels the configurable encounter Training Dummy")
	var fight_setup: Control = screen._target_content.get_node("FightSetupPanel")
	check(screen._target_content.get_child(-1) == fight_setup, "the Target drawer ends with Fight Setup")
	check(fight_setup.position.y >= screen._target_panel.position.y + screen._target_panel.size.y
		and not fight_setup.find_child("PracticeGoldSpin", true, false) and not fight_setup.find_child("MissingAttemptsSpin", true, false),
		"Fight Setup sits below Target and contains no stash or lives inputs")
	check(screen._target_panel._armor_spin.editable, "dummy defenses are editable")
	var index := 1 if width == 1280 else 4
	screen._road_selector.select(index)
	screen._road_selector.item_selected.emit(index)
	var combat: Control = screen._combat_view
	check(combat._previous_background.visible and combat._stage_background.modulate.a < 1.0, "new encounter artwork fades in over the previous background")
	for frame in 120:
		if not combat._previous_background.visible: break
		await process_frame
	check(not combat._previous_background.visible and is_equal_approx(combat._stage_background.modulate.a, 1.0), "encounter background finishes fading in")
	var target := state.encounter_target()
	check(target.id == ("boarceratops" if width == 1280 else "yeti_chieftain"),
		"authored encounter loads the matching target")
	check(not screen._duration_spin.editable and not screen._target_panel._armor_spin.editable
		and screen._target_panel._generator_difficulty_option.disabled
		and screen._target_panel._armor_spin.value == target.armor and screen._target_panel._title.text == target.display_name,
		"authored target shows its stats and disables the target inputs")
	var health: Label = combat_view._dojo_health_text
	var armor: Label = combat_view._info_label
	var resistance: Label = combat_view._resist_label
	var previous_health_x := health.get_global_rect().position.x
	var armor_x := armor.get_global_rect().position.x
	var bar_right: float = combat_view._dojo_health_bar.get_global_rect().end.x
	var large_target := target.duplicate() as Monster
	large_target.hp = 987654321012345
	combat_view._refresh_dojo_health(large_target)
	await process_frame
	await process_frame
	check(health.get_global_rect().position.x < previous_health_x and is_equal_approx(armor.get_global_rect().position.x, armor_x)
		and is_equal_approx(resistance.get_global_rect().end.x, bar_right),
		"long HP text grows left while Armor and Resistance stay aligned with the bar")
	combat_view._refresh_dojo_health(target)
	await settle()
	fits(screen._target_drawer, "Practice target drawer with scrolling")
	await shot("practice_target_%d" % width)
	await click(screen._target_tab)

	var original := state.selected_class
	var boosted: ClassDef = original.duplicate()
	boosted.base_stats = original.base_stats.duplicate()
	boosted.base_stats.physical_damage_multiplier = 1000000.0
	state.selected_class = boosted
	var skills: Array[Skill] = [STAB]
	state.set_rotation(skills)
	state.set_locked(true)
	screen._combat_view._instant_playback = true
	await click(screen._fight_button)
	state.selected_class = original
	check(state.last_result != null and state.last_result.is_win and screen.navigation_capabilities().get("log", false),
		"authored fight resolves and enables the shared Combat Log")
	check(screen._combat_view._combat_stage.enemy_sprite_available() and not screen._fight_button.disabled,
		"authored monster appears and Fight can repeat the encounter")
	await shot("practice_result_%d" % width)

	state.set_practice_gold(271)
	check(PracticeSaveSystem.save_setup(state), "save selected Practice encounter and build")
	var copied := practice_state()
	copied.practice_save_path = PracticeSaveSystem.core_save_path
	check(PracticeSaveSystem.load_setup(copied).status == "loaded" and copied.mountain_selection == state.mountain_selection
		and copied.configured_gold == 271 and copied.current_practice_lives() == 2 and copied.practice_max_lives == 7
		and copied.last_result == null, "restore the saved target, gold and lives")
	screen._road_selector.select(0)
	screen._road_selector.item_selected.emit(0)
	await settle()
	check(screen._target_panel._armor_spin.editable and screen._duration_spin.editable,
		"returning to the dummy restores configurable inputs")


func enabled_toolbar_buttons(menu: Control) -> Array:
	return menu._action_bar.get_children().filter(func(button): return not button.disabled).map(func(button): return button.name)


func apply_counter(dialog: ConfirmationDialog) -> void:
	var button := dialog.get_ok_button()
	var point := Vector2(dialog.position) + button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await settle()


func enter_practice(game) -> void:
	var practice_button: Button = game._current_screen.find_children("*", "Button", true, false).filter(func(button): return button.text == "Practice Room")[0]
	await click(practice_button)
	await screen_settled(game)


func _row_has_icons(row: Control, ids: Array) -> bool:
	return row.get_children().map(func(chip: Node): return chip.get_node("Icon").texture) == ids.map(GameIcons.icon_for)
