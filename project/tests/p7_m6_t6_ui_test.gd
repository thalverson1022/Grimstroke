extends "res://tests/p7_m6_t3_ui_test.gd"

const Mountain = preload("res://scripts/systems/mountain_adventure_state.gd")
const Nightkiss = preload("res://data/gear/nightkiss_kitana.tres")
const Signet = preload("res://data/gear/signet_of_the_old_kings.tres")
const Mirror := "frosted_mirror"
const Kiss := "chilling_kiss"
const Berries := "mysterious_berries"
const Poem := "cryptic_poem"


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated finale effect UI profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		await check_finale(game, state, dimensions.x)
		if failed:
			break
	game.queue_free()
	await process_frame
	print("M6 T6 UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_finale(game, state, width: int) -> void:
	await prepare_town(game, false, false)
	check(state.add_inventory_item(Nightkiss), "acquired a sole source of Exsanguinate")
	var weapon: GearItem
	for item: GearItem in state.inventory:
		if item != null and item.id == Nightkiss.id:
			weapon = item
			break
	check(weapon != null and state.equip_from_inventory(weapon), "equipped the Mirror candidate")
	if failed:
		return
	var exact_id := weapon.instance_id
	var ascent: String = state.phase7.run_id + "/ascent/" + str(state.phase7.next_ascent)
	var first := Mountain.round_entry(1)
	first.mirror_eligible_at_reveal = true
	var second := Mountain.round_entry(2)
	second.mirror_eligible_at_reveal = true
	second.selected_offerings = [Mirror]
	var third := Mountain.round_entry(3)
	third.mirror_eligible_at_reveal = true
	third.selected_offerings = [Mirror, Kiss]
	var last_offering := Berries if width == 1280 else Poem
	for seed_value in 4096:
		if Mirror in Mountain.offers(seed_value, ascent, first) and Kiss in Mountain.offers(seed_value, ascent, second) and last_offering in Mountain.offers(seed_value, ascent, third):
			state.set_adventure_seed(seed_value)
			break
	check(state.begin_mountain_ascent(), "start finale UI fixture")
	for id in ["boarceratops", "gormac", "yeti_chieftain", "mysterious_hermit"]:
		check(state.enter_mountain_encounter(id), "enter " + id)
		for round_index in Mountain.ROUNDS[id]:
			var result := CombatResolver.CombatResult.new()
			result.is_win = true
			result.duration_ms = 1000
			var context: Dictionary = state.mountain_round_context()
			check(state.commit_mountain_round_result(result, {}, context.revision, context.action_id), "clear " + id)
			check(state.advance_mountain_round(), "advance " + id)
	game._show_combat_screen()
	await screen_settled(game)
	var combat = game._current_screen
	var crown_tip: String = combat._finale_offering_tooltip("frozen_crown", {}, {"crown": 7})
	var vial_tip: String = combat._finale_offering_tooltip("frozen_vial", {}, {"vial_physical": 5, "vial_elemental": 8})
	check(crown_tip.ends_with("+70 Block\n+70 Absorb") and vial_tip.ends_with("2.5% physical damage reduction\n4.0% elemental damage reduction"),
		"active Crown and Vial tooltips report the exact current values")
	var song_tip: String = combat._finale_offering_tooltip("haunting_song", {}, {})
	check(song_tip.contains("Singing the song causes all skills with cooldowns to be locked out"),
		"Song tooltip explains the immediate interrupt")
	var macro_panel = combat._skill_build_panel
	var cooldown_skill := Skill.new()
	cooldown_skill.cooldown_ms = 1000
	var free_skill := Skill.new()
	macro_panel.set_cooldown_skills_interrupted(true)
	check(macro_panel._shows_interrupt_lock(cooldown_skill) and not macro_panel._shows_interrupt_lock(free_skill),
		"Song displays the Interrupt state on cooldown skills only")
	macro_panel.set_cooldown_skills_interrupted(false)
	check(not macro_panel._shows_interrupt_lock(cooldown_skill), "leaving Song clears the Interrupt state")
	combat.instant_playback = true
	await pointer(combat._mountain_map.node_buttons["finale"])
	await pointer(combat._mountain_map.entry_button)
	var offer = combat._finale_panel
	check(offer.offer_buttons.has(Mirror) and offer.offer_buttons.size() == 2, "reveals only the locked pair")
	if failed:
		return
	await pointer(offer.offer_buttons[Mirror])
	await pointer(game._drawer_layer.inventory_button)
	await drag_offering_gear(game._drawer_layer.gear_panel._weapon_slot, offer.mirror_slot)
	await pointer(game._drawer_layer.inventory_button)
	var item_tooltip: Control = offer.mirror_slot._make_custom_tooltip(offer.mirror_slot.tooltip_text)
	check(item_tooltip.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return label.text.contains("Unavailable skills · Exsanguinate")), "Mirror previews the lost skill on the staged item's hover")
	item_tooltip.free()
	check(not offer.offer_buttons[Mirror].disabled and not offer.confirm_button.visible, "the staged Mirror applies from its tile")
	await shot("t6_mirror_preview_%d" % width)
	await pointer(offer.offer_buttons[Mirror])
	var round_panel = combat._mountain_round_panel
	var mirror_chip: Control
	for chip: Control in combat._hud_effect_row.get_children():
		if chip.get_meta("effect_id", "") == Mirror: mirror_chip = chip
	check(mirror_chip != null and mirror_chip.tooltip_text.contains(weapon.display_name)
		and mirror_chip.tooltip_text.contains("legendary affix"), "the active Mirror icon shows the exact item and its rule")
	if failed: return
	var tooltip = mirror_chip._make_custom_tooltip(mirror_chip.tooltip_text)
	check(tooltip is PanelContainer and tooltip.get_child_count() > 0, "active offering builds the standard rich tooltip")
	tooltip.free()
	fits(mirror_chip, "prepared Mirror icon")
	await shot("t6_mirror_prepared_%d" % width)
	await fight(combat, state, true)
	await pointer(combat._continue_button)
	await take_offering(combat, Kiss)
	check(round_panel._offering_rows[Kiss].text.contains("12000 HP/s"), "prepared Dragon advertises Kiss from its modified HP")
	check(combat._hud_resist_label.text == "66.7%", "prepared Dragon shows fractional resistance")

	var rotation: Array[Skill] = [preload("res://data/skills/stab.tres"), preload("res://data/skills/hold.tres")]
	state.set_rotation(rotation)
	state.set_locked(true)
	check(state.can_start_current_fight() and not combat._enemy_panel.fight_button().disabled
		and not combat._fight_map_is_visible(), "Kiss fixture is ready for Fight")
	combat.instant_playback = false
	var base: PlayerStats = state.selected_class.base_stats
	var saved_damage := base.physical_damage_multiplier
	base.physical_damage_multiplier = 20.0
	var probe: CombatResolver.CombatResult = state.resolve_mountain_round(state.mountain_round_context())
	check(probe.is_valid and not probe.is_win and probe.enemy_healing > 0.0,
		"Kiss fixture resolves a timed loss with healing (duration %d, damage %.1f, healed %.1f)" %
		[probe.duration_ms, probe.total_damage, probe.enemy_healing])
	var timeline := CombatResultFormatter.event_log(probe)
	check(timeline.count("Chilling Kiss restored") == probe.enemy_healing_events.size(), "combat log includes each resolved heal event")
	check(CombatResultFormatter.format(probe, state.current_target_monster()).contains("Net health lost:"), "combat log distinguishes damage from net health lost")
	var preview_timeline := preload("res://scripts/ui/skill_category_preview_style.gd").log_text(probe)
	check(preview_timeline.count("Chilling Kiss restored") == probe.enemy_healing_events.size(), "category preview retains heal timeline entries")
	if failed:
		base.physical_damage_multiplier = saved_damage
		return
	await pointer(combat._enemy_panel.fight_button())
	base.physical_damage_multiplier = saved_damage
	check(state.phase7.result.get("outcome", "") == "loss",
		"Kiss Fight commits a loss (%s)" % combat._status_label.text)
	check(combat._playback_active, "real playback begins for the losing Kiss attempt")
	if failed:
		return
	combat.set_process(false)
	var presenter: CombatPlaybackPresenter = combat._playback_presenter
	var healed_seen := false
	for frame in 8000:
		presenter.advance(0.001)
		if round_panel._offering_rows[Kiss].text.contains("Regenerating"):
			healed_seen = true
			break
	check(healed_seen, "live Kiss playback indicates regeneration between damage events")
	var heal_popup: Label
	for frame in 500:
		presenter.advance(0.01)
		heal_popup = combat._popup_layer.get_node_or_null("EnemyHealPopup") as Label
		if heal_popup != null: break
	check(heal_popup != null and heal_popup.text.begins_with("+")
		and heal_popup.get_theme_color("font_color") != UIColors.TEXT_POISON, "healing shows an amount in a separate green combat popup")
	await shot("t6_kiss_regeneration_%d" % width)
	var metrics: Dictionary = state.phase7.result.metrics
	check(float(metrics.get("enemy_healing", 0.0)) > 0.0, "actual regeneration persists in the result")
	combat._skip_playback()
	for frame in 360:
		if not combat._playback_active:
			break
		await process_frame
	await settle()
	check(not combat._playback_active, "Skip settles the healed result")
	var post_fight_hp: String = combat._hud_hp_text_label.text
	check(round_panel._offering_rows[Kiss].text.contains("HP restored"), "the final panel reports actual healing")
	await check_healing_log(combat, width)
	check(SaveSystem.suspend_run(state), "suspend the healed result")
	game._on_continue_pressed()
	await screen_settled(game)
	combat = game._current_screen
	check(combat._hud_hp_text_label.text == post_fight_hp, "restored result retains HP net of healing")
	await pointer(combat._outcome_retry_button)
	await fight(combat, state, true)
	await pointer(combat._continue_button)
	var stats = game._drawer_layer.stats_panel
	var signet_physical := 0.0
	if last_offering == Berries:
		state.equip(Signet)
		var before: PlayerStats = stats._display_stats()
		signet_physical = before.legendary_added_physical
		check(before.legendary_added_ias > 0.0 and not stats._stats_label.text.contains("Attack Speed: 0%\n"),
			"Signet contributes visible attack speed before Berries")
	await take_offering(combat, last_offering)
	if DisplayServer.get_name() != "headless":
		var active_mirror: Control
		for chip: Control in combat._hud_effect_row.get_children():
			if chip.get_meta("effect_id", "") == Mirror: active_mirror = chip
		if active_mirror != null: await check_offering_hover(active_mirror, width)
	check(combat._mountain_round_panel.has_offering(last_offering), "third choice appears alongside both earlier choices")
	if last_offering == Berries:
		check(stats._stats_label.text.contains("[color=#f28e86][s]Attack Speed: 0%[/s][/color]"), "Berries show zero attack speed in red strikethrough")
		var after: PlayerStats = stats._display_stats()
		check(after.legendary_added_ias == 0.0 and after.legendary_added_physical == signet_physical and signet_physical > 0.0
			and stats._stats_label.text.contains("Crit Chance: 0%\n"), "Berries preserve Signet's physical bonus and crit denial on the sheet")
	if last_offering == Poem:
		var normal_cap: int = state.current_player_stats().poison_stack_cap
		var effective_cap := ceili(float(normal_cap) / 2.0)
		check(stats._stats_label.text.contains("Poison Stack Cap: %d[" % effective_cap), "prepared sheet shows Poem's effective rounded cap")
		check(combat._status_chip_tooltip(GameIcons.icon_for("status.poison")).contains("%d maximum stacks" % effective_cap), "Poem cap agrees with Poison hover readout")
	check(not combat._mountain_round_panel.visible, "the fire Dragon keeps its round panel hidden")
	for chip: Control in combat._hud_effect_row.get_children():
		if chip.get_meta("effect_id", "") in [Mirror, Kiss, last_offering]:
			fits(chip, "the %s offering icon" % chip.get_meta("effect_id"))
	await shot("t6_accumulated_%d" % width)


func take_offering(combat, id: String) -> void:
	var offer = combat._finale_panel
	check(offer.offer_buttons.has(id), "expected locked choice " + id)
	if not offer.offer_buttons.has(id):
		return
	await pointer(offer.offer_buttons[id])


func check_offering_hover(row: Control, width: int) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = row.get_global_rect().get_center()
	root.push_input(motion, true)
	await create_timer(0.85).timeout
	check(root.gui_get_hovered_control() == row, "active offering receives a real pointer hover")
	var visible_tooltip := find_offering_tooltip(root)
	check(visible_tooltip != null, "Godot renders the offering tooltip")
	if visible_tooltip != null:
		var popup := visible_tooltip.get_window()
		check(root.get_visible_rect().encloses(Rect2(Vector2(popup.position), Vector2(popup.size))), "offering tooltip fits the supported viewport")
		await shot("t6_offering_hover_%d" % width)


func check_healing_log(combat, width: int) -> void:
	var menu = combat.get_parent()._settings_menu_layer
	var log = menu._adventure_log
	await pointer(menu._navigation_buttons["log"])
	check(log.visible and log._inspector._summary_row.visible, "Combat Log opens with the healing summary")
	var names := PackedStringArray()
	for chip in log._inspector._summary_row.get_children():
		names.append(chip.get_child(0).get_child(0).text)
	check("Net health lost" in names and "Regenerated" in names, "visible summary labels distinguish healing and net health lost")
	fits(log._inspector._summary_row, "combat log healing summary")
	log._tabs.current_tab = 1
	await shot("t6_kiss_combat_log_%d" % width)
	await pointer(menu._navigation_buttons["log"])


func find_offering_tooltip(node: Node) -> Control:
	if node.name == "TooltipHeading" and node is Label and node.text == "Frosted Mirror" and node.is_visible_in_tree():
		return node
	for child in node.get_children(true):
		var found := find_offering_tooltip(child)
		if found != null:
			return found
	return null
