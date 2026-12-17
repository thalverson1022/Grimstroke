extends Control
## Standalone Practice owns a separate TrainingRoomState and setup save.
## Full-screen playback and the shared combat panels read that local build.
## The side drawers expose character stats and the Practice item editor.
## The target drawer owns encounter selection, enemy stats and fight setup.

signal back_pressed

const TARGET_RULES := preload("res://scripts/systems/training_target_rules.gd")
const CARD_TITLE_FONT_SIZE := 20
const PAPER_DOLL_HELM_SLOT_SIZE := Vector2(66, 66)
const PAPER_DOLL_ARMOR_SLOT_SIZE := Vector2(96, 96)
const PAPER_DOLL_WEAPON_SLOT_SIZE := Vector2(78, 78)
const PAPER_DOLL_SMALL_SLOT_SIZE := Vector2(56, 56)
const GEAR_EDITOR_POPUP_SIZE := Vector2(390, 285)
const ROGUE_CLASS_PATH := "res://data/classes/rogue.tres"
const BACKDROP_COLOR := UIColors.OVERLAY_BACKDROP
const FIGHT_ICON := preload("res://assets/ui/icons/fight.png")

const UI_MOTION := preload("res://scripts/ui/ui_motion.gd")
const DRAWER := preload("res://scripts/ui/combat_drawer.gd")
const DRAWER_LAYER := preload("res://scripts/ui/adventure_drawer_layer.gd")
const ROAD_ENCOUNTERS := ["boarceratops", "gormac", "ezmerelda", "yeti_chieftain"]
const DRAWER_TOP := 76.0
const COUNTER_DIALOG := preload("res://scripts/ui/compact_confirmation.gd")
const GOLD_ICON := preload("res://assets/ui/icons/gold.png")
const LIVES_ICON := preload("res://assets/ui/icons/rogue_lives.tres")
const TALENT_PANEL_SCENE := preload("res://scenes/combat/talent_panel.tscn")
const AVAILABLE_SKILLS_PANEL_SCENE := preload("res://scenes/combat/available_skills_panel.tscn")
const SKILL_BUILD_PANEL_SCENE := preload("res://scenes/combat/skill_build_panel.tscn")
const CHARACTER_STATS_PANEL_SCENE := preload("res://scenes/combat/character_stats_panel.tscn")
const LOG_OVERLAY_SCENE := preload("res://scenes/combat/log_overlay.tscn")

const RARITY_NAMES := {
	GearItem.Tier.CRUDE: "Crude",
	GearItem.Tier.BASIC: "Basic",
	GearItem.Tier.MASTER: "Master",
	GearItem.Tier.EPIC: "Epic",
	GearItem.Tier.CURSED: "Cursed",
	GearItem.Tier.CHAOS: "Chaos",
	GearItem.Tier.UNIQUE: "Unique",
}

# P5M2 practice customization started on Basic/Master/Cursed; P5M9 brings the
# editor up to the active generated Phase 5 rarity set now shown in Adventure.
const PRACTICE_CUSTOM_TIERS := [
	GearItem.Tier.BASIC,
	GearItem.Tier.MASTER,
	GearItem.Tier.EPIC,
	GearItem.Tier.CURSED,
	GearItem.Tier.CHAOS,
	GearItem.Tier.UNIQUE,
]

## Sentinel OptionButton item id for the "None" rarity choice (empties the
## slot entirely) -- distinct from any real GearItem.Tier enum value (0-3).
## Deliberately NOT -1: Godot's OptionButton/PopupMenu.add_item() treats an
## explicit id of -1 as "auto-assign the item's index as its id" (the same
## sentinel meaning as omitting the id argument entirely), so passing -1
## here would silently collide with Basic's real id of 0 (since "None" is
## added at index 0) instead of ever comparing equal to -1 anywhere.
const NONE_RARITY_ID := 100

var _state: TrainingRoomState
var _weapon_slot_button: Button
var _helm_slot_button: Button
var _armor_slot_button: Button
var _trinket_slot_button: Button
var _charm_slot_button: Button
var _legs_slot_button: Button
var _hands_slot_button: Button
var _carried_button: Button
var _carried_overlay: Control
var _carried_rows: VBoxContainer
var _carried_slot_row: HBoxContainer
var _carried_slot_option: OptionButton
var _gear_validation_label: Label
var _gear_slot_buttons: Dictionary = {}
var _gear_editor_overlay: Control
var _gear_editor_title: Label
var _gear_rarity_option: OptionButton
var _gear_legendary_option: OptionButton
var _legendary_details: VBoxContainer
var _gear_affix_column: VBoxContainer
var _editing_gear_item: GearItem = null
var _editing_gear_slot_name := ""
var _editing_gear_is_weapon := false
var _target_panel: TrainingTargetPanel
var _road_selector: OptionButton
var _target_tab: Button
var _target_clip: Control
var _target_drawer: PanelContainer
var _target_content: VBoxContainer
var _target_tween: Tween
var _character_drawer: PanelContainer
var _inventory_drawer: PanelContainer
var _skill_cluster: VBoxContainer

var _duration_spin: SpinBox
var _seed_spin: SpinBox
var _random_seed_toggle: CheckBox
var _gold_badge: Button
var _lives_badge: Button
var _combat_view: TrainingRoomCombatView
var _skill_build_panel
var _fight_button: Button
var _log_overlay: Control
var _log_inspector
var _result_log: RichTextLabel
var _talent_overlay: Control
var _talent_overlay_content: VBoxContainer
var _talent_overlay_scroll: ScrollContainer
var _talent_panel


var _setup_save_queued := false
var _setup_autosave := true

func _ready() -> void:
	_state = TrainingRoomState.new()
	_state.content_registry = BuildContentRegistry.test_mode()
	_state.practice_save_path = PracticeSaveSystem.core_save_path
	_state.set_class(_state.content_registry.classes["class.rogue"])
	_state.configure_ranked_build(_state.content_registry.trees["tree.bladedancer"])
	var restored := PracticeSaveSystem.load_setup(_state)
	_setup_autosave = restored.status != "failed"

	if not _state.mountain_selection.is_empty() and _state.mountain_selection not in ROAD_ENCOUNTERS:
		_state.select_mountain_encounter("")

	_combat_view = TrainingRoomCombatView.new()
	_combat_view.name = "CombatView"
	_combat_view.fullscreen_practice = true
	_combat_view.finished.connect(_on_combat_view_finished)
	_combat_view.gold_stolen_callback = Callable(_state, "add_practice_combat_gold")
	add_child(_combat_view)
	_combat_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var actions := HBoxContainer.new()
	actions.name = "FightButtonRow"
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_combat_view.add_action_row(actions)
	_fight_button = Button.new()
	_fight_button.name = "FightButton"
	_fight_button.text = "FIGHT!"
	CardStyle.configure_icon_button(_fight_button, FIGHT_ICON)
	_fight_button.custom_minimum_size = Vector2(118, 40)
	_fight_button.pressed.connect(_on_fight_button_pressed)
	actions.add_child(_fight_button)
	CardStyle.use_compact_combat_padding(_fight_button)

	_skill_cluster = VBoxContainer.new()
	_skill_cluster.name = "PracticeSkillCluster"
	_skill_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_cluster.add_theme_constant_override("separation", 8)
	add_child(_skill_cluster)
	var available_skills_panel := AVAILABLE_SKILLS_PANEL_SCENE.instantiate()
	available_skills_panel.state = _state
	_skill_cluster.add_child(available_skills_panel)
	_skill_build_panel = SKILL_BUILD_PANEL_SCENE.instantiate()
	_skill_build_panel.state = _state
	_skill_cluster.add_child(_skill_build_panel)
	_skill_build_panel._title_label.add_theme_font_size_override("font_size", 24)
	_combat_view.skill_build_panel = _skill_build_panel
	resized.connect(_layout_combat_controls)
	_skill_cluster.minimum_size_changed.connect(_layout_combat_controls)
	_layout_combat_controls.call_deferred()

	_build_side_drawers()
	_build_target_drawer(restored.message)
	_build_gear_editor_overlay()
	_build_talent_overlay()
	_build_log_overlay()
	_state.build_changed.connect(_queue_setup_save)
	_state.fight_setup_changed.connect(_queue_setup_save)

	_state.build_changed.connect(_refresh_talent_panel)
	_state.build_changed.connect(_refresh_gear_editor)
	_state.build_changed.connect(_refresh_fight_button)
	_state.build_changed.connect(_refresh_fight_setup_controls)
	_state.build_changed.connect(_invalidate_result_review)
	_state.stats_preview_changed.connect(_refresh_counters)
	_state.build_changed.connect(_refresh_counters)
	_state.lock_changed.connect(_refresh_counters)
	_state.lock_changed.connect(_refresh_fight_button)
	_state.lock_changed.connect(_refresh_target_panel)
	_state.lock_changed.connect(_refresh_fight_setup_controls)
	_state.fight_setup_changed.connect(_refresh_target_panel)
	_state.fight_setup_changed.connect(_refresh_fight_setup_controls)
	_state.fight_setup_changed.connect(_refresh_combat_view_fight_window)
	_state.fight_setup_changed.connect(_refresh_combat_view_target)
	_state.fight_setup_changed.connect(_invalidate_result_review)
	_state.fight_finished.connect(_on_state_fight_finished)
	_refresh_talent_panel()
	_refresh_gear_editor()
	_refresh_counters()
	_refresh_fight_button()
	_refresh_target_panel()
	_refresh_combat_view_target()
	_refresh_combat_view_fight_window()


func _refresh_talent_panel() -> void:
	if _talent_panel != null and _talent_panel.has_method("refresh_panel"):
		_talent_panel.refresh_panel()


func _on_primary_tree_selected(tree: SubclassTree) -> void:
	_state.set_primary_tree(tree)
	_refresh_talent_panel()


func _on_secondary_tree_selected(tree: SubclassTree) -> void:
	_state.set_secondary_tree(tree)
	_refresh_talent_panel()


func _show_talent_overlay() -> void:
	UI_MOTION.show(_talent_overlay)


func _build_talent_overlay() -> void:
	_talent_overlay = Control.new()
	_talent_overlay.name = "TalentOverlay"
	_talent_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_talent_overlay.visible = false
	add_child(_talent_overlay)
	var panel := CardStyle.build_modal_panel(_talent_overlay, true, true)
	_talent_overlay.z_index = 420
	_talent_overlay.offset_top = DRAWER_TOP
	_talent_overlay.resized.connect(_resize_talent_overlay_to_viewport)
	var style := CardStyle.make_stylebox(18)
	style.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", style)

	var content := VBoxContainer.new()
	_talent_overlay_content = content
	content.custom_minimum_size = Vector2(940, 740)
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Talent Trees"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.theme_type_variation = &"PanelHeader"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", CardStyle.ACCENT_COLOR)
	header.add_child(title)

	content.add_child(header)

	var scroll := ScrollContainer.new()
	_talent_overlay_scroll = scroll
	scroll.name = "TalentTreeScroll"
	scroll.custom_minimum_size = Vector2(900, 660)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)

	_talent_panel = TALENT_PANEL_SCENE.instantiate()
	_talent_panel.name = "TalentPanel"
	_talent_panel.state = _state
	_talent_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_talent_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(_talent_panel)
	var navigation := preload("res://scripts/ui/talent_modal_navigation.gd").new()
	navigation.name = "TalentKeyboardNavigation"
	_talent_overlay.add_child(navigation)
	_talent_panel.minimum_size_changed.connect(_resize_talent_overlay_to_viewport.call_deferred)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_resize_talent_overlay_to_viewport)
	_resize_talent_overlay_to_viewport()


func _resize_talent_overlay_to_viewport() -> void:
	if _talent_overlay_content == null or _talent_overlay_scroll == null:
		return
	# Use the space below the system bar, including the subtitle area.
	# Budget panel borders explicitly instead of losing another96px to padding.
	var panel := _talent_overlay_content.get_parent() as PanelContainer
	var frame := panel.get_theme_stylebox("panel").get_minimum_size()
	var available := _talent_overlay.size - Vector2(96, 32 + frame.y)
	_talent_overlay_content.custom_minimum_size = Vector2(minf(940, available.x), 0)
	var chrome: float = _talent_overlay_content.get_child(0).get_combined_minimum_size().y + 10
	_talent_overlay_scroll.custom_minimum_size = Vector2(0, minf(_talent_panel.get_combined_minimum_size().y, maxf(180, available.y - chrome)))


func _build_gear_paper_doll(parent: Container) -> void:
	var panel := PanelContainer.new()
	panel.name = "PracticeGearPanel"
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	var title := Label.new()
	title.text = "Inventory"
	title.theme_type_variation = &"PanelHeader"
	title.add_theme_font_size_override("font_size", CARD_TITLE_FONT_SIZE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	header.add_child(title)
	_gold_badge = _counter_badge("PracticeGoldBadge", GOLD_ICON, "Edit Practice gold")
	_gold_badge.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	_gold_badge.pressed.connect(_edit_practice_gold)
	header.add_child(_gold_badge)

	var doll := HBoxContainer.new()
	doll.name = "PracticeGearDoll"
	doll.alignment = BoxContainer.ALIGNMENT_CENTER
	doll.add_theme_constant_override("separation", 8)
	content.add_child(doll)
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 6)
	doll.add_child(left)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 6)
	doll.add_child(center)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 6)
	doll.add_child(right)
	_weapon_slot_button = _add_practice_slot(left, PAPER_DOLL_WEAPON_SLOT_SIZE, GearItem.SlotType.WEAPON, "Weapon")
	_hands_slot_button = _add_practice_slot(left, Vector2(60, 60), GearItem.SlotType.HANDS, "Gloves")
	_helm_slot_button = _add_practice_slot(center, PAPER_DOLL_HELM_SLOT_SIZE, GearItem.SlotType.HELM, "Helm")
	_armor_slot_button = _add_practice_slot(center, PAPER_DOLL_ARMOR_SLOT_SIZE, GearItem.SlotType.ARMOR, "Armor")
	_legs_slot_button = _add_practice_slot(center, Vector2(88, 88), GearItem.SlotType.LEGS, "Pants")
	_charm_slot_button = _add_practice_slot(right, PAPER_DOLL_SMALL_SLOT_SIZE, GearItem.SlotType.CHARM, "Charm")
	_trinket_slot_button = _add_practice_slot(right, PAPER_DOLL_SMALL_SLOT_SIZE, GearItem.SlotType.TRINKET, "Trinket")



func _add_practice_slot(parent: Container, slot_size: Vector2, slot_id: int, label: String) -> Button:
	var button := _make_gear_slot_button(slot_size, slot_id)
	button.name = "%sSlot" % label
	# Resolve the current shell on click: loading a setup replaces item resources.
	button.pressed.connect(func(): _show_gear_slot_editor(label, _state.get("practice_" + GearItem.SlotType.keys()[slot_id].to_lower()), slot_id == GearItem.SlotType.WEAPON))
	button.gui_input.connect(func(event: InputEvent): _on_practice_slot_gui_input(event, slot_id, button))
	parent.add_child(button)
	_gear_slot_buttons[slot_id] = button
	return button


func _on_practice_slot_gui_input(event: InputEvent, slot_id: int, button: Button) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_RIGHT or not event.pressed:
		return
	button.accept_event()
	if _state.allocation_locked:
		return
	# Resolve the current custom shell, even when a Legendary occupies the slot
	# or a restored setup has replaced the original resource.
	_state.clear_slot(_state.get("practice_" + GearItem.SlotType.keys()[slot_id].to_lower()))


func _show_carried_editor() -> void:
	if _carried_overlay == null:
		_carried_overlay = Control.new()
		_carried_overlay.name = "CarriedGearOverlay"
		_carried_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_carried_overlay)
		var panel := CardStyle.build_modal_panel(_carried_overlay, true)
		var column := VBoxContainer.new()
		column.custom_minimum_size = Vector2(360, 0)
		column.add_theme_constant_override("separation", 8)
		panel.add_child(column)
		var title := Label.new()
		title.text = "Carried Gear  -  Practice Only"
		column.add_child(title)
		_carried_rows = VBoxContainer.new()
		column.add_child(_carried_rows)
		var done := Button.new()
		done.text = "Done"
		done.pressed.connect(func(): _carried_overlay.hide())
		column.add_child(done)
	_refresh_carried_editor()
	_carried_overlay.show()


func _refresh_carried_editor() -> void:
	if _carried_button != null:
		_carried_button.text = "Carried Gear (%d/3)" % _state.carried_items.size()
	if _carried_rows == null:
		return
	for child in _carried_rows.get_children():
		_carried_rows.remove_child(child)
		child.queue_free()
	for i in _state.carried_items.size():
		var item: GearItem = _state.carried_items[i]
		var row := HBoxContainer.new()
		_carried_rows.add_child(row)
		var edit := Button.new()
		edit.text = "%d. %s" % [i + 1, item.display_name]
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.tooltip_text = _gear_tooltip(item)
		edit.pressed.connect(func(): _show_gear_slot_editor("Carried %d" % (i + 1), item, false))
		row.add_child(edit)
		var remove := Button.new()
		remove.text = "Remove"
		remove.pressed.connect(func(): _state.remove_carried_item(i))
		row.add_child(remove)
	var add := Button.new()
	add.text = "Add Carried Item"
	add.disabled = _state.carried_items.size() >= TrainingRoomState.MAX_CARRIED_ITEMS
	add.pressed.connect(func(): _state.add_carried_item())
	_carried_rows.add_child(add)


func _make_gear_slot_button(slot_size: Vector2, gear_slot: int) -> Button:
	var slot := GearCompareButton.new()
	slot.text = ""
	slot.custom_minimum_size = slot_size
	slot.focus_mode = Control.FOCUS_NONE
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var slot_background := TextureRect.new()
	slot_background.name = "SlotTypeBackground"
	slot_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slot_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	slot_background.texture = GearIcons.slot_background_for(gear_slot)
	slot_background.modulate = Color(1, 1, 1, 0.46)
	slot_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	if gear_slot in [GearItem.SlotType.LEGS, GearItem.SlotType.HANDS]:
		slot_background.offset_left = 4
		slot_background.offset_top = 4
		slot_background.offset_right = -4
		slot_background.offset_bottom = -4
	slot.add_child(slot_background)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	if gear_slot in [GearItem.SlotType.LEGS, GearItem.SlotType.HANDS]:
		icon.offset_left = 4
		icon.offset_top = 4
		icon.offset_right = -4
		icon.offset_bottom = -4
	slot.add_child(icon)
	return slot


func _build_gear_editor_overlay() -> void:
	_gear_editor_overlay = Control.new()
	_gear_editor_overlay.name = "GearEditorOverlay"
	_gear_editor_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gear_editor_overlay.visible = false
	add_child(_gear_editor_overlay)

	var panel := CardStyle.build_modal_panel(_gear_editor_overlay, true)
	_gear_editor_overlay.z_index = 440
	panel.add_theme_stylebox_override("panel", CardStyle.make_stylebox())

	var content := VBoxContainer.new()
	content.custom_minimum_size = GEAR_EDITOR_POPUP_SIZE
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)

	var header := HBoxContainer.new()
	_gear_editor_title = Label.new()
	_gear_editor_title.text = "Edit Gear"
	_gear_editor_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gear_editor_title.theme_type_variation = &"PanelHeader"
	_gear_editor_title.add_theme_font_size_override("font_size", CARD_TITLE_FONT_SIZE)
	header.add_child(_gear_editor_title)

	var close_button := Button.new()
	close_button.text = "Done"
	close_button.pressed.connect(func(): _gear_editor_overlay.visible = false)
	header.add_child(close_button)
	content.add_child(header)

	_carried_slot_row = _build_labeled_row(content, "Slot")
	_carried_slot_option = OptionButton.new()
	for slot in GearItem.SlotType.values():
		_carried_slot_option.add_item("Pants" if slot == GearItem.SlotType.LEGS else ("Gloves" if slot == GearItem.SlotType.HANDS else GearGenerator.universal_slot_label(slot)), slot)
	_carried_slot_option.item_selected.connect(func(index): _state.set_carried_slot(_editing_gear_item, _carried_slot_option.get_item_id(index)))
	_carried_slot_row.add_child(_carried_slot_option)
	var rarity_row := _build_labeled_row(content, "Rarity")
	_gear_rarity_option = OptionButton.new()
	_gear_rarity_option.name = "RarityOption"
	_gear_rarity_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gear_rarity_option.item_selected.connect(_on_editor_rarity_selected)
	rarity_row.add_child(_gear_rarity_option)

	_gear_legendary_option = OptionButton.new()
	_gear_legendary_option.name = "LegendaryOption"
	_gear_legendary_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gear_legendary_option.item_selected.connect(_on_weapon_legendary_selected)
	content.add_child(_gear_legendary_option)

	var separator := HSeparator.new()
	content.add_child(separator)

	_legendary_details = VBoxContainer.new()
	_legendary_details.name = "LegendaryDetails"
	_legendary_details.add_theme_constant_override("separation", 5)
	content.add_child(_legendary_details)

	_gear_affix_column = VBoxContainer.new()
	_gear_affix_column.name = "AffixRows"
	_gear_affix_column.add_theme_constant_override("separation", 4)
	content.add_child(_gear_affix_column)
	_gear_validation_label = Label.new()
	_gear_validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gear_validation_label.custom_minimum_size.x = GEAR_EDITOR_POPUP_SIZE.x
	content.add_child(_gear_validation_label)


func _show_gear_slot_editor(slot_name: String, item: GearItem, is_weapon: bool) -> void:
	if _state.allocation_locked:
		return
	_editing_gear_slot_name = slot_name
	_editing_gear_item = item
	_editing_gear_is_weapon = is_weapon
	_gear_editor_title.text = slot_name
	_refresh_gear_editor()
	if _carried_overlay != null: _carried_overlay.hide()
	move_child(_gear_editor_overlay, get_child_count() - 1)
	# Backdrop dismissal fades the editor to zero opacity.
	UI_MOTION.settle_visibility(_gear_editor_overlay, true)


func _configure_editor_rarity() -> void:
	var item := _editing_gear_item
	_populate_rarity_option(_editing_gear_is_weapon)
	if _state.carried_items.has(item):
		_gear_rarity_option.remove_item(_gear_rarity_option.get_item_index(NONE_RARITY_ID))
		if item.tier == GearItem.Tier.LEGENDARY and _gear_rarity_option.get_item_index(GearItem.Tier.LEGENDARY) < 0:
			_gear_rarity_option.add_item("Legendary (fixed)", GearItem.Tier.LEGENDARY)
	var fixed_carried := _state.carried_items.has(item) and item.tier == GearItem.Tier.LEGENDARY
	_gear_rarity_option.disabled = fixed_carried
	_carried_slot_option.disabled = fixed_carried


func _populate_rarity_option(is_weapon: bool) -> void:
	_gear_rarity_option.clear()
	_gear_rarity_option.add_item("None", NONE_RARITY_ID)
	if is_weapon:
		_gear_rarity_option.add_item(RARITY_NAMES[GearItem.Tier.CRUDE], GearItem.Tier.CRUDE)
	for tier in PRACTICE_CUSTOM_TIERS:
		_gear_rarity_option.add_item(RARITY_NAMES[tier], tier)
	if not _state.carried_items.has(_editing_gear_item) and not _legendary_items_for_editor().is_empty():
		_gear_rarity_option.add_item("Legendary", GearItem.Tier.LEGENDARY)


func _on_editor_rarity_selected(index: int) -> void:
	if _editing_gear_item == null:
		return
	_on_rarity_selected(index, _gear_rarity_option, _editing_gear_item, _editing_gear_is_weapon)


func _on_rarity_selected(index: int, option: OptionButton, item: GearItem, is_weapon: bool) -> void:
	var tier: int = option.get_item_id(index)
	if tier == GearItem.Tier.LEGENDARY:
		if _state.carried_items.has(item):
			return
		var items := _legendary_items_for_editor()
		if items.is_empty():
			return
		var current_index := items.find(_equipped_editor_item())
		_state.equip_legendary(items[current_index] if current_index >= 0 else items[0])
		return
	if is_weapon and _state.is_weapon_legendary():
		_state.use_custom_weapon()
	if tier == NONE_RARITY_ID:
		_state.clear_slot(item)
	else:
		_state.set_slot_rarity(item, tier)


func _on_weapon_legendary_selected(index: int) -> void:
	var items := _legendary_items_for_editor()
	if not _state.carried_items.has(_editing_gear_item) and index >= 0 and index < items.size():
		_state.equip_legendary(items[index])


func _refresh_gear_editor() -> void:
	_refresh_carried_editor()
	_refresh_paper_doll_slots()
	if _editing_gear_item == null or _gear_affix_column == null:
		return
	var content := _gear_affix_column.get_parent() as Control
	content.custom_minimum_size.x = 550.0 if _editing_gear_item.tier == GearItem.Tier.CHAOS else GEAR_EDITOR_POPUP_SIZE.x
	_configure_editor_rarity()
	_carried_slot_row.visible = _state.carried_items.has(_editing_gear_item)
	_carried_slot_option.select(_carried_slot_option.get_item_index(_editing_gear_item.slot))
	_refresh_gear_validation()
	_refresh_popup_slot(_editing_gear_item, _editing_gear_item.tier == GearItem.Tier.LEGENDARY or (not _state.carried_items.has(_editing_gear_item) and _equipped_editor_item() != null and _equipped_editor_item().tier == GearItem.Tier.LEGENDARY))


func _refresh_paper_doll_slots() -> void:
	_update_paper_doll_slot(_weapon_slot_button, "Weapon", _state.equipped_weapon)
	_update_paper_doll_slot(_helm_slot_button, "Helm", _state.equipped_helm)
	_update_paper_doll_slot(_armor_slot_button, "Armor", _state.equipped_armor)
	_update_paper_doll_slot(_charm_slot_button, "Charm", _state.equipped_charm)
	_update_paper_doll_slot(_trinket_slot_button, "Trinket", _state.equipped_trinket)
	_update_paper_doll_slot(_legs_slot_button, "Pants", _state.equipped_legs)
	_update_paper_doll_slot(_hands_slot_button, "Gloves", _state.equipped_hands)


func _update_paper_doll_slot(slot: Button, slot_name: String, gear: GearItem) -> void:
	if slot == null:
		return
	_style_gear_slot_button(slot, gear)
	(slot.get_node("Icon") as TextureRect).texture = GearIcons.icon_for(gear)
	(slot.get_node("SlotTypeBackground") as TextureRect).modulate = Color(1, 1, 1, 0.28 if gear != null else 0.56)
	slot.tooltip_text = "%s: Empty" % slot_name if gear == null else _gear_tooltip(gear)
	var compare_slot := slot as GearCompareButton
	if compare_slot == null:
		return
	if gear == null:
		compare_slot.tooltip_builder = Callable()
	else:
		compare_slot.tooltip_builder = func() -> Control:
			return CardStyle.build_gear_tooltip(self, gear)


func _style_gear_slot_button(slot: Button, gear: GearItem) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		slot.add_theme_stylebox_override(state, CardStyle.make_gear_item_stylebox(gear, gear != null, state))


func _refresh_popup_slot(item: GearItem, showing_legendary: bool) -> void:
	if _gear_rarity_option.item_count == 0:
		_populate_rarity_option(_editing_gear_is_weapon)
	if showing_legendary:
		_gear_rarity_option.select(_gear_rarity_option.get_item_index(GearItem.Tier.LEGENDARY))
	elif item.affixes.is_empty() and not _state.carried_items.has(item):
		_gear_rarity_option.select(_gear_rarity_option.get_item_index(NONE_RARITY_ID))
	else:
		_gear_rarity_option.select(_gear_rarity_option.get_item_index(item.tier))

	var fixed_carried := _state.carried_items.has(item) and item.tier == GearItem.Tier.LEGENDARY
	_refresh_legendary_details(item if fixed_carried else _equipped_editor_item(), showing_legendary)
	_gear_legendary_option.visible = showing_legendary and not fixed_carried
	_gear_affix_column.visible = not showing_legendary or fixed_carried
	for child in _gear_affix_column.get_children():
		child.queue_free()

	if fixed_carried:
		return
	if showing_legendary:
		_refresh_legendary_option()
		return
	for i in item.affixes.size():
		_gear_affix_column.add_child(_build_affix_row(item, i))
	if item.affixes.is_empty():
		var empty_label := Label.new()
		empty_label.text = "No gear equipped."
		empty_label.add_theme_color_override("font_color", UIColors.TEXT_DISABLED)
		_gear_affix_column.add_child(empty_label)


func _refresh_legendary_option() -> void:
	_gear_legendary_option.clear()
	var items := _legendary_items_for_editor()
	for legendary_item in items:
		_gear_legendary_option.add_item(legendary_item.display_name)
	var current_index := items.find(_equipped_editor_item())
	_gear_legendary_option.select(maxi(current_index, 0))
	_gear_legendary_option.tooltip_text = _gear_tooltip(_equipped_editor_item())


func _legendary_items_for_editor() -> Array[GearItem]:
	var items: Array[GearItem] = []
	for item in LegendaryCatalog.all_items():
		if _editing_gear_item != null and item.slot == _editing_gear_item.slot:
			items.append(item)
	return items


func _equipped_editor_item() -> GearItem:
	if _editing_gear_item == null: return null
	match _editing_gear_item.slot:
		GearItem.SlotType.WEAPON: return _state.equipped_weapon
		GearItem.SlotType.HELM: return _state.equipped_helm
		GearItem.SlotType.ARMOR: return _state.equipped_armor
		GearItem.SlotType.CHARM: return _state.equipped_charm
		GearItem.SlotType.TRINKET: return _state.equipped_trinket
		GearItem.SlotType.LEGS: return _state.equipped_legs
		GearItem.SlotType.HANDS: return _state.equipped_hands
	return null


func _gear_tooltip(gear: GearItem) -> String:
	if gear == null:
		return ""
	return "\n".join(CardStyle.gear_tooltip_lines(gear))


func _build_affix_row(item: GearItem, index: int) -> HBoxContainer:
	var modifier: StatModifier = item.affixes[index]
	var pool := _stat_ids_for_affix_slot(item, index)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)

	var stat_option := OptionButton.new()
	stat_option.name = "StatOption"
	stat_option.fit_to_longest_item = false
	stat_option.clip_text = true
	stat_option.custom_minimum_size.x = 230
	stat_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for stat_id in pool:
		stat_option.add_item(StatCatalog.label_for(stat_id))
		stat_option.set_item_tooltip(stat_option.item_count - 1, StatCatalog.label_for(stat_id))
		stat_option.set_item_metadata(stat_option.item_count - 1, stat_id)
	var current_id := StatCatalog.canonical_id_for_modifier(modifier)
	if not pool.has(current_id) and item.tier != GearItem.Tier.CHAOS:
		stat_option.add_item("Legacy: " + StatCatalog.label_for(current_id))
		stat_option.set_item_metadata(stat_option.item_count - 1, current_id)
	stat_option.select(_stat_option_index(stat_option, current_id))
	stat_option.tooltip_text = StatCatalog.label_for(current_id)
	stat_option.item_selected.connect(_on_affix_stat_selected.bind(item, index, stat_option))
	row.add_child(stat_option)

	var value_spin := SpinBox.new()
	value_spin.name = "AffixValue"
	value_spin.custom_minimum_size.x = 110
	value_spin.min_value = -1000.0
	value_spin.max_value = 1000.0
	value_spin.allow_greater = true
	value_spin.allow_lesser = true
	value_spin.step = _editor_step_for_modifier(modifier)
	value_spin.rounded = _editor_uses_integer_steps(modifier)
	value_spin.value = _editor_value_for_modifier(modifier)
	value_spin.value_changed.connect(_on_affix_value_changed.bind(modifier))
	row.add_child(value_spin)

	if item.tier == GearItem.Tier.CHAOS:
		var type_option := OptionButton.new()
		type_option.name = "AffixTypeOption"
		type_option.add_item("Positive Basic", StatModifier.StatCategory.BASIC)
		type_option.add_item("Positive Rare", StatModifier.StatCategory.RARE)
		type_option.add_item("Negative Basic", StatModifier.StatCategory.DRAWBACK)
		type_option.select(type_option.get_item_index(modifier.category))
		type_option.tooltip_text = "Affix type: positive Basic, positive Rare, or negative Basic"
		type_option.item_selected.connect(_on_chaos_affix_type_selected.bind(item, index, type_option))
		row.add_child(type_option)

	return row


func _on_chaos_affix_type_selected(index: int, item: GearItem, affix_index: int, type_option: OptionButton) -> void:
	_state.set_chaos_affix_type(item, affix_index, type_option.get_item_id(index))


func _on_affix_stat_selected(index: int, item: GearItem, affix_index: int, stat_option: OptionButton) -> void:
	var metadata: Variant = stat_option.get_item_metadata(index)
	_state.set_affix_stat(item, affix_index, metadata if metadata != null else stat_option.get_item_id(index))


## Still freely editable after the stat pick auto-fills a real tier value,
## per the confirmed design -- this preserves the raw editor's original
## magnitude-testing power on top of the new rarity-first defaults.
func _on_affix_value_changed(new_value: float, modifier: StatModifier) -> void:
	if _state.allocation_locked:
		return
	modifier.value = _modifier_value_from_editor(modifier, new_value)
	_state.notify_gear_edited()


func _refresh_gear_validation() -> void:
	if _gear_validation_label == null or _editing_gear_item == null:
		return
	var errors: PackedStringArray = []
	for modifier in _editing_gear_item.affixes:
		var error := "Non-finite affix value." if not is_finite(modifier.value) else StatCatalog.modifier_validation_error(modifier)
		if error != "": errors.append(error)
	_gear_validation_label.text = "\n".join(errors)
	_gear_validation_label.visible = not errors.is_empty()


func _editor_value_for_modifier(modifier: StatModifier) -> float:
	var kind := _value_kind_for_modifier(modifier)
	match kind:
		StatCatalog.VALUE_PERCENT, StatCatalog.VALUE_CHANCE:
			return modifier.value * 100.0
		StatCatalog.VALUE_FLAT, StatCatalog.VALUE_STACKS:
			return round(modifier.value)
	return modifier.value


func _modifier_value_from_editor(modifier: StatModifier, editor_value: float) -> float:
	var kind := _value_kind_for_modifier(modifier)
	match kind:
		StatCatalog.VALUE_PERCENT, StatCatalog.VALUE_CHANCE:
			return editor_value / 100.0
		StatCatalog.VALUE_FLAT, StatCatalog.VALUE_STACKS:
			return round(editor_value)
	return editor_value


func _editor_step_for_modifier(modifier: StatModifier) -> float:
	return 1.0 if _editor_uses_integer_steps(modifier) else 0.0001


func _editor_uses_integer_steps(modifier: StatModifier) -> bool:
	var kind := _value_kind_for_modifier(modifier)
	return (
		kind == StatCatalog.VALUE_FLAT
		or kind == StatCatalog.VALUE_STACKS
	)


func _value_kind_for_modifier(modifier: StatModifier) -> String:
	if modifier == null:
		return ""
	return StatCatalog.value_kind_for(StatCatalog.canonical_id_for_modifier(modifier))


func _stat_ids_for_affix_slot(item: GearItem, index: int) -> Array[String]:
	if item == null or index < 0 or index >= item.affixes.size():
		return []
	var modifier: StatModifier = item.affixes[index]
	if modifier.category == StatModifier.StatCategory.DRAWBACK:
		return StatCatalog.drawback_stat_ids_for_slot(item.slot)
	var category := StatCatalog.CATEGORY_BASIC
	if modifier.category == StatModifier.StatCategory.RARE:
		category = StatCatalog.CATEGORY_RARE
	elif modifier.category == StatModifier.StatCategory.SPECIAL:
		category = StatCatalog.CATEGORY_SPECIAL
	return StatCatalog.stat_ids_for_slot(item.slot, category)


func _stat_option_index(option: OptionButton, stat_id: String) -> int:
	for i in option.item_count:
		if String(option.get_item_metadata(i)) == stat_id:
			return i
	return 0


func _layout_combat_controls() -> void:
	var logical_width := maxf(900.0, _skill_cluster.get_combined_minimum_size().x)
	var cluster_width := minf(size.x - 100.0, maxf(620.0, size.x * 0.62))
	var zoom := minf(0.9, cluster_width / logical_width)
	_skill_cluster.scale = Vector2.ONE * zoom
	_skill_cluster.size = Vector2(logical_width, _skill_cluster.get_combined_minimum_size().y)
	var height := _skill_cluster.size.y * zoom
	_skill_cluster.position = Vector2((size.x - logical_width * zoom) * 0.5, size.y - height - 14.0)
	_combat_view.set_dojo_action_bottom(-height - 28.0)


func uses_practice_drawers() -> bool:
	return true


func _build_side_drawers() -> void:
	var stats := CHARACTER_STATS_PANEL_SCENE.instantiate()
	stats.state = _state
	stats.flat_content = true
	stats.body_font_size = 20
	stats.section_font_size = 24
	stats.title_font_size = 24
	_character_drawer = _side_drawer("Character", stats, false)
	_lives_badge = _counter_badge("PracticeLivesBadge", LIVES_ICON, "Edit current and total Practice lives")
	_lives_badge.pressed.connect(_edit_practice_lives)
	stats.find_child("CharacterCounters", true, false).add_child(_lives_badge)
	var inventory := VBoxContainer.new()
	_build_gear_paper_doll(inventory)
	_inventory_drawer = _side_drawer("Inventory", inventory, true)


func _side_drawer(label: String, content: Control, right: bool) -> PanelContainer:
	var opener := DRAWER_LAYER.make_side_arrow(self, "Practice" + label + "Button", not right)
	opener.tooltip_text = label
	var drawer := DRAWER.new()
	drawer.name = "Practice" + label + "Drawer"
	drawer.persistent_layout = true
	drawer.fit_content_height = right
	drawer.center_vertically = right
	add_child(drawer)
	drawer.configure(label, content, right, opener)
	opener.pressed.connect(drawer.toggle)
	drawer.opened.connect(func(): opener.text = ">" if right else "<")
	drawer.closed.connect(func(): opener.text = "<" if right else ">")
	return drawer


func _counter_badge(node_name: String, texture: Texture2D, tooltip: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.tooltip_text = tooltip
	button.custom_minimum_size.y = 38
	button.icon = texture
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_constant_override("icon_max_width", 24)
	button.add_theme_constant_override("h_separation", 6)
	button.add_theme_font_size_override("font_size", 20)
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := CardStyle.make_action_button_stylebox(UIColors.PANEL_DEEP, UIColors.PANEL_BORDER, state_name)
		style.content_margin_left = 8
		style.content_margin_right = 10
		style.content_margin_top = 3
		style.content_margin_bottom = 4
		button.add_theme_stylebox_override(state_name, style)
	return button


func _refresh_counters() -> void:
	_gold_badge.text = "%dg" % _state.gold
	_lives_badge.text = "%d/%d" % [_state.current_practice_lives(), _state.practice_max_lives]
	_gold_badge.disabled = _state.allocation_locked
	_lives_badge.disabled = _state.allocation_locked


func _counter_editor(title: String) -> ConfirmationDialog:
	var dialog := COUNTER_DIALOG.new()
	dialog.name = "PracticeCounterEditor"
	dialog.title = title
	dialog.ok_button_text = "Apply"
	dialog.exclusive = true
	dialog.transient = true
	add_child(dialog)
	dialog.get_label().hide()
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	return dialog


func _counter_field(parent: VBoxContainer, caption: String, node_name: String, low: int, high: int, current: int) -> SpinBox:
	var row := _build_labeled_row(parent, caption)
	var spin := SpinBox.new()
	spin.name = node_name
	spin.min_value = low
	spin.max_value = high
	spin.step = 1
	spin.value = current
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spin)
	return spin


func _edit_practice_gold() -> void:
	if _state.allocation_locked: return
	var dialog := _counter_editor("Practice Gold")
	var fields := VBoxContainer.new()
	dialog.add_child(fields)
	var amount := _counter_field(fields, "Gold stash", "PracticeGoldSpin", 0, maxi(_state.gold, 2147483647), _state.gold)
	dialog.confirmed.connect(func():
		amount.apply()
		if not _state.allocation_locked: _state.set_practice_gold(int(amount.value)))
	dialog.popup_centered(Vector2i(400, 0))


func _edit_practice_lives() -> void:
	if _state.allocation_locked: return
	var dialog := _counter_editor("Practice Lives")
	var fields := VBoxContainer.new()
	dialog.add_child(fields)
	var total := _counter_field(fields, "Total lives", "PracticeTotalLivesSpin", 1,
		TrainingRoomState.MAX_PRACTICE_LIVES, _state.practice_max_lives)
	var current := _counter_field(fields, "Current lives", "PracticeCurrentLivesSpin", 0,
		_state.practice_max_lives, _state.current_practice_lives())
	total.value_changed.connect(func(value): current.max_value = value)
	dialog.confirmed.connect(func():
		total.apply()
		current.apply()
		_state.set_practice_lives(int(current.value), int(total.value)))
	dialog.popup_centered(Vector2i(400, 0))


func _build_target_drawer(restore_message: String) -> void:
	_target_tab = Button.new()
	_target_tab.name = "PracticeTargetDrawerButton"
	_target_tab.text = "Target ▾"
	_target_tab.tooltip_text = restore_message
	_target_tab.toggle_mode = true
	_target_tab.z_index = 351
	add_child(_target_tab)
	CardStyle.use_compact_combat_padding(_target_tab, 10.0)
	_target_tab.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_target_tab.toggled.connect(_set_target_drawer_open)

	_target_clip = Control.new()
	_target_clip.name = "PracticeTargetDrawer"
	_target_clip.z_index = 350
	_target_clip.clip_contents = true
	_target_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_target_clip)
	_target_clip.hide()
	_target_drawer = PanelContainer.new()
	_target_drawer.add_theme_stylebox_override("panel", CardStyle.make_stylebox(12))
	_target_clip.add_child(_target_drawer)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_target_drawer.add_child(scroll)
	_target_content = VBoxContainer.new()
	_target_content.add_theme_constant_override("separation", 10)
	_target_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_target_content)

	var encounter := _build_labeled_row(_target_content, "Encounter")
	_road_selector = OptionButton.new()
	_road_selector.name = "PracticeEncounter"
	_road_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter.add_child(_road_selector)
	_add_practice_encounter("", "Training Dummy")
	for id: String in ROAD_ENCOUNTERS:
		_add_practice_encounter(id, TrainingRoomState.ROAD.monster(id).display_name)
	_road_selector.item_selected.connect(func(index: int):
		_state.select_mountain_encounter(_road_selector.get_item_metadata(index)))

	_target_panel = TrainingTargetPanel.new()
	_target_panel.name = "TargetPanel"
	_target_panel.compact_defenses = true
	_target_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_target_panel.defense_changed.connect(_on_target_defense_changed)
	_target_panel.preset_selected.connect(_on_target_preset_selected)
	_target_panel.generated_roll_requested.connect(_on_generated_roll_requested)
	_target_content.add_child(_target_panel)
	_build_fight_setup_panel(_target_content)
	resized.connect(_fit_target_drawer)
	_target_content.minimum_size_changed.connect(_fit_target_drawer)
	_fit_target_drawer.call_deferred()
	if not _setup_autosave: _target_tab.set_pressed.call_deferred(true)


func _fit_target_drawer() -> void:
	var tab_size := _target_tab.get_combined_minimum_size()
	_target_tab.offset_left = -tab_size.x * 0.5
	_target_tab.offset_right = tab_size.x * 0.5
	_target_tab.offset_top = 16.0
	_target_tab.offset_bottom = 16.0 + tab_size.y
	var viewport_width := size.x
	var width := minf(540.0, viewport_width - 32.0)
	var height := minf(size.y - DRAWER_TOP - 16.0, _target_content.get_combined_minimum_size().y + 32.0)
	_target_clip.position = Vector2((viewport_width - width) * 0.5, DRAWER_TOP)
	_target_clip.size = Vector2(width, height)
	_target_drawer.size = _target_clip.size


func _set_target_drawer_open(open: bool) -> void:
	if _target_tween != null: _target_tween.kill()
	_target_tab.text = "Target ▴" if open else "Target ▾"
	_fit_target_drawer()
	if open and not _target_clip.visible:
		_target_drawer.position.y = -_target_clip.size.y
		_target_clip.show()
	var destination := 0.0 if open else -_target_clip.size.y
	if CombatEffectIcons.reduced_motion:
		_target_drawer.position.y = destination
		_target_clip.visible = open
		return
	_target_tween = UI_MOTION.tween(self)
	_target_tween.tween_property(_target_drawer, "position:y", destination, UI_MOTION.DRAWER)
	if not open: _target_tween.tween_callback(_target_clip.hide)


func _add_practice_encounter(id: String, label: String) -> void:
	_road_selector.add_item(label)
	var index := _road_selector.item_count - 1
	_road_selector.set_item_metadata(index, id)
	if _state.mountain_selection == id: _road_selector.select(index)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"): return
	if _gear_editor_overlay.visible:
		_gear_editor_overlay.hide()
	elif UI_MOTION.target_open(_talent_overlay):
		UI_MOTION.hide(_talent_overlay)
	elif _target_tab.button_pressed:
		_target_tab.button_pressed = false
	elif _inventory_drawer.is_open:
		_inventory_drawer.close_drawer()
	elif _character_drawer.is_open:
		_character_drawer.close_drawer()
	else:
		return
	get_viewport().set_input_as_handled()


func _build_fight_setup_panel(parent: Container) -> void:
	var panel := PanelContainer.new()
	panel.name = "FightSetupPanel"
	panel.add_theme_stylebox_override("panel", CardStyle.make_stylebox(12))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	var title := Label.new()
	title.text = "Fight Setup"
	title.theme_type_variation = &"PanelHeader"
	title.add_theme_font_size_override("font_size", CARD_TITLE_FONT_SIZE)
	content.add_child(title)

	var controls := VBoxContainer.new()
	controls.name = "FightSetupRow"
	controls.add_theme_constant_override("separation", 6)
	content.add_child(controls)

	_build_fight_setup_controls(controls)


## Encounter timing and seed controls live below the target profile.
func _build_fight_setup_controls(parent: VBoxContainer) -> void:
	var timing_row := HBoxContainer.new()
	timing_row.add_theme_constant_override("separation", 6)
	parent.add_child(timing_row)

	var duration_label := Label.new()
	duration_label.text = "Seconds"
	duration_label.custom_minimum_size = Vector2(62, 0)
	timing_row.add_child(duration_label)

	_duration_spin = SpinBox.new()
	_duration_spin.min_value = TARGET_RULES.MIN_SECONDS
	_duration_spin.max_value = TARGET_RULES.MAX_SECONDS
	_duration_spin.step = 1
	_duration_spin.value = _state.encounter_duration_ms() / 1000.0
	_duration_spin.custom_minimum_size = Vector2(72, 0)
	_duration_spin.value_changed.connect(_on_duration_changed)
	timing_row.add_child(_duration_spin)

	var seed_label := Label.new()
	seed_label.text = "Seed"
	seed_label.custom_minimum_size = Vector2(40, 0)
	timing_row.add_child(seed_label)

	_seed_spin = SpinBox.new()
	_seed_spin.name = "FightSeedSpin"
	_seed_spin.min_value = 0
	_seed_spin.max_value = 2147483647
	_seed_spin.step = 1
	_seed_spin.rounded = true
	_seed_spin.value = _state.fight_seed
	_seed_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_spin.value_changed.connect(_on_fight_seed_changed)
	timing_row.add_child(_seed_spin)

	_random_seed_toggle = CheckBox.new()
	_random_seed_toggle.name = "RandomFightSeedToggle"
	_random_seed_toggle.text = "Random"
	_random_seed_toggle.tooltip_text = "Use a fresh random seed for each practice fight and generated target roll"
	_random_seed_toggle.button_pressed = _state.random_fight_seed_enabled
	_random_seed_toggle.toggled.connect(_on_random_fight_seed_toggled)
	timing_row.add_child(_random_seed_toggle)



func _build_labeled_row(parent: VBoxContainer, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(100, 0)
	row.add_child(label)
	return row


func _on_target_armor_changed(value: int) -> void:
	_state.set_target_armor(value)


func _on_target_poison_resist_changed(value: float) -> void:
	_state.set_target_poison_resistance(value)


func _on_target_defense_changed(field: String, value: Variant) -> void:
	_state.set_target_defense(field, value)


func _on_target_preset_selected(preset_id: String) -> void:
	_state.apply_target_preset(preset_id)


func _on_generated_roll_requested(contract_level: int, difficulty_id: int, monster_kind: String, archetype_a_id: String, archetype_b_id: String) -> void:
	var seed := -1 if _state.random_fight_seed_enabled else _state.fight_seed
	_state.roll_generated_target(difficulty_id, seed, monster_kind, archetype_a_id, archetype_b_id, contract_level)


## Pushes the target's current defenses into the card -- called
## once up front and again on every fight_setup_changed (target or duration
## edits).
func _refresh_target_panel() -> void:
	var configurable := _state.mountain_selection.is_empty()
	_road_selector.disabled = _state.allocation_locked
	_target_panel.set_target_editable(configurable and not _state.allocation_locked)
	_target_panel.show_authored_target(null if configurable else _state.encounter_target())
	if configurable:
		_target_panel.refresh_defenses(_state.target_defense_snapshot())
		_target_panel.refresh_generated_info(_state.generated_monster_draft)


func _refresh_fight_setup_controls() -> void:
	if _duration_spin != null:
		_duration_spin.editable = not _state.allocation_locked and _state.mountain_selection.is_empty()
		_duration_spin.set_block_signals(true)
		_duration_spin.value = _state.encounter_duration_ms() / 1000.0
		_duration_spin.set_block_signals(false)
	if _seed_spin != null:
		_seed_spin.set_block_signals(true)
		_seed_spin.value = _state.fight_seed
		_seed_spin.editable = not _state.allocation_locked and not _state.random_fight_seed_enabled
		_seed_spin.set_block_signals(false)
	if _random_seed_toggle != null:
		_random_seed_toggle.disabled = _state.allocation_locked
		_random_seed_toggle.set_block_signals(true)
		_random_seed_toggle.button_pressed = _state.random_fight_seed_enabled
		_random_seed_toggle.set_block_signals(false)


func _refresh_combat_view_fight_window() -> void:
	if _combat_view != null:
		_combat_view.set_fight_window_ms(_state.encounter_duration_ms())


func _refresh_combat_view_target() -> void:
	if _combat_view != null:
		_combat_view.set_target_preview(_state.encounter_target(), int(_state.mountain_entry.get("round", 0)))


func _on_duration_changed(seconds: float) -> void:
	_state.set_duration_ms(roundi(seconds * 1000.0))


func _on_fight_seed_changed(value: float) -> void:
	_state.set_fight_seed(int(value))


func _on_random_fight_seed_toggled(enabled: bool) -> void:
	_state.set_random_fight_seed_enabled(enabled)


## An empty macro is a guaranteed zero-damage loss -- same guard
## `skill_build_panel.gd`'s Lock button already uses for the same reason.
func _refresh_fight_button() -> void:
	_fight_button.disabled = not (_state.can_run_fight() or _can_repeat_encounter())
	if _state.mountain_choice_pending():
		_fight_button.tooltip_text = "Choose an offering before fighting"
	elif _state.rotation.is_empty():
		_fight_button.tooltip_text = "Slot at least one skill before fighting"
	elif not _state.build_locked:
		_fight_button.tooltip_text = "Lock your skill build to fight"
	else:
		_fight_button.tooltip_text = ""


func _can_repeat_encounter() -> bool:
	return not _state.mountain_selection.is_empty() and _state.last_result != null \
		and not _state.allocation_locked and _state.build_locked and not _state.rotation.is_empty()


func _on_fight_button_pressed() -> void:
	if _can_repeat_encounter(): _state.replay_mountain_encounter()
	if not _state.can_run_fight():
		_refresh_fight_button()
		CardStyle.pulse_blocked_control(_fight_button)
		return
	_state.run_fight()


## Combat has already fully resolved synchronously inside _state.run_fight()
## by this point -- this only starts the combat view's re-play of the
## already-recorded timeline. The result log itself is filled in once that
## animation (or its headless instant-skip) finishes, via _combat_view's
## `finished` signal -> _on_combat_view_finished().
func _on_state_fight_finished() -> void:
	if not _state.last_result.is_valid:
		_on_combat_view_finished()
		return
	_state.allocation_locked = true
	_state.lock_changed.emit()
	var stats := _state.current_player_stats()
	var target := _state.encounter_target()
	_combat_view.play(
		_state.last_result,
		target,
		_state.combat_presentation_gear(),
		stats.shred_value,
		CombatResolver.effective_enemy_slow(stats, target),
		_base_poison_damage_for_stats(stats),
		stats.decay_value
	)


func _base_poison_damage_for_stats(stats: PlayerStats) -> float:
	var base_damage := stats.base_poison_damage + stats.bonus_base_elemental_damage
	if stats.base_poison_damage > 0.0 or stats.bonus_base_elemental_damage != 0.0:
		base_damage = maxf(PlayerStats.MIN_DAMAGE_BASE, base_damage)
	return base_damage


func _on_combat_view_finished() -> void:
	_state.allocation_locked = false
	_state.lock_changed.emit()
	var target := _state.encounter_target()
	var authored := not _state.mountain_selection.is_empty()
	var summary := CombatResultFormatter.format(_state.last_result, target) if authored else CombatResultFormatter.format_practice(_state.last_result, target)
	_log_overlay.practice_mode = not authored
	_log_overlay.set_result(_state.last_result, target, summary)


func _invalidate_result_review() -> void:
	if _log_overlay != null:
		UI_MOTION.settle_visibility(_log_overlay, false)
		_log_overlay.set_result_text("")


## Dimmed backdrop (click to dismiss) + a centered card holding the actual
## log. Hidden until
## the first fight resolves.
func _build_log_overlay() -> void:
	_log_overlay = LOG_OVERLAY_SCENE.instantiate()
	_log_overlay.practice_mode = true
	add_child(_log_overlay)
	_log_inspector = _log_overlay._inspector
	_result_log = _log_overlay._log_label


func _queue_setup_save() -> void:
	if not _setup_autosave or _setup_save_queued:
		return
	_setup_save_queued = true
	call_deferred("_commit_setup_save")

func _commit_setup_save() -> void:
	_setup_save_queued = false
	if not PracticeSaveSystem.save_setup(_state):
		_setup_autosave = false
		_target_tab.tooltip_text = PracticeSaveSystem.last_error
	else:
		_setup_autosave = true
		_target_tab.tooltip_text = ""


func _refresh_legendary_details(item: GearItem, showing: bool) -> void:
	for child in _legendary_details.get_children():
		_legendary_details.remove_child(child)
		child.queue_free()
	_legendary_details.visible = showing and item != null
	if not _legendary_details.visible: return
	var text := Label.new()
	text.custom_minimum_size.x = GEAR_EDITOR_POPUP_SIZE.x
	text.add_theme_font_size_override("font_size", 17)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lines := CardStyle.gear_tooltip_lines(item)
	if lines.size() > 2: lines = lines.slice(2)
	text.text = "\n".join(lines)
	_legendary_details.add_child(text)


func navigation_capabilities() -> Dictionary:
	return {"talents": not _state.allocation_locked, "abandon": true,
		"log": _log_overlay != null and _log_overlay.has_fight_details()}


func navigation_pressed(action: String) -> bool:
	if action == "talents": return UI_MOTION.target_open(_talent_overlay)
	return action == "log" and _log_overlay != null and UI_MOTION.target_open(_log_overlay)


func toggle_combat_log() -> void:
	if navigation_pressed("log"): _log_overlay.close()
	else:
		UI_MOTION.hide(_talent_overlay)
		_log_overlay.show_log()

func activate_navigation(action: String, _opener: Control) -> void:
	match action:
		"abandon": back_pressed.emit()
		"talents":
			if navigation_pressed("talents"): UI_MOTION.hide(_talent_overlay)
			else:
				_log_overlay.close()
				_target_tab.button_pressed = false
				_show_talent_overlay()
