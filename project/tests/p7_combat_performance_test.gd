extends "res://tests/p7_persistent_drawers_test.gd"
## Rendered synthetic profile; run exclusively through the isolated P7 runner.
## Baseline mode records evidence without imposing the new assertions.
var _baseline := OS.get_environment("GRIMSTROKE_COMBAT_BASELINE") == "1"

func run() -> void:
	var state = root.get_node("BuildState")
	var save_system = load("res://scripts/systems/save_system.gd")
	check(save_system.save_path.begins_with("res://reports/"), "combat fixture uses isolated profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await settle()
	game._on_new_game_pressed(445566)
	await settle()
	var registry := BuildContentRegistry.adventure()
	state.introduction_pending = false
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await settle()
	var town = game._current_screen
	town.navigate_destination("Tavern")
	await settle()
	town._on_tavern_enter()
	await settle()
	var combat = game._current_screen
	combat._on_tavern_arrival_proceed()
	await settle()
	var palette = combat._available_skills_panel._skills_box
	var skills: Array[Skill] = state.unlocked_skills()
	var attack_index := -1
	for i in skills.size():
		if skills[i].category == Skill.Category.ATTACK and skills[i].poison_stacks_applied == 0:
			attack_index = i
			if skills[i].id == "skill.stab": break
	check(attack_index >= 0, "actual damaging attack is available for the opening animation fixture")
	if attack_index < 0:
		quit(1)
		return
	print("ATTACK_FIXTURE skill_id=", skills[attack_index].id, " category=", skills[attack_index].category)
	for i in 10: await click(palette.get_child(attack_index))
	await click(combat._skill_build_panel._lock_button)
	combat._set_playback_speed(4.0)
	var start := Time.get_ticks_usec()
	combat._on_fight_pressed()
	var start_usec := Time.get_ticks_usec() - start
	combat.set_process(false)
	var presenter = combat._playback_presenter
	var timeline = presenter._playback
	var result = presenter._result
	var monster = presenter._monster
	check(timeline != null and combat._playback_active, "real fight starts at remembered 4x")
	# A slow input/resolver/save frame belongs before the fresh visual clock.
	var intro: float = presenter._intro_remaining_sec
	combat._process(0.25)
	print("TIMING startup_usec=", start_usec, " first_delta_ms=250 initial_intro=", intro, " intro_after=", presenter._intro_remaining_sec, " elapsed_after=", timeline.elapsed_ms(), " events_after=", timeline.events_fired())
	if not _baseline: check(timeline.elapsed_ms() == 0 and presenter._intro_remaining_sec == intro and timeline.events_fired() == 0, "startup frame cannot consume intro or first attacks")
	if not _baseline:
		var first_attack_index := -1
		for i in timeline._events.size():
			var candidate = timeline._events[i]
			if not candidate.is_tick and candidate.cast.skill.id == skills[attack_index].id and candidate.damage > 0.0:
				first_attack_index = i
				break
		check(first_attack_index >= 0, "recorded opening attack deals positive damage")
		var windup_seen := false
		for frame in 180:
			await process_frame
			combat._process(root.get_process_delta_time())
			if not windup_seen and timeline.events_fired() <= first_attack_index and combat._combat_stage.last_player_animation_key == "attack_physical":
				windup_seen = true
				await shot("combat_opening_windup_4x")
			if timeline.events_fired() > first_attack_index: break
		check(windup_seen and timeline.events_fired() == first_attack_index + 1 and combat._combat_stage.player_sprite_available(), "4x opening windup renders before the first damaging attack")
		var first = timeline._events[first_attack_index]
		print("OPENING_EVENT tick=", first.is_tick, " cast=", first.cast.skill.id if first.cast != null else "none", " damage=", first.damage, " contacts=", combat._combat_stage.contact_feedback_count, " impacts=", combat._combat_stage.cast_impact_count, " reduced_motion=", CombatEffectIcons.reduced_motion, " elapsed=", timeline.elapsed_ms())
		if first.cast != null: print("OPENING_CAST cooldown_blocked=", first.cast.cooldown_blocked, " unavailable=", first.cast.resource_unavailable, " dodged=", first.cast.was_dodged, " interrupted=", first.cast.was_interrupted, " physical=", first.cast.physical_damage)
		await shot("combat_opening_impact_4x")
		check(combat._combat_stage.contact_feedback_count == 1, "first real attack produces its own contact feedback")
		check(presenter._hp == maxf(0.0, monster.hp-first.total_health_loss()), "first actual impact removes its authoritative damage from the HUD")
		var attacks: Array = []
		for i in timeline._events.size():
			var event = timeline._events[i]
			if not event.is_tick and event.damage > 0.0: attacks.append(i)
		var opening_health: float = monster.hp - first.total_health_loss()
		for number in [2, 3]:
			var index: int = attacks[number-1]
			for frame in 180:
				await process_frame
				combat._process(root.get_process_delta_time())
				if timeline.events_fired() > index: break
			opening_health = maxf(0.0, opening_health - timeline._events[index].total_health_loss())
			check(timeline.events_fired() > index and combat._combat_stage.contact_feedback_count == number and presenter._hp == opening_health, "opening attack "+str(number)+" retains its own recorded damage and contact")
		print("OPENING_THREE contacts=", combat._combat_stage.contact_feedback_count, " hp=", presenter._hp, " events=", timeline.events_fired(), " elapsed=", timeline.elapsed_ms())
		await shot("combat_opening_third_impact_4x")
		var visible_hit_rects: Array[Rect2] = []
		for popup in combat._popup_layer.get_children():
			if popup is Control and popup.visible and popup.has_meta("cue_lane") and int(popup.get_meta("cue_lane")) < 2:
				visible_hit_rects.append(popup.get_global_rect())
		check(visible_hit_rects.size() == 2 and not visible_hit_rects[0].intersects(visible_hit_rects[1]), "rapid real attacks retain separate readable popup lanes")
		var macro = combat._skill_build_panel
		var slot: Button = macro._slot_buttons[0]
		macro._apply_slot_style(slot, true, false)
		var active_style: StyleBox = slot.get_theme_stylebox("normal")
		macro._apply_slot_style(slot, true, false)
		check(slot.get_theme_stylebox("normal") == active_style, "unchanged macro state reuses its style resources")
		macro._apply_slot_style(slot, true, true)
		check(slot.get_theme_stylebox("normal") != active_style, "macro pulse still changes the visible style")
		macro._apply_slot_style(slot, false, false)
		check(slot.get_theme_stylebox("normal").get("border_width_left") == 1, "macro state can return to its inactive border")
	var ids_before: Array = []
	for chip in combat._hud_status_row.find_children("StatusChip", "HBoxContainer", true, false): ids_before.append(chip.get_instance_id())
	var samples: Array = []
	for i in 120:
		start = Time.get_ticks_usec()
		combat._process(1.0/240.0)
		samples.append(Time.get_ticks_usec()-start)
	var ids_after: Array = []
	for chip in combat._hud_status_row.find_children("StatusChip", "HBoxContainer", true, false): ids_after.append(chip.get_instance_id())
	samples.sort()
	print("TIMING manual_advance_usec median=", samples[60], " p95=", samples[114], " max=", samples[-1], " status_nodes_reused=", ids_before == ids_after)
	if not _baseline: check(ids_before == ids_after, "unchanged combat statuses retain their actual nodes")
	if not _baseline:
		var potency: Texture2D = GameIcons.icon_for("status.potency")
		combat._add_hud_status_chip("x2", UIColors.TEXT_MAGIC, potency, "0.5s remaining", 0.5)
		var chip: HBoxContainer = combat._hud_status_chips[potency.get_instance_id()]
		var clock = chip.get_node("Icon/Countdown")
		check(chip.get_node("Text").text == "x2" and clock.visible and clock.progress == 0.5 and chip.tooltip_text == "0.5s remaining", "reused timed chips update counters, countdown and tooltip")
		combat._add_hud_status_chip("x0", Color.GRAY, potency)
		check(chip.get_node("Text").text == "x0" and not clock.visible and chip.get_node("Icon").material != null, "expired timed chip hides countdown and restores inactive art")
	# Retaining decoded frames should survive switching sprite frames.
	var paths: PackedStringArray = combat._combat_stage._player_animation_frame_paths("attack_physical")
	var texture = combat._combat_stage._texture_from_path(paths[0])
	var weak_texture: WeakRef = weakref(texture)
	texture = null
	var retained: bool = weak_texture.get_ref() != null
	print("TIMING decoded_frame_retained=", retained)
	if not _baseline: check(retained, "active stage retains decoded animation textures")
	# Ordinary damage and poison use bounded lanes beside the actual actors.
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		combat._popup_layer.clear_transient_effects()
		var hit: Label = combat._popup_layer.spawn("Stab -36!", CombatPopupLayer.Kind.CRIT)
		var followup: Label = combat._popup_layer.spawn("Heavy Slash -72!", CombatPopupLayer.Kind.CRIT)
		combat._popup_layer.spawn_poison_tick(12, true)
		var point: Vector2 = combat._combat_stage.enemy_popup_global_position()
		print("LAYOUT viewport=", dimensions, " hit=", hit.get_global_rect(), " enemy_anchor=", point)
		if not _baseline: check(absf(hit.get_global_rect().get_center().x-point.x) < combat.size.x*0.25, "damage text remains beside the fighting actors")
		if not _baseline:
			check(not hit.get_global_rect().intersects(followup.get_global_rect()), "both critical lanes remain separate at their maximum punch scale")
			check(minf(hit.get_global_rect().position.y, followup.get_global_rect().position.y) > combat._hud_health_bar.get_global_rect().end.y, "critical lanes remain below the health HUD")
		await shot("combat_text_"+str(dimensions.x))
	# Real rendered frames at 4x, with frame CPU and visible first hit captured.
	var frame_times: Array = []
	var last := Time.get_ticks_usec()
	for i in 180:
		await process_frame
		var now := Time.get_ticks_usec()
		frame_times.append(now-last)
		last = now
		combat._process(minf(root.get_process_delta_time(), 0.025))
	frame_times.sort()
	print("TIMING rendered_frame_usec median=", frame_times[90], " p95=", frame_times[171], " max=", frame_times[-1])
	combat._skip_playback()
	check(timeline.events_fired() == timeline.total_events(), "Skip dispatches every authoritative event exactly once")
	check(is_equal_approx(timeline.damage_dealt(), result.total_damage), "Skip preserves authoritative total damage")
	# Presenter starts at both normal and accelerated speeds; no prior frame debt.
	for speed in [1.0,4.0]:
		var isolated = load("res://scripts/ui/combat_playback_presenter.gd").new()
		root.add_child(isolated)
		isolated.start(result, monster, false, false, false)
		isolated.set_speed(speed)
		if isolated.has_method("begin_visual_frames"): isolated.begin_visual_frames()
		var p = isolated._playback
		isolated.advance(0.25)
		if not _baseline: check(p.elapsed_ms() == 0, "fresh presenter excludes stale frame at "+str(speed)+"x")
		isolated.advance(0.01)
		check(is_equal_approx(p.elapsed_ms(), 10.0*speed) if not _baseline else p.elapsed_ms() > 0, "subsequent frame honors playback speed")
		var first_deadline: float = p._events[0].presentation_ms
		var until_first: float = maxf(0.0, first_deadline - p._presentation_ms) / (1000.0 * speed)
		isolated.advance(until_first + 0.00001)
		check(p.events_fired() >= 1, "first recorded event remains reachable at "+str(speed)+"x")
		isolated.skip()
		check(p.events_fired() == p.total_events(), "first-event guard leaves Skip complete")
		if isolated.has_method("begin_visual_frames"): isolated.begin_visual_frames()
		isolated.start(result, monster, false, false, false)
		isolated.advance(0.01)
		if not _baseline: check(isolated.elapsed_ms() == 10.0, "new direct start resets previously armed frame guard")
		isolated.queue_free()
	if not _baseline:
		var stage = load("res://scripts/ui/combat_stage.gd").new()
		root.add_child(stage)
		stage.configure("Rogue", "Mouthy Drunk")
		var prior_paths: Array = stage._stage_texture_cache.keys()
		stage.configure("Rogue", "Tavern Bouncer")
		for path in prior_paths:
			if not String(path).begins_with("res://assets/placeholder_combat_sprites/rogue_bandit/"):
				check(not stage._stage_texture_cache.has(path), "changing target releases previous opponent texture cache")
		stage.queue_free()
	game.queue_free()
	await process_frame
	print("Phase7 combat performance: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
