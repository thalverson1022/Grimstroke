extends Control
## One in-memory set of Adventure drawers. Activity swaps never own/free them.
const DRAWER := preload("res://scripts/ui/combat_drawer.gd")
const REWARD_ATTENTION := preload("res://scripts/ui/reward_attention.gd")
const BLESSING_ICONS := preload("res://scripts/ui/cathedral_blessing_icons.gd")
var _gear_attention
var _unseen_gear_reward := false
var character
var inventory
var stats_panel
var gear_panel
var stats_button: Button
var inventory_button: Button
var inventory_scroll: ScrollContainer
var _screen: Control
var _valid_context := false
var _screen_edit_locked := true
var _run_id := ""
var _order: Array[Control] = []
var _open_serial := 0
var _modal_windows: Array[Window] = []
var _inventory_auto_opened := false
var relic_bar: VBoxContainer
var _life_relics: HBoxContainer
var _other_relics: HBoxContainer
var _relic_signature := ""
var blessing_bar: HFlowContainer
var _displayed_blessings: Array = []

func _ready() -> void:
	theme = preload("res://assets/ui_theme.tres")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 680
	get_tree().node_added.connect(_on_node_added)
	for window in get_parent().find_children("*", "Window", true, false): _on_node_added(window)
	stats_button = _arrow("CharacterDrawerButton", true)
	inventory_button = _arrow("EquipmentDrawerButton", false)
	_gear_attention = REWARD_ATTENTION.new()
	_gear_attention.name = "GearRewardAttention"
	inventory_button.add_child(_gear_attention)
	character = DRAWER.new()
	character.name = "PersistentCharacterDrawer"
	character.persistent_layout = true
	character.panel_width = 350
	add_child(character)
	stats_panel = preload("res://scenes/combat/character_stats_panel.tscn").instantiate()
	stats_panel.show_adventure_lives = true
	stats_panel.flat_content = true
	stats_panel.body_font_size = 20
	stats_panel.section_font_size = 24
	stats_panel.title_font_size = 24
	character.configure("Character", stats_panel, false, stats_button)
	inventory = DRAWER.new()
	inventory.name = "PersistentInventoryDrawer"
	inventory.persistent_layout = true
	# At the 1600px canvas, this starts at the combat Skill Build right edge.
	inventory.panel_width = 350
	add_child(inventory)
	gear_panel = preload("res://scenes/combat/gear_panel.tscn").instantiate()
	gear_panel.town_layout = true
	gear_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gear_panel.external_modal_guard = _external_gear_modal
	inventory.configure("Inventory", gear_panel, true, inventory_button)
	inventory_scroll = inventory.find_child("DrawerContentScroll", true, false)
	stats_button.pressed.connect(toggle_character)
	inventory_button.pressed.connect(toggle_inventory)
	for drawer in [character, inventory]:
		drawer.opened.connect(_opened.bind(drawer))
		drawer.closed.connect(_closed.bind(drawer))
	relic_bar = VBoxContainer.new()
	relic_bar.name = "OwnedRelics"
	relic_bar.z_index = -1
	relic_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relic_bar.add_theme_constant_override("separation", 4)
	add_child(relic_bar)
	_life_relics = HBoxContainer.new()
	_life_relics.name = "LifeRelics"
	_other_relics = HBoxContainer.new()
	_other_relics.name = "OtherRelics"
	_other_relics.custom_minimum_size.y = 48
	for row: HBoxContainer in [_life_relics, _other_relics]:
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		relic_bar.add_child(row)
	relic_bar.minimum_size_changed.connect(_fit_relic_bar)
	resized.connect(_fit_relic_bar)
	BuildState.build_changed.connect(_refresh_relics)
	_refresh_relics()
	blessing_bar = HFlowContainer.new()
	blessing_bar.name = "CathedralPlayerBlessings"
	blessing_bar.z_index = -1
	blessing_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blessing_bar.add_theme_constant_override("h_separation", 8)
	blessing_bar.add_theme_constant_override("v_separation", 6)
	add_child(blessing_bar)
	blessing_bar.position = Vector2(16, 82)
	blessing_bar.size.x = 204
	blessing_bar.hide()
	BuildState.run_state_changed.connect(refresh_blessings)
	refresh_modal_state()

func _arrow(button_name: String, left: bool) -> Button:
	return make_side_arrow(self, button_name, left)

static func make_side_arrow(parent: Control, button_name: String, left: bool) -> Button:
	var button := Button.new()
	button.name = button_name
	button.custom_minimum_size = Vector2(30, 50)
	button.text = ">" if left else "<"
	button.tooltip_text = "" if left else "Inventory"
	button.z_index = 310
	parent.add_child(button)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_left = 4
		style.content_margin_right = 4
		button.add_theme_stylebox_override(state, style)
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if left else Control.PRESET_CENTER_RIGHT)
	button.grow_horizontal = Control.GROW_DIRECTION_END if left else Control.GROW_DIRECTION_BEGIN
	button.offset_left = 0 if left else -30
	button.offset_right = 30 if left else 0
	button.offset_top = -25
	button.offset_bottom = 25
	return button

func bind_screen(screen: Control) -> void:
	_screen = screen
	if not screen.has_method("inventory_service_select"):
		gear_panel.set_service_item("")
		gear_panel.service_selection_label = ""
		gear_panel.service_selection_available = Callable()
		gear_panel.service_select = Callable()
	gear_panel.sale_available = screen.inventory_sale_available if screen.has_method("inventory_sale_available") else Callable()
	gear_panel.sale_commit = screen.inventory_sale_commit if screen.has_method("inventory_sale_commit") else Callable()
	gear_panel.potion_sale_available = screen.potion_sale_available if screen.has_method("potion_sale_available") else Callable()
	gear_panel.potion_sale_commit = screen.potion_sale_commit if screen.has_method("potion_sale_commit") else Callable()
	gear_panel.potion_use_available = screen.potion_use_available if screen.has_method("potion_use_available") else Callable()
	gear_panel.potion_use_commit = screen.potion_use_commit if screen.has_method("potion_use_commit") else Callable()
	gear_panel.refresh_potion_belt.call_deferred()
	if _run_id != str(BuildState.phase7.run_id):
		_run_id = str(BuildState.phase7.run_id)
		_unseen_gear_reward = false
		reset_open_state()
	_valid_context = screen.has_method("uses_adventure_drawers") and screen.uses_adventure_drawers()
	relic_bar.visible = _valid_context and not BuildState.is_test_mode
	_refresh_relics()
	refresh_blessings()
	_screen_edit_locked = not _valid_context
	if screen.has_method("drawer_editing_locked"): _screen_edit_locked = screen.drawer_editing_locked()
	set_fixed_inventory(screen.has_method("fixed_inventory_required") and screen.fixed_inventory_required())
	character.visible = _valid_context and (character.is_open or (character.visible and character._tween != null and character._tween.is_running()))
	inventory.visible = _valid_context and (inventory.is_open or (inventory.visible and inventory._tween != null and inventory._tween.is_running()))
	character._fit()
	inventory._fit()
	refresh_modal_state()

func refresh_blessings() -> void:
	var entries: Array = []
	if _valid_context and is_instance_valid(_screen) and not BuildState.is_test_mode:
		entries = BuildState.cathedral_blessings
		if _screen.has_method("cathedral_blessings_for_display"):
			entries = _screen.cathedral_blessings_for_display()
	if entries != _displayed_blessings:
		_displayed_blessings = entries.duplicate(true)
		BLESSING_ICONS.populate(blessing_bar, entries)

func blessing_target(record: Dictionary) -> Vector2:
	var chip := blessing_bar.get_node_or_null(BLESSING_ICONS.group_key(record).replace(":", "_")) as Control
	return chip.global_position if chip != null else blessing_bar.global_position

func set_editing_locked(locked: bool) -> void:
	_screen_edit_locked = locked
	refresh_modal_state()

func set_fixed_inventory(fixed: bool) -> void:
	inventory.fixed_open = fixed and _valid_context
	if inventory.fixed_open and not inventory.is_open:
		_inventory_auto_opened = true
		inventory.open_drawer()
	refresh_modal_state()

## Open once for a service visit without preventing the player's toggle.
func auto_open_inventory() -> void:
	if not _valid_context: return
	inventory.fixed_open = false
	_inventory_auto_opened = true
	inventory.open_drawer()
	refresh_modal_state()

func return_to_town() -> void:
	# Service auto-opening is temporary; ordinary manual drawer state persists.
	if _inventory_auto_opened:
		inventory.fixed_open = false
		inventory.close_drawer()
	_inventory_auto_opened = false
	refresh_modal_state()

func reset_open_state() -> void:
	_inventory_auto_opened = false
	for drawer in [character, inventory]:
		if drawer._tween != null: drawer._tween.kill()
		drawer.is_open = false
		drawer.hide()
	_order.clear()

func _on_node_added(node: Node) -> void:
	if node is Window and get_parent().is_ancestor_of(node) and not _modal_windows.has(node):
		_modal_windows.append(node)
		if not node.visibility_changed.is_connected(refresh_modal_state):
			node.visibility_changed.connect(refresh_modal_state)
		node.tree_exited.connect(func(): _modal_windows.erase(node), CONNECT_ONE_SHOT)

func _settings_open() -> bool:
	var settings = get_parent().get("_settings_menu_layer")
	return is_instance_valid(settings) and settings._overlay != null and settings._overlay.visible

func _native_modal(exclude_gear: bool = false) -> bool:
	for window in _modal_windows:
		if not is_instance_valid(window): continue
		if not window.visible: continue
		if exclude_gear and is_instance_valid(gear_panel) and gear_panel.is_ancestor_of(window): continue
		if window is AcceptDialog or window is PopupMenu or window.exclusive: return true
	return false

func _external_gear_modal() -> bool:
	return not _valid_context or _settings_open() or _native_modal(true)

func refresh_modal_state() -> void:
	if gear_panel == null: return
	if not is_instance_valid(_screen):
		_valid_context = false
		character.hide()
		inventory.hide()
	if _valid_context and is_instance_valid(_screen) and _screen.has_method("drawer_editing_locked"):
		_screen_edit_locked = _screen.drawer_editing_locked()
	var editing_locked := _screen_edit_locked or not _valid_context
	if gear_panel._combat_interaction_locked != editing_locked:
		gear_panel.set_combat_interaction_locked(editing_locked)
	var blocked := not _valid_context or _settings_open() or _native_modal()
	stats_button.disabled = blocked
	inventory_button.disabled = blocked or inventory.fixed_open
	stats_button.text = "<" if character.is_open else ">"
	inventory_button.text = ">" if inventory.is_open else "<"
	var has_own_drawers: bool = is_instance_valid(_screen) and _screen.has_method("uses_practice_drawers") and _screen.uses_practice_drawers()
	stats_button.visible = not has_own_drawers
	inventory_button.visible = not has_own_drawers
	stats_button.tooltip_text = ""
	inventory_button.tooltip_text = "Choose an Adventure build to inspect character and equipment." if not _valid_context else ("Inventory stays open at this location" if inventory.fixed_open else "Inventory")
	if stats_panel._lives_badge != null: stats_panel._lives_badge.visible = not BuildState.is_test_mode
	if gear_panel._potion_belt != null:
		var screen_allows_belt: bool = not is_instance_valid(_screen) or not _screen.has_method("shows_adventure_potion_belt") or _screen.shows_adventure_potion_belt()
		var show_belt := not BuildState.is_test_mode and screen_allows_belt
		gear_panel._potion_belt.visible = show_belt
		gear_panel.find_child("PotionBeltHeading", true, false).visible = show_belt
	_gear_attention.set_attention(_unseen_gear_reward and not inventory.is_open and not inventory_button.disabled)

func notify_gear_reward() -> void:
	# Called only after a successful reward claim, never from generic build edits.
	if not _valid_context or BuildState.is_test_mode: return
	_unseen_gear_reward = not inventory.is_open
	refresh_modal_state()

func gold_reward_target_rect() -> Rect2:
	if inventory.is_open and inventory.is_visible_in_tree() and is_instance_valid(gear_panel._gold_icon) and gear_panel._gold_icon.is_visible_in_tree():
		return gear_panel._gold_icon.get_global_rect()
	return inventory_button.get_global_rect()

func _process(_delta: float) -> void:
	if _valid_context and is_instance_valid(_screen) and _screen.has_method("fixed_inventory_required"):
		var required: bool = _screen.fixed_inventory_required()
		if required != inventory.fixed_open: set_fixed_inventory(required)
	refresh_modal_state()

func toggle_character() -> void:
	if not stats_button.disabled: character.toggle()

func toggle_inventory() -> void:
	if not inventory_button.disabled: inventory.toggle()

func _opened(drawer: Control) -> void:
	if drawer == inventory:
		_unseen_gear_reward = false
		gear_panel.refresh_potion_belt.call_deferred()
	_open_serial += 1
	drawer.set_meta("drawer_open_serial", _open_serial)
	_order.erase(drawer)
	_order.append(drawer)
	refresh_modal_state()

func _closed(drawer: Control) -> void:
	_order.erase(drawer)
	refresh_modal_state()

func dismiss_latest_drawer() -> bool:
	for i in range(_order.size() - 1, -1, -1):
		var drawer = _order[i]
		if drawer.is_open and not drawer.fixed_open:
			drawer.close_drawer()
			return true
	return false


func mark_overlay_open(overlay: Control) -> void:
	_open_serial += 1
	overlay.set_meta("drawer_open_serial", _open_serial)

func dismiss_drawer_above(overlay: Control) -> bool:
	var marker: int = overlay.get_meta("drawer_open_serial", 0)
	for i in range(_order.size() - 1, -1, -1):
		var drawer = _order[i]
		if drawer.is_open and not drawer.fixed_open and int(drawer.get_meta("drawer_open_serial", 0)) > marker:
			drawer.close_drawer()
			return true
	return false

func _fit_relic_bar() -> void:
	relic_bar.size = relic_bar.get_combined_minimum_size()
	relic_bar.position = Vector2(16, size.y - relic_bar.size.y - 16)


func _refresh_relics() -> void:
	if relic_bar == null: return
	var signature := str([BuildState.phase7.run_id, BuildState.relic_purchase_order, BuildState.town_services.levels])
	if signature == _relic_signature: return
	_relic_signature = signature
	for row: HBoxContainer in [_life_relics, _other_relics]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	var catalog = BuildState.UPGRADE_CATALOG
	for id in BuildState.relic_purchase_order:
		var level: int = BuildState.town_services.levels[id]
		var details: Array = catalog.presentation(id, level)
		var entry := HBoxContainer.new()
		entry.name = "OwnedRelic_" + id
		entry.tooltip_text = "%s\n%s" % [details[0], details[2]]
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = catalog.icon_texture(id, level)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(48, 48)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(icon)
		if id in ["maximum_lives", "restore_life"]:
			var count := Label.new()
			count.name = "Count"
			count.text = "× %d" % level
			count.add_theme_font_size_override("font_size", 20)
			entry.add_child(count)
			entry.tooltip_text += "\nPurchased %d times" % level
			_life_relics.add_child(entry)
			if id == "restore_life": _life_relics.move_child(entry, 0)
		else:
			_other_relics.add_child(entry)
	_life_relics.visible = _life_relics.get_child_count() > 0
	_fit_relic_bar()
