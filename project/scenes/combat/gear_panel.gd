extends PanelContainer
## Combat dashboard panel: gear, split into an Equipment paper doll and an
## earned inventory grid per the user's mockup.
##
## Equipment doll layout: hood (top), doublet (center, largest), dagger
## (left), gloves below dagger, pants below doublet, necklace above ring.
## These are the seven universal
## equipment slots, filled by rewards/shop inventory decisions.
## Slots render as gray boxes when empty and tier-treated when filled. Hovering
## a slot shows its name, or the item's name and stats.
##
## Inventory contains up to three items bought from the shop or earned from
## rewards. Primary clicks move gear between inventory and equipment; right-
## click action menus expose shop-gated selling.

const CARD_TITLE_FONT_SIZE := 20
const SECTION_LABEL_FONT_SIZE := 15
const GOLD_FONT_SIZE := 28
const GOLD_GHOST_DURATION_SEC := 0.28
const GOLD_GHOST_ARC_HEIGHT := 26.0
const GOLD_REWARD_SETTLE_SEC := 0.22

const HELM_SLOT_SIZE := Vector2(76, 76)
const ARMOR_SLOT_SIZE := Vector2(112, 112)
const WEAPON_SLOT_SIZE := Vector2(88, 88)
const SMALL_SLOT_SIZE := Vector2(60, 60)
const LEGS_SLOT_SIZE := Vector2(88, 88)
const HANDS_SLOT_SIZE := Vector2(68, 68)
const INVENTORY_SLOT_SIZE := Vector2(88, 88)
const ACTION_EQUIP_ID := 1
const ACTION_SELL_ID := 2
const ACTION_UNEQUIP_ID := 3
const ACTION_DESTROY_ID := 4
const ACTION_SERVICE_ID := 5
const GEAR_GHOST_DURATION_SEC := 0.24
const GEAR_GHOST_ARC_HEIGHT := 34.0
const GEAR_LANDING_PULSE_SEC := 0.22
const GOLD_ICON := preload("res://assets/ui/icons/gold.png")
const GearTooltipPanelScript := preload("res://scripts/ui/gear_tooltip_panel.gd")
const GearDrag := preload("res://scripts/ui/gear_drag.gd")

const EMPTY_SLOT_COLOR := UIColors.SLOT_EMPTY
const SLOT_BORDER_COLOR := UIColors.SLOT_BORDER
const EMPTY_SLOT_PALETTE := """
shader_type canvas_item;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	// Match the paper doll's face color while retaining the inset shadows.
	if (distance(pixel.rgb, vec3(70.0, 56.0, 44.0) / 255.0) < 0.005) {
		pixel.rgb = vec3(154.0, 142.0, 122.0) / 255.0;
	}
	COLOR = pixel * tint;
}
"""
static var _empty_slot_material: ShaderMaterial
## Opt-in composition for the full-height Town drawer and item services.
var external_modal_guard: Callable
var sale_available: Callable
var sale_commit: Callable
var service_selection_label := ""
var service_selection_available: Callable
var service_select: Callable
var _service_item_id := ""
var potion_sale_available: Callable
var potion_use_available: Callable
var potion_use_commit: Callable
var _potion_use_menu: PopupMenu
var _potion_menu_id := ""
const USE_POTION_ACTION := 0
const SELL_POTION_ACTION := 1
const DESTROY_POTION_ACTION := 2
var potion_sale_commit: Callable
var _potion_sell_dialog: ConfirmationDialog
var _pending_potion_id := ""
var _pending_potion_revision := -1
var _pending_potion_destroy := false

func _selling_available() -> bool:
	return bool(sale_available.call()) if sale_available.is_valid() else BuildState.shop_round_pending

var show_potion_belt := true
var town_layout := false
var _potion_belt: HBoxContainer
var _combat_interaction_locked := false

func set_combat_interaction_locked(value: bool) -> void:
	_combat_interaction_locked = value
	if value:
		GearDrag.cancel_in(get_viewport())
		if _inventory_action_menu != null: _inventory_action_menu.hide()
		if _equipped_action_menu != null: _equipped_action_menu.hide()
		if _sell_dialog != null: _sell_dialog.hide()
		if _potion_sell_dialog != null: _potion_sell_dialog.hide()
		_close_potion_use_menu()
		if _destroy_dialog != null: _destroy_dialog.hide()

func _editing_locked() -> bool:
	if _combat_interaction_locked or (external_modal_guard.is_valid() and bool(external_modal_guard.call())):
		return true
	# The tutorial teaches manual equipping between fights. The rotation may
	# stay locked across reward claims and the next opponent's story.
	if BuildState.phase7.expedition.get("kind", "") == "tutorial":
		if BuildState.is_tavern_planning() or (BuildState.run_phase == BuildState.RunPhase.RESULT and BuildState.last_fight_won):
			return false
	return BuildState.build_locked

var _helm_slot: Panel
var _armor_slot: Panel
var _weapon_slot: Panel
var _trinket_slot: Panel
var _charm_slot: Panel
var _legs_slot: Panel
var _hands_slot: Panel
var _inventory_grid: GridContainer
var _gold_badge: PanelContainer
var _gold_row: HBoxContainer
var _gold_icon: TextureRect
var _gold_label: Label
var _sell_dialog: ConfirmationDialog
var _destroy_dialog: ConfirmationDialog
var _inventory_action_menu: PopupMenu
var _equipped_action_menu: PopupMenu
var _pending_inventory_action_item: GearItem = null
var _pending_equipped_action_item: GearItem
var _pressed_equipped_item: GearItem
var _pending_sell_item: GearItem
var _pending_sell_item_id := ""
var _pending_sell_equipped_slot: int = -1
var _pending_sell_revision: int = -1
var _pending_sell_run_id := ""
var _pending_sell_value := 0
var _pending_destroy_inventory_item: GearItem = null
var _pending_destroy_equipped_slot: int = -1


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new() if town_layout else CardStyle.make_stylebox())

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6 if town_layout else 8)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(content)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	content.add_child(header)

	var title := Label.new()
	title.text = "Inventory" if town_layout else "Gear"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.theme_type_variation = &"PanelHeader"
	title.add_theme_font_size_override("font_size", CARD_TITLE_FONT_SIZE)
	header.add_child(title)

	_gold_badge = PanelContainer.new()
	_gold_badge.tooltip_text = "Gold stash"
	_gold_badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	var gold_badge_style := CardStyle.make_action_button_stylebox(UIColors.PANEL_DEEP, UIColors.PANEL_BORDER, "normal")
	gold_badge_style.content_margin_left = 8
	gold_badge_style.content_margin_right = 10
	gold_badge_style.content_margin_top = 4
	gold_badge_style.content_margin_bottom = 6
	_gold_badge.add_theme_stylebox_override("panel", gold_badge_style)
	header.add_child(_gold_badge)

	_gold_row = HBoxContainer.new()
	_gold_row.alignment = BoxContainer.ALIGNMENT_END
	_gold_row.add_theme_constant_override("separation", 7)
	_gold_row.tooltip_text = "Gold stash"
	_gold_badge.add_child(_gold_row)

	_gold_icon = CardStyle.make_pixel_icon(GOLD_ICON, Vector2(34, 34))
	_gold_row.add_child(_gold_icon)
	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_label.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	_gold_label.add_theme_color_override("font_outline_color", UIColors.TEXT_OUTLINE)
	_gold_label.add_theme_constant_override("outline_size", 4)
	_gold_label.add_theme_font_size_override("font_size", GOLD_FONT_SIZE)
	_gold_row.add_child(_gold_label)

	if not town_layout:
		var equipment_label := Label.new()
		equipment_label.text = "Equipment"
		equipment_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		equipment_label.add_theme_font_size_override("font_size", SECTION_LABEL_FONT_SIZE)
		content.add_child(equipment_label)

	var doll := _build_doll()
	doll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(doll)

	if town_layout and show_potion_belt: _build_potion_belt(content)

	var inventory_label := Label.new()
	inventory_label.text = "Backpack" if town_layout else "Inventory"
	inventory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_label.add_theme_font_size_override("font_size", SECTION_LABEL_FONT_SIZE)
	content.add_child(inventory_label)


	var inventory := PanelContainer.new()
	inventory.name = "GearInventoryArea"
	inventory.custom_minimum_size = Vector2(0, 88 if town_layout else 120)
	inventory.tooltip_text = "Backpack — storage for unequipped gear" if town_layout else "Inventory -- storage for unequipped gear"
	var inventory_style := CardStyle.make_stylebox(8)
	inventory_style.bg_color = UIColors.PANEL_DEEP
	inventory.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if town_layout else inventory_style)
	content.add_child(inventory)

	var inventory_margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		inventory_margin.add_theme_constant_override(side, 0 if town_layout else 8)
	inventory.add_child(inventory_margin)

	_inventory_grid = GridContainer.new()
	_inventory_grid.columns = 3
	_inventory_grid.add_theme_constant_override("h_separation", 8)
	_inventory_grid.add_theme_constant_override("v_separation", 8)
	_inventory_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if town_layout else Control.SIZE_EXPAND_FILL
	inventory_margin.add_child(_inventory_grid)

	BuildState.build_changed.connect(_refresh)
	if BuildState.has_signal("stats_preview_changed"):
		BuildState.stats_preview_changed.connect(_refresh)
	_build_sell_dialog()
	_build_destroy_dialog()
	_build_inventory_action_menu()
	_build_equipped_action_menu()
	_refresh()


## Seven-slot arrangement shared with Practice: weapon/gloves on the left,
## helm/chest/pants in the center, charm/trinket on the right.
func _build_doll() -> HBoxContainer:
	var doll := HBoxContainer.new()
	doll.alignment = BoxContainer.ALIGNMENT_CENTER
	doll.add_theme_constant_override("separation", 10)
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 8)
	doll.add_child(left)
	_weapon_slot = _make_slot(WEAPON_SLOT_SIZE, GearItem.SlotType.WEAPON)
	_hands_slot = _make_slot(HANDS_SLOT_SIZE, GearItem.SlotType.HANDS)
	left.add_child(_weapon_slot)
	left.add_child(_hands_slot)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 8)
	doll.add_child(center)
	_helm_slot = _make_slot(HELM_SLOT_SIZE, GearItem.SlotType.HELM)
	_armor_slot = _make_slot(ARMOR_SLOT_SIZE, GearItem.SlotType.ARMOR)
	_legs_slot = _make_slot(LEGS_SLOT_SIZE, GearItem.SlotType.LEGS)
	center.add_child(_helm_slot)
	center.add_child(_armor_slot)
	center.add_child(_legs_slot)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 6)
	doll.add_child(right)
	_charm_slot = _make_slot(SMALL_SLOT_SIZE, GearItem.SlotType.CHARM)
	_trinket_slot = _make_slot(SMALL_SLOT_SIZE, GearItem.SlotType.TRINKET)
	right.add_child(_charm_slot)
	right.add_child(_trinket_slot)
	return doll


func _make_slot(slot_size: Vector2, gear_slot: int) -> Panel:
	var slot: Panel = GearTooltipPanelScript.new()
	slot.name = "EquipmentSlot%d" % gear_slot
	slot.custom_minimum_size = slot_size
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_STOP

	var slot_background := _add_slot_background(slot, GearIcons.slot_background_for(gear_slot), 0.46)
	if gear_slot in [GearItem.SlotType.LEGS, GearItem.SlotType.HANDS]:
		slot_background.offset_left = 4
		slot_background.offset_top = 4
		slot_background.offset_right = -4
		slot_background.offset_bottom = -4

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Nearest-neighbor keeps the 32x32 pixel art crisp when scaled up to fill
	# the slot, instead of blurring like the project's photographic
	# backgrounds (which use the default linear filter).
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	if gear_slot in [GearItem.SlotType.LEGS, GearItem.SlotType.HANDS]:
		icon.offset_left = 4
		icon.offset_top = 4
		icon.offset_right = -4
		icon.offset_bottom = -4
	slot.add_child(icon)
	slot.gui_input.connect(_on_equipped_slot_gui_input.bind(gear_slot))
	GearDrag.bind(slot, _equipped_drag_item.bind(gear_slot), _can_drop_on_equipment.bind(gear_slot), _drop_on_equipment, &"equipment")
	return slot


func set_service_item(item_id: String) -> void:
	if item_id == _service_item_id: return
	_service_item_id = item_id
	# A drop can still be unwinding on the source Control.
	_refresh.call_deferred()


func _visible_gear(gear: GearItem) -> GearItem:
	if gear != null and not _service_item_id.is_empty() and gear.instance_id == _service_item_id:
		return null
	return gear


func _refresh() -> void:
	_gold_label.text = "%dg" % BuildState.gold
	_update_slot(_helm_slot, "Hood", BuildState.equipped_helm)
	_update_slot(_armor_slot, "Doublet", BuildState.equipped_armor)
	_update_slot(_weapon_slot, "Dagger", BuildState.equipped_weapon)
	_update_slot(_charm_slot, "Necklace", BuildState.equipped_charm)
	_update_slot(_trinket_slot, "Ring", BuildState.equipped_trinket)
	_update_slot(_legs_slot, "Pants", BuildState.equipped_legs)
	_update_slot(_hands_slot, "Gloves", BuildState.equipped_hands)
	_refresh_inventory()
	refresh_potion_belt()


func _refresh_inventory() -> void:
	# Durable reward/continuation commits replace Resource instances. Keep the
	# pressed Control alive when its persistent item identity is unchanged.
	var existing: Dictionary = {}
	for child in _inventory_grid.get_children():
		existing[child.get_meta("inventory_key", "")] = child
	var desired: Array[Button] = []
	for index in BuildState.backpack_capacity():
		var owned: GearItem = BuildState.backpack_item_at(index)
		var gear := _visible_gear(owned)
		var key := ("item:" + gear.instance_id if gear.instance_id != "" else "resource:" + str(gear.get_instance_id())) if gear != null else "empty:" + str(index)
		var slot: Button = existing.get(key)
		if slot == null:
			slot = _make_inventory_slot(gear)
			if gear == null:
				slot.name = "EmptyBackpackSlot%d" % index
			slot.set_meta("inventory_key", key)
			_inventory_grid.add_child(slot)
		else:
			existing.erase(key)
			if gear != null:
				slot.set_meta("gear_item", gear)
				slot.tooltip_text = _inventory_tooltip(gear)
				(slot.get_node("Icon") as TextureRect).texture = GearIcons.icon_for(gear)
				_style_box_button(slot, gear)
		slot.set_meta("backpack_position", index)
		if gear == null:
			slot.tooltip_text = "Item staged in another slot." if owned != null else "Empty inventory slot"
		desired.append(slot)
	if town_layout and not BuildState.is_test_mode:
		for index in range(BuildState.backpack_capacity(), 6):
			var key := "locked:" + str(index)
			var locked: Button = existing.get(key)
			if locked == null:
				locked = _make_inventory_slot(null, true)
				locked.name = "LockedBackpackSlot%d" % index
				locked.set_meta("inventory_key", key)
				locked.tooltip_text = "Locked backpack slot. Unlock three more slots with Bag of Holding at Potions & Curios."
				_inventory_grid.add_child(locked)
				_add_capacity_lock(locked)
			else: existing.erase(key)
			desired.append(locked)
	for child in existing.values():
		_inventory_grid.remove_child(child)
		child.queue_free()
	for index in desired.size(): _inventory_grid.move_child(desired[index], index)

func _slot_inventory_item(slot: Button) -> GearItem:
	return _visible_gear(BuildState.backpack_item_at(int(slot.get_meta("backpack_position", -1))))

func _current_inventory_item(previous: GearItem) -> GearItem:
	if previous == null: return null
	if BuildState.inventory.has(previous): return previous
	for current in BuildState.inventory:
		if previous.instance_id != "" and current.instance_id == previous.instance_id: return current
	return null


func _add_slot_background(slot: Control, texture: Texture2D, opacity: float) -> TextureRect:
	var background := TextureRect.new()
	background.name = "SlotTypeBackground"
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	background.texture = texture
	background.modulate.a = opacity
	slot.add_child(background)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	return background


func _style_empty_inventory_slot(slot: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		slot.add_theme_stylebox_override(state, CardStyle.make_gear_item_stylebox(null))
	if _empty_slot_material == null:
		var shader := Shader.new()
		shader.code = EMPTY_SLOT_PALETTE
		_empty_slot_material = ShaderMaterial.new()
		_empty_slot_material.shader = shader
	_add_slot_background(slot, GearIcons.SLOT_EMPTY_BACKGROUND, 0.56).material = _empty_slot_material


func _add_capacity_lock(slot: Button) -> void:
	slot.disabled = true
	slot.set_meta("capacity_locked", true)
	var tint := ColorRect.new()
	tint.name = "CapacityLockOverlay"
	tint.color = Color(0.65, 0.04, 0.04, 0.48)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mark := TextureRect.new()
	mark.texture = preload("res://assets/ui/icons/build_lock.png")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mark.offset_left = -12
	mark.offset_top = -12
	mark.offset_right = 12
	mark.offset_bottom = 12


func _make_inventory_slot(gear: GearItem, locked: bool = false) -> Button:
	var slot: Button = GearCompareButton.new() if gear != null else Button.new()
	slot.custom_minimum_size = INVENTORY_SLOT_SIZE
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if town_layout else Control.SIZE_EXPAND_FILL
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.focus_mode = Control.FOCUS_NONE if gear == null else Control.FOCUS_ALL
	slot.text = ""
	if gear == null:
		_style_empty_inventory_slot(slot)
	else:
		_style_box_button(slot, gear)
		CardStyle.add_shop_slot_bevel(slot)
	if gear == null:
		slot.disabled = true
		slot.tooltip_text = "Empty inventory slot"
		if not locked:
			GearDrag.bind(slot, Callable(), _can_drop_on_backpack.bind(slot), _drop_on_backpack.bind(slot))
	else:
		# Icon + slot/tier caption, same box content the shop item boxes
		# carry (shared via CardStyle rather than duplicated -- P2:R7 second
		# playtest-feedback pass, item 2; art added in the P2:R7 gear-art
		# pass).
		CardStyle.build_gear_box_content(slot, gear)
		var art := slot.get_node("Icon") as TextureRect
		art.offset_left = 12
		art.offset_top = 12
		art.offset_right = -12
		art.offset_bottom = -12
		slot.set_meta("gear_item", gear)
		slot.tooltip_text = _inventory_tooltip(gear)
		var compare_slot := slot as GearCompareButton
		compare_slot.tooltip_builder = func() -> Control:
			return CardStyle.build_gear_compare_tooltip(
				self,
				_inventory_tooltip(_slot_inventory_item(slot)),
				BuildState.equipped_item_for_slot(gear.slot),
				_slot_inventory_item(slot)
			)
		slot.pressed.connect(func(): _on_inventory_slot_pressed(_slot_inventory_item(slot), slot))
		slot.gui_input.connect(_on_inventory_slot_gui_input.bind(slot))
		GearDrag.bind(slot, _inventory_drag_item.bind(slot), _can_drop_on_backpack.bind(slot), _drop_on_backpack.bind(slot), &"backpack")
	return slot


func _inventory_drag_item(slot: Button) -> GearItem:
	return null if _editing_locked() else _slot_inventory_item(slot)


func _equipped_drag_item(gear_slot: GearItem.SlotType) -> GearItem:
	return null if _editing_locked() else _visible_gear(BuildState.equipped_item_for_slot(gear_slot))


func _can_drop_on_equipment(data: Dictionary, gear_slot: GearItem.SlotType) -> bool:
	var gear: GearItem = data.gear
	if _editing_locked() or gear.slot != gear_slot: return false
	var equipped := BuildState.equipped_item_for_slot(gear_slot)
	if data.origin in [&"forge", &"mirror"]:
		return gear.instance_id == _service_item_id and (equipped == gear or (equipped == null and BuildState.has_inventory_item(gear)))
	if equipped != null and _visible_gear(equipped) == null: return false
	return data.origin == &"backpack" and BuildState.has_inventory_item(gear)


func _drop_on_equipment(data: Dictionary) -> void:
	# Removing the carried item opens room for the previously worn item.
	if BuildState.has_inventory_item(data.gear):
		BuildState.equip_from_inventory(data.gear)


func _can_drop_on_backpack(data: Dictionary, slot: Button) -> bool:
	if _editing_locked(): return false
	var position := int(slot.get_meta("backpack_position", -1))
	if position < 0 or position >= BuildState.backpack_capacity(): return false
	var gear: GearItem = data.gear
	var destination: GearItem = BuildState.backpack_item_at(position)
	if data.origin in [&"forge", &"mirror"]:
		if gear.instance_id != _service_item_id: return false
		if destination == gear: return true
		return destination == null and (BuildState.can_move_backpack_item(gear, position) or BuildState.equipped_item_for_slot(gear.slot) == gear)
	if _visible_gear(gear) == null or (destination != null and _visible_gear(destination) == null): return false
	match data.origin:
		&"backpack": return BuildState.can_move_backpack_item(gear, position)
		&"equipment": return destination == null and BuildState.equipped_item_for_slot(gear.slot) == gear
	return false


func _drop_on_backpack(data: Dictionary, slot: Button) -> void:
	var position := int(slot.get_meta("backpack_position", -1))
	var gear: GearItem = data.gear
	match data.origin:
		&"backpack": BuildState.move_backpack_item(gear, position)
		&"equipment": BuildState.unequip(gear.slot, position)
		&"forge", &"mirror":
			if BuildState.backpack_item_at(position) == gear: return
			if BuildState.has_inventory_item(gear):
				BuildState.move_backpack_item(gear, position)
			else:
				BuildState.unequip(gear.slot, position)


func _on_inventory_slot_pressed(gear: GearItem, source_slot: Control = null) -> void:
	_equip_from_inventory_with_animation(gear, source_slot)


func _on_inventory_slot_gui_input(event: InputEvent, slot: Button) -> void:
	if _is_gear_menu_event(event):
		slot.accept_event()
		_show_inventory_action_menu(_slot_inventory_item(slot), _gear_menu_position(event, slot))


func _is_gear_menu_event(event: InputEvent) -> bool:
	if not event.is_pressed():
		return false
	if event is InputEventMouseButton:
		return event.button_index == MOUSE_BUTTON_RIGHT
	return event is InputEventKey and not event.echo and (event.keycode == KEY_MENU or (event.shift_pressed and event.keycode == KEY_F10))


func _gear_menu_position(event: InputEvent, slot: Control) -> Vector2i:
	if event is InputEventMouseButton:
		return Vector2i(slot.get_global_transform_with_canvas() * event.position)
	return Vector2i(slot.get_global_transform_with_canvas() * Vector2(0.0, slot.size.y))


func _build_inventory_action_menu() -> void:
	_inventory_action_menu = PopupMenu.new()
	_inventory_action_menu.add_item("Equip", ACTION_EQUIP_ID)
	_inventory_action_menu.add_item("Sell", ACTION_SELL_ID)
	_inventory_action_menu.add_item("Destroy", ACTION_DESTROY_ID)
	_inventory_action_menu.id_pressed.connect(_on_inventory_action_selected)
	add_child(_inventory_action_menu)


func _show_inventory_action_menu(gear: GearItem, position := Vector2i(-1, -1)) -> void:
	if gear == null:
		return
	_pending_inventory_action_item = gear
	_inventory_action_menu.set_item_disabled(_inventory_action_menu.get_item_index(ACTION_EQUIP_ID), _editing_locked())
	_inventory_action_menu.set_item_disabled(_inventory_action_menu.get_item_index(ACTION_DESTROY_ID), _editing_locked())
	_inventory_action_menu.set_item_text(_inventory_action_menu.get_item_index(ACTION_SELL_ID), _sell_action_text(gear))
	_inventory_action_menu.set_item_disabled(_inventory_action_menu.get_item_index(ACTION_SELL_ID), not _selling_available() or _editing_locked())
	_update_service_menu_item(_inventory_action_menu, gear)
	_inventory_action_menu.position = Vector2i(get_viewport().get_mouse_position()) if position == Vector2i(-1, -1) else position
	_inventory_action_menu.popup()


func _on_inventory_action_selected(action_id: int) -> void:
	if _editing_locked():
		return
	var gear := _visible_gear(_current_inventory_item(_pending_inventory_action_item))
	_pending_inventory_action_item = null
	if gear == null:
		return
	match action_id:
		ACTION_EQUIP_ID:
			_equip_from_inventory_with_animation(gear, _inventory_button_for_item(gear))
		ACTION_SELL_ID:
			if _selling_available():
				_confirm_sell_inventory_item(gear)
		ACTION_DESTROY_ID:
			_confirm_destroy_inventory_item(gear)
		ACTION_SERVICE_ID:
			_select_service_item(gear)


func _build_equipped_action_menu() -> void:
	_equipped_action_menu = PopupMenu.new()
	_equipped_action_menu.add_item("Unequip", ACTION_UNEQUIP_ID)
	_equipped_action_menu.add_item("Sell", ACTION_SELL_ID)
	_equipped_action_menu.add_item("Destroy", ACTION_DESTROY_ID)
	_equipped_action_menu.id_pressed.connect(_on_equipped_action_selected)
	add_child(_equipped_action_menu)


func _show_equipped_action_menu(gear_slot: GearItem.SlotType, position := Vector2i(-1, -1)) -> void:
	var gear := _visible_gear(BuildState.equipped_item_for_slot(gear_slot))
	if gear == null:
		return
	_pending_equipped_action_item = gear
	_equipped_action_menu.set_item_disabled(_equipped_action_menu.get_item_index(ACTION_DESTROY_ID), _editing_locked())
	_equipped_action_menu.set_item_text(_equipped_action_menu.get_item_index(ACTION_SELL_ID), _sell_action_text(gear))
	_equipped_action_menu.set_item_disabled(_equipped_action_menu.get_item_index(ACTION_UNEQUIP_ID), not _can_unequip_to_inventory())
	_equipped_action_menu.set_item_tooltip(_equipped_action_menu.get_item_index(ACTION_UNEQUIP_ID), "Inventory full -- make space first." if not _can_unequip_to_inventory() else "Move this item to inventory.")
	_equipped_action_menu.set_item_disabled(_equipped_action_menu.get_item_index(ACTION_SELL_ID), not _selling_available() or _editing_locked())
	_update_service_menu_item(_equipped_action_menu, gear)
	_equipped_action_menu.position = Vector2i(get_viewport().get_mouse_position()) if position == Vector2i(-1, -1) else position
	_equipped_action_menu.popup()


func _update_service_menu_item(menu: PopupMenu, gear: GearItem) -> void:
	var index := menu.get_item_index(ACTION_SERVICE_ID)
	if index >= 0:
		menu.remove_item(index)
	if not service_selection_label.is_empty():
		menu.add_item(service_selection_label, ACTION_SERVICE_ID)
		menu.set_item_disabled(menu.get_item_index(ACTION_SERVICE_ID), not _can_select_service_item(gear))


func _can_select_service_item(gear: GearItem) -> bool:
	return gear != null and not gear.instance_id.is_empty() and not _editing_locked() \
		and service_selection_available.is_valid() and service_select.is_valid() \
		and bool(service_selection_available.call(gear.instance_id))


func _select_service_item(gear: GearItem) -> void:
	if _can_select_service_item(gear):
		service_select.call(gear.instance_id)


func _on_equipped_action_selected(action_id: int) -> void:
	var gear := _pending_equipped_action_item
	_pending_equipped_action_item = null
	if _editing_locked():
		return
	if _visible_gear(gear) == null or BuildState.equipped_item_for_slot(gear.slot) != gear:
		return
	match action_id:
		ACTION_UNEQUIP_ID:
			_unequip_to_inventory_with_animation(gear.slot)
		ACTION_SELL_ID:
			if _selling_available():
				_confirm_sell_equipped_item(gear.slot)
		ACTION_DESTROY_ID:
			_confirm_destroy_equipped_item(gear.slot)
		ACTION_SERVICE_ID:
			_select_service_item(gear)


func _build_sell_dialog() -> void:
	_sell_dialog = preload("res://scripts/ui/compact_confirmation.gd").new()
	_sell_dialog.title = "Sell Gear"
	_sell_dialog.dialog_hide_on_ok = false
	_sell_dialog.confirmed.connect(_on_sell_confirmed)
	_sell_dialog.canceled.connect(_clear_pending_sale)
	_sell_dialog.visibility_changed.connect(func():
		if not _sell_dialog.visible: _clear_pending_sale())
	add_child(_sell_dialog)


func _build_destroy_dialog() -> void:
	_destroy_dialog = preload("res://scripts/ui/compact_confirmation.gd").new()
	_destroy_dialog.title = "Destroy Gear"
	_destroy_dialog.confirmed.connect(_on_destroy_confirmed)
	add_child(_destroy_dialog)


func request_sale(item_id: String) -> bool:
	var gear := BuildState.blacksmith_owned_item(item_id)
	if gear == null:
		return false
	var equipped_slot: int = gear.slot if BuildState.equipped_item_for_slot(gear.slot) == gear else -1
	return _offer_sale(gear, equipped_slot)


func _confirm_sell_inventory_item(gear: GearItem) -> void:
	if BuildState.has_inventory_item(gear):
		_offer_sale(gear, -1)


func _confirm_sell_equipped_item(slot: GearItem.SlotType) -> void:
	_offer_sale(BuildState.equipped_item_for_slot(slot), slot)


func _offer_sale(gear: GearItem, equipped_slot: int) -> bool:
	if gear == null or _sell_dialog.visible or _editing_locked() or not _selling_available():
		return false
	_pending_sell_item = gear
	_pending_sell_item_id = gear.instance_id
	_pending_sell_equipped_slot = equipped_slot
	_pending_sell_revision = BuildState.phase7.revision
	_pending_sell_run_id = BuildState.phase7.run_id
	_pending_sell_value = BuildState.sell_value_for(gear)
	var item_name := gear.display_name if equipped_slot == -1 else "equipped " + gear.display_name
	_sell_dialog.dialog_text = "Sell %s for %dg?" % [item_name, _pending_sell_value]
	_sell_dialog.popup_compact()
	return true


func _clear_pending_sale() -> void:
	_pending_sell_item = null
	_pending_sell_item_id = ""
	_pending_sell_equipped_slot = -1
	_pending_sell_revision = -1
	_pending_sell_run_id = ""
	_pending_sell_value = 0


func _confirm_destroy_inventory_item(gear: GearItem) -> void:
	if gear == null:
		return
	_pending_destroy_inventory_item = gear
	_pending_destroy_equipped_slot = -1
	_destroy_dialog.dialog_text = "Destroy %s? This cannot be undone." % gear.display_name
	_destroy_dialog.popup_compact()


func _confirm_destroy_equipped_item(slot: GearItem.SlotType) -> void:
	var gear: GearItem = BuildState.equipped_item_for_slot(slot)
	if gear == null:
		return
	_pending_destroy_inventory_item = null
	_pending_destroy_equipped_slot = slot
	_destroy_dialog.dialog_text = "Destroy equipped %s? This cannot be undone." % gear.display_name
	_destroy_dialog.popup_compact()


func _on_sell_confirmed() -> void:
	var gear := _pending_sell_item
	var item_id := _pending_sell_item_id
	var slot := _pending_sell_equipped_slot
	var revision := _pending_sell_revision
	var run_id := _pending_sell_run_id
	var sale_value := _pending_sell_value
	_clear_pending_sale()
	_sell_dialog.hide()
	if gear == null or _editing_locked() or not _selling_available():
		return
	if gear.instance_id != item_id or revision != BuildState.phase7.revision or run_id != BuildState.phase7.run_id or sale_value != BuildState.sell_value_for(gear):
		return
	var current_gear := _current_inventory_item(gear) if slot == -1 else BuildState.equipped_item_for_slot(slot)
	if current_gear != gear:
		return
	var source := _inventory_button_for_item(gear) as Control if slot == -1 else _equipped_panel_for_slot(slot) as Control
	var source_rect := _global_rect_for(source)
	var sold := false
	if sale_commit.is_valid():
		sold = bool(sale_commit.call(gear))
	elif slot == -1:
		sold = BuildState.sell_inventory_item(gear)
	else:
		sold = BuildState.sell_equipped_item(slot)
	if not sold and sale_commit.is_valid():
		_sell_dialog.dialog_text = "The sale did not complete. Your item was kept.\n" + SaveSystem.last_error
		_sell_dialog.popup_compact.call_deferred()
		return
	if sold:
		var audio_manager := get_node_or_null("/root/AudioManager")
		if audio_manager != null and audio_manager.has_method("play_shop_change_sfx"):
			audio_manager.play_shop_change_sfx()
		await animate_gold_from_rect(source_rect, sale_value)


func _on_destroy_confirmed() -> void:
	if _editing_locked():
		return
	var destroyed := false
	if _pending_destroy_inventory_item != null:
		destroyed = BuildState.destroy_inventory_item(_pending_destroy_inventory_item)
	elif _pending_destroy_equipped_slot != -1:
		destroyed = BuildState.destroy_equipped_item(_pending_destroy_equipped_slot)
	_pending_destroy_inventory_item = null
	_pending_destroy_equipped_slot = -1
	_destroy_dialog.hide()
	if destroyed:
		var audio_manager := get_node_or_null("/root/AudioManager")
		if audio_manager != null and audio_manager.has_method("play_shop_change_sfx"):
			audio_manager.play_shop_change_sfx()


## Equipped slots use a thicker accent-colored border (vs. the neutral
## SLOT_BORDER_COLOR on empty slots and inventory items) so "this is worn"
## reads as visually distinct from "this is in the bag," per the task's
## equipped-vs-inventory clarity requirement -- inventory slots keep the
## plain border via _style_box_button() below.
func _update_slot(slot: Panel, slot_name: String, gear: GearItem) -> void:
	gear = _visible_gear(gear)
	slot.focus_mode = Control.FOCUS_NONE if gear == null else Control.FOCUS_ALL
	var style := CardStyle.make_gear_item_stylebox(gear, gear != null)
	slot.add_theme_stylebox_override("panel", style)
	(slot.get_node("Icon") as TextureRect).texture = GearIcons.icon_for(gear)
	(slot.get_node("SlotTypeBackground") as TextureRect).modulate = Color(1, 1, 1, 0.28 if gear != null else 0.56)

	if gear == null:
		slot.tooltip_text = "%s: Empty" % slot_name
		if slot.get_script() == GearTooltipPanelScript:
			slot.set("tooltip_builder", Callable())
		return
	slot.tooltip_text = _equipped_tooltip(gear)
	if slot.get_script() == GearTooltipPanelScript:
		slot.set("tooltip_builder", func() -> Control:
			return CardStyle.build_gear_tooltip(self, gear)
		)
## Native dragging takes the mouse focus from the slot before button release.
## A click only unequips when the same item is still under the pointer.
func _on_equipped_slot_gui_input(event: InputEvent, gear_slot: GearItem.SlotType) -> void:
	var slot := _equipped_panel_for_slot(gear_slot)
	var equipped := BuildState.equipped_item_for_slot(gear_slot)
	if equipped != null and _visible_gear(equipped) == null: return
	if _is_gear_menu_event(event):
		slot.accept_event()
		_show_equipped_action_menu(gear_slot, _gear_menu_position(event, slot))
	elif event.is_action_pressed("ui_accept") and not event.is_echo():
		slot.accept_event()
		_unequip_to_inventory_with_animation(gear_slot)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var gear := BuildState.equipped_item_for_slot(gear_slot)
		if event.pressed:
			_pressed_equipped_item = gear
		else:
			var selected := _pressed_equipped_item
			_pressed_equipped_item = null
			if gear != null and selected == gear and Rect2(Vector2.ZERO, slot.size).has_point(event.position):
				_unequip_to_inventory_with_animation(gear_slot)


func _can_unequip_to_inventory() -> bool:
	return not _editing_locked() and BuildState.first_free_backpack_position() >= 0


func _unequip_to_inventory(gear_slot: GearItem.SlotType) -> void:
	if _can_unequip_to_inventory() and _visible_gear(BuildState.equipped_item_for_slot(gear_slot)) != null:
		BuildState.unequip(gear_slot)


func animate_gain_from_source(gear: GearItem, source: Control) -> void:
	await animate_gain_from_rect(gear,_global_rect_for(source))

func animate_gain_from_rect(gear: GearItem, source_rect: Rect2) -> void:
	if gear == null: return
	await get_tree().process_frame
	var owned := _current_inventory_item(gear)
	if owned == null:
		var equipped: GearItem = BuildState.equipped_item_for_slot(gear.slot)
		if equipped != null and (equipped == gear or (gear.instance_id != "" and equipped.instance_id == gear.instance_id)): owned = equipped
	if owned == null: return
	var destination := _destination_control_for_item(owned)
	# A closed shared drawer has offscreen content; fly to its visible toggle.
	var layer := get_parent()
	while layer != null and not layer.has_method("notify_gear_reward"): layer = layer.get_parent()
	if layer != null and (not layer.inventory.is_open or destination == null): destination = layer.inventory_button
	if CombatEffectIcons.reduced_motion: return
	var flight := _play_gear_motion(owned,source_rect,_global_rect_for(destination))
	_pulse_slot(destination)
	if is_instance_valid(flight): await flight.tree_exited


func animate_gold_from_source(source: Control, amount: int) -> void:
	await animate_gold_from_rect(_global_rect_for(source), amount)


func animate_gold_from_rect(source_rect: Rect2, amount: int, wait_for_completion: bool = false) -> void:
	if amount <= 0:
		return
	await get_tree().process_frame
	var played := _play_gold_motion(source_rect, _global_rect_for(_gold_icon), amount, "+")
	_pulse_slot(_gold_badge)
	if wait_for_completion and played:
		await get_tree().create_timer(GOLD_GHOST_DURATION_SEC).timeout
		await get_tree().create_timer(GOLD_REWARD_SETTLE_SEC).timeout


func animate_gold_to_rect(destination_rect: Rect2, amount: int, wait_for_completion: bool = false) -> void:
	if amount <= 0:
		return
	await get_tree().process_frame
	var played := _play_gold_motion(_global_rect_for(_gold_icon), destination_rect, amount, "-")
	_pulse_slot(_gold_badge)
	if wait_for_completion and played:
		await get_tree().create_timer(GOLD_GHOST_DURATION_SEC).timeout


func _equip_from_inventory_with_animation(gear: GearItem, source_slot: Control = null) -> void:
	if _editing_locked() or _visible_gear(gear) == null or not BuildState.has_inventory_item(gear):
		return
	var replaced: GearItem = BuildState.equipped_item_for_slot(gear.slot)
	if replaced != null and _visible_gear(replaced) == null:
		return
	var target_slot := _equipped_panel_for_slot(gear.slot)
	var source_rect := _global_rect_for(source_slot if source_slot != null else _inventory_button_for_item(gear))
	var target_rect := _global_rect_for(target_slot)
	var replaced_source_rect := target_rect
	if not BuildState.equip_from_inventory(gear):
		return
	await get_tree().process_frame
	_play_gear_motion(gear, source_rect, _global_rect_for(target_slot))
	_pulse_slot(target_slot)
	if replaced != null and replaced != gear:
		var replaced_destination := _inventory_button_for_item(replaced)
		_play_gear_motion(replaced, replaced_source_rect, _global_rect_for(replaced_destination))
		_pulse_slot(replaced_destination)


func _unequip_to_inventory_with_animation(gear_slot: GearItem.SlotType) -> void:
	if not _can_unequip_to_inventory():
		return
	var gear: GearItem = BuildState.equipped_item_for_slot(gear_slot)
	if _visible_gear(gear) == null:
		return
	var source_slot := _equipped_panel_for_slot(gear_slot)
	var source_rect := _global_rect_for(source_slot)
	BuildState.unequip(gear_slot)
	await get_tree().process_frame
	var destination_slot := _inventory_button_for_item(gear)
	_play_gear_motion(gear, source_rect, _global_rect_for(destination_slot))
	_pulse_slot(destination_slot)


func _inventory_button_for_item(gear: GearItem) -> Button:
	var owned := _visible_gear(_current_inventory_item(gear))
	if owned == null: return null
	var position: int = BuildState.backpack_position_of(owned)
	if position < 0 or position >= _inventory_grid.get_child_count(): return null
	return _inventory_grid.get_child(position) as Button


func _destination_control_for_item(gear: GearItem) -> Control:
	var inventory_button := _inventory_button_for_item(gear)
	if inventory_button != null:
		return inventory_button
	if BuildState.equipped_item_for_slot(gear.slot) == gear:
		return _equipped_panel_for_slot(gear.slot)
	return null


func _equipped_panel_for_slot(gear_slot: GearItem.SlotType) -> Panel:
	match gear_slot:
		GearItem.SlotType.WEAPON:
			return _weapon_slot
		GearItem.SlotType.HELM:
			return _helm_slot
		GearItem.SlotType.ARMOR:
			return _armor_slot
		GearItem.SlotType.TRINKET:
			return _trinket_slot
		GearItem.SlotType.CHARM:
			return _charm_slot
		GearItem.SlotType.LEGS:
			return _legs_slot
		GearItem.SlotType.HANDS:
			return _hands_slot
	return null


func _global_rect_for(node: Control) -> Rect2:
	if node == null or not node.is_inside_tree():
		return Rect2()
	return node.get_global_rect()


func _play_gear_motion(gear: GearItem, from_rect: Rect2, to_rect: Rect2) -> Control:
	if CombatEffectIcons.reduced_motion or gear == null or from_rect.size == Vector2.ZERO or to_rect.size == Vector2.ZERO:
		return null
	var ghost := Button.new()
	ghost.name = "GearItemFlight"
	ghost.set_meta("from_rect",from_rect)
	ghost.set_meta("to_rect",to_rect)
	ghost.set_meta("item_id",gear.instance_id)
	ghost.text = ""
	ghost.disabled = true
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.custom_minimum_size = from_rect.size
	ghost.size = from_rect.size
	ghost.modulate = Color(1, 1, 1, 0.72)
	ghost.z_index = 200
	ghost.top_level = true
	_style_box_button(ghost, gear)
	CardStyle.build_gear_box_content(ghost, gear)
	var game = get_tree().root.get_node_or_null("GameRoot")
	if game != null:
		game.add_child(ghost)
		ghost.z_index = 2000
	else: add_child(ghost)
	ghost.global_position = from_rect.position

	var flight_screen = game._current_screen if game != null else null
	var end_scale := minf(0.9,0.9*minf(to_rect.size.x/from_rect.size.x,to_rect.size.y/from_rect.size.y))
	var end_position := to_rect.get_center()-from_rect.size*end_scale*0.5
	var midpoint := (from_rect.position + end_position) * 0.5 + Vector2(0, -GEAR_GHOST_ARC_HEIGHT)
	var motion := func(t: float) -> void:
		if not is_instance_valid(ghost): return
		if is_instance_valid(game) and game._current_screen != flight_screen:
			ghost.queue_free()
			return
		var u := 1.0-t
		ghost.global_position = u*u*from_rect.position + 2.0*u*t*midpoint + t*t*end_position
	var tween := ghost.create_tween()
	ghost.set_meta("gear_flight_tween",tween)
	tween.set_parallel(true)
	tween.tween_method(motion, 0.0, 1.0, GEAR_GHOST_DURATION_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ghost, "scale", Vector2.ONE*end_scale, GEAR_GHOST_DURATION_SEC).from(Vector2.ONE)
	tween.tween_property(ghost, "modulate:a", 0.0, GEAR_GHOST_DURATION_SEC).from(0.72).set_delay(GEAR_GHOST_DURATION_SEC * 0.55)
	tween.set_parallel(false)
	tween.tween_callback(func() -> void:
		if is_instance_valid(ghost):
			ghost.queue_free()
	)
	return ghost


func _play_gold_motion(from_rect: Rect2, to_rect: Rect2, amount: int, sign: String = "+") -> bool:
	if from_rect.size == Vector2.ZERO or to_rect.size == Vector2.ZERO:
		return false
	var ghost := HBoxContainer.new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.modulate = Color(1, 1, 1, 0.86)
	ghost.z_index = 220
	ghost.top_level = true
	ghost.add_theme_constant_override("separation", 4)
	ghost.add_child(CardStyle.make_pixel_icon(GOLD_ICON, Vector2(20, 20)))
	var label := Label.new()
	label.text = "%s%dg" % [sign, amount]
	label.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	label.add_theme_color_override("font_outline_color", UIColors.TEXT_OUTLINE)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_font_size_override("font_size", 18)
	ghost.add_child(label)
	add_child(ghost)
	ghost.global_position = from_rect.get_center() - Vector2(18, 12)

	var target := to_rect.get_center() - Vector2(18, 12)
	var midpoint := (ghost.global_position + target) * 0.5 + Vector2(0, -GOLD_GHOST_ARC_HEIGHT)
	var start := ghost.global_position
	var motion := func(t: float) -> void:
		if is_instance_valid(ghost):
			ghost.global_position = _quadratic_bezier(start, midpoint, target, t)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_method(motion, 0.0, 1.0, GOLD_GHOST_DURATION_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ghost, "scale", Vector2(0.85, 0.85), GOLD_GHOST_DURATION_SEC).from(Vector2(1.12, 1.12))
	tween.tween_property(ghost, "modulate:a", 0.0, GOLD_GHOST_DURATION_SEC).from(0.86).set_delay(GOLD_GHOST_DURATION_SEC * 0.58)
	tween.set_parallel(false)
	tween.tween_callback(func() -> void:
		if is_instance_valid(ghost):
			ghost.queue_free()
	)
	return true


func _pulse_slot(slot: Control) -> void:
	if slot == null or not slot.is_inside_tree():
		return
	var original_modulate := slot.modulate
	slot.modulate = UIColors.FEEDBACK_REWARD_PULSE
	var tween := create_tween()
	tween.tween_property(slot, "modulate", original_modulate, GEAR_LANDING_PULSE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _quadratic_bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var ab := a.lerp(b, t)
	var bc := b.lerp(c, t)
	return ab.lerp(bc, t)


func _style_box_button(button: Button, gear: GearItem) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, CardStyle.make_gear_item_stylebox(gear, false, state))


func _inventory_tooltip(gear: GearItem) -> String:
	return _gear_tooltip(gear)


func _equipped_tooltip(gear: GearItem) -> String:
	return _gear_tooltip(gear)


func _gear_tooltip(gear: GearItem) -> String:
	return "\n".join(CardStyle.gear_tooltip_lines(gear))


func _sell_action_text(gear: GearItem) -> String:
	return "Sell for %dg" % BuildState.sell_value_for(gear) if BuildState.shop_round_pending else "Sell"


func _build_potion_belt(content: VBoxContainer) -> void:
	var heading := Label.new()
	heading.name = "PotionBeltHeading"
	heading.text = "Potion Belt"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", SECTION_LABEL_FONT_SIZE)
	content.add_child(heading)
	_potion_belt = HBoxContainer.new()
	_potion_belt.name = "TownPotionBelt"
	_potion_belt.alignment = BoxContainer.ALIGNMENT_CENTER
	_potion_belt.add_theme_constant_override("separation", 8)
	content.add_child(_potion_belt)
	_potion_use_menu = PopupMenu.new()
	_potion_use_menu.name = "PotionUseMenu"
	_potion_use_menu.id_pressed.connect(_on_potion_use_action)
	add_child(_potion_use_menu)
	_potion_sell_dialog = preload("res://scripts/ui/compact_confirmation.gd").new()
	_potion_sell_dialog.title = "Sell Potion"
	_potion_sell_dialog.confirmed.connect(_confirm_potion_sale)
	_potion_sell_dialog.canceled.connect(func(): _pending_potion_id = "")
	add_child(_potion_sell_dialog)

func _can_sell_potion() -> bool:
	return not _editing_locked() and potion_sale_available.is_valid() and bool(potion_sale_available.call())

func _can_prepare_potions() -> bool:
	return not _combat_interaction_locked and potion_use_available.is_valid() and bool(potion_use_available.call()) and (not external_modal_guard.is_valid() or not bool(external_modal_guard.call()))


func _close_potion_use_menu() -> void:
	_potion_menu_id = ""
	if _potion_use_menu != null: _potion_use_menu.hide()


func _show_potion_use_menu(id: String) -> void:
	_potion_menu_id = id
	_potion_use_menu.clear()
	_potion_use_menu.add_item("Use", USE_POTION_ACTION)
	_potion_use_menu.add_item("Sell", SELL_POTION_ACTION)
	_potion_use_menu.add_item("Destroy", DESTROY_POTION_ACTION)
	_potion_use_menu.set_item_disabled(0, not _can_prepare_potions())
	_potion_use_menu.set_item_disabled(1, not _can_sell_potion())
	_potion_use_menu.set_item_disabled(2, _editing_locked() or not BuildState.can_visit_town())
	_potion_use_menu.reset_size()
	_potion_use_menu.position = Vector2i(get_viewport().get_mouse_position())
	_potion_use_menu.popup()


func _on_potion_use_action(action: int) -> void:
	var id := _potion_menu_id
	_close_potion_use_menu()
	if id.is_empty(): return
	if action == USE_POTION_ACTION and _can_prepare_potions() and potion_use_commit.is_valid():
		potion_use_commit.call(id)
	elif action == SELL_POTION_ACTION and _can_sell_potion():
		_offer_potion_sale(id)
	elif action == DESTROY_POTION_ACTION and not _editing_locked() and BuildState.can_visit_town():
		_offer_potion_sale(id, true)

func refresh_potion_belt() -> void:
	if _potion_belt == null: return
	_close_potion_use_menu()
	for child in _potion_belt.get_children():
		_potion_belt.remove_child(child)
		child.queue_free()
	for index in 3:
		var slot: Button
		var locked: bool = index >= BuildState.potion_capacity()
		if index < BuildState.carried_potions.size():
			var potion: Dictionary = BuildState.carried_potions[index]
			slot = preload("res://scripts/ui/potion_card.gd").make_card(potion.id, potion.rarity)
			slot.tooltip_text += "\nRight-click for potion actions"
			slot.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
					slot.accept_event()
					_show_potion_use_menu(potion.instance_id))
			slot.pressed.connect(func(): _show_potion_use_menu(potion.instance_id))
			slot.disabled = _combat_interaction_locked
		else:
			slot = Button.new()
			_style_empty_inventory_slot(slot)
			slot.disabled = true
			slot.tooltip_text = "Locked potion slot. Buy Demonhide Sash, then Belt of the Giants at Potions & Curios" if locked else "Empty potion slot. Buy potions at Potions & Curios"
		slot.name = "PotionBeltSlot%d" % index
		slot.custom_minimum_size = Vector2(44, 44)
		slot.set_meta("capacity_locked", locked)
		_potion_belt.add_child(slot)
		if locked: _add_capacity_lock(slot)

func _offer_potion_sale(id: String, destroy: bool = false) -> void:
	if not destroy and not _can_sell_potion(): return
	for potion in BuildState.carried_potions:
		if potion.instance_id != id: continue
		_pending_potion_id = id
		_pending_potion_revision = BuildState.phase7.revision
		_pending_potion_destroy = destroy
		_potion_sell_dialog.title = "Destroy Potion" if destroy else "Sell Potion"
		var name_text: String = BuildState.POTION_CATALOG.ENTRIES[potion.id].name
		_potion_sell_dialog.dialog_text = "Destroy %s?" % name_text if destroy else "Sell %s for %dg?" % [name_text, BuildState.potion_sell_value(potion)]
		_potion_sell_dialog.popup_compact()
		return

func _confirm_potion_sale() -> void:
	if _pending_potion_id == "": return
	var destroy := _pending_potion_destroy
	if destroy and (_editing_locked() or not BuildState.can_visit_town()): return
	if not destroy and (not _can_sell_potion() or not potion_sale_commit.is_valid()): return
	var id := _pending_potion_id
	_pending_potion_id = ""
	var committed: bool = BuildState.town_potion_transaction("destroy", id, _pending_potion_revision) if destroy else potion_sale_commit.call(id, _pending_potion_revision)
	if not committed:
		_potion_sell_dialog.dialog_text = "The potion was kept. " + SaveSystem.last_error
		_potion_sell_dialog.popup_compact.call_deferred()
	else:
		_potion_sell_dialog.hide()
