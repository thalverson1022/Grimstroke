extends Control

const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
## New top-level orchestrator, replacing the retired build_planner.gd
## wizard root. Swaps between title -> class_select -> subclass_select ->
## combat_screen, listening to each screen's signals -- screens don't know
## what comes next, matching the pattern the retired build_planner.gd used.

const TOWN_SCREEN := preload("res://scenes/town/town_screen.gd")
const TITLE_SCENE := preload("res://scenes/title/title.tscn")
const PLAYTEST_MENU := preload("res://scenes/title/playtest_menu.gd")
const PLAYTEST_BUILDS := preload("res://scripts/systems/playtest_build_catalog.gd")
const CLASS_SELECT_SCENE := preload("res://scenes/class_select/class_select.tscn")
const SUBCLASS_SELECT_SCENE := preload("res://scenes/subclass_select/subclass_select.tscn")
const COMBAT_SCREEN_SCENE := preload("res://scenes/combat/combat_screen.tscn")
const TRAINING_ROOM_SCENE := preload("res://scenes/training_room/training_room.tscn")
const ADVENTURE_DRAWERS := preload("res://scripts/ui/adventure_drawer_layer.gd")
const SETTINGS_MENU_LAYER := preload("res://scripts/ui/settings_menu_layer.gd")
const ROGUE_CLASS_PATH := "res://data/classes/rogue.tres"
const ASSASSIN_TREE_PATH := "res://data/subclass_trees/assassin.tres"
const BLADEDANCER_TREE_PATH := "res://data/subclass_trees/bladedancer.tres"
const BANDIT_BLADE_PATH := "res://data/gear/bandit_blade.tres"
const SCREEN_TRANSITION_DURATION_SEC := UI_MOTION.SCREEN
const MOUNTAIN_ROAD_MAP = preload("res://scripts/ui/mountain_road_preview.gd")

var _current_screen: Node = null
var _test_mode_points := BuildProgression.TAVERN_TOTAL
var _test_mode_main_tree := "tree.bladedancer"
var _test_mode_secondary_tree := ""
var _settings_menu_layer: Control = null
var _drawer_layer: Control
var _screen_transition_generation := 0
var _screen_tween: Tween
var _encounter_interface_tween: Tween
var _transition_input_blocker: Control = null
var _close_requested := false
var _save_failure_notice: Control


func _ready() -> void:
	get_tree().auto_accept_quit = false
	BuildState.reset()
	Phase7AdventureBoundary.initialize()
	AudioManager.play_menu_intro_audio()
	_add_adventure_drawers()
	_show_title()
	_add_settings_menu_layer()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _close_requested:
		_close_requested = true
		# Native close intentionally discards the active Adventure, including
		# unconfirmed talent edits. Only Save & Quit creates a suspension.
		get_tree().quit()


func _add_settings_menu_layer() -> void:
	_settings_menu_layer = SETTINGS_MENU_LAYER.new()
	_settings_menu_layer.name = "SettingsMenuLayer"
	add_child(_settings_menu_layer)
	_settings_menu_layer._overlay.visibility_changed.connect(_drawer_layer.refresh_modal_state)


func _raise_settings_menu_layer() -> void:
	# Control mouse hit testing follows sibling order, not visual z_index.
	# Keep persistent drawers after the full-screen activity that they cover.
	if _drawer_layer != null and _drawer_layer.get_parent() == self:
		move_child(_drawer_layer, get_child_count() - 1)
	if _settings_menu_layer != null and _settings_menu_layer.get_parent() == self:
		move_child(_settings_menu_layer, get_child_count() - 1)
	if _transition_input_blocker != null and _transition_input_blocker.get_parent() == self:
		move_child(_transition_input_blocker, get_child_count() - 1)
	if is_instance_valid(_save_failure_notice):
		move_child(_save_failure_notice, get_child_count() - 1)


func _clear_current() -> void:
	if _current_screen != null:
		_current_screen.queue_free()
		_current_screen = null


func _show_title(animate: bool = true) -> void:
	if _settings_menu_layer != null: _settings_menu_layer.reset_adventure_log()
	if SaveSystem.session_only: BuildState.reset()
	AudioManager.play_menu_intro_audio()
	var screen = TITLE_SCENE.instantiate()
	screen.adventure_pressed.connect(func():
		if screen == _current_screen and screen.process_mode != Node.PROCESS_MODE_DISABLED: _on_new_game_pressed(screen.selected_seed()))
	screen.continue_pressed.connect(func():
		if screen == _current_screen and screen.process_mode != Node.PROCESS_MODE_DISABLED: _on_continue_pressed())
	screen.training_room_pressed.connect(func():
		if screen == _current_screen and screen.process_mode != Node.PROCESS_MODE_DISABLED: _show_training_room())
	screen.playtest_pressed.connect(func():
		if screen == _current_screen and screen.process_mode != Node.PROCESS_MODE_DISABLED: _show_playtest_menu(screen.selected_seed()))
	screen.contract_test_pressed.connect(func():
		if screen == _current_screen and screen.process_mode != Node.PROCESS_MODE_DISABLED: _on_contract_test_pressed(screen.selected_seed(), screen.selected_test_points(), screen.selected_test_main_tree(), screen.selected_test_secondary_tree()))
	_present_screen(screen, animate)


func _show_playtest_menu(seed: int) -> void:
	if is_instance_valid(_save_failure_notice) or SaveSystem.town_save_status().pending: return
	var screen := PLAYTEST_MENU.new()
	screen.back_pressed.connect(func():
		if screen == _current_screen: _show_title())
	screen.start_pressed.connect(func(bracket: String, primary: String):
		if screen != _current_screen or screen.process_mode == Node.PROCESS_MODE_DISABLED: return
		var error := PLAYTEST_BUILDS.start(BuildState, bracket, primary, seed)
		if not error.is_empty():
			screen.show_error(error)
			return
		_show_town())
	_present_screen(screen)


## Practice Room is a separate practice mode (P2:R10) -- it deliberately
## never touches BuildState/save data, unlike every other screen swap here,
## so entering or leaving it can never affect a real Adventure run.
func _show_training_room() -> void:
	if is_instance_valid(_save_failure_notice): return
	AudioManager.fade_out_all_menu_audio()
	var screen = TRAINING_ROOM_SCENE.instantiate()
	screen.back_pressed.connect(func():
		if screen == _current_screen and screen.process_mode != Node.PROCESS_MODE_DISABLED: _show_title())
	_present_screen(screen)


func _on_new_game_pressed(seed: int = BuildState.DEFAULT_ADVENTURE_SEED) -> void:
	if is_instance_valid(_save_failure_notice): return
	if SaveSystem.town_save_status().pending: return
	if not BuildContentRegistry.ADVENTURE_ENABLED: return
	SaveSystem.session_only = false
	if not SaveSystem.delete_save():
		_show_save_failure(SaveSystem.last_error)
		return
	BuildState.reset()
	BuildState.introduction_pending = true
	BuildState.set_adventure_seed(seed)
	_show_class_select()


func _on_continue_pressed() -> void:
	if is_instance_valid(_save_failure_notice): return
	if SaveSystem.town_save_status().pending: return
	if not BuildContentRegistry.ADVENTURE_ENABLED: return
	var result := SaveSystem.resume_run_result(BuildState)
	match result.status:
		"loaded":
			if BuildState.selected_class == null:
				_show_class_select()
			elif BuildState.selected_trees.is_empty():
				_show_subclass_select()
			else:
				_show_adventure_destination()
		"reset-incompatible":
			_show_class_select()
		_:
			_show_title()
	var message: String = result.message
	if result.status == "loaded" and (not BuildState.rotation_changes.get("removed", []).is_empty() or not BuildState.rotation_changes.get("overflow", []).is_empty()):
		message += " Rotation entries removed: %s; beyond ten slots: %s." % [str(BuildState.rotation_changes.get("removed", [])), str(BuildState.rotation_changes.get("overflow", []))]
	if message != "":
		_show_save_failure(message)


func _on_contract_test_pressed(seed: int = BuildState.DEFAULT_ADVENTURE_SEED, points: int = BuildProgression.TAVERN_TOTAL, main_tree: String = "tree.bladedancer", secondary_tree: String = "") -> void:
	if is_instance_valid(_save_failure_notice): return
	if SaveSystem.town_save_status().pending: return
	if points not in [BuildProgression.TAVERN_TOTAL, 10, 45]:
		return
	var registry := BuildContentRegistry.test_mode()
	if not registry.trees.has(main_tree) or (secondary_tree != "" and (not registry.trees.has(secondary_tree) or secondary_tree == main_tree)):
		return
	_test_mode_points = points
	_test_mode_main_tree = main_tree
	_test_mode_secondary_tree = secondary_tree
	BuildState.reset()
	BuildState.is_test_mode = true
	SaveSystem.session_only = true
	BuildState.set_adventure_seed(seed)
	if registry.error != "":
		push_error("Test Mode content: " + registry.error)
		BuildState.reset()
		_show_title()
		return
	BuildState.set_class(registry.classes["class.rogue"])
	BuildState.earned_talent_points = points
	if not BuildState.configure_ranked_build(registry.trees[main_tree], registry.trees.get(secondary_tree)):
		push_error("Test Mode build: " + BuildState.last_build_error)
		BuildState.reset()
		_show_title()
		return
	BuildState.gold = 100
	# The test loadout replaces the class starter rather than stashing it.
	BuildState.equipped_weapon = null
	BuildState.grant_gear(load(BANDIT_BLADE_PATH).duplicate(true), true)
	if not BuildState.start_generated_contract_loop_offer({"route_difficulty": "medium"}, 3):
		push_error("Test Mode could not start the generated contract flow.")
		BuildState.reset()
		_show_title()
		return
	_show_combat_screen()


func _show_class_select() -> void:
	AudioManager.play_menu_intro_audio()
	var screen = CLASS_SELECT_SCENE.instantiate()
	screen.advanced.connect(_show_subclass_select)
	screen.back_pressed.connect(_show_title)
	_present_screen(screen)


func _show_subclass_select() -> void:
	AudioManager.play_menu_intro_audio()
	var screen = SUBCLASS_SELECT_SCENE.instantiate()
	screen.advanced.connect(_on_subclass_select_advanced)
	screen.back_pressed.connect(_show_class_select)
	_present_screen(screen)


## Initial build/stock preparation remains in memory until Save & Quit.
func _on_subclass_select_advanced() -> void:
	if _current_screen != null and _current_screen.get_script() == TOWN_SCREEN: return
	if not BuildState.initialize_town_shop():
		_show_save_failure(SaveSystem.last_error)
		return
	_show_town()


func _show_adventure_destination() -> void:
	if BuildState.adventure_resume_destination() == "town" and BuildState.can_visit_town(): _show_town()
	else: _show_combat_screen()


func _show_town(initial_destination: String = "", resume_dojo_first_visit: bool = false, from_peak: bool = false) -> void:
	if not BuildState.can_visit_town():
		_show_combat_screen()
		return
	if initial_destination.is_empty() and not BuildState.ghit_introduction_pending:
		AudioManager.transition_to_town_ambience()
	var screen = TOWN_SCREEN.new()
	screen.initial_destination = initial_destination
	screen.resume_dojo_first_visit = resume_dojo_first_visit
	screen.arriving_from_peak = from_peak
	screen.dojo_training_pressed.connect(func():
		if screen == _current_screen and screen.destination == "Weapon Master" and BuildState.can_enter_dojo_training():
			_show_dojo_training(not screen.dojo_returning))
	screen.depart_pressed.connect(_show_combat_screen.bind(true))
	screen.abandon_pressed.connect(_on_main_menu_pressed)
	screen.title_pressed.connect(func():
		if screen == _current_screen and screen.title_save_committed(): _show_title()
	)
	_present_screen(screen)


func _show_dojo_training(first_visit: bool) -> void:
	var screen := preload("res://scenes/training_room/dojo_training.gd").new()
	screen.leave_pressed.connect(func():
		if screen == _current_screen: _show_town("Weapon Master", first_visit))
	screen.title_pressed.connect(func():
		if screen == _current_screen: _show_title())
	screen.abandon_pressed.connect(func():
		if screen == _current_screen: _on_main_menu_pressed())
	_present_screen(screen, false)


func _show_combat_screen(from_town: bool = false) -> void:
	var screen = COMBAT_SCREEN_SCENE.instantiate()
	screen.town_pressed.connect(_show_adventure_destination)
	screen.peak_return_pressed.connect(_show_town.bind("", false, true))
	screen.main_menu_pressed.connect(_on_main_menu_pressed)
	screen.adventure_restart_pressed.connect(func():
		if screen == _current_screen: _on_adventure_restart_pressed())
	screen.save_and_quit_pressed.connect(func():
		if screen == _current_screen: _on_save_and_quit_pressed())
	screen.encounter_interface_hidden.connect(_set_encounter_interface_visible.bind(false))
	screen.encounter_interface_revealing.connect(_reveal_encounter_interface)
	screen.encounter_interface_revealed.connect(_set_encounter_interface_visible.bind(true))
	if BuildState.is_mountain_ascent():
		if from_town:
			screen.road_departure_intro = BuildState.phase7.mountain.active_encounter
		if screen.road_departure_intro == "boarceratops":
			AudioManager.fade_out_all_menu_audio()
		elif BuildState.peak_victory_pending() or BuildState.run_phase == BuildState.RunPhase.RUN_ENDED:
			AudioManager.fade_out_all_menu_audio()
		else:
			AudioManager.transition_to_road_music()
	elif BuildState.needs_tavern_map_choice() and BuildState.current_encounter_index == 0 and BuildState.active_contract == null:
		AudioManager.play_menu_intro_audio()
	elif _should_use_contract_audio_scene():
		var biome := _current_contract_audio_biome()
		if biome != "":
			AudioManager.transition_to_contract_biome_ambience(biome)
		else:
			AudioManager.transition_to_contract_ambience()
	elif BuildState.run_phase != BuildState.RunPhase.RUN_ENDED and not BuildState.is_contract_fight_active():
		AudioManager.play_tavern_map_rain()
	else:
		AudioManager.fade_out_all_menu_audio()
	_present_screen(screen)


func _present_screen(screen: Control, animate: bool = true) -> void:
	_screen_transition_generation += 1
	var generation := _screen_transition_generation
	var previous_screen := _current_screen as Control
	if previous_screen != null:
		# Stop outgoing combat immediately, before the visual crossfade ends.
		previous_screen.process_mode = Node.PROCESS_MODE_DISABLED
		AudioManager.cancel_combat_sfx()
	_current_screen = screen
	if _settings_menu_layer != null: _settings_menu_layer.close_reference_overlays()
	if screen.has_signal("combat_log_ready"):
		screen.combat_log_ready.connect(func(result, monster):
			if screen == _current_screen: _settings_menu_layer.record_adventure_combat(result, monster))
		screen.combat_log_preview_changed.connect(func(enabled: bool):
			if screen == _current_screen: _settings_menu_layer.set_adventure_log_preview(enabled))
	_add_screen_below_chrome(screen)
	_drawer_layer.bind_screen(screen)
	_set_encounter_interface_visible(not screen.has_signal("encounter_interface_revealing") or screen.get("road_departure_intro") == "")
	_raise_settings_menu_layer()
	if previous_screen == null or not animate or DisplayServer.get_name() == "headless":
		if previous_screen != null:
			previous_screen.queue_free()
		screen.modulate.a = 1.0
		screen.position = Vector2.ZERO
		if previous_screen == null and animate and DisplayServer.get_name() != "headless":
			screen.modulate.a = 0.0
			_set_transition_input_blocked(true)
			var opening := UI_MOTION.tween(self)
			_screen_tween = opening
			opening.tween_property(screen, "modulate:a", 1.0, SCREEN_TRANSITION_DURATION_SEC)
			await opening.finished
		_set_transition_input_blocked(false)
		_notify_screen_presentation_ready(screen)
		return
	_set_transition_input_blocked(true)
	screen.visible = true
	screen.modulate.a = 0.0
	screen.position = Vector2.ZERO
	previous_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := UI_MOTION.tween(self)
	_screen_tween = tween
	tween.set_parallel(true)
	var road_anchor: Variant = null
	if screen.has_signal("encounter_interface_revealing") and screen.get("road_departure_intro") != "" \
			and previous_screen.has_method("mountain_departure_anchor") and not CombatEffectIcons.reduced_motion:
		road_anchor = previous_screen.mountain_departure_anchor()
	var town := previous_screen as TOWN_SCREEN
	if town != null and not CombatEffectIcons.reduced_motion and town.animate_tavern_departure(tween):
		tween.tween_property(screen, "modulate:a", 1.0, UI_MOTION.BACKGROUND).set_delay(TOWN_SCREEN.LOCATION_ZOOM_SEC)
	elif road_anchor is Vector2:
		tween.tween_method(MOUNTAIN_ROAD_MAP.zoom_into_departure.bind(previous_screen, road_anchor), 0.0, 1.0, MOUNTAIN_ROAD_MAP.ENTRY_TRANSITION_SEC)
		# Fade the full encounter scene over the map during the push, avoiding a dip to black.
		tween.tween_property(screen, "modulate:a", 1.0,
			MOUNTAIN_ROAD_MAP.ENTRY_TRANSITION_SEC - MOUNTAIN_ROAD_MAP.ENTRY_FADE_DELAY).set_delay(MOUNTAIN_ROAD_MAP.ENTRY_FADE_DELAY)
	else:
		tween.tween_property(previous_screen, "modulate:a", 0.0, SCREEN_TRANSITION_DURATION_SEC)
		tween.tween_property(screen, "modulate:a", 1.0, SCREEN_TRANSITION_DURATION_SEC)
	await tween.finished
	if generation != _screen_transition_generation:
		if is_instance_valid(previous_screen):
			previous_screen.queue_free()
		return
	if is_instance_valid(previous_screen):
		previous_screen.queue_free()
	screen.modulate.a = 1.0
	screen.position = Vector2.ZERO
	_set_transition_input_blocked(false)
	_notify_screen_presentation_ready(screen)


func _set_encounter_interface_visible(shown: bool) -> void:
	if _encounter_interface_tween != null: _encounter_interface_tween.kill()
	for layer: Control in [_drawer_layer, _settings_menu_layer]:
		if layer == null: continue
		layer.visible = shown
		layer.modulate.a = 1.0 if shown else 0.0
		layer.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED


func _reveal_encounter_interface(duration: float) -> void:
	_encounter_interface_tween = UI_MOTION.tween(self).set_parallel()
	for layer: Control in [_drawer_layer, _settings_menu_layer]:
		layer.show()
		_encounter_interface_tween.tween_property(layer, "modulate:a", 1.0, duration)


func _notify_screen_presentation_ready(screen: Control) -> void:
	if is_instance_valid(screen) and screen == _current_screen and screen.has_method("preparation_presentation_ready"):
		screen.preparation_presentation_ready()


func _add_screen_below_chrome(screen: Control) -> void:
	if screen.has_method("uses_adventure_drawers"): screen.shared_drawers = _drawer_layer
	add_child(screen)
	if _settings_menu_layer != null and _settings_menu_layer.get_parent() == self:
		move_child(screen, max(0, _settings_menu_layer.get_index()))


func _set_transition_input_blocked(blocked: bool) -> void:
	if blocked:
		if _transition_input_blocker == null:
			_transition_input_blocker = UI_MOTION.InputShield.new()
			_transition_input_blocker.name = "TransitionInputBlocker"
			_transition_input_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
			_transition_input_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
		if _transition_input_blocker.get_parent() == null:
			add_child(_transition_input_blocker)
		_transition_input_blocker.visible = true
		_raise_settings_menu_layer()
		return
	if _transition_input_blocker != null:
		_transition_input_blocker.visible = false


func _current_contract_audio_biome() -> String:
	if BuildState.current_route_node != null and _has_biome_contract_audio(BuildState.current_route_node.biome):
		return BuildState.current_route_node.biome
	if BuildState.active_contract != null:
		if _has_biome_contract_audio(BuildState.active_contract.selected_biome):
			return BuildState.active_contract.selected_biome
	return ""


func _should_use_contract_audio_scene() -> bool:
	if BuildState.is_contract_fight_active():
		return true
	return (
		BuildState.active_contract != null
		and BuildState.run_phase == BuildState.RunPhase.CONTRACT_ROUTE
		and BuildState.current_route_node != null
		and BuildState.current_route_node != BuildState.active_contract.offer_node
	)


func _has_biome_contract_audio(biome: String) -> bool:
	return (
		AudioManager.BIOME_MUSIC_PATHS.has(biome)
		or biome in ["Forest", "Keep", "Ancient Keep", "Ruins"]
	)


func _on_main_menu_pressed() -> void:
	BuildState.reset()
	_show_title()


## Test restart remains session-only. A deliberate Adventure restart first
## retires any parked suspension before constructing the fresh build.
func _on_adventure_restart_pressed() -> void:
	if BuildState.is_test_mode:
		_on_contract_test_pressed(BuildState.adventure_seed, _test_mode_points, _test_mode_main_tree, _test_mode_secondary_tree)
		return
	if BuildState.run_phase != BuildState.RunPhase.RUN_ENDED: return
	if not SaveSystem.delete_save():
		_show_save_failure(SaveSystem.last_error)
		return
	BuildState.reset(true)
	BuildState.introduction_pending = true
	_show_class_select()


func _on_save_and_quit_pressed() -> void:
	if BuildState.is_test_mode:
		BuildState.reset()
	_show_title()


func _show_save_failure(message: String) -> void:
	if is_instance_valid(_save_failure_notice):
		_save_failure_notice.hide()
		_save_failure_notice.queue_free()
	_save_failure_notice = preload("res://scripts/ui/adventure_save_notice.gd").new()
	_save_failure_notice.message = message
	_save_failure_notice.dismissed.connect(_dismiss_save_failure)
	add_child(_save_failure_notice)
	_raise_settings_menu_layer()

func _dismiss_save_failure() -> void:
	if not is_instance_valid(_save_failure_notice): return
	_save_failure_notice.hide()
	_save_failure_notice.queue_free()
	_save_failure_notice = null



## The persistent chrome asks the mounted activity for capabilities. Recheck on
## activation so stale input cannot cross a transition or a newly opened modal.
func navigation_capabilities() -> Dictionary:
	if is_instance_valid(_save_failure_notice) and _save_failure_notice.visible: return {}
	if _transition_input_blocker != null and _transition_input_blocker.visible: return {}
	for window in find_children("*", "Window", true, false):
		if window.visible and (window is AcceptDialog or window is PopupMenu or window.exclusive): return {}
	if _current_screen == null or not _current_screen.has_method("navigation_capabilities"): return {}
	var capabilities: Dictionary = _current_screen.navigation_capabilities()
	if _current_screen.has_method("uses_adventure_drawers"):
		capabilities["manual"] = BuildState.phase7.tutorial_completed and not BuildState.ghit_introduction_pending \
			and (not BuildState.pending_contract_offers.is_empty() or BuildState.completed_contract_count > 0)
		if not capabilities.has("log"):
			capabilities["log"] = (not _current_screen.has_method("allows_adventure_log") or _current_screen.allows_adventure_log()) and _settings_menu_layer.has_adventure_log()
	return capabilities

func request_talent_exit(after: Callable) -> bool:
	if not is_instance_valid(_current_screen): return false
	var overlay = _current_screen.get("_talents")
	if overlay == null: overlay = _current_screen.get("_talent_overlay")
	if is_instance_valid(overlay) and overlay.has_method("request_close") and overlay.visible:
		overlay.request_close(after)
		return true
	return false

func navigation_pressed(action: String) -> bool:
	if _settings_menu_layer.reference_is_open(action): return true
	if not is_instance_valid(_current_screen): return false
	if _current_screen.has_method("navigation_pressed"):
		if _current_screen.navigation_pressed(action): return true
	if action != "talents": return false
	var talents = _current_screen.get("_talents")
	if talents == null: talents = _current_screen.get("_talent_overlay")
	return is_instance_valid(talents) and talents.has_method("request_close") and UI_MOTION.target_open(talents)


func activate_navigation(action: String, opener: Control) -> void:
	if not navigation_capabilities().get(action, false): return
	if action == "manual":
		_settings_menu_layer.toggle_manual()
		return
	if action == "log":
		if _current_screen.has_method("toggle_combat_log") and _current_screen.navigation_capabilities().get("log", false):
			_settings_menu_layer.close_reference_overlays()
			_current_screen.toggle_combat_log()
		else:
			_settings_menu_layer.toggle_adventure_log()
		return
	_settings_menu_layer.close_reference_overlays()
	if action not in ["talents", "map"] and request_talent_exit(func(): activate_navigation(action, opener)): return
	_current_screen.activate_navigation(action, opener)


func _add_adventure_drawers() -> void:
	_drawer_layer = ADVENTURE_DRAWERS.new()
	_drawer_layer.name = "AdventureDrawers"
	add_child(_drawer_layer)
