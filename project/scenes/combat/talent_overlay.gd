extends Control

const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
const TALENT_SCENE := preload("res://scenes/combat/talent_panel.tscn")
const TREE_ART = preload("res://scripts/ui/talent_tree_backdrop.gd")
signal secondary_tree_chosen(tree: SubclassTree)
signal closed
var _talent_panel
var _scroll: ScrollContainer
var _origin_focus: Control
var _destination: Control
var _art: Array[TextureRect] = []
var _badge: PanelContainer
var _points_label: Label
var _save_status: Label
var _save_status_row: HBoxContainer
var _save_retry: Button
var _returning := false
var draft_state
var _floor: Dictionary = {}
var _baseline: Dictionary = {}
var _pending_exit: Callable
var _draft_commit_action := ""
var _confirm: ConfirmationDialog
var _draft_error := ""
var _stale_draft := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_destination = Control.new()
	_destination.name = "TalentDestination"
	_destination.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_destination)
	for slot in 2:
		var art := TextureRect.new()
		art.name = "PrimaryBackground" if slot == 0 else "SecondaryBackground"
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.anchor_left = slot * 0.5
		art.anchor_right = (slot + 1) * 0.5
		art.anchor_bottom = 1.0
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_destination.add_child(art)
		_art.append(art)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_destination.add_child(shade)
	var content := VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 24
	content.offset_right = -24
	content.offset_top = 82
	content.offset_bottom = -100
	content.add_theme_constant_override("separation", 12)
	_destination.add_child(content)
	var title := Label.new()
	title.text = "Talent Trees"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"PanelHeader"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", CardStyle.ACCENT_COLOR)
	content.add_child(title)
	_scroll = ScrollContainer.new()
	_scroll.name = "TalentTreeScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_scroll)
	_talent_panel = TALENT_SCENE.instantiate()
	_talent_panel.destination_presentation = true
	_talent_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_talent_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_talent_panel.secondary_tree_chosen.connect(func(tree): secondary_tree_chosen.emit(tree))
	_scroll.add_child(_talent_panel)
	var badge := PanelContainer.new()
	_badge = badge
	badge.name = "AvailableTalentPoints"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	badge.offset_left = -81
	badge.offset_right = 81
	badge.offset_top = -88
	badge.offset_bottom = -40
	badge.tooltip_text = "Available talent points / earned"
	var style := CardStyle.make_action_button_stylebox(UIColors.PANEL_DEEP, UIColors.PANEL_BORDER, "normal")
	style.content_margin_left = 8
	style.content_margin_right = 10
	badge.add_theme_stylebox_override("panel", style)
	_destination.add_child(badge)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	badge.add_child(row)
	row.add_child(CardStyle.make_pixel_icon(CardStyle.talent_point_icon(), Vector2(34, 34)))
	_points_label = Label.new()
	_points_label.add_theme_font_size_override("font_size", 28)
	row.add_child(_points_label)
	_save_status_row = HBoxContainer.new()
	_save_status_row.name = "TalentSaveStatusRow"
	_save_status_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_save_status_row.offset_left = -180
	_save_status_row.offset_right = 180
	_save_status_row.offset_top = -34
	_save_status_row.offset_bottom = -12
	_save_status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_save_status_row.add_theme_constant_override("separation", 8)
	_destination.add_child(_save_status_row)
	_save_status = Label.new()
	_save_status.name = "TalentSaveStatus"
	_save_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_status.add_theme_font_size_override("font_size", 16)
	_save_status.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	_save_status_row.add_child(_save_status)
	_save_retry = Button.new()
	_save_retry.name = "TalentSaveRetry"
	_save_retry.text = "Retry"
	_save_retry.add_theme_font_size_override("font_size", 16)
	_save_status_row.add_child(_save_retry)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var retry_style := _save_retry.get_theme_stylebox(state).duplicate() as StyleBox
		retry_style.content_margin_top = 2
		retry_style.content_margin_bottom = 2
		retry_style.content_margin_left = 8
		retry_style.content_margin_right = 8
		_save_retry.add_theme_stylebox_override(state, retry_style)
	_save_retry.pressed.connect(func(): SaveSystem.retry_town_save())
	_save_status_row.hide()
	BuildState.build_changed.connect(_refresh_destination)
	if BuildState.has_signal("run_state_changed"): BuildState.run_state_changed.connect(_refresh_destination)
	var navigation := preload("res://scripts/ui/talent_modal_navigation.gd").new()
	navigation.name = "TalentKeyboardNavigation"
	add_child(navigation)
	visibility_changed.connect(_on_visibility_changed)

func _refresh_destination() -> void:
	if _art.is_empty(): return
	var model_state = draft_state if draft_state != null else BuildState
	for slot in 2:
		var tree: SubclassTree = null
		if model_state.ranked_build != null:
			tree = model_state.ranked_build.primary_tree() if slot == 0 else model_state.ranked_build.secondary_tree()
		elif slot < model_state.selected_trees.size(): tree = model_state.selected_trees[slot]
		_art[slot].texture = load(TREE_ART.PATHS[tree.id]) if tree != null and TREE_ART.PATHS.has(tree.id) else null
	var spent: int = model_state.ranked_build.points_spent() if model_state.ranked_build != null else PassiveAllocator.points_spent(model_state.selected_talents)
	var remaining: int = model_state.earned_talent_points - spent
	_points_label.text = ": %d/%d" % [remaining, model_state.earned_talent_points]
	_points_label.add_theme_color_override("font_color", UIColors.TEXT_GOLD if remaining > 0 else UIColors.TEXT_NORMAL)

func show_overlay(_origin: String = "Preparation", origin_focus: Control = null) -> void:
	if visible: return
	_returning = false
	_start_draft()
	_origin_focus = origin_focus if origin_focus != null else get_viewport().gui_get_focus_owner()
	_refresh_destination()
	_talent_panel.refresh_panel()
	UI_MOTION.settle_visibility(_destination, false)
	# The opaque black canvas first fades the outgoing activity and artwork;
	# only then does the new destination reveal its full-height split artwork.
	UI_MOTION.show(self, func():
		if not _returning: UI_MOTION.show(_destination))

func close_overlay() -> void:
	request_close()

func request_close(after: Callable = Callable()) -> void:
	if _returning: return
	_pending_exit = after
	if draft_state == null or not draft_changed():
		_finish_close()
		return
	if is_instance_valid(_confirm): return
	_confirm = preload("res://scripts/ui/compact_confirmation.gd").new()
	_confirm.name = "TalentAllocationConfirmation"
	_confirm.title = "Confirm talents"
	_confirm.dialog_text = _confirmation_text()
	_confirm.ok_button_text = "Yes"
	_confirm.cancel_button_text = "No"
	_confirm.dialog_hide_on_ok = false
	_confirm.confirmed.connect(_confirm_draft)
	_confirm.canceled.connect(func():
		_confirm.queue_free()
		_confirm = null
		_pending_exit = Callable()
		if _stale_draft:
			_start_draft()
			_refresh_destination())
	add_child(_confirm)
	_confirm.popup_compact()

func _finish_close() -> void:
	_returning = true
	if is_instance_valid(_confirm): _confirm.queue_free()
	_confirm = null
	UI_MOTION.hide(_destination, func(): UI_MOTION.hide(self))

func _start_draft() -> void:
	if is_instance_valid(_talent_panel): _talent_panel.free()
	_talent_panel = null
	if draft_state != null: draft_state.free()
	draft_state = null
	_baseline = {}
	_floor = {}
	_draft_commit_action = ""
	_stale_draft = false
	if not BuildState.is_test_mode and BuildState.ranked_build != null:
		draft_state = SaveSystem.detached_candidate(BuildState)
		_rebase_floor()
	_talent_panel = TALENT_SCENE.instantiate()
	_talent_panel.secondary_tree_chosen.connect(func(tree): secondary_tree_chosen.emit(tree))
	_talent_panel.state = draft_state if draft_state != null else BuildState
	_talent_panel.destination_presentation = true
	_talent_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_talent_panel)

func _rebase_floor() -> void:
	_floor = BuildState.ranked_build.rank_map()
	_baseline = {"run":BuildState.phase7.run_id,"primary":BuildState.ranked_build.primary_tree().id,"secondary":BuildState.ranked_build.secondary_tree().id if BuildState.ranked_build.secondary_tree() != null else "","ranks":_floor.duplicate(),"budget":BuildState.earned_talent_points,"unspent":BuildState.ranked_build.unspent_points(),"tutorial_completed":BuildState.phase7.tutorial_completed}

func is_talent_draft_active() -> bool:
	return draft_state != null and not _returning

func draft_changed() -> bool:
	return draft_state != null and draft_state.ranked_build.rank_map() != _floor

func draft_floor(id: String) -> int:
	return 0 if tutorial_refunds_allowed() else int(_floor.get(id,0))

func tutorial_refunds_allowed() -> bool:
	return not _baseline.get("tutorial_completed", true) and not BuildState.phase7.tutorial_completed

func _confirmation_text() -> String:
	var policy := "Talent changes are free until you complete the tutorial." if tutorial_refunds_allowed() else "Confirmed choices can only be changed later at The Dojo."
	var text := "Are you happy with your choices?\n\n" + policy
	if draft_state != null:
		var changes := BuildResolver.normalize_rotation(BuildState.rotation, draft_state.unlocked_skills())
		if not changes.removed.is_empty():
			text += "\n\nNewly locked skills will leave your sequence. You may need to edit it."
	return text

func draft_edit_block() -> String:
	if BuildState.phase7.status != "alive" or BuildState.run_phase in [BuildState.RunPhase.FIGHTING,BuildState.RunPhase.RUN_ENDED]: return "Talent editing is unavailable."
	var owner := get_parent()
	while owner != null:
		if owner.get("_playback_active") == true: return "Finish playback before editing."
		owner = owner.get_parent()
	return ""

func edit_draft(action: String, id: String) -> bool:
	if draft_state == null or draft_edit_block() != "": return false
	var model: RankedBuild = draft_state.ranked_build
	if action == "refund" and model.rank_of(id) <= draft_floor(id): return false
	var ok: bool = model.buy(id) if action == "buy" else model.refund(id,true)
	if ok:
		draft_state._finish_rank_edit(true)
		_refresh_destination()
	return ok

func reset_tree_draft(tree_id: String) -> bool:
	if draft_state == null or draft_edit_block() != "": return false
	var ranks: Dictionary = draft_state.ranked_build.rank_map()
	for tree in draft_state.ranked_build.trees():
		if tree.id != tree_id: continue
		for talent in tree.talents:
			if draft_floor(talent.id) == 0: ranks.erase(talent.id)
			else: ranks[talent.id] = draft_floor(talent.id)
	var model: RankedBuild = draft_state.ranked_build
	var ok := model.configure(model.primary_tree(),model.secondary_tree(),model.budget(),ranks)
	if ok:
		draft_state._finish_rank_edit(true)
		_refresh_destination()
	return ok

func choose_secondary_tree_from_talents(tree: SubclassTree) -> bool:
	if draft_state == null or draft_edit_block() != "": return false
	if not _draft_baseline_matches():
		draft_state.last_build_error = "The confirmed build changed. Reopen Talents before choosing a secondary subclass."
		return false
	var ranks: Dictionary = draft_state.ranked_build.rank_map()
	var primary: SubclassTree = BuildState.ranked_build.primary_tree()
	var budget: int = BuildState.earned_talent_points
	var error := RankedBuild.validate(primary, tree, budget, ranks)
	if error != "":
		draft_state.last_build_error = error
		return false
	var owner := get_parent()
	while owner != null and not owner.has_method("choose_secondary_tree_from_talents"): owner = owner.get_parent()
	var chosen: bool = owner.choose_secondary_tree_from_talents(tree) if owner != null else BuildState.choose_secondary_tree(tree)
	if chosen:
		draft_state.ranked_build.configure(primary, BuildState.ranked_build.secondary_tree(), budget, ranks)
		_rebase_floor()
		draft_state._finish_rank_edit(true)
		_refresh_destination()
	else: draft_state.last_build_error = BuildState.last_build_error
	return chosen

func _draft_baseline_matches() -> bool:
	var model: RankedBuild = BuildState.ranked_build
	if model == null or model.primary_tree() == null: return false
	var secondary_id := model.secondary_tree().id if model.secondary_tree() != null else ""
	return (
		BuildState.phase7.run_id == _baseline.run
		and model.primary_tree().id == _baseline.primary
		and secondary_id == _baseline.secondary
		and BuildState.earned_talent_points == _baseline.budget
		and model.rank_map() == _baseline.ranks
		and BuildState.phase7.tutorial_completed == _baseline.tutorial_completed
	)

func _confirm_draft() -> void:
	if _returning or not is_instance_valid(_confirm): return
	var error := draft_edit_block()
	_stale_draft = BuildState.phase7.status != "alive" or BuildState.run_phase == BuildState.RunPhase.RUN_ENDED
	if not _draft_baseline_matches():
		_stale_draft = true
		error = "The confirmed build changed."
	for id in _floor:
		if draft_state.ranked_build.rank_of(id) < draft_floor(id): error = "Confirmed ranks cannot be refunded here."
	if error == "" and SaveSystem.town_save_status().pending: error = "Confirmed changes are still saving. Retry Yes when saving finishes."
	if error == "" and draft_changed():
		var candidate = SaveSystem.detached_candidate(BuildState)
		var model: RankedBuild = candidate.ranked_build
		if not model.configure(model.primary_tree(),model.secondary_tree(),model.budget(),draft_state.ranked_build.rank_map()): error = model.last_error
		else:
			candidate._finish_rank_edit(true)
			_draft_commit_action = BuildState.next_adventure_action_id()
			var host := get_parent()
			while host != null and not host.has_method("commit_talent_allocation_candidate"): host = host.get_parent()
			var saved: bool = host.commit_talent_allocation_candidate(candidate,_draft_commit_action) if host != null else SaveSystem.commit_candidate(BuildState,candidate,BuildState.phase7.revision,_draft_commit_action)
			if not saved: error = "Your choices were not saved. Retry Yes. " + SaveSystem.last_error
		candidate.free()
	if error != "":
		if _stale_draft: error += " Choose No to discard the unconfirmed changes and reload the latest confirmed build."
		_draft_error = error
		_confirm.dialog_text = _confirmation_text() + "\n\n" + error
		_confirm.popup_compact()
		return
	_finish_close()

func _on_visibility_changed() -> void:
	if visible: return
	if is_instance_valid(_origin_focus) and _origin_focus.is_visible_in_tree():
		_origin_focus.grab_focus.call_deferred()
	closed.emit()
	var after := _pending_exit
	_pending_exit = Callable()
	if after.is_valid(): after.call_deferred()

func _process(_delta: float) -> void:
	_save_status_row.hide()

func _exit_tree() -> void:
	if draft_state != null: draft_state.free()
