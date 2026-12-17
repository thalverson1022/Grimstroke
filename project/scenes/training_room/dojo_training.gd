extends Control

signal leave_pressed
signal title_pressed
signal abandon_pressed

const UI_MOTION := preload("res://scripts/ui/ui_motion.gd")
const TARGET_RULES := preload("res://scripts/systems/training_target_rules.gd")
const TALENTS := preload("res://scenes/combat/talent_overlay.tscn")
const LOG := preload("res://scenes/combat/log_overlay.tscn")
const CONFIRM := preload("res://scripts/ui/compact_confirmation.gd")

var shared_drawers
var _talents
var _log
var _combat_view: TrainingRoomCombatView
var _target_panel: TrainingTargetPanel
var _available_skills
var _sequence
var _seconds: SpinBox
var _fight_button: Button
var _leave_button: Button
var _overlay: Control
var _skill_cluster: VBoxContainer
var _entering := true
var _defenses: Dictionary = {}
var _playback_active := false
var _leaving := false
var _result: CombatResolver.CombatResult
var _attempt_target: Monster
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "DojoTraining"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://assets/ui_theme.tres")
	_rng.randomize()
	_combat_view = TrainingRoomCombatView.new()
	_combat_view.name = "DojoCombatView"
	_combat_view.initial_target_name = "Training Dummy"
	_combat_view.dojo_presentation = true
	_combat_view.finished.connect(_on_playback_finished)
	add_child(_combat_view)
	_combat_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_combat_view.set_target_preview(TARGET_RULES.make_dummy(_defenses))

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	_combat_view.add_action_row(actions)
	_fight_button = _button(actions, "Fight", _fight)
	_fight_button.name = "DojoFight"

	_overlay = Control.new()
	_overlay.name = "DojoCombatControls"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.modulate.a = 0.0
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_target_controls()

	_skill_cluster = VBoxContainer.new()
	_skill_cluster.name = "DojoSkillCluster"
	_skill_cluster.add_theme_constant_override("separation", 8)
	_overlay.add_child(_skill_cluster)
	_available_skills = preload("res://scenes/combat/available_skills_panel.tscn").instantiate()
	_skill_cluster.add_child(_available_skills)
	_sequence = preload("res://scenes/combat/skill_build_panel.tscn").instantiate()
	_skill_cluster.add_child(_sequence)
	_combat_view.skill_build_panel = _sequence

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	_overlay.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	footer.offset_left = -164.0
	footer.offset_right = -22.0
	footer.offset_top = -56.0
	footer.offset_bottom = -16.0
	_leave_button = _button(footer, "Leave", _leave)
	_leave_button.disabled = true

	_log = LOG.instantiate()
	_log.practice_mode = true
	_log.dojo_training = true
	add_child(_log)
	_log.visibility_changed.connect(func(): shared_drawers.refresh_modal_state())
	_talents = TALENTS.instantiate()
	add_child(_talents)
	_talents.visibility_changed.connect(func():
		if _talents.visible: shared_drawers.mark_overlay_open(_talents))
	BuildState.build_changed.connect(_refresh_fight)
	resized.connect(_layout_combat_controls)
	_skill_cluster.minimum_size_changed.connect(_layout_combat_controls)
	_layout_combat_controls.call_deferred()
	_refresh_fight()


func preparation_presentation_ready() -> void:
	await _combat_view.reveal_dojo(_overlay)
	_entering = false
	_leave_button.disabled = false
	_refresh_fight()


func _layout_combat_controls() -> void:
	var zoom := minf(0.82, size.x / 1400.0)
	var width := 1000.0
	_skill_cluster.scale = Vector2.ONE * zoom
	_skill_cluster.size = Vector2(width, _skill_cluster.get_combined_minimum_size().y)
	var skill_height := _skill_cluster.size.y * zoom
	_skill_cluster.position = Vector2((size.x - width * zoom) * 0.5, size.y - skill_height - 14.0)
	_combat_view.set_dojo_action_bottom(-skill_height - 28.0)


func _build_target_controls() -> void:
	var scroll := ScrollContainer.new()
	scroll.z_index = 24
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_overlay.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	# Clear the Inventory arrow and leave a gap above the Leave button.
	scroll.offset_left = -334.0
	scroll.offset_right = -44.0
	scroll.offset_bottom = -68.0
	_target_panel = TrainingTargetPanel.new()
	_target_panel.manual_only = true
	_target_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_panel.defense_changed.connect(_change_defense)
	scroll.add_child(_target_panel)
	var fit_target := func():
		var height := minf(_target_panel.get_combined_minimum_size().y, maxf(0.0, size.y - 160.0))
		scroll.offset_top = scroll.offset_bottom - height
	resized.connect(fit_target)
	_target_panel.minimum_size_changed.connect(fit_target)
	fit_target.call_deferred()
	_seconds = _target_panel._defense_spins.time


func _button(parent: Container, caption: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(112, 40)
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


func _change_defense(field: String, value: Variant) -> void:
	if _playback_active or _leaving: return
	if field == "time":
		_combat_view.set_fight_window_ms(int(value) * 1000)
		return
	_defenses[field] = value
	var target := TARGET_RULES.make_dummy(_defenses)
	if target != null: _combat_view.set_target_preview(target)


func _refresh_fight() -> void:
	_fight_button.disabled = _entering or _playback_active or _leaving or not BuildState.can_enter_dojo_training() or BuildState.rotation.is_empty()
	_fight_button.tooltip_text = "Add a skill to your sequence." if BuildState.rotation.is_empty() else ""


func _fight() -> void:
	if not _available() or BuildState.rotation.is_empty() or _talents.visible: return
	_set_attempt_active(true)
	var outcome: Dictionary = BuildState.resolve_dojo_training(_defenses, int(_seconds.value), _rng.randi(), BuildState.phase7.revision, BuildState.next_adventure_action_id())
	if outcome.has("error"):
		_show_error(outcome.error)
		_set_attempt_active(false)
		return
	_result = outcome.result
	_attempt_target = outcome.target
	var stats: PlayerStats = outcome.stats
	var poison := stats.base_poison_damage + stats.bonus_base_elemental_damage
	if stats.base_poison_damage > 0.0 or stats.bonus_base_elemental_damage != 0.0:
		poison = maxf(PlayerStats.MIN_DAMAGE_BASE, poison)
	_combat_view.play(_result, _attempt_target, BuildState.equipped_gear(), stats.shred_value,
		CombatResolver.effective_enemy_slow(stats, _attempt_target), poison, stats.decay_value)


func _set_attempt_active(active: bool) -> void:
	_playback_active = active
	for spin in _target_panel._defense_spins.values():
		spin.editable = not active
	_seconds.editable = not active
	_available_skills.set_combat_interaction_locked(active)
	_sequence.set_combat_interaction_locked(active)
	_leave_button.disabled = active
	shared_drawers.refresh_modal_state()
	_refresh_fight()


func _on_playback_finished() -> void:
	if not _playback_active or _result == null: return
	_log.set_result(_result, _attempt_target, CombatResultFormatter.format_practice(_result, _attempt_target))
	_set_attempt_active(false)


func uses_adventure_drawers() -> bool:
	return true


func shows_adventure_potion_belt() -> bool:
	return false


func drawer_editing_locked() -> bool:
	return _playback_active or _leaving or _log.visible


func _available() -> bool:
	return not _entering and not _leaving and not _playback_active and not _log.visible and BuildState.can_enter_dojo_training()


func navigation_capabilities() -> Dictionary:
	var available := _available()
	var capabilities := {"talents": available, "save": available, "abandon": available}
	if _playback_active or _leaving:
		capabilities["log"] = false
	elif _log != null and _log.has_fight_details():
		capabilities["log"] = true
	return capabilities


func navigation_pressed(action: String) -> bool:
	return action == "log" and _log != null and UI_MOTION.target_open(_log)


func toggle_combat_log() -> void:
	if navigation_pressed("log"): _log.close()
	else: _log.show_log()


func activate_navigation(action: String, opener: Control) -> void:
	if not navigation_capabilities().get(action, false): return
	match action:
		"talents":
			if _talents.visible: _talents.close_overlay()
			else: _talents.show_overlay("Dojo Training", opener)
		"save":
			_leaving = true
			if SaveSystem.suspend_run(BuildState):
				title_pressed.emit()
			else:
				_leaving = false
				_show_error("Could not save Adventure. " + SaveSystem.last_error)
		"abandon":
			_confirm_abandon()


func _show_error(message: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Dojo Training"
	dialog.dialog_text = message
	dialog.dialog_autowrap = true
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(430, 140))


func _confirm_abandon() -> void:
	var dialog := CONFIRM.new()
	dialog.title = "Abandon Run"
	dialog.dialog_text = "Abandon this Adventure and return to Title?"
	dialog.ok_button_text = "Abandon"
	dialog.confirmed.connect(func():
		dialog.queue_free()
		if not _available(): return
		if SaveSystem.delete_save():
			_leaving = true
			abandon_pressed.emit()
		else:
			_show_error("Could not abandon Adventure. " + SaveSystem.last_error))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_compact()


func _leave() -> void:
	if not _available() or _talents.visible: return
	_leaving = true
	leave_pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"): return
	if _talents.visible: _talents.close_overlay()
	elif _log.visible: _log.close()
	elif not shared_drawers.dismiss_latest_drawer(): _leave()
	get_viewport().set_input_as_handled()
