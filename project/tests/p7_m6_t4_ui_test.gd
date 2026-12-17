extends "res://tests/p7_m6_t3_ui_test.gd"
## Real Road controls, production profiles and resolver with controlled player damage.

const HERMIT := "mysterious_hermit"
const PUMACORN := "pumacorn"
const HARPEE := "banshee_harpee"
const STAB = preload("res://data/skills/stab.tres")
const EXSANGUINATE = preload("res://data/skills/exsanguinate.tres")
const NIGHTKISS = preload("res://data/gear/nightkiss_kitana.tres")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated upper-mountain profile")
	if failed:
		quit(1)
		return
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var combat = await enter_upper_fork(game, state, dimensions.x)
		if failed: break
		await check_hermit(game, combat, state, dimensions.x)
		if failed: break
		combat = await enter_upper_fork(game, state, dimensions.x)
		if failed: break
		await check_long_route(game, combat, state, dimensions.x)
		if failed: break
	game.queue_free()
	await process_frame
	print("M6 T4 UI: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func enter_upper_fork(game, state, width: int):
	var town = await prepare_town(game, false, false)
	state.ranked_build = null
	var content := BuildContentRegistry.adventure()
	state.add_talent_points(3)
	check(state.configure_ranked_build(content.trees["tree.assassin"]), "fixture selects Assassin")
	check(state.select_talent(content.talents["talent.assassin.quick_hands"]), "fixture unlocks Venom Jab")
	state.gold = maxi(state.gold, 100)
	var belt: Dictionary = state.town_upgrade_offers[0]
	for offer: Dictionary in state.town_upgrade_offers:
		if offer.id == "potion_belt": belt = offer
	belt.id = "potion_belt"
	belt.level = 1
	check(state.town_relic_transaction(belt.offer_id, state.phase7.revision) and state.potion_capacity() == 2,
		"fixture buys a belt that can carry two potions: " + SaveSystem.last_error)
	if failed: return null
	state.carried_potions.append({"id": "chrono_potion", "rarity": "Basic", "instance_id": Phase7AdventureState.allocate(state.phase7, "instance")})
	state.carried_potions.append({"id": "death_potion", "rarity": "Basic", "instance_id": Phase7AdventureState.allocate(state.phase7, "instance")})
	check(state.grant_gear(NIGHTKISS), "fixture adds unequipped Nightkiss")
	await settle()
	check(not town._save_dirty, "town verifies fixture ownership before departure: " + SaveSystem.last_error)
	if failed:
		await shot("upper_departure_blocked_%d" % width)
		return null
	await pointer(town.find_child("RoadDestination", true, false))
	var preview = town.find_child("MountainRoadMap", true, false)
	check(preview != null and town.destination == "Road", "the Road opens its departure preview")
	if failed:
		await shot("upper_preview_blocked_%d" % width)
		return null
	await pointer(preview.node_buttons["boarceratops"])
	await pointer(preview.depart_button)
	await confirmation(town, "MountainDepartureConfirmation", true)
	await screen_settled(game)
	var combat = game._current_screen
	combat.instant_playback = true
	for id: String in ["boarceratops", "gormac", "yeti_chieftain"]:
		var map = combat._mountain_map
		if id != "boarceratops":
			await pointer(map.node_buttons[id])
			await pointer(map.entry_button)
		await fight(combat, state, true)
		await pointer(combat._continue_button)
		if failed: return combat
	var map = combat._mountain_map
	check(not combat._mountain_round_panel.is_visible_in_tree(), "the route does not reveal future mechanics")
	await pointer(map.node_buttons[HERMIT])
	check(not map.entry_button.disabled and map.node_buttons[HERMIT].tooltip_text.contains("faint light") and not map.node_buttons[HERMIT].tooltip_text.contains("round"), "Hermit’s map clue leaves the reveal a surprise")
	await pointer(map.node_buttons[PUMACORN])
	check(not map.entry_button.disabled and map.node_buttons[PUMACORN].tooltip_text.contains("hide") and not map.node_buttons[PUMACORN].tooltip_text.contains("armor"), "Pumacorn entry retains cryptic Road copy")
	await shot("upper_fork_%d" % width)
	return combat


func check_hermit(game, combat, state, width: int) -> void:
	combat.instant_playback = false
	var prior_run_ins: int = combat._combat_stage.player_run_in_count
	await enter_boss(combat, HERMIT, "Mysterious Hermit", width)
	check(combat._road_intro != null and combat._combat_stage.player_run_in_count == prior_run_ins + 1
		and combat._combat_stage.enemy_actor_anchor.modulate.a == 0.0, "Hermit’s approach runs the Rogue in with the Hermit concealed")
	await play_road_story(game, combat, HERMIT, ["faint flicker", "he lunges"], width)
	if failed: return
	var study := hermit_chip(combat)
	check(study != null and study.get_node("Icon").texture.resource_path.ends_with("hermit_study.png")
		and study.tooltip_text == "Studying\nThe Hermit watches how you attack."
		and not combat._mountain_round_panel.visible, "phase one shows only the study icon and a spoiler-free tooltip")
	check_road_icon_size(combat, study)
	var venom: Skill = state.unlocked_skills().filter(func(skill: Skill) -> bool: return skill.id == "skill.venom_jab").front()
	var sequence: Array[Skill] = [venom, STAB]
	# Give both skills and the first poison tick time to land with the Road playtest gear.
	var damage := winning_damage(state, sequence, [1200.0, 800.0, 500.0, 300.0, 180.0], func(signature: Dictionary) -> bool:
		var observed: Dictionary = signature.get("hermit_learning", {})
		return observed.get("skill.venom_jab", 0) > 0 and observed.get("skill.stab", 0) > 0 and observed.get("poison", 0) > 0)
	if failed: return
	await resolve_attempt(combat, state, sequence, damage, true, true)
	if failed: return
	var signature: Dictionary = state.phase7.result.signature.duplicate(true)
	var learning: Dictionary = signature.hermit_learning
	check(learning.get("skill.venom_jab", 0) > 0 and learning.get("skill.stab", 0) > 0 and learning.get("poison", 0) > 0, "real Hermit round learns individual skills and shared Poison")
	if failed: return
	combat._skip_playback()
	var deadline := create_timer(6.0)
	while combat._road_intro == null and deadline.time_left > 0.0: await process_frame
	check(combat._road_intro != null and not combat._victory_overlay.visible
		and HERMIT not in state.phase7.mountain.cleared_nodes, "first win goes straight into the reveal with the result preserved")
	await play_road_story(game, combat, "hermit_reveal", ["drops to his knees", "strange glint"], width)
	if failed: return
	check_round_two(combat, state, HERMIT, "199750/199750")
	if failed: return
	check(state.phase7.mountain.checkpoints[HERMIT].entry_signature == signature, "the reveal advances exactly once, carrying frozen learning")
	var adaptation := hermit_chip(combat)
	var rows := adaptation.tooltip_text
	var count: int = learning.poison
	var uses := "1 use" if count == 1 else "%d uses" % count
	check(adaptation.get_node("Icon").texture.resource_path.ends_with("hermit_adaptation.png")
		and rows.contains("Venom Jab") and rows.contains("Stab") and rows.contains("Poison · %s · −%d%% damage" % [uses, mini(count, 50)]), "phase two uses the adaptation icon with exact frozen reductions on hover")
	check_road_icon_size(combat, adaptation)
	var hover := InputEventMouseMotion.new()
	hover.position = adaptation.get_global_rect().get_center()
	hover.global_position = hover.position
	root.push_input(hover, true)
	await create_timer(0.9).timeout
	await shot("hermit_frozen_learning_%d" % width)

	var gear: GearItem = state.inventory.filter(func(item: GearItem) -> bool: return item.id == NIGHTKISS.id).front()
	check(state.equip_from_inventory(gear), "round-two preparation permits legal equipment edit")
	var points: Talent = BuildContentRegistry.adventure().talents["talent.assassin.quick_hands"]
	check(state.select_talent(points) and not state.can_respec(), "round-two preparation allows spending an unspent point while refunds stay town-only")
	var changed: Array[Skill] = [STAB]
	state.set_rotation(changed)
	check(state.rotation.size() == 1 and state.rotation[0].id == STAB.id, "round-two preparation permits changing the sequence")
	check(combat.potion_use_commit(state.carried_potions[0].instance_id), "round-two preparation permits an existing carried potion")
	check(state.carried_potions.size() == 1 and state.applied_fight_potions.size() == 1 and hermit_chip(combat).tooltip_text == rows, "preparation spends one carried potion and leaves learning frozen")
	await resolve_attempt(combat, state, changed, 1.0, false)
	if failed: return
	check(state.phase7.lives == 2 and state.carried_potions.size() == 1 and state.applied_fight_potions.is_empty(), "round-two loss charges one life and keeps the shared remaining potion")
	combat = await suspend_and_resume(game, combat)
	check(combat._outcome_retry_button.is_visible_in_tree(), "Resume exposes upper round-two retry")
	await pointer(combat._outcome_retry_button)
	check_round_two(combat, state, HERMIT, "199750/199750")
	check(hermit_chip(combat).tooltip_text == rows, "retry displays the same frozen learning")
	await pointer(combat._flee_button)
	await confirmation(combat, "FleeConfirmation", true)
	var map = combat._mountain_map
	check(state.phase7.lives == 1 and map._statuses[HERMIT].contains("Re-enter") and map._statuses[PUMACORN].contains("Available"), "flee preserves round two and keeps the alternative open")
	await pointer(map.node_buttons[HERMIT])
	await pointer(map.entry_button)
	check_round_two(combat, state, HERMIT, "199750/199750")
	check(hermit_chip(combat).tooltip_text == rows, "re-entry restores the exact learning and round")
	await resolve_attempt(combat, state, changed, 50000.0, true)
	if failed: return
	await pointer(combat._continue_button)
	check(map.is_visible_in_tree() and map._statuses[HERMIT].contains("Cleared") and map._statuses[PUMACORN].contains("Closed") and state.phase7.mountain.checkpoints.is_empty(), "second victory clears Hermit and its adaptation")
	await shot("hermit_route_cleared_%d" % width)


func hermit_chip(combat) -> Control:
	for chip in combat._hud_effect_row.get_children():
		if chip.get_meta("effect_id", "") == "hermit_defense": return chip
	return null


func play_road_story(game, combat, cue_id: String, lines: Array, width: int) -> void:
	var intro = combat._road_intro
	if intro == null:
		check(false, "%s cinematic is staged" % cue_id)
		return
	var story: Control = intro._story
	var audio = game.get_node("/root/AudioManager")
	var player := audio.get_node("RoadEncounterCue") as AudioStreamPlayer
	var song_player := audio.get_node("HarpeeSong") as AudioStreamPlayer
	var music_player := audio.get_node("RoadMusicPlayer") as AudioStreamPlayer
	var song: AudioStreamWAV = audio._road_encounter_cues.get("harpee_song")
	for line: String in lines:
		var beat_deadline := create_timer(5.0)
		while (not story.visible or story._proceed_button.disabled) and beat_deadline.time_left > 0.0: await process_frame
		check(story.visible and story._story_label.text.contains(line)
			and combat._combat_content.modulate.a == 0.0 and not game._settings_menu_layer.visible, "%s story hides the interface and uses the requested beat" % cue_id)
		if cue_id == "harpee_reveal":
			if intro._beat == 0:
				check(not song_player.playing, "the siren song waits for the singing beat")
			else:
				check(song_player.playing and song_player.stream == song and song_player.bus == &"Effects"
					and song.loop_mode == AudioStreamWAV.LOOP_FORWARD,
					"the siren song begins at the singing beat and plays underneath the story")
				if intro._beat == 1:
					await create_timer(0.60).timeout
					check(music_player.playing and is_equal_approx(song_player.volume_linear, 1.0)
						and is_equal_approx(music_player.volume_db, audio._road_music_mix_db - 4.5),
						"the song fades in while Road music drops by 4.5 dB")
		await shot("%s_story_%d_%d" % [cue_id, intro._beat, width])
		story._proceed_button.pressed.emit()
	if cue_id in ["hermit_reveal", "pumacorn_reveal"]:
		var sprite: TextureRect = combat._combat_stage._enemy_sprite
		var flash_deadline := create_timer(3.0)
		while (sprite.material == null or float(sprite.material.get_shader_parameter("intensity")) < 0.7) and flash_deadline.time_left > 0.0: await process_frame
		check(sprite.material != null and float(sprite.material.get_shader_parameter("intensity")) >= 0.7
			and combat._combat_world.scale.x < 1.4, "%s flashes before the close-up" % cue_id)
		await shot("%s_flash_%d" % [cue_id, width])
	var bus := AudioServer.get_bus_index("Effects")
	var capture := AudioEffectRecord.new()
	capture.format = AudioStreamWAV.FORMAT_16_BITS
	var effect_index := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, capture)
	capture.set_recording_active(true)
	var cue_deadline := create_timer(5.0)
	var expected_cue: AudioStream = audio._road_encounter_cues[cue_id]
	while (not player.playing or player.stream != expected_cue) and cue_deadline.time_left > 0.0: await process_frame
	check(player.playing and player.bus == &"Effects" and combat._combat_world.scale.x > 1.4
		and player.stream == expected_cue, "%s close-up plays its authored sound on the Effects bus" % cue_id)
	if cue_id == "harpee_reveal":
		check(song_player.playing and song_player.volume_linear > 0.8,
			"the song carries through the close-up and overlaps the scream")
		await create_timer(0.25).timeout
		check(player.playing and song_player.playing and song_player.volume_linear > 0.2
			and song_player.volume_linear < 0.85, "the song audibly fades under the attack of the scream")
	await shot("%s_close_up_%d" % [cue_id, width])
	await create_timer(1.1).timeout
	capture.set_recording_active(false)
	var recording := capture.get_recording()
	AudioServer.remove_bus_effect(bus, effect_index)
	var peak := 0
	if recording != null:
		var pcm := recording.data
		for i in range(0, pcm.size() - 1, 2):
			peak = maxi(peak, absi(pcm.decode_s16(i)))
	check(peak > 2600, "%s is audible in the Effects mix (peak %.1f dBFS)" % [cue_id, linear_to_db(maxf(float(peak) / 32768.0, 0.0001))])
	if cue_id == "harpee_reveal":
		check(not song_player.playing and audio._harpee_music_duck_db > -4.5,
			"the song ends and the score begins to return under the scream")
	if cue_id == "pumacorn_reveal": await capture_defense_reveal(combat, width)
	var finish_deadline := create_timer(6.0)
	while combat._road_intro != null and finish_deadline.time_left > 0.0: await process_frame
	await process_frame
	var completion := "intro=%s, scale=%s, HUD alpha=%.5f, settings=%s" % [
		is_instance_valid(combat._road_intro), combat._combat_world.scale, combat._combat_content.modulate.a, game._settings_menu_layer.visible]
	check(combat._road_intro == null and combat._combat_world.scale.is_equal_approx(Vector2.ONE)
		and is_equal_approx(combat._combat_content.modulate.a, 1.0) and game._settings_menu_layer.visible,
		"%s pulls back and restores combat preparation (%s)" % [cue_id, completion])
	if cue_id == "harpee_reveal":
		check(music_player.playing and is_equal_approx(music_player.volume_db, audio._road_music_mix_db),
			"Road music returns to the normal mix by combat preparation")
	await shot("%s_preparation_%d" % [cue_id, width])


func check_long_route(game, combat, state, width: int) -> void:
	combat.instant_playback = false
	var run_ins: int = combat._combat_stage.player_run_in_count
	await enter_boss(combat, PUMACORN, "Pumacorn", width)
	check(combat._road_intro != null and combat._combat_stage.player_run_in_count == run_ins + 1
		and combat._combat_stage.enemy_actor_anchor.modulate.a == 0.0, "Pumacorn’s approach runs in with the enemy concealed")
	await play_road_story(game, combat, PUMACORN, ["across the frozen field", "silhouette of ... something", "majestic & dangerous"], width)
	if failed: return
	var venom: Skill = state.unlocked_skills().filter(func(skill: Skill) -> bool: return skill.id == "skill.venom_jab").front()
	var sequence: Array[Skill] = [venom, STAB]
	check(not combat._mountain_round_panel.visible, "Pumacorn’s preparation keeps the second phase a surprise")
	var dodge_chip: Control
	for chip: Control in combat._hud_effect_row.get_children():
		if chip.get_meta("effect_id", "") == "elemental_dodge": dodge_chip = chip
	check(dodge_chip != null and dodge_chip.get_node("Icon").material == combat._pumacorn_dodge_material()
		and dodge_chip.tooltip_text == "Elemental Dodge: 30% chance to dodge both physical and elemental attacks.", "red dodge icon shows the requested tooltip")
	check_road_icon_size(combat, dodge_chip)
	var damage := winning_damage(state, sequence, [180.0, 120.0, 80.0, 50.0, 30.0, 20.0, 15.0, 12.0, 10.0, 8.0, 6.0, 4.0, 2.0], func(signature: Dictionary) -> bool:
		return int(signature.get("pumacorn_dodges", 0)) > 0)
	if failed: return
	await resolve_attempt(combat, state, sequence, damage, true, true)
	if failed: return
	var dodges: int = state.phase7.result.signature.get("pumacorn_dodges", 0)
	check(dodges > 0, "controlled round one demonstrates actual dodges")
	combat._skip_playback()
	var deadline := create_timer(6.0)
	while combat._road_intro == null and deadline.time_left > 0.0: await process_frame
	check(combat._road_intro != null and not combat._victory_overlay.visible, "Pumacorn’s first win leads directly into the revival")
	await play_road_story(game, combat, "pumacorn_reveal", ["The majestic animal lays fallen", "horn begins to shimmer"], width)
	if failed: return
	check_round_two(combat, state, PUMACORN, "120442/120442")
	var inactive_dodge: Control
	for chip: Control in combat._hud_effect_row.get_children():
		if chip.get_meta("effect_id", "") == "dodge_chance": inactive_dodge = chip
	check(combat._hud_info_label.text == str(150 * dodges) and combat._hud_resist_label.text == "%d%%" % mini(90, 2 * dodges)
		and inactive_dodge != null and inactive_dodge.get_node("Text").text == "0%"
		and inactive_dodge.get_node("Icon").material == CombatStatusIcons.INACTIVE_MATERIAL,
		"the defense counters end on the authored values and the absent dodge is gray")
	check(combat._hud_armor_icon.tooltip_text.contains("%d dodges granted +%d armor" % [dodges, 150 * dodges])
		and combat._hud_resist_icon.tooltip_text.contains("+%d%% resistance" % mini(90, 2 * dodges)), "Pumacorn’s defenses explain adaptation on hover")
	for defense: Control in [combat._hud_armor_icon, combat._hud_resist_icon]:
		defense.grab_focus()
		await process_frame
		var keyboard_tip := defense.get_node_or_null("KeyboardTooltip") as Control
		check(keyboard_tip != null and keyboard_tip.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
			return label.text.contains("Hardened Adaptation")
		), "Pumacorn’s defense tooltip explains adaptation on keyboard focus")
		if defense == combat._hud_resist_icon: await shot("pumacorn_keyboard_adaptation_%d" % width)
		defense.release_focus()
	await shot("pumacorn_adaptation_%d" % width)
	await resolve_attempt(combat, state, sequence, 50000.0, true)
	if failed: return
	await check_windscar_return_fade(combat, width)
	var map = combat._mountain_map
	check(map._statuses[PUMACORN].contains("Cleared") and map._statuses[HARPEE].contains("Available") and state.phase7.mountain.checkpoints.is_empty(), "Pumacorn ends before Harpee and clears its own adaptation")

	combat.instant_playback = false
	await enter_boss(combat, HARPEE, "Banshee Harpee", width)
	await play_road_story(game, combat, HARPEE, ["towering rocky outcrops", "giant nests", "gleaming razor talons"], width)
	if failed: return
	var gear: GearItem = state.inventory.filter(func(item: GearItem) -> bool: return item.id == NIGHTKISS.id).front()
	check(state.equip_from_inventory(gear), "owned Nightkiss provides a native cooldown skill")
	sequence = [EXSANGUINATE, STAB]
	state.set_rotation(sequence)
	var resolved := BuildResolver.resolve_rotation(state.rotation, state.unlocked_skills())
	var harpee_skill: Skill = resolved.front()
	await settle()
	var first := harpee_chip(combat)
	var curse_copy := "Harpee's Curse\nCooldown skills gain +5 sec per cast.\nEach stack adds 20,000 HP in round 2."
	check(first != null and first.get_node("Icon").texture == combat._harpee_icon(false)
		and first.tooltip_text == curse_copy and not combat._mountain_round_panel.visible,
		"Harpee's Curse shows the supplied icon and short tooltip without a round panel")
	if failed: return
	check_road_icon_size(combat, first)
	if failed: return
	await resolve_attempt(combat, state, sequence, 4000.0, true, true)
	if failed: return
	check(combat._playback_active, "Harpee uses real playback")
	for frame in 360:
		if not combat._playback_active or combat._playback_harpee_curses.get(EXSANGUINATE.id, 0) > 0: break
		await process_frame
	check(combat._playback_active and combat._playback_harpee_curses.get(EXSANGUINATE.id, 0) == 1
		and harpee_chip(combat).tooltip_text == curse_copy, "Harpee tracks the first stack during playback and keeps the short tooltip")
	await shot("harpee_playback_%d" % width)
	var receipt_count: int = state.phase7.mountain.receipts.size()
	var carried: Dictionary = state.phase7.result.signature.duplicate(true)
	await pointer(combat.find_child("SkipButton", true, false))
	for frame in 360:
		if not combat._playback_active: break
		await process_frame
	await settle()
	check(not combat._playback_active and state.phase7.mountain.receipts.size() == receipt_count and state.phase7.result.signature == carried, "Skip presents the committed curse without recording another attempt")
	var reveal_deadline := create_timer(5.0)
	while combat._road_intro == null and reveal_deadline.time_left > 0.0: await process_frame
	check(combat._road_intro != null and not combat._victory_overlay.visible, "Harpee’s first win goes directly into the singing interlude")
	await play_road_story(game, combat, "harpee_reveal", ["flurry of feathers", "start ... singing", "song is intoxicating", "find the song irresistible"], width)
	if failed: return
	var count: int = carried.harpee_curses[EXSANGUINATE.id]
	var round_two_hp := 240000 + 20000 * count
	var expected_hp := "%d/%d" % [round_two_hp, round_two_hp]
	check_round_two(combat, state, HARPEE, expected_hp)
	var next_ms: int = CombatResolver.harpee_cooldown_ms(harpee_skill, count, 2, state.current_player_stats().cooldown_factor)
	var heading := "Corrupted Time\nEach stack carried from round 1 adds 20,000 HP."
	var expected := "%s\nExsanguinate | %s sec." % [heading, str(float(next_ms) / 1000.0)]
	var second := harpee_chip(combat)
	check(second != null and second.get_node("Icon").texture == combat._harpee_icon(true)
		and second.tooltip_text == expected, "Corrupted Time shows the shortened copy and exact cooldown, excluding Stab")
	if failed: return
	check_road_icon_size(combat, second)
	var hover := InputEventMouseMotion.new()
	hover.position = second.get_global_rect().get_center()
	hover.global_position = hover.position
	root.push_input(hover, true)
	await create_timer(0.9).timeout
	await shot("harpee_carried_curse_%d" % width)
	await resolve_attempt(combat, state, sequence, 1.0, false)
	if failed: return
	combat = await suspend_and_resume(game, combat)
	check(combat._outcome_retry_button.is_visible_in_tree() and state.phase7.result.signature.harpee_curses[EXSANGUINATE.id] > count, "Resume retains the failed attempt's additional curse stacks")
	var restored := harpee_chip(combat)
	var failed_count: int = state.phase7.result.signature.harpee_curses[EXSANGUINATE.id]
	var failed_ms: int = CombatResolver.harpee_cooldown_ms(harpee_skill, failed_count, 2, state.current_player_stats().cooldown_factor)
	check(restored != null and restored.tooltip_text == "%s\nExsanguinate | %s sec." % [heading, str(float(failed_ms) / 1000.0)],
		"the resumed result shows the cooldown from the failed attempt")
	check_restored_result_layout(combat, width)
	await shot("harpee_resumed_defeat_%d" % width)
	await pointer(combat._outcome_retry_button)
	check_round_two(combat, state, HARPEE, expected_hp)
	check(harpee_chip(combat).tooltip_text.contains(expected) and PUMACORN in state.phase7.mountain.cleared_nodes, "Harpee retry restores carried stacks without replaying Pumacorn")
	await shot("harpee_retry_%d" % width)
	await resolve_attempt(combat, state, sequence, 50000.0, true)
	if failed: return
	await pointer(combat._continue_button)
	map = combat._mountain_map
	check(map._statuses[HARPEE].contains("Cleared") and state.phase7.mountain.checkpoints.is_empty(), "second Harpee victory clears the curse and returns to the Road")
	await pointer(map.node_buttons["finale"])
	check(not map.entry_button.disabled, "the completed upper route opens the T5 finale")
	await shot("long_route_cleared_%d" % width)


func check_windscar_return_fade(combat, width: int) -> void:
	var ridge: Texture2D = combat._road_background_texture(PUMACORN)
	check(combat._continue_button.text == "Continue" and combat._tavern_background.texture == ridge,
		"Windscar Ridge victory still shows the tundra backdrop")
	combat._continue_button.pressed.emit()
	var map_overlay: Control = combat._mountain_overlay
	var marker: Vector2 = combat._mountain_map.get_transform() * combat._mountain_map.marker_position(PUMACORN)
	var focus := map_overlay.get_transform() * marker
	check(is_equal_approx(map_overlay.scale.x, combat.MOUNTAIN_ROAD_MAP.ENTRY_ZOOM)
		and focus.distance_to(map_overlay.size * 0.5) < 1.0 and map_overlay.modulate.a == 0.0,
		"the return begins focused on the cleared Windscar Ridge marker")
	var held_ridge: bool = combat._tavern_background.texture == ridge
	var captured := false
	var deadline := create_timer(2.0)
	while deadline.time_left > 0.0 and (not map_overlay.visible or map_overlay.modulate.a < 1.0):
		held_ridge = held_ridge and combat._tavern_background.texture == ridge
		if not captured and map_overlay.visible and map_overlay.modulate.a >= 0.25 and map_overlay.modulate.a < 0.85:
			captured = true
			check(is_equal_approx(map_overlay.scale.x, combat.MOUNTAIN_ROAD_MAP.ENTRY_ZOOM),
				"the map holds its close-up throughout the crossfade")
			await shot("windscar_return_crossfade_%d" % width)
		await process_frame
	check(captured and held_ridge, "return frames fade directly from Windscar Ridge to the map")
	while map_overlay.scale.x > 1.7 and deadline.time_left > 0.0: await process_frame
	check(combat._mountain_victory_handoff and is_equal_approx(map_overlay.modulate.a, 1.0)
		and map_overlay.scale.x > 1.0, "the fully visible map pulls back before accepting input")
	await shot("windscar_return_pullback_%d" % width)
	while combat._mountain_victory_handoff and deadline.time_left > 0.0: await process_frame
	check(map_overlay.visible and is_equal_approx(map_overlay.modulate.a, 1.0) and not combat._victory_overlay.visible
		and map_overlay.scale == Vector2.ONE and map_overlay.position == Vector2.ZERO
		and not combat._mountain_victory_handoff, "the full Road map takes over after the pullback")
	await shot("windscar_return_map_%d" % width)


func harpee_chip(combat) -> Control:
	for chip in combat._hud_effect_row.get_children():
		if chip.get_meta("effect_id", "") == "harpee_time": return chip
	return null


func check_road_icon_size(combat, chip: Control) -> void:
	if chip == null: return
	var icon := chip.get_node("Icon") as TextureRect
	var image_size := icon.texture.get_size()
	var visible_width := minf(icon.size.x, icon.size.y * image_size.x / image_size.y)
	var armor_width: float = combat._hud_armor_icon.get_combined_minimum_size().x
	check(absf(visible_width - armor_width) <= 1.0, "%s matches the standard defense icon width" % chip.get_meta("effect_id"))


func capture_defense_reveal(combat, width: int) -> void:
	var timer := create_timer(4.0)
	var split = combat.get_node_or_null("PumacornDefenseReveal")
	while split == null and timer.time_left > 0.0:
		await process_frame
		split = combat.get_node_or_null("PumacornDefenseReveal")
	check(split != null and split._pieces.size() == 2 and combat._hud_info_label.text == "0"
		and combat._hud_resist_label.text == "0%", "the split starts with two icon halves and zero defenses")
	if split == null: return
	while is_instance_valid(split) and split._travel < 0.33 and timer.time_left > 0.0: await process_frame
	check(is_instance_valid(split) and split._travel < 1.0 and split._pieces[0].position.distance_to(split._pieces[1].position) > 24.0,
		"the halves travel apart toward the defense icons")
	await shot("pumacorn_defense_split_%d" % width)
	while is_instance_valid(split) and split._charge < 0.15 and timer.time_left > 0.0: await process_frame
	check(is_instance_valid(split) and int(combat._hud_info_label.text) > 0
		and int(combat._hud_info_label.text) <= int(split._final_values[0]), "armor counts up after the pieces arrive")
	await shot("pumacorn_defense_charge_%d" % width)


func winning_damage(state, sequence: Array[Skill], candidates: Array, signature_matches: Callable) -> float:
	state.set_rotation(sequence)
	state.set_locked(true)
	var stats: PlayerStats = state.selected_class.base_stats
	var old_damage := stats.physical_damage_multiplier
	var old_crit := stats.crit_chance
	var chosen := 0.0
	stats.crit_chance = 1.0
	for damage: float in candidates:
		stats.physical_damage_multiplier = damage
		var result: CombatResolver.CombatResult = state.resolve_mountain_round(state.mountain_round_context())
		if result.is_win and signature_matches.call(result.mountain_signature):
			chosen = damage
			break
	stats.physical_damage_multiplier = old_damage
	stats.crit_chance = old_crit
	check(chosen > 0.0, "fixture can win and demonstrate the mechanic at the current attempt seed")
	return chosen


func check_round_two(combat, state, id: String, full_hp: String) -> void:
	check(state.run_phase == state.RunPhase.PLANNING and state.phase7.expedition.round == 2 and state.phase7.mountain.active_encounter == id, "current preparation is round two of " + id)
	check(not combat._mountain_map.is_visible_in_tree() and combat._hud_hp_text_label.text == full_hp, "round two stays in combat preparation at full authored HP")
	if id == HERMIT:
		check(not combat._mountain_round_panel.visible and hermit_chip(combat) != null, "Hermit uses a defensive icon in place of the round panel")
		fits(hermit_chip(combat), "Hermit’s defensive icon")
	else:
		check(not combat._mountain_round_panel.visible, id + " uses HUD tooltips in place of the panel")
	fits(combat._enemy_panel.fight_button(), "round-two Fight button")


func check_restored_result_layout(combat, width: int) -> void:
	var summary: Rect2 = combat._victory_stack.get_global_rect()
	var health_bar: Rect2 = combat._hud_health_bar.get_global_rect()
	var actions: Rect2 = combat._fight_button_row.get_global_rect()
	check(combat._victory_stack.is_visible_in_tree() and summary.position.y >= health_bar.end.y and summary.end.y <= actions.position.y,
		"restored result fits between health bar and combat actions at %d (summary %.1f–%.1f, actions start %.1f)" % [width, summary.position.y, summary.end.y, actions.position.y])


func resolve_attempt(combat, state, sequence: Array[Skill], multiplier: float, wins: bool, with_playback: bool = false) -> void:
	state.set_rotation(sequence)
	state.set_locked(true)
	var stats: PlayerStats = state.selected_class.base_stats
	var old_multiplier := stats.physical_damage_multiplier
	var old_crit := stats.crit_chance
	stats.physical_damage_multiplier = multiplier
	stats.crit_chance = 1.0
	combat.instant_playback = not with_playback
	await pointer(combat._enemy_panel.fight_button())
	stats.physical_damage_multiplier = old_multiplier
	stats.crit_chance = old_crit
	check(state.run_phase == state.RunPhase.RESULT and state.last_fight_won == wins, "production Fight yields controlled %s in %s round %d" % ["victory" if wins else "defeat", state.phase7.mountain.active_encounter, state.phase7.expedition.round])
