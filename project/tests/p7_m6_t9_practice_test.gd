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
	if not failed: await check_boarceratops_cry(game._current_screen)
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
		check(state.select_mountain_encounter(id) and state.encounter_target().id == id
			and state.encounter_target().hp == ROAD.monster(id).hp and state.encounter_duration_ms() == 60000,
			"select authored profile " + id)
	for round_number in [2, 3]:
		check(state.select_mountain_encounter("dragon_round_%d" % round_number) and state.mountain_entry.round == round_number
			and state.encounter_target().display_name == "White Dragon" and state.mountain_choice_pending(),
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
	check(dodges > 0 and state.advance_mountain_practice(), "native Pumacorn dodges carry to round 2")
	check(state.encounter_target().armor == dodges * 20 and is_zero_approx(state.encounter_target().dodge_chance),
		"Pumacorn derives adapted defenses from successful dodges")
	var pick_pocket := preload("res://scripts/systems/p6_thief_contracts.gd").skill("pick_pocket")
	state.selected_class.base_skills = state.selected_class.base_skills.duplicate()
	state.selected_class.base_skills.append(pick_pocket)
	check(state.select_mountain_encounter("banshee_harpee"), "start Harpee practice")
	var sequence: Array[Skill] = [pick_pocket, STAB]
	state.set_rotation(sequence)
	state.set_locked(true)
	state.run_fight()
	check(state.last_result != null and state.last_result.is_win
		and state.last_result.mountain_signature.get("harpee_curses", {}).get(pick_pocket.id, 0) == 1,
		"Harpee records the authored cooldown start")
	check(state.advance_mountain_practice() and state.mountain_entry.entry_signature.harpee_curses[pick_pocket.id] == 1,
		"Harpee carries the native per-skill curse into round 2")


func select_with_offering(state: TrainingRoomState, selection: String, offering: String) -> bool:
	for seed_value in range(1, 100):
		state.set_fight_seed(seed_value)
		state.select_mountain_encounter(selection)
		if offering in state.mountain_entry.locked_offers: return true
	return false


func check_practice_screen(game, width: int) -> void:
	game._show_training_room()
	await screen_settled(game)
	var screen = game._current_screen
	var state: TrainingRoomState = screen._state
	check(screen._road_selector.item_count == 11, "selector exposes configurable target and every Road form")
	var index := 8 if width == 1280 else 10
	screen._road_selector.select(index)
	screen._road_selector.item_selected.emit(index)
	await settle()
	check(screen._road_offer_overlay.visible and state.mountain_choice_pending(), "selector opens locked choices")
	check(not screen._duration_spin.editable and not screen._target_panel.visible, "authored profiles use fixed setup")
	fits(screen._road_offers, "Practice offering cards")
	await shot("practice_offers_%d" % width)
	var offering: String = state.mountain_entry.locked_offers[0]
	# Use a non-Mirror choice so saved setup remains a legal, portable build.
	if offering == MOUNTAIN.MIRROR: offering = state.mountain_entry.locked_offers[1]
	await click(screen._road_offers.offer_buttons[offering])
	await click(screen._road_offers.confirm_button)
	check(not screen._road_offer_overlay.visible and not state.mountain_choice_pending(), "commit the visible choice")
	if failed: return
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
	check(state.last_result != null and state.last_result.is_win and not screen._view_log_button.disabled,
		"Fight renders an authored win and enables the log")
	check(screen._road_outcome.visible and screen._road_panel.visible and screen._combat_view._combat_stage.enemy_sprite_available(),
		"authored result, effect panel and supplied sprite are visible")
	var sprite := screen._combat_view._combat_stage.enemy_actor_anchor.get_node("EnemySprite") as TextureRect
	if state.mountain_entry.round == 3:
		check(sprite.texture.resource_path.ends_with("ice_dragon_fire.png"), "direct round-three Practice uses the fire form")
	var alpha := Rect2(sprite.texture.get_image().get_used_rect())
	alpha.position.x = sprite.size.x - alpha.end.x
	var bounds := sprite.get_global_transform() * alpha
	var hud_bottom: float = maxf(screen._combat_view._status_row.get_global_rect().end.y, screen._combat_view._mechanic_row.get_global_rect().end.y)
	check(bounds.position.y >= hud_bottom - 1.0 and bounds.end.y <= screen._fight_button.get_global_rect().position.y,
		"Road sprite fits between Practice HUD and actions")
	await shot("practice_result_%d" % width)
	state.set_practice_gold(271)
	check(PracticeSaveSystem.save_setup(state), "save selected Practice encounter and build")
	var copied := practice_state()
	copied.practice_save_path = PracticeSaveSystem.core_save_path
	check(PracticeSaveSystem.load_setup(copied).status == "loaded" and copied.mountain_selection == state.mountain_selection
		and copied.configured_gold == 271 and copied.last_result == null and copied.mountain_entry.selected_offerings.is_empty()
		and copied.mountain_entry.round == copied.mountain_start_round(), "saved selection restores a fresh drill without transient round progress")
	var path := PracticeSaveSystem.core_save_path
	var snapshot := FileAccess.get_file_as_string(path)
	var old: Dictionary = StrictSaveJson.read(snapshot).data
	old.setup.erase("mountain_selection")
	put(path, JSON.stringify(old))
	var legacy := practice_state()
	legacy.practice_save_path = path
	check(PracticeSaveSystem.load_setup(legacy).status == "loaded" and legacy.mountain_selection.is_empty(),
		"older Practice setup opens the configurable target")
	put(path, snapshot)
	screen._road_selector.select(0)
	screen._road_selector.item_selected.emit(0)
	await settle()
	check(screen._target_panel.visible and screen._duration_spin.editable and not screen._road_content.visible,
		"switching back restores ordinary Practice controls")
