extends Control

const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
const TAVERN_CONTRACT_PREVIEW = preload("res://scenes/town/tavern_contract_preview.gd")
const LIGHTNING_OVERLAY = preload("res://scripts/ui/title_lightning_flash_overlay.gd")
const TOWN_THUNDER_SOUND := "res://assets/audio/fx/thunder.mp3"
const LOCATION_AUDIO_FADE := 0.6
const LOCATION_AUDIO := {
	"ShopBell": ["res://assets/audio/fx/bell_enter.mp3", AudioManager.EFFECTS_BUS, -12.0, false],
	"AlchemistMusic": ["res://assets/audio/music/alchemist.mp3", AudioManager.MUSIC_BUS, -8.0, true],
	"PotionBubbles": ["res://assets/audio/fx/potion_bubble.mp3", AudioManager.EFFECTS_BUS, -24.0, true],
	"CathedralMusic": ["res://assets/audio/music/church.mp3", AudioManager.MUSIC_BUS, -11.0, true],
	"RitualBurn": ["res://assets/audio/fx/burn.mp3", AudioManager.EFFECTS_BUS, -12.0, false],
}
const SAVE_QUEUE = preload("res://scripts/systems/town_build_save_queue.gd")
const FORGE_PANEL = preload("res://scripts/ui/forge_panel.gd")
const MOUNTAIN_ROAD_MAP = preload("res://scripts/ui/mountain_road_preview.gd")
const TOWN_DESTINATION_MAP := preload("res://scenes/town/town_destination_map.gd")
const LOCATION_ZOOM_SEC := 0.65
const INTRO_SIGN_UV := Vector2(0.835, 0.722)
const INTRO_SIGN_SCREEN := Vector2(0.665, 0.45)
const INTRO_ZOOM_SCALE := 2.15
const INTRO_ZOOM_SEC := 0.85
const TAVERN_DOOR_UV := Vector2(0.609, 0.661)
const RETURN_ZOOM_AT_CROSSFADE_END := 0.72
var _town_map: TOWN_DESTINATION_MAP
var _road_preview: MOUNTAIN_ROAD_MAP
var _confirmed_road_anchor: Variant = null
var _road_zoom := 0.0
## Full-screen town activities. Gameplay changes use existing state/persistence APIs.
signal dojo_training_pressed
signal depart_pressed
signal title_pressed
signal abandon_pressed
const DOJO_STORIES := [
	"You enter a humble abode filled with battle worn weapons and blood stained armor. The soft bamboo mat bounces beneath your feet.",
	"Before you sits an ancient man. He sits so still you are not 100% sure he is not a statue.",
	"Greetings, I am Master Senzo Tanaka. I have made quite the living training feckless adventurers who seek the mountains riches. What brings you into my humble abode?",
]
const DOJO_RETURN_GREETING := "Welcome back. How may I assist you?"

const DESTINATIONS := ["Tavern", "Shop", "Blacksmith", "Alchemist", "Cathedral", "Weapon Master", "Road"]
## Display names are separate from the stable navigation/save keys.
const DESTINATION_NAMES := {
	"Tavern": "The Noob Inn",
	"Shop": "The Pwn Shop",
	"Blacksmith": "The Forge",
	"Alchemist": "Potions & Curios",
	"Cathedral": "St. Critopher's Cathedral",
	"Weapon Master": "The Dojo",
	"Road": "Ascend the Peak",
}
const DESTINATION_ART := {
	"Shop": "res://assets/backgrounds/Shop_Background.jpg",
	"Blacksmith": "res://assets/backgrounds/blacksmith_backgroud.jpg",
	"Alchemist": "res://assets/backgrounds/alchemist_background.jpg",
	"Cathedral": "res://assets/backgrounds/Catherdral_background.jpg",
	"Weapon Master": "res://assets/backgrounds/weapon_master_background.jpg",
}
static var _destination_art_cache: Dictionary = {}
var shared_drawers
var _fixed_inventory_space: Control
var _footer_inventory_space: Control
var destination := ""
var _body: VBoxContainer
var _status: Label
var _title: Label
var _back: Button

const CONTRACT_CARD := preload("res://scripts/ui/contract_offer_card.gd")
const GEAR_SCENE := preload("res://scenes/combat/gear_panel.tscn")
const STATS_SCENE := preload("res://scenes/combat/character_stats_panel.tscn")
const TAVERN_CONTENT := preload("res://scenes/combat/map_overlay.gd")
const STORY_SCENE := preload("res://scenes/combat/story_overlay.tscn")
const TALENTS_SCENE := preload("res://scenes/combat/talent_overlay.tscn")
var _navigation_busy := false
var _transition_target := ""
var _transition_committed := false
var _activity_tween: Tween
var _background_blend: TextureRect
var _return_destination_focus := ""
var _introduction: Control
var _introduction_fading := false
var _introduction_tween: Tween
var _introduction_zoom := 0.0
var _tavern_entering := false
var _contract_map: Control
var _contract_preview_tween: Tween
var _preview_offer_id := ""
var _ghit_story: Control
var _ghit_pitch := false
var _ghit_fading := false
var _ghit_tween: Tween
const GHIT_BACKGROUND := preload("res://assets/backgrounds/Ghit_Gud_Background.jpg")
var _tavern_story: Control
var _background: TextureRect
var _town_lightning: LIGHTNING_OVERLAY
var _town_thunder: AudioStreamPlayer
var _location_audio_players: Dictionary[String, AudioStreamPlayer] = {}
var _location_ambience: Array[AudioStreamPlayer] = []
var _location_audio_fade: Tween
var _main_panel: PanelContainer
var _main_scroll: ScrollContainer
var _shop_reveal
var _shop_reveal_key := ""
var _potion_reveal_pending := false
var _potion_reveal_cards: Array = []
const POTION_REVEAL_TIERS: Array[int] = [GearItem.Tier.BASIC, GearItem.Tier.MASTER, GearItem.Tier.EPIC, GearItem.Tier.LEGENDARY]
const POTION_CARD := preload("res://scripts/ui/potion_card.gd")
var _shop_cards: Array = []
var _shop_skip: Button
var _shop_stage: Control
const ALCHEMIST_STORIES := ["The acrid smell hits your senses almost knocking you to the ground. Before you are an assortment of glowing jars and ancient relics.", "An ancient wizard stands before you. His billowing robes and stained and singed. He barely even acknowledges you as you enter.", "Speak quickly. I am not one for idle chit chat & I do not have all day."]
const BLACKSMITH_STORIES := ["The ringing of the dwarf's hammer deafening. Sparks and magical energies dance across the room with each strike.", "The dwarf after noticing your presence plunges the blade into a bucket of oil. The glowing blade sings and hisses. He tosses his hammer to the side, wipes his hands, and looks at you. From your vantage you can make out three letters craved into the head of the massive forging hammer… B.A.N.", "Greetings boy, I am Min Max. What brings you into my shop in the dark of night?"]
var _blacksmith_story: Control
var _blacksmith_story_transitioning := false
var _forge_panel: FORGE_PANEL
const GEAR_DRAG = preload("res://scripts/ui/gear_drag.gd")
const CATHEDRAL_OFFERING = preload("res://scripts/ui/cathedral_offering_panel.gd")
const CATHEDRAL_STORIES := [
	"The small church has familiar imagery. It seems like a perfect place for quiet reflection.",
	"On the altar you see the traditional effects. The candles lit around the brazier welcome weary pilgrims to pray to Arengesus for fortune, but you know that the gods are fickle and everything comes at a price.",
]
var _cathedral_panel: CATHEDRAL_OFFERING
var _cathedral_story: Control
var _cathedral_story_transitioning := false
var _alchemist_story: Control
var _alchemist_story_transitioning := false
var _alchemist_visit_opened := false
var _shop_story: Control
var _shop_story_transitioning := false
var _shop_visit_opened := false
const SHOP_STORIES := [
	"Gleaming armor and ornate blades sparkle and dance in the light. Some of the items in here must cost a fortune.",
	"Welcome my friend. Please tell me what McSwindle can help you with. We have all manner of items for any adventurer… on any budget."
]
var _shop_reroll: Button
var _potion_reroll: Button
var _shop_sell: VBoxContainer
var _shop_potions: PanelContainer
var _shop_gap: Control
var _gear_scroll: ScrollContainer
var _gear_panel: Control
var _stats_drawer: PanelContainer
var _stats_button: Button
var _talents_button: Control
var _inventory_button: Button
var _inventory_drawer: Control
var _inventory_open := false:
	get:
		return shared_drawers.inventory.is_open if shared_drawers != null else _inventory_open
var _inventory_tween: Tween
var _drawer_order: Array[Control] = []
var _abandon_dialog: ConfirmationDialog
var initial_destination := ""
var arriving_from_peak := false
var resume_dojo_first_visit := false
var dojo_returning := false
var _dojo_confirmation: ConfirmationDialog
var _dojo_story: Control
var _dojo_story_transitioning := false
var _dojo_respec_button: Button
var _talents: Control
var _retry_save: Button
var _leaving := false
var _save_dirty := false
var _transaction_busy := false
var _save_queue
var _exit_busy := false
var _title_save_committed := false
var _stats_open := false:
	get:
		return shared_drawers.character.is_open if shared_drawers != null else _stats_open
var _drawer_tween: Tween
var _layout_row: HBoxContainer
var _content_margin: MarginContainer
const FORGE_ANVIL_SOUND := "res://assets/audio/fx/forge_magic_anvil_hit.wav"
const FORGE_ANVIL_FIRST_DELAY := 3.0
const FORGE_ANVIL_PERIOD := 12.0
const FORGE_ANVIL_HIT_SPACING := 0.26
var _forge_anvil_players: Array[AudioStreamPlayer] = []
var _forge_anvil_cadence: Tween
var _forge_imbue_player: AudioStreamPlayer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://assets/ui_theme.tres")
	_background = TextureRect.new()
	_background.texture = preload("res://assets/backgrounds/Ponesville.jpg")
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	_town_lightning = LIGHTNING_OVERLAY.new()
	_town_lightning.name = "TownLightningFlashOverlay"
	_town_lightning.localized_flash_uv = Vector2(0.667, 0.132)
	_town_lightning.bind_background(_background)
	_town_lightning.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_town_thunder = AudioStreamPlayer.new()
	_town_thunder.name = "TownThunder"
	_town_thunder.bus = AudioManager.EFFECTS_BUS
	_town_thunder.volume_db = -14.0
	var thunder_source := ProjectSettings.globalize_path(TOWN_THUNDER_SOUND)
	if FileAccess.file_exists(thunder_source):
		_town_thunder.stream = AudioStreamMP3.load_from_file(thunder_source)
	if _town_thunder.stream == null and ResourceLoader.exists(TOWN_THUNDER_SOUND):
		_town_thunder.stream = load(TOWN_THUNDER_SOUND) as AudioStream
	if _town_thunder.stream != null:
		_town_lightning.minimum_burst_interval = _town_thunder.stream.get_length()
		_town_lightning.burst_started.connect(_town_thunder.play)
	_town_lightning.add_child(_town_thunder)
	add_child(_town_lightning)
	_background_blend = TextureRect.new()
	_background_blend.name = "DestinationBackgroundBlend"
	_background_blend.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_blend.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background_blend.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background_blend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_blend.hide()
	add_child(_background_blend)

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.025, 0.02, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_content_margin = MarginContainer.new()
	_content_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]: _content_margin.add_theme_constant_override("margin_" + side, 20)
	add_child(_content_margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_content_margin.add_child(outer)
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 52
	outer.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"PanelHeader"
	_title.add_theme_font_size_override("font_size", 40)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_layout_row = HBoxContainer.new()
	_layout_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout_row.add_theme_constant_override("separation", 16)
	outer.add_child(_layout_row)
	_main_panel = PanelContainer.new()
	_main_panel.add_theme_stylebox_override("panel", CardStyle.make_stylebox(14))
	_main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout_row.add_child(_main_panel)
	_main_scroll = ScrollContainer.new()
	_main_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_main_scroll.follow_focus = true
	_main_panel.add_child(_main_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	_main_scroll.add_child(_body)
	_body.minimum_size_changed.connect(_fit_shop_panel)
	_body.minimum_size_changed.connect(_fit_dojo_panel)
	_body.minimum_size_changed.connect(_fit_forge_panel)
	_shop_stage = Control.new()
	_shop_stage.name = "ShopStage"
	_shop_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shop_stage)
	_shop_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_stage.hide()
	if shared_drawers != null:
		_gear_scroll = shared_drawers.inventory_scroll
		_gear_panel = shared_drawers.gear_panel
		_fixed_inventory_space = Control.new()
		_fixed_inventory_space.custom_minimum_size.x = 426
		_fixed_inventory_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layout_row.add_child(_fixed_inventory_space)
	else:
		_gear_scroll = ScrollContainer.new()
		_gear_scroll.name = "LocationInventory"
		_gear_scroll.custom_minimum_size.x = 350
		_gear_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_gear_scroll.follow_focus = true
		_layout_row.add_child(_gear_scroll)
		_gear_panel = GEAR_SCENE.instantiate()
		_gear_panel.town_layout = true
		_gear_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_gear_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_gear_scroll.add_child(_gear_panel)
	var footer := HBoxContainer.new()
	outer.add_child(footer)
	var footer_space := Control.new()
	footer_space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_space)
	_back = _button("Leave", _go_back, footer)
	_back.name = "TownBack"
	_back.size_flags_horizontal = Control.SIZE_SHRINK_END
	_back.custom_minimum_size = Vector2.ZERO
	_back.clip_text = false
	if shared_drawers != null:
		_footer_inventory_space = Control.new()
		_footer_inventory_space.custom_minimum_size.x = 426
		_footer_inventory_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_child(_footer_inventory_space)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 18)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	outer.add_child(_status)
	_retry_save = _button("Retry save", _retry_pending_save, outer)
	_retry_save.name = "TownRetrySave"
	_retry_save.hide()
	if shared_drawers != null:
		_stats_drawer = shared_drawers.character
		_inventory_drawer = shared_drawers.inventory
		_stats_button = shared_drawers.stats_button
		_inventory_button = shared_drawers.inventory_button
	else:
		_build_stats_drawer()
		_build_inventory_drawer()
		_build_edge_toggles()
	_build_abandon_dialog()
	_build_tavern_story()
	_talents = TALENTS_SCENE.instantiate()
	_talents.z_index = 40
	add_child(_talents)
	_talents.closed.connect(_on_talents_closed)
	_talents.visibility_changed.connect(_on_talents_visibility_changed)
	_save_queue = SAVE_QUEUE.new()
	_save_queue.state = BuildState
	_save_queue.changed.connect(_on_save_queue_changed)
	add_child(_save_queue)
	BuildState.build_changed.connect(_on_build_changed)
	resized.connect(_layout_activity)
	_build_ghit_story()
	_build_dojo_story()
	_build_shop_story()
	_build_alchemist_story()
	_build_blacksmith_story()
	_build_cathedral_story()
	_town_map = TOWN_DESTINATION_MAP.new()
	_town_map.name = "TownDestinationMap"
	add_child(_town_map)
	_town_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_town_map.configure(DESTINATIONS, DESTINATION_NAMES)
	_town_map.destination_pressed.connect(navigate_destination)
	show_destination("Tavern" if BuildState.ghit_introduction_pending else initial_destination)
	if arriving_from_peak and not CombatEffectIcons.reduced_motion:
		_navigation_busy = true
		_set_activity_opacity(0.0)
		_set_road_zoom(1.0)
	_build_introduction()

func _build_stats_drawer() -> void:
	_stats_drawer = PanelContainer.new()
	_stats_drawer.name = "TownStatsDrawer"
	_stats_drawer.add_theme_stylebox_override("panel", CardStyle.make_stylebox(12))
	add_child(_stats_drawer)
	var column := VBoxContainer.new()
	_stats_drawer.add_child(column)
	var stats := STATS_SCENE.instantiate()
	stats.show_adventure_lives = true
	stats.flat_content = true
	stats.body_font_size = 18
	stats.section_font_size = 22
	stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(stats)
	_stats_drawer.hide()

func _layout_activity() -> void:
	if _stats_drawer == null: return
	if shared_drawers == null:
		_stats_drawer.size = Vector2(minf(350, size.x * 0.42), maxf(180, size.y - 104))
		if _drawer_tween == null or not _drawer_tween.is_running():
			_stats_drawer.position = Vector2(32, 88)
		if _inventory_drawer != null:
			_inventory_drawer.size = Vector2(minf(398, size.x * 0.44), maxf(180, size.y - 104))
			if _inventory_tween == null or not _inventory_tween.is_running():
				_inventory_drawer.position = Vector2(size.x - _inventory_drawer.size.x - 32, 88)
	var compact_contract: bool = destination == "Tavern" and BuildState.phase7.tutorial_completed
	var compact: bool = compact_contract or destination in ["Blacksmith", "Cathedral", "Shop", "Alchemist", "Weapon Master"]
	_layout_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_main_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if compact else Control.SIZE_EXPAND_FILL
	_main_panel.custom_minimum_size.x = minf(420, size.x - 40) if compact else 0
	if compact_contract:
		_main_panel.custom_minimum_size.x = _body.get_combined_minimum_size().x + _main_panel.get_theme_stylebox("panel").get_minimum_size().x
	if destination in ["Shop", "Alchemist"]: _main_panel.custom_minimum_size.x = 3 * 112 + 2 * 14 + _main_panel.get_theme_stylebox("panel").get_minimum_size().x
	_main_panel.size_flags_vertical = Control.SIZE_SHRINK_END if destination in ["Weapon Master", "Shop"] else (Control.SIZE_SHRINK_CENTER if compact else Control.SIZE_FILL)
	if destination in ["Blacksmith", "Cathedral"]:
		_fit_forge_panel()
	elif destination in ["Shop", "Alchemist"]:
		_fit_shop_panel.call_deferred()
	elif destination == "Weapon Master":
		_fit_dojo_panel.call_deferred()
	elif compact_contract:
		_main_panel.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y + _main_panel.get_theme_stylebox("panel").get_minimum_size().y, maxf(200, size.y - 190))
	else:
		_main_panel.custom_minimum_size.y = 0

func _fit_shop_panel() -> void:
	if destination not in ["Shop", "Alchemist"] or _body == null: return
	var padding := _main_panel.get_theme_stylebox("panel").get_minimum_size().y
	_main_panel.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y + padding, maxf(200, size.y - 190))
	if destination in ["Shop", "Alchemist"]:
		_main_panel.custom_minimum_size.y = _body.get_combined_minimum_size().y + padding
		_main_panel.size = _main_panel.custom_minimum_size
		var bottom: float = size.y * 0.55 + _main_panel.size.y * 0.5 if destination == "Alchemist" else size.y - 112.0
		_main_panel.position = Vector2((size.x - _main_panel.size.x) * 0.5, bottom - _main_panel.size.y)
		if is_instance_valid(_shop_reroll):
			_shop_reroll.size = Vector2(88, 66)
			_shop_reroll.position = Vector2(_main_panel.position.x - 108, bottom - 66)
		if is_instance_valid(_potion_reroll) and is_instance_valid(_shop_potions):
			var potion_width := _shop_potions.get_combined_minimum_size().x
			_potion_reroll.size = Vector2(88, 66)
			_potion_reroll.position = Vector2((size.x - potion_width) * 0.5 - 108, bottom - 66)
		if is_instance_valid(_shop_skip):
			_shop_skip.size = _shop_skip.get_combined_minimum_size()
			_shop_skip.position = Vector2((size.x - _shop_skip.size.x) * 0.5, bottom + 8)
		if is_instance_valid(_shop_sell):
			_shop_sell.size = _shop_sell.get_combined_minimum_size()
			_shop_sell.position = Vector2(_main_panel.position.x + _main_panel.size.x + 20, bottom - _shop_sell.size.y)


func _toggle_stats() -> void:
	if shared_drawers != null:
		shared_drawers.toggle_character()
		return
	if _required_story_pending(): return
	if _drawer_tween != null: _drawer_tween.kill()
	_stats_open = not _stats_open
	_stats_button.text = "<" if _stats_open else ">"
	if _stats_open:
		if not _stats_drawer.visible:
			_stats_drawer.position.x = -_stats_drawer.size.x
		_stats_drawer.show()
		_drawer_order.append(_stats_drawer)
	else:
		_drawer_order.erase(_stats_drawer)
		_stats_button.grab_focus()
	_drawer_tween = UI_MOTION.tween(self)
	_drawer_tween.tween_property(_stats_drawer, "position:x", 32.0 if _stats_open else -_stats_drawer.size.x, UI_MOTION.DRAWER)
	if not _stats_open:
		_drawer_tween.tween_callback(func():
			if not _stats_open: _stats_drawer.hide())

func _show_talents() -> void:
	if not navigation_capabilities().get("talents", false): return
	_close_forge_overlays()
	move_child(_talents, get_child_count() - 1)
	_talents.show_overlay("Ponesville" if destination == "" else destination, _talents_button)

func _on_talents_closed() -> void:
	# Rebuild stock eligibility after talent edits without changing committed stock.
	if not _save_dirty and destination == "Shop": show_destination(destination, false)
	_refresh_dojo_respec()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if not dismiss_latest_overlay():
			if destination != "": _go_back()
		get_viewport().set_input_as_handled()

func dismiss_latest_overlay() -> bool:
	if _talents.visible:
		if shared_drawers != null and shared_drawers.dismiss_drawer_above(_talents): return true
		_talents.close_overlay()
		return true
	if _contract_map != null and _contract_map.visible:
		if shared_drawers != null and shared_drawers.dismiss_drawer_above(_contract_map): return true
		_close_contract_preview()
		return true
	if is_instance_valid(_forge_panel) and _forge_panel.dismiss_picker(): return true
	if shared_drawers != null: return shared_drawers.dismiss_latest_drawer()
	if not _drawer_order.is_empty():
		if _drawer_order.back() == _stats_drawer: _toggle_stats()
		else: _toggle_inventory()
		return true
	return false

func _on_talents_visibility_changed() -> void:
	if shared_drawers != null and _talents.visible: shared_drawers.mark_overlay_open(_talents)

func _go_back() -> void:
	if _contract_map != null and _contract_map.visible:
		_close_contract_preview()
		return
	if _required_story_pending(): return
	if _navigation_busy or not _ensure_saved(): return
	if destination == "": _save_and_title()
	else:
		_return_destination_focus = destination
		navigate_destination("")

func commit_talent_allocation_candidate(candidate, action_id: String) -> bool:
	if _transaction_busy or _leaving: return false
	if _save_dirty:
		_retry_pending_save()
		SaveSystem.last_error = "Saving confirmed changes. Retry Yes when saving finishes. " + str(_save_queue.status().error)
		return false
	_transaction_busy = true
	var saved := SaveSystem.commit_candidate(BuildState,candidate,BuildState.phase7.revision,action_id)
	_transaction_busy = false
	return saved

func choose_secondary_tree_from_talents(tree: SubclassTree) -> bool:
	if _leaving or _navigation_busy or _transaction_busy: return false
	if _save_dirty:
		_retry_pending_save()
		BuildState.last_build_error = "Build changes are still saving. Retry the secondary choice when Saving finishes."
		return false
	_transaction_busy = true
	var chosen: bool = BuildState.choose_secondary_tree(tree)
	_transaction_busy = false
	return chosen

func _on_build_changed() -> void:
	if _leaving or _transaction_busy or not BuildState.can_visit_town() or is_queued_for_deletion(): return
	_save_dirty = true
	_save_queue.request()

func _ensure_saved() -> bool:
	if _leaving: return false
	if not _save_dirty: return true
	_retry_pending_save()
	return not _save_dirty

func _retry_pending_save() -> void:
	if _leaving: return
	if not _save_dirty: return
	_save_queue.retry()

func _on_save_queue_changed() -> void:
	var status: Dictionary = _save_queue.status()
	_save_dirty = status.dirty
	if not _save_dirty:
		_retry_save.hide()
		_status.text = ""
		_refresh_shop_after_edit.call_deferred()
		_refresh_dojo_respec.call_deferred()
	elif status.pending:
		_retry_save.hide()
		_status.text = "Saving…"
	else:
		_status.text = "Build changes are not saved. Retry before leaving or trading. " + status.error
		_retry_save.show()
	if shared_drawers != null: shared_drawers.refresh_modal_state()

func _set_exit_input_blocked(blocked: bool) -> void:
	var game = get_tree().root.get_node_or_null("GameRoot")
	if game != null: game._set_transition_input_blocked(blocked)

func _save_and_title() -> void:
	if _exit_busy or _leaving: return
	_close_forge_overlays()
	_exit_busy = true
	_set_exit_input_blocked(true)
	var saved: bool = SaveSystem.suspend_run(BuildState)
	if saved:
		BuildState.cathedral_basic_dagger_streak = 0
		_title_save_committed = true
		_leaving = true
		_stop_forge_anvil()
		title_pressed.emit()
	else:
		_exit_busy = false
		_set_exit_input_blocked(false)
		_status.text = "Could not save Adventure. " + SaveSystem.last_error

func title_save_committed() -> bool:
	return _title_save_committed

func exit_in_progress() -> bool:
	return _exit_busy

func is_leaving() -> bool:
	return _leaving

func drain_for_shutdown() -> bool:
	return true

func flush_for_shutdown() -> bool:
	return true

func _refresh_shop_after_edit() -> void:
	if not _leaving and not is_queued_for_deletion() and not _save_dirty and not _navigation_busy and destination in ["Shop", "Alchemist"] and not _talents.visible:
		show_destination(destination, false)

func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(label)
	return label

func _button(text: String, callback: Callable, parent: Node = null) -> Button:
	var button := Button.new()
	button.text = text
	button.clip_text = true
	button.tooltip_text = text
	button.custom_minimum_size.y = 50
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func():
		if not _leaving and (not _navigation_busy or button == _stats_button or button == _inventory_button): callback.call())
	(parent if parent != null else _body).add_child(button)
	return button

## Synchronous reconstruction for transactions, reloads and direct setup.
func show_destination(value: String, focus_content: bool = true) -> void:
	_cancel_activity_transition()
	_apply_destination(value, focus_content)

func _apply_destination(value: String, focus_content: bool = true) -> void:
	GEAR_DRAG.cancel_in(get_viewport())
	if BuildState.introduction_pending and value != "": return
	if BuildState.ghit_introduction_pending and value != "Tavern": return
	if not _ensure_saved(): return
	if not BuildState.can_visit_town():
		_status.text = "Finish your expedition and its rewards before visiting town."
		return
	if destination == "Cathedral" and value != destination:
		BuildState.cathedral_basic_dagger_streak = 0
	if _contract_map is TAVERN_CONTRACT_PREVIEW and _contract_map.visible:
		_finish_scenic_preview_close()
	if value == "Blacksmith":
		_start_forge_anvil()
	else:
		_stop_forge_anvil()
	if _shop_reveal != null: _shop_reveal.cancel(value != destination or _shop_reveal.active)
	_shop_cards = []
	_potion_reveal_cards = []
	if value != destination: _change_location_audio(value)
	_close_dojo_confirmation()
	_close_forge_overlays()
	_gear_panel.set_service_item("")
	_forge_panel = null
	_cathedral_panel = null
	_gear_panel.service_selection_label = "Use at Forge" if value == "Blacksmith" else "Choose offering" if value == "Cathedral" else ""
	_gear_panel.service_selection_available = inventory_service_available
	_gear_panel.service_select = inventory_service_select
	if value != "Shop": _shop_visit_opened = false
	if value != "Alchemist": _alchemist_visit_opened = false
	_alchemist_story_transitioning = false
	UI_MOTION.settle_visibility(_alchemist_story, false)
	_blacksmith_story_transitioning = false
	UI_MOTION.settle_visibility(_blacksmith_story, false)
	_cathedral_story_transitioning = false
	UI_MOTION.settle_visibility(_cathedral_story, false)
	_shop_story_transitioning = false
	UI_MOTION.settle_visibility(_shop_story, false)
	if is_instance_valid(_shop_skip):
		_shop_skip.get_parent().remove_child(_shop_skip)
		_shop_skip.queue_free()
		_shop_skip = null
	if is_instance_valid(_road_preview):
		remove_child(_road_preview)
		_road_preview.queue_free()
		_road_preview = null
	_background.scale = Vector2.ONE
	_background.position = Vector2.ZERO
	_road_zoom = 0.0
	_content_margin.visible = value != "Road"
	destination = value
	var panel_parent: Node = _shop_stage if value in ["Shop", "Alchemist", "Blacksmith", "Cathedral"] else _layout_row
	if _main_panel.get_parent() != panel_parent:
		_main_panel.reparent(panel_parent)
		if panel_parent == _layout_row: _layout_row.move_child(_main_panel, 0)
	_shop_stage.visible = panel_parent == _shop_stage
	_shop_stage.modulate.a = 1.0
	if is_instance_valid(_shop_gap):
		_shop_gap.get_parent().remove_child(_shop_gap)
		_shop_gap.queue_free()
		_shop_gap = null
	if is_instance_valid(_shop_potions):
		_shop_potions.get_parent().remove_child(_shop_potions)
		_shop_potions.queue_free()
		_shop_potions = null
	if is_instance_valid(_potion_reroll):
		_potion_reroll.get_parent().remove_child(_potion_reroll)
		_potion_reroll.queue_free()
		_potion_reroll = null
	if is_instance_valid(_shop_reroll):
		_shop_reroll.get_parent().remove_child(_shop_reroll)
		_shop_reroll.queue_free()
		_shop_reroll = null
	if is_instance_valid(_shop_sell):
		_shop_sell.get_parent().remove_child(_shop_sell)
		_shop_sell.queue_free()
		_shop_sell = null
	_body.add_theme_constant_override("separation", 24 if value == "Alchemist" else 10)
	if value in ["Weapon Master", "Alchemist"]:
		_main_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	elif value == "Tavern" and BuildState.phase7.tutorial_completed:
		var shadow_space := StyleBoxEmpty.new()
		shadow_space.set_content_margin_all(10)
		# Lower the transparent board so the cards clear Ghit's face.
		shadow_space.content_margin_top = 210
		_main_panel.add_theme_stylebox_override("panel", shadow_space)
	else:
		var activity_style := CardStyle.make_stylebox(14)
		if value == "Shop": activity_style.bg_color.a = 0.82
		if value in ["Blacksmith", "Cathedral"]:
			activity_style.content_margin_left = 2
			activity_style.content_margin_right = 2
			activity_style.content_margin_top = 2
		_main_panel.add_theme_stylebox_override("panel", activity_style)
	_gear_panel.refresh_potion_belt.call_deferred()
	_set_inventory_location(_destination_locks_inventory(value))
	if value == "" and shared_drawers != null: shared_drawers.return_to_town()
	if value != "Tavern" and _contract_map != null: _contract_map.hide()
	_background.texture = _destination_background(value)
	_background.flip_h = value in ["Blacksmith", "Alchemist"]
	_town_lightning.visible = value in ["", "Road"]
	if not _town_lightning.visible: _town_thunder.stop()
	_layout_activity()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_status.text = ""
	_status.visible = value not in ["Shop", "Alchemist"]
	_tavern_story.hide()
	_ghit_story.hide()
	UI_MOTION.settle_visibility(_dojo_story, false)
	_dojo_story_transitioning = false
	_main_panel.visible = value != ""
	_town_map.visible = value == "" and not BuildState.introduction_pending
	if _town_map.visible: _town_map.refresh(not BuildState.phase7.first_conquest.is_empty())
	var showing_tavern_story: bool = value == "Tavern" and (not BuildState.phase7.tutorial_completed or BuildState.ghit_introduction_pending)
	_title.text = "" if value in ["Shop", "Alchemist", "Weapon Master", "Blacksmith"] or showing_tavern_story else "Mountain Road" if value == "Road" else DESTINATION_NAMES.get(value, value)
	_back.visible = value != ""
	_back.text = "Return to title" if value == "" else "Leave"
	_back.tooltip_text = ""
	match value:
		"Tavern": _tavern()
		"Road": _road()
		"Shop": _shop()
		"Alchemist": _alchemist()
		"Weapon Master": _dojo()
		"Blacksmith": _blacksmith()
		"Cathedral": _cathedral()
	var available := _body.find_children("*", "Button", true, false).filter(func(node): return not node.disabled)
	var focus := _destination_focus(available)
	if value not in ["", "Road"] and focus_content and not _destination_uses_unfocused_selection(): focus.grab_focus.call_deferred()

func _destination_uses_unfocused_selection() -> bool:
	return (destination == "Tavern" and BuildState.phase7.tutorial_completed and not BuildState.ghit_introduction_pending) or (destination == "Blacksmith" and BuildState.blacksmith_intro_beat == 3)

func _destination_focus(available: Array) -> Button:
	for story in [_ghit_story, _tavern_story, _dojo_story, _shop_story, _alchemist_story, _blacksmith_story, _cathedral_story]:
		if story.visible and story._proceed_button.visible: return story._proceed_button
	return available.front() if not available.is_empty() else _back


func _tavern() -> void:
	if not BuildState.phase7.tutorial_completed:
		_main_panel.hide()
		_tavern_story.clear_save_error()
		_tavern_story.show()
	elif BuildState.ghit_introduction_pending:
		_main_panel.hide()
		_back.hide()
		_ghit_story.show()
		_ghit_story._proceed_button.grab_focus.call_deferred()
	else:
		_offers()

func _offers() -> void:
	if _preview_offer_id == "": _preview_offer_id = BuildState.phase7.reserved_offer_id
	var row := HBoxContainer.new()
	row.name = "TownContractCards"
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	for offer in BuildState.pending_contract_offers:
		var id: String = BuildState.contract_offer_key(offer)
		var button := CONTRACT_CARD.build_offer(offer, false)
		button.name = "ContractOfferCard" + str(row.get_child_count())
		button.set_meta("offer_id", id)
		button.pressed.connect(_open_contract_preview.bind(id))
		row.add_child(button)
	_layout_activity()

func _open_contract_preview(id: String) -> void:
	if _leaving or _navigation_busy or _transaction_busy or _exit_busy or _required_story_pending(): return
	if destination != "Tavern" or (_contract_map != null and _contract_map.visible): return
	var offer: ContractDef = BuildState.pending_contract_offer_by_id(id)
	if offer == null or not _ensure_saved(): return
	_preview_offer_id = id
	var scenic := offer.has_generated_route_state()
	if _contract_map != null and scenic != (_contract_map is TAVERN_CONTRACT_PREVIEW):
		remove_child(_contract_map)
		_contract_map.queue_free()
		_contract_map = null
	if _contract_map == null:
		# Older supported saves can contain authored offers without depth/lanes.
		_contract_map = TAVERN_CONTRACT_PREVIEW.new() if scenic else preload("res://scenes/combat/map_overlay.tscn").instantiate()
		_contract_map.name = "TownContractPreview"
		_contract_map.hide()
		add_child(_contract_map)
		move_child(_contract_map, _talents.get_index())
		_contract_map.visibility_changed.connect(_on_contract_preview_visibility_changed)
		_contract_map.offer_accept_requested.connect(_leave_for_contract)
		if scenic: _contract_map.back_requested.connect(_close_contract_preview)
	if scenic: _open_scenic_preview(offer)
	else: _contract_map.show_offer_preview(offer)


func _open_scenic_preview(offer: ContractDef) -> void:
	var preview := _contract_map as TAVERN_CONTRACT_PREVIEW
	GEAR_DRAG.cancel_in(get_viewport())
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and _content_margin.is_ancestor_of(focus): focus.release_focus()
	_content_margin.process_mode = Node.PROCESS_MODE_DISABLED
	preview.prepare(offer)
	preview.modulate.a = 0.0
	preview.show()
	_background_blend.texture = preview.route_view.biome_texture()
	_background_blend.flip_h = false
	_background_blend.modulate.a = 0.0
	if CombatEffectIcons.reduced_motion:
		_reveal_scenic_background()
		_finish_scenic_preview_open()
		return
	_contract_preview_tween = UI_MOTION.tween(self)
	_contract_preview_tween.tween_property(_content_margin, "modulate:a", 0.0, UI_MOTION.CONTENT)
	_contract_preview_tween.tween_callback(_reveal_scenic_background)
	_contract_preview_tween.tween_property(_background_blend, "modulate:a", 1.0, UI_MOTION.BACKGROUND)
	_contract_preview_tween.tween_property(preview, "modulate:a", 1.0, UI_MOTION.CONTENT)
	_contract_preview_tween.tween_callback(_finish_scenic_preview_open)


func _reveal_scenic_background() -> void:
	_content_margin.hide()
	_background_blend.show()


func _finish_scenic_preview_open() -> void:
	_contract_preview_tween = null
	_background_blend.modulate.a = 1.0
	_contract_map.modulate.a = 1.0
	_contract_map.set_interactive(true)
	if shared_drawers != null: shared_drawers.refresh_modal_state()


func _close_contract_preview() -> void:
	if _contract_map == null or not _contract_map.visible or _preview_transitioning() or _leaving: return
	if not _contract_map is TAVERN_CONTRACT_PREVIEW:
		_contract_map.close_offer_preview()
		return
	_contract_map.set_interactive(false)
	if CombatEffectIcons.reduced_motion:
		_finish_scenic_preview_close()
		return
	_contract_preview_tween = UI_MOTION.tween(self)
	_contract_preview_tween.tween_property(_contract_map, "modulate:a", 0.0, UI_MOTION.CONTENT)
	_contract_preview_tween.tween_property(_background_blend, "modulate:a", 0.0, UI_MOTION.BACKGROUND)
	_contract_preview_tween.tween_callback(func():
		_background_blend.hide()
		_content_margin.modulate.a = 0.0
		_content_margin.show())
	_contract_preview_tween.tween_property(_content_margin, "modulate:a", 1.0, UI_MOTION.CONTENT)
	_contract_preview_tween.tween_callback(_finish_scenic_preview_close)


func _finish_scenic_preview_close() -> void:
	if _contract_preview_tween != null: _contract_preview_tween.kill()
	_contract_preview_tween = null
	_background_blend.hide()
	_background_blend.texture = null
	_content_margin.modulate.a = 1.0
	_content_margin.process_mode = Node.PROCESS_MODE_INHERIT
	_content_margin.show()
	_contract_map.set_interactive(false)
	_contract_map.hide()
	if shared_drawers != null: shared_drawers.refresh_modal_state()


func _selected_preview_encounter() -> ContractRouteNode:
	if _contract_map is TAVERN_CONTRACT_PREVIEW: return _contract_map.selected_node()
	var node: ContractRouteNode = _contract_map._pending_contract_route_node
	return node if node != null and _contract_map._route_node_is_selectable(node) else null

func _leave_for_contract() -> void:
	if _leaving or _navigation_busy or _transaction_busy or _preview_transitioning() or not _ensure_saved(): return
	if _contract_map == null or not _contract_map.visible or get_node_or_null("ContractDepartureConfirmation") != null: return
	var node := _selected_preview_encounter()
	if node == null: return
	var offer_id := _preview_offer_id
	var revision: int = BuildState.phase7.revision
	if BuildState.skip_contract_departure_confirmation:
		_commit_contract_departure(offer_id, node, revision)
		return

	var dialog := preload("res://scripts/ui/compact_confirmation.gd").new()
	dialog.name = "ContractDepartureConfirmation"
	dialog.title = "Prepared to leave town?"
	dialog.ok_button_text = "Accept"
	dialog.dialog_text = "Are you ready? Once you leave you can only return to town at the cost of 1 life."
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	var message := Label.new()
	message.custom_minimum_size.x = 360
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.text = dialog.dialog_text
	content.add_child(message)
	var skip := CheckBox.new()
	skip.name = "SkipContractDepartureConfirmation"
	skip.text = "Don't show this again"
	skip.add_theme_font_size_override("font_size", 18)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_END
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		skip.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	content.add_child(skip)
	dialog.add_child(content)
	dialog.confirmed.connect(func():
		_commit_contract_departure(offer_id, node, revision, skip.button_pressed)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.get_label().hide()
	dialog.popup_compact()


func _commit_contract_departure(offer_id: String, node: ContractRouteNode, revision: int, remember_skip: bool = false) -> bool:
	if _leaving or _transaction_busy or _preview_offer_id != offer_id or not _contract_map.visible or _selected_preview_encounter() != node:
		return false
	_transaction_busy = true
	var saved: bool = BuildState.accept_adventure_offer(offer_id, node.id, revision, BuildState.next_adventure_action_id(), remember_skip)
	_transaction_busy = false
	if saved:
		_leaving = true
		depart_pressed.emit()
	else:
		var message := "Could not depart. Try Accept again. " + SaveSystem.last_error
		if _contract_map is TAVERN_CONTRACT_PREVIEW: _contract_map.report_departure_error(message)
		else: _contract_map._map_story_label.text = message
	return saved


func _fit_dojo_panel() -> void:
	if destination != "Weapon Master": return
	var margins := _main_panel.get_theme_stylebox("panel").get_minimum_size()
	_main_panel.custom_minimum_size.y = _body.get_combined_minimum_size().y + margins.y


func _build_shop_story() -> void:
	_shop_story = STORY_SCENE.instantiate()
	_shop_story.name = "ShopIntroduction"
	_shop_story.use_parent_background = true
	_shop_story.action_text = "Proceed"
	add_child(_shop_story)
	_shop_story.proceed_pressed.connect(_on_shop_story_proceed)

func _on_shop_story_proceed() -> void:
	if destination != "Shop" or _navigation_busy or _leaving or _shop_story_transitioning or BuildState.shop_intro_beat >= 2: return
	_transaction_busy = true
	var advanced: bool = BuildState.advance_shop_introduction(BuildState.shop_intro_beat)
	_transaction_busy = false
	if not advanced:
		_shop_story.show_save_error("Could not continue the introduction. " + SaveSystem.last_error)
		return
	_shop_story_transitioning = true
	UI_MOTION.hide(_shop_story, func():
		if destination != "Shop" or _leaving: return
		if BuildState.shop_intro_beat < 2:
			_shop_story._story_label.text = SHOP_STORIES[BuildState.shop_intro_beat]
			UI_MOTION.show(_shop_story, func(): _shop_story_transitioning = false)
		else:
			_apply_destination("Shop", false)
			UI_MOTION.settle_visibility(_shop_stage, false)
			_shop_story_transitioning = true
			UI_MOTION.show(_shop_stage, func(): _shop_story_transitioning = false))

func _build_alchemist_story() -> void:
	_alchemist_story = STORY_SCENE.instantiate()
	_alchemist_story.name = "AlchemistIntroduction"
	_alchemist_story.use_parent_background = true
	_alchemist_story.action_text = "Proceed"
	add_child(_alchemist_story)
	_alchemist_story.proceed_pressed.connect(_on_alchemist_story_proceed)

func _on_alchemist_story_proceed() -> void:
	if destination != "Alchemist" or _navigation_busy or _leaving or _alchemist_story_transitioning or BuildState.alchemist_intro_beat >= 3: return
	_transaction_busy = true
	var advanced: bool = BuildState.advance_alchemist_introduction(BuildState.alchemist_intro_beat)
	_transaction_busy = false
	if not advanced:
		_alchemist_story.show_save_error("Could not continue the introduction. " + SaveSystem.last_error)
		return
	_alchemist_story_transitioning = true
	UI_MOTION.hide(_alchemist_story, func():
		if destination != "Alchemist" or _leaving: return
		if BuildState.alchemist_intro_beat < 3:
			_alchemist_story._story_label.text = ALCHEMIST_STORIES[BuildState.alchemist_intro_beat]
			UI_MOTION.show(_alchemist_story, func(): _alchemist_story_transitioning = false)
		else:
			_apply_destination("Alchemist", false)
			UI_MOTION.settle_visibility(_shop_stage, false)
			_alchemist_story_transitioning = true
			UI_MOTION.show(_shop_stage, func(): _alchemist_story_transitioning = false))

func _build_blacksmith_story() -> void:
	_blacksmith_story = STORY_SCENE.instantiate()
	_blacksmith_story.name = "BlacksmithIntroduction"
	_blacksmith_story.use_parent_background = true
	_blacksmith_story.action_text = "Proceed"
	add_child(_blacksmith_story)
	_blacksmith_story.proceed_pressed.connect(_on_blacksmith_story_proceed)

func _on_blacksmith_story_proceed() -> void:
	if destination != "Blacksmith" or _navigation_busy or _leaving or _blacksmith_story_transitioning or BuildState.blacksmith_intro_beat >= 3: return
	_transaction_busy = true
	var advanced: bool = BuildState.advance_blacksmith_introduction(BuildState.blacksmith_intro_beat)
	_transaction_busy = false
	if not advanced:
		_blacksmith_story.show_save_error("Could not continue the introduction. " + SaveSystem.last_error)
		return
	_blacksmith_story_transitioning = true
	UI_MOTION.hide(_blacksmith_story, func():
		if destination != "Blacksmith" or _leaving: return
		if BuildState.blacksmith_intro_beat < 3:
			_blacksmith_story._story_label.text = BLACKSMITH_STORIES[BuildState.blacksmith_intro_beat]
			UI_MOTION.show(_blacksmith_story, func(): _blacksmith_story_transitioning = false)
		else:
			_apply_destination("Blacksmith", false)
			UI_MOTION.settle_visibility(_main_panel, false)
			_blacksmith_story_transitioning = true
			UI_MOTION.show(_main_panel, func(): _blacksmith_story_transitioning = false))

func _build_cathedral_story() -> void:
	_cathedral_story = STORY_SCENE.instantiate()
	_cathedral_story.name = "CathedralIntroduction"
	_cathedral_story.use_parent_background = true
	_cathedral_story.action_text = "Proceed"
	add_child(_cathedral_story)
	_cathedral_story.proceed_pressed.connect(_on_cathedral_story_proceed)

func _on_cathedral_story_proceed() -> void:
	if destination != "Cathedral" or _navigation_busy or _leaving or _exit_busy or _cathedral_story_transitioning or not _cathedral_story.visible: return
	var beat: int = BuildState.cathedral_intro_beat
	if beat >= CATHEDRAL_STORIES.size(): return
	_transaction_busy = true
	var advanced: bool = BuildState.advance_cathedral_introduction(beat)
	_transaction_busy = false
	if not advanced:
		_cathedral_story.show_save_error("Could not continue the introduction. " + SaveSystem.last_error)
		return
	_cathedral_story.clear_save_error()
	_cathedral_story_transitioning = true
	UI_MOTION.hide(_cathedral_story, func():
		if destination != "Cathedral" or _leaving: return
		if BuildState.cathedral_intro_beat < CATHEDRAL_STORIES.size():
			_cathedral_story._story_label.text = CATHEDRAL_STORIES[BuildState.cathedral_intro_beat]
			UI_MOTION.show(_cathedral_story, func():
				_cathedral_story_transitioning = false
				_cathedral_story._proceed_button.grab_focus())
		else:
			_apply_destination("Cathedral", false)
			UI_MOTION.settle_visibility(_main_panel, false)
			_cathedral_story_transitioning = true
			UI_MOTION.show(_main_panel, func(): _cathedral_story_transitioning = false))

func _build_dojo_story() -> void:
	_dojo_story = STORY_SCENE.instantiate()
	_dojo_story.name = "DojoStory"
	_dojo_story.use_parent_background = true
	add_child(_dojo_story)
	if shared_drawers == null: move_child(_dojo_story, _stats_drawer.get_index())
	_dojo_story.proceed_pressed.connect(_on_dojo_story_proceed)


func _set_dojo_story_copy(returning: bool) -> void:
	_dojo_story._story_label.text = DOJO_RETURN_GREETING if returning else DOJO_STORIES[BuildState.dojo_intro_beat]
	_dojo_story._proceed_button.visible = BuildState.dojo_intro_beat < BuildState.DOJO_INTRO_COMPLETE
	_dojo_story.clear_save_error()


func _dojo() -> void:
	var introduced: bool = BuildState.dojo_intro_beat == BuildState.DOJO_INTRO_COMPLETE
	dojo_returning = introduced and not resume_dojo_first_visit
	resume_dojo_first_visit = false
	_set_dojo_story_copy(dojo_returning)
	_dojo_story.modulate.a = 0.0 if _navigation_busy else 1.0
	_dojo_story.show()
	if introduced:
		_build_dojo_actions()
	else:
		_main_panel.hide()


func _on_dojo_story_proceed() -> void:
	if destination != "Weapon Master" or _navigation_busy or _leaving or _dojo_story_transitioning: return
	var beat: int = BuildState.dojo_intro_beat
	if beat >= BuildState.DOJO_INTRO_COMPLETE: return
	_transaction_busy = true
	var advanced: bool = BuildState.advance_dojo_introduction(beat)
	_transaction_busy = false
	if not advanced:
		_dojo_story.show_save_error("Could not continue the Dojo introduction. " + SaveSystem.last_error)
		return
	_dojo_story_transitioning = true
	UI_MOTION.hide(_dojo_story, func():
		_set_dojo_story_copy(false)
		if BuildState.dojo_intro_beat == BuildState.DOJO_INTRO_COMPLETE:
			_build_dojo_actions()
			UI_MOTION.show(_main_panel)
		UI_MOTION.show(_dojo_story, func():
			_dojo_story_transitioning = false
			if _dojo_story._proceed_button.visible: _dojo_story._proceed_button.grab_focus()
			else: _destination_focus(_body.find_children("*", "Button", true, false).filter(func(node): return not node.disabled)).grab_focus()))


func _build_dojo_actions() -> void:
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	_body.add_child(actions)
	var train := _button("Train", _open_dojo_training, actions)
	train.custom_minimum_size = Vector2(104, 42)
	train.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	train.name = "DojoTraining"
	train.tooltip_text = ""
	train.disabled = not BuildState.can_enter_dojo_training()
	_dojo_respec_button = _button("Respec", _open_dojo_confirmation, actions)
	_dojo_respec_button.name = "DojoRespec"
	_dojo_respec_button.custom_minimum_size = Vector2(164, 42)
	_dojo_respec_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dojo_respec_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	CardStyle.add_shop_price_badge(_dojo_respec_button, BuildState.dojo_respec_fee())
	var badge := _dojo_respec_button.get_node("PriceBadge") as PanelContainer
	badge.anchor_top = 0.5
	badge.anchor_bottom = 0.5
	badge.offset_top = -15
	badge.offset_bottom = 15
	badge.offset_right = -6
	_refresh_dojo_respec()


func _open_dojo_training() -> void:
	if _can_confirm_dojo_respec() and not is_instance_valid(_dojo_confirmation) and BuildState.can_enter_dojo_training():
		_leaving = true
		if DisplayServer.get_name() != "headless":
			var fade := UI_MOTION.tween(self).set_parallel(true)
			fade.tween_property(_main_panel, "modulate:a", 0.0, UI_MOTION.CONTENT)
			fade.tween_property(_back, "modulate:a", 0.0, UI_MOTION.CONTENT)
			fade.tween_property(_dojo_story, "modulate:a", 0.0, UI_MOTION.CONTENT)
			await fade.finished
		dojo_training_pressed.emit()


func _refresh_dojo_respec() -> void:
	if destination != "Weapon Master" or not is_instance_valid(_dojo_respec_button): return
	var fee: int = BuildState.dojo_respec_fee()
	var badge := _dojo_respec_button.get_node("PriceBadge") as PanelContainer
	var price := badge.find_child("PriceLabel", true, false) as Label
	if fee == 0:
		price.text = "Free"
	elif fee > 0:
		price.text = "%dg" % fee
	else:
		price.text = "%d × 2^%dg" % [BuildState.DOJO_RESPEC_BASE_GOLD, BuildState.phase7.paid_respec_count]
	var badge_width := maxf(58.0, badge.get_combined_minimum_size().x)
	badge.offset_left = -badge_width - 6.0
	_dojo_respec_button.custom_minimum_size.x = maxf(164.0, 104.0 + badge_width)
	var reason: String = BuildState.dojo_respec_block_reason()
	_dojo_respec_button.tooltip_text = reason
	_dojo_respec_button.disabled = reason != ""
	_fit_dojo_panel.call_deferred()


func _close_dojo_confirmation() -> void:
	if not is_instance_valid(_dojo_confirmation): return
	_dojo_confirmation.hide()
	_dojo_confirmation.queue_free()
	_dojo_confirmation = null


func _open_dojo_confirmation() -> void:
	if not _can_confirm_dojo_respec() or is_instance_valid(_dojo_confirmation): return
	if BuildState.dojo_respec_block_reason() != "": return
	var fee: int = BuildState.dojo_respec_fee()
	var revision: int = BuildState.phase7.revision
	var action_id: String = BuildState.next_adventure_action_id()
	var dialog := preload("res://scripts/ui/compact_confirmation.gd").new()
	_dojo_confirmation = dialog
	dialog.name = "DojoRespecConfirmation"
	dialog.title = "Confirm full respec"
	var points := BuildState.ranked_build.points_spent()
	var refund := "Use your free Dojo respec to refund all %d allocated talent points?" % points
	if fee > 0:
		refund = "Spend %d gold to refund all %d allocated talent points?" % [fee, points]
	dialog.dialog_text = refund + " You keep your subclasses.\n\nNewly locked skills will leave your sequence. You may need to edit it."
	dialog.ok_button_text = "Respec"
	dialog.cancel_button_text = "Cancel"
	dialog.confirmed.connect(func():
		if _dojo_confirmation != dialog: return
		_close_dojo_confirmation()
		if not _can_confirm_dojo_respec(): return
		_transaction_busy = true
		var committed: bool = BuildState.commit_dojo_respec(destination, fee, revision, action_id)
		_transaction_busy = false
		_refresh_dojo_respec()
		if not committed: _status.text = SaveSystem.last_error)
	dialog.canceled.connect(_close_dojo_confirmation)
	add_child(dialog)
	dialog.popup_compact()


func _can_confirm_dojo_respec() -> bool:
	return destination == "Weapon Master" and BuildState.dojo_intro_beat == BuildState.DOJO_INTRO_COMPLETE and not _dojo_story_transitioning and not _leaving and not _navigation_busy and not _transaction_busy and not _exit_busy and not _talents.visible and _ensure_saved()


func _road() -> void:
	_road_preview = MOUNTAIN_ROAD_MAP.new()
	add_child(_road_preview)
	_road_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_road_preview.show_route({}, [], true, BuildState.can_begin_mountain_ascent())
	_road_preview.depart_requested.connect(_on_mountain_departure_requested)
	_road_preview.close_requested.connect(_go_back)
	_road_preview.resized.connect(func(): _set_road_zoom(_road_zoom))
	_set_road_zoom(0.0 if _navigation_busy else 1.0)
	_set_road_reveal(0.0 if _navigation_busy else 1.0)

func _set_road_zoom(value: float) -> void:
	_road_zoom = value
	_background.scale = Vector2.ONE * lerpf(1.0, MOUNTAIN_ROAD_MAP.ZOOM, value)
	_background.position = MOUNTAIN_ROAD_MAP.camera_offset(size, value)
	_town_lightning.queue_redraw()
	if is_instance_valid(_road_preview): _road_preview.set_frame(value)

func _set_road_reveal(value: float) -> void:
	if is_instance_valid(_road_preview): _road_preview.set_reveal(value)

func animate_tavern_departure(tween: Tween) -> bool:
	if destination != "Tavern" or not _leaving or not _tavern_entering: return false
	var door := MOUNTAIN_ROAD_MAP.source_point(TAVERN_DOOR_UV, _background.size)
	tween.tween_property(_tavern_story, "modulate:a", 0.0, UI_MOTION.CONTENT)
	tween.tween_property(_back, "modulate:a", 0.0, UI_MOTION.CONTENT)
	tween.tween_method(MOUNTAIN_ROAD_MAP.zoom_into_departure.bind(_background, door), 0.0, 1.0, LOCATION_ZOOM_SEC)
	return true


func mountain_departure_anchor() -> Variant:
	if _confirmed_road_anchor is Vector2: return _confirmed_road_anchor
	if not is_instance_valid(_road_preview) or not _road_preview.eligible(_road_preview.selected_id): return null
	return _road_preview.get_transform() * _road_preview.departure_marker_position()

func _animate_road_transition(value: String) -> void:
	_activity_tween = UI_MOTION.tween(self)
	if value == "Road":
		_activity_tween.tween_method(_set_activity_opacity, 1.0, 0.0, 0.25)
		_activity_tween.tween_callback(_commit_activity_transition)
		_activity_tween.tween_method(_set_road_zoom, 0.0, 1.0, 0.8)
		_activity_tween.tween_method(_set_road_reveal, 0.0, 1.0, 0.25)
	else:
		_activity_tween.tween_method(_set_road_reveal, 1.0, 0.0, 0.18)
		_activity_tween.tween_method(_set_road_zoom, _road_zoom, 0.0, 0.65)
		_activity_tween.tween_callback(_commit_activity_transition)
		_activity_tween.tween_method(_set_activity_opacity, 0.0, 1.0, 0.25)
	_activity_tween.tween_callback(_complete_activity_transition)


func preparation_presentation_ready() -> void:
	if not arriving_from_peak or CombatEffectIcons.reduced_motion: return
	arriving_from_peak = false
	_activity_tween = UI_MOTION.tween(self)
	_activity_tween.tween_method(_set_road_zoom, 1.0, 0.0, 0.85)
	_activity_tween.tween_method(_set_activity_opacity, 0.0, 1.0, 0.25)
	_activity_tween.tween_callback(_complete_activity_transition)

func _on_mountain_departure_requested() -> void:
	if destination != "Road" or _leaving or _navigation_busy or _transaction_busy or not _ensure_saved(): return
	if not is_instance_valid(_road_preview) or not _road_preview.eligible(_road_preview.selected_id): return
	if not BuildState.can_begin_mountain_ascent() or get_node_or_null("MountainDepartureConfirmation") != null: return
	var revision: int = BuildState.phase7.revision
	var action_id: String = BuildState.next_adventure_action_id()
	var anchor: Variant = mountain_departure_anchor()
	var dialog := preload("res://scripts/ui/compact_confirmation.gd").new()
	dialog.name = "MountainDepartureConfirmation"
	dialog.title = "Ascend the Mountain"
	dialog.dialog_text = "CAUTION:\nThe path up to the peak is filled with danger. Once you begin it will cost you 1 life to return. Are you sure you are ready for what lies before you?"
	dialog.ok_button_text = "Accept"
	dialog.cancel_button_text = "Cancel"
	dialog.confirmed.connect(func():
		dialog.queue_free()
		_confirm_mountain_departure.call_deferred(revision, action_id, anchor)
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_compact()


func _confirm_mountain_departure(revision: int, action_id: String, anchor: Variant) -> void:
	if destination != "Road" or _leaving or _navigation_busy or _transaction_busy: return
	_transaction_busy = true
	var departed := BuildState.begin_mountain_ascent(revision, action_id, true)
	_transaction_busy = false
	if departed:
		_confirmed_road_anchor = anchor
		_leaving = true
		depart_pressed.emit()
	else:
		_status.text = "Could not leave for the Mountain Road. Try again."
		if is_instance_valid(_road_preview): _road_preview.report_error(_status.text)

func _depart(kind: String) -> bool:
	if _leaving or _transaction_busy or _navigation_busy or _required_story_pending() or _introduction_fading: return false
	if not _ensure_saved(): return false
	_transaction_busy = true
	var success: bool = BuildState.depart_adventure(kind, BuildState.phase7.revision, BuildState.next_adventure_action_id())
	_transaction_busy = false
	if success:
		_leaving = true
		if kind == "tutorial":
			_tavern_story.clear_save_error()
			_tavern_story._proceed_button.disabled = true
		depart_pressed.emit()
	else:
		var message := "Departure was not saved. " + SaveSystem.last_error
		if kind == "tutorial" and _tavern_story.visible: _tavern_story.show_save_error(message)
		else: _status.text = message
	return success

func _shop_skip_icon(enabled: bool) -> Texture2D:
	var fill := "#746035" if enabled else "#272727"
	var knob := "#f0cd78" if enabled else "#aaaaaa"
	var center := 34 if enabled else 14
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="28"><rect x="1" y="3" width="46" height="22" rx="11" fill="%s" stroke="#b39a61" stroke-width="2"/><circle cx="%d" cy="14" r="8" fill="%s"/></svg>' % [fill, center, knob]
	var image := Image.new()
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)

func _shop() -> void:
	if BuildState.shop_intro_beat < 2:
		_main_panel.hide()
		_shop_stage.hide()
		_shop_story._story_label.text = SHOP_STORIES[BuildState.shop_intro_beat]
		_shop_story.clear_save_error()
		_shop_story.modulate.a = 0.0 if _navigation_busy else 1.0
		_shop_story.show()
		if shared_drawers != null: shared_drawers.inventory.close_drawer(true)
		return
	if not _shop_visit_opened:
		_shop_visit_opened = true
		if shared_drawers != null: shared_drawers.auto_open_inventory()
	_transaction_busy = true
	var initialized: bool = BuildState.initialize_town_shop()
	_transaction_busy = false
	if not initialized:
		_status.text = "Could not load Shop stock. " + SaveSystem.last_error
		return
	var view_revision: int = BuildState.phase7.revision
	_shop_sell = VBoxContainer.new()
	_shop_sell.name = "ShopSellArea"
	_shop_sell.add_theme_constant_override("separation", 6)
	_shop_stage.add_child(_shop_sell)
	var sell_target := Button.new()
	sell_target.name = "ShopSellTarget"
	sell_target.text = "+"
	sell_target.tooltip_text = "Drop an equipped or carried item to review its sale price."
	sell_target.add_theme_font_override("font", preload("res://assets/fonts/VT323-Regular.ttf"))
	sell_target.add_theme_font_size_override("font_size", 22)
	sell_target.custom_minimum_size = Vector2(72, 72)
	sell_target.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_shop_sell.add_child(sell_target)
	CardStyle.style_empty_shop_slot(sell_target)
	var sell_label := Label.new()
	sell_label.name = "ShopSellLabel"
	sell_label.text = "drag to sell"
	sell_label.add_theme_font_size_override("font_size", 18)
	sell_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop_sell.add_child(sell_label)
	GEAR_DRAG.bind(sell_target, Callable(), _accept_sale_drop, _drop_sale)
	var shop_row := HBoxContainer.new()
	shop_row.add_theme_constant_override("separation", 20)
	_body.add_child(shop_row)
	var grid := GridContainer.new()
	grid.name = "ShopStockGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_row.add_child(grid)
	# New upgrade rows are prepended visually; the first three stay at the bottom.
	var display_slots: Array = []
	var row_count: int = ceili(BuildState.town_shop_slots.size() / 3.0)
	for row in range(row_count - 1, -1, -1):
		display_slots.append_array(BuildState.town_shop_slots.slice(row * 3, row * 3 + 3))
	for slot in display_slots:
		if slot.sold:
			var sold := Button.new()
			grid.add_child(sold)
			# Sold offers retain their cell, using the empty equipment-slot frame.
			CardStyle.style_empty_shop_slot(sold)
			sold.custom_minimum_size = Vector2(112, 112)
			sold.disabled = true
			continue
		for offer in BuildState.shop_offers:
			if offer.instance_id != slot.instance_id: continue
			var card := GearCompareButton.new()
			card.custom_minimum_size = Vector2(112, 112)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			CardStyle.style_shop_item_box(card, offer)
			CardStyle.add_shop_slot_bevel(card)
			CardStyle.build_gear_box_content(card, offer)
			# Leave the bevel visible around the smaller, nearest-filtered artwork.
			var art := card.get_node("Icon") as TextureRect
			art.offset_left = 16
			art.offset_top = 16
			art.offset_right = -16
			art.offset_bottom = -16
			card.tooltip_text = "\n".join(CardStyle.gear_tooltip_lines(offer)) + "\nBuy: %d gold" % BuildState.shop_purchase_price_for(offer)
			if BuildState.gold < BuildState.shop_purchase_price_for(offer): card.tooltip_text += "\nNot enough gold."
			if not BuildState.can_store_shop_offer(offer): card.tooltip_text += "\nBackpack is full."
			card.tooltip_builder = func(): return CardStyle.build_gear_compare_tooltip(self, card.tooltip_text, BuildState.equipped_item_for_slot(offer.slot), offer)
			card.disabled = BuildState.gold < BuildState.shop_purchase_price_for(offer) or not BuildState.can_store_shop_offer(offer)
			card.pressed.connect(func(): _transact("buy", offer.instance_id, view_revision))
			grid.add_child(card)
			_shop_cards.append({"card": card, "offer": offer, "tooltip": card.tooltip_text, "tooltip_builder": card.tooltip_builder})
			CardStyle.add_shop_price_badge(card, BuildState.shop_purchase_price_for(offer))
	_shop_reroll = _make_store_reroll("ShopRerollButton", "Reroll shop stock", BuildState.shop_reroll_cost,
		BuildState.gold < BuildState.shop_reroll_cost, func(): _transact("reroll", "", view_revision))
	_build_store_skip("ShopSkipAnimations")
	_fit_shop_panel.call_deferred()
	var key := "%s:%d:%d" % [BuildState.phase7.run_id, BuildState.shop_round_index, BuildState.shop_reroll_count]
	if key != _shop_reveal_key:
		_shop_reveal_key = key
		_shop_reveal.begin(_shop_cards.duplicate())
	_refresh_shop_actions()
	if BuildState.inventory.size() >= BuildState.backpack_capacity():
		_status.text = "Backpack is full. Sell or equip gear to make room."
	elif BuildState.shop_offers.any(func(offer): return BuildState.gold < BuildState.shop_purchase_price_for(offer)):
		_status.text = "Some gear costs more gold than you have."

func _build_store_skip(node_name: String) -> void:
	if _shop_reveal == null:
		_shop_reveal = preload("res://scripts/ui/town_shop_reveal.gd").new()
		add_child(_shop_reveal)
		_shop_reveal.finished.connect(_refresh_shop_actions)
	_shop_skip = Button.new()
	_shop_skip.name = node_name
	_shop_skip.accessibility_name = "Skip stock reveal animations"
	_shop_skip.toggle_mode = true
	for style_name in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_shop_skip.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	_shop_skip.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var label := Label.new()
	label.name = "SkipLabel"
	label.text = "Skip"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var switch := TextureRect.new()
	switch.name = "SkipSwitch"
	switch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var enabled_icon := _shop_skip_icon(true)
	var disabled_icon := _shop_skip_icon(false)
	var skip := preload("res://scripts/ui/shop_reveal_preferences.gd").load_skip_animations()
	switch.texture = enabled_icon if skip else disabled_icon
	row.add_child(switch)
	_shop_stage.add_child(_shop_skip)
	_shop_skip.custom_minimum_size = row.get_combined_minimum_size()
	_shop_skip.set_pressed_no_signal(skip)
	_shop_skip.toggled.connect(func(enabled: bool):
		switch.texture = enabled_icon if enabled else disabled_icon
		preload("res://scripts/ui/shop_reveal_preferences.gd").save_skip_animations(enabled)
		if enabled and _shop_reveal.active: _shop_reveal.settle())

func _make_store_reroll(node_name: String, description: String, price: int, disabled: bool, callback: Callable) -> Button:
	var button := _button("", callback, _shop_stage)
	button.name = node_name
	button.custom_minimum_size = Vector2(88, 66)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.tooltip_text = "%s — %d gold" % [description, price]
	button.disabled = disabled
	var dice := TextureRect.new()
	dice.texture = _load_town_art("res://assets/ui/icons/shop_reroll_dice.png")
	dice.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dice.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(dice)
	dice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	dice.name = "RerollDice"
	dice.offset_left = -52
	dice.offset_right = 52
	dice.offset_top = -60
	dice.offset_bottom = 44
	CardStyle.add_shop_price_badge(button, price)
	return button

func _store_window(window_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = window_name
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", CardStyle.make_stylebox(14))
	_body.add_child(panel)
	return panel

func _build_upgrade_offers() -> void:
	var catalog = BuildState.UPGRADE_CATALOG
	var revision: int = BuildState.phase7.revision
	var panel := _store_window("RelicWindow")
	var row := HBoxContainer.new()
	row.name = "UpgradeStock"
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	if BuildState.town_upgrade_offers.is_empty():
		var empty := Label.new()
		empty.text = "All relics acquired"
		row.add_child(empty)
	for offer in BuildState.town_upgrade_offers:
		var details: Array = catalog.presentation(offer.id, offer.level)
		var card := Button.new()
		card.name = "UpgradeOffer%d" % row.get_child_count()
		card.custom_minimum_size = Vector2(112, 112)
		var reason: String = BuildState.relic_purchase_error(offer)
		card.disabled = reason != ""
		card.tooltip_text = "%s\n%s\nBuy: %d gold" % [details[0], details[2], catalog.price(offer.id, offer.level)]
		if reason != "": card.tooltip_text += "\n" + reason
		card.pressed.connect(func(): _relic_transact(offer.offer_id, revision))
		row.add_child(card)
		if offer.sold:
			CardStyle.style_empty_shop_slot(card)
			continue
		var icon := TextureRect.new()
		icon.name = "RelicIcon"
		icon.texture = catalog.icon_texture(offer.id, offer.level)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(20, 4)
		icon.size = Vector2(72, 72)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(icon)
		CardStyle.add_shop_price_badge(card, catalog.price(offer.id, offer.level))
	_fit_shop_panel.call_deferred()

func _relic_transact(id: String, revision: int) -> bool:
	if not potion_sale_available() or _transaction_busy or not _ensure_saved(): return false
	_transaction_busy = true
	var success: bool = BuildState.town_relic_transaction(id, revision)
	_transaction_busy = false
	if success: show_destination("Alchemist", false)
	else: _status.text = SaveSystem.last_error
	return success

func _alchemist() -> void:
	if BuildState.alchemist_intro_beat < 3:
		_main_panel.hide()
		_shop_stage.hide()
		_alchemist_story._story_label.text = ALCHEMIST_STORIES[BuildState.alchemist_intro_beat]
		_alchemist_story.clear_save_error()
		_alchemist_story.modulate.a = 0.0 if _navigation_busy else 1.0
		_alchemist_story.show()
		if shared_drawers != null: shared_drawers.inventory.close_drawer(true)
		return
	if not _alchemist_visit_opened:
		_alchemist_visit_opened = true
		if shared_drawers != null: shared_drawers.auto_open_inventory()
	_build_upgrade_offers()
	var revision: int = BuildState.phase7.revision
	var grid := GridContainer.new()
	grid.name = "PotionStock"
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_shop_potions = _store_window("PotionWindow")
	_shop_potions.add_child(grid)
	var reroll_reason: String = BuildState.potion_reroll_error()
	_potion_reroll = _make_store_reroll("PotionRerollButton", "Reroll potion stock", BuildState.potion_reroll_price(),
		reroll_reason != "", func(): _potion_transact("reroll", "", revision))
	if reroll_reason != "": _potion_reroll.tooltip_text += "\n" + reroll_reason
	_build_store_skip("PotionSkipAnimations")
	for offer in BuildState.town_potion_offers:
		var card: Button
		if offer.sold:
			card = Button.new()
			CardStyle.style_empty_shop_slot(card)
			card.disabled = true
			card.tooltip_text = "Sold out"
		else:
			card = preload("res://scripts/ui/potion_card.gd").make_card(offer.id, offer.rarity)
			card.tooltip_text += "\nBuy: %d gold" % BuildState.potion_purchase_price(offer)
			var reason: String = BuildState.potion_purchase_error(offer)
			if reason != "": card.tooltip_text += "\n" + reason.trim_suffix(".")
			card.disabled = reason != ""
			card.pressed.connect(func(): _potion_transact("buy", offer.offer_id, revision))
			CardStyle.add_shop_price_badge(card, BuildState.potion_purchase_price(offer))
		card.name = "PotionOffer%d" % grid.get_child_count()
		card.custom_minimum_size = Vector2(88, 88)
		grid.add_child(card)
		if _potion_reveal_pending and not offer.sold:
			var steps: Array[int] = POTION_REVEAL_TIERS.slice(0, BuildState.POTION_CATALOG.RARITIES.find(offer.rarity) + 1)
			_potion_reveal_cards.append({"card": card, "offer": offer, "steps": steps,
				"render": _render_potion_reveal.bind(card, card.tooltip_text)})
	if _potion_reveal_pending:
		_potion_reveal_pending = false
		_potion_reroll.disabled = true
		_shop_reveal.begin(_potion_reveal_cards.duplicate())
	var capacity: int = BuildState.potion_capacity()
	if BuildState.carried_potions.size() >= capacity:
		_status.text = "Potion Belt is full. Sell a potion to make room."
	elif BuildState.town_potion_offers.any(func(offer): return not offer.sold and BuildState.gold < BuildState.potion_purchase_price(offer)):
		_status.text = "Some potions cost more gold than you have."

func _render_potion_reveal(tier: int, active: bool, card: Button, final_tooltip: String) -> void:
	var index := POTION_REVEAL_TIERS.find(tier)
	var rarity: String = "" if index < 0 else BuildState.POTION_CATALOG.RARITIES[index]
	POTION_CARD.style_card_rarity(card, rarity)
	card.get_node("PotionIcon").visible = tier >= 0
	card.get_node("PriceBadge").visible = not active
	card.tooltip_text = "" if active else final_tooltip


func _potion_transact(operation: String, id: String, revision: int) -> bool:
	if not potion_sale_available() or _transaction_busy or not _ensure_saved(): return false
	_transaction_busy = true
	var success: bool = BuildState.town_potion_transaction(operation, id, revision)
	_transaction_busy = false
	if success:
		_potion_reveal_pending = operation == "reroll"
		show_destination("Alchemist", false)
		_potion_reveal_pending = false
	else: _status.text = SaveSystem.last_error
	return success

func potion_sale_available() -> bool:
	return destination == "Alchemist" and (_shop_reveal == null or not _shop_reveal.active) and BuildState.alchemist_intro_beat == 3 and not _alchemist_story_transitioning and not _leaving and not _navigation_busy and not _talents.visible and not drawer_editing_locked() and not _save_dirty

func potion_sale_commit(id: String, revision: int) -> bool:
	return _potion_transact("sell", id, revision)

func _refresh_shop_actions() -> void:
	if destination == "Alchemist":
		if is_instance_valid(_potion_reroll): _potion_reroll.disabled = BuildState.potion_reroll_error() != ""
		for entry in _potion_reveal_cards:
			if is_instance_valid(entry.card): entry.card.disabled = BuildState.potion_purchase_error(entry.offer) != ""
		return
	if destination != "Shop": return
	var busy: bool = _shop_reveal != null and _shop_reveal.active
	if is_instance_valid(_shop_reroll): _shop_reroll.disabled = busy or BuildState.gold < BuildState.shop_reroll_cost
	for entry in _shop_cards:
		if is_instance_valid(entry.card): entry.card.disabled = busy or BuildState.gold < BuildState.shop_purchase_price_for(entry.offer) or not BuildState.can_store_shop_offer(entry.offer)

func _transact(operation: String, id: String = "", revision: int = -1) -> bool:
	if destination != "Shop" or BuildState.shop_intro_beat < 2 or _shop_story_transitioning or _transaction_busy or (_shop_reveal != null and _shop_reveal.active): return false
	if _navigation_busy or _required_story_pending() or _introduction_fading: return false
	if not _ensure_saved(): return false
	_transaction_busy = true
	var success: bool = BuildState.town_shop_transaction(operation, id, revision)
	_transaction_busy = false
	if success: show_destination("Shop")
	else: _status.text = "The transaction did not complete. " + SaveSystem.last_error
	return success

func inventory_sale_available() -> bool:
	return destination == "Shop" and BuildState.shop_intro_beat == 2 and not _shop_story_transitioning and not _leaving and not _navigation_busy and not _talents.visible and not drawer_editing_locked() and not _save_dirty

func inventory_sale_commit(item: GearItem) -> bool:
	if not inventory_sale_available() or item == null: return false
	return _transact("sell", item.instance_id, BuildState.phase7.revision)

func _accept_sale_drop(data: Dictionary) -> bool:
	return inventory_sale_available() and not _transaction_busy and (_shop_reveal == null or not _shop_reveal.active) and BuildState.blacksmith_owned_item(data.item_id) != null

func _drop_sale(data: Dictionary) -> void:
	if _accept_sale_drop(data): _gear_panel.request_sale(data.item_id)

func inventory_service_available(item_id: String) -> bool:
	if not is_inside_tree() or _leaving or _navigation_busy or _exit_busy or _talents.visible or drawer_editing_locked(): return false
	if BuildState.blacksmith_owned_item(item_id) == null: return false
	if destination == "Blacksmith": return is_instance_valid(_forge_panel) and _can_confirm_blacksmith() and not is_instance_valid(_forge_panel._confirmation)
	return destination == "Cathedral" and not _cathedral_story_transitioning and is_instance_valid(_cathedral_panel) and BuildState.can_visit_town() and not BuildState.has_pending_cathedral_rewards()

func inventory_service_select(item_id: String) -> void:
	if not inventory_service_available(item_id): return
	if destination == "Blacksmith": _forge_panel._select_item(item_id)
	elif destination == "Cathedral": _cathedral_panel.select_item(item_id)


func _build_edge_toggles() -> void:
	_stats_button = _button(">", _toggle_stats, self)
	_stats_button.name = "TownCharacterButton"
	_stats_button.tooltip_text = "Character stats"
	_inventory_button = _button("<", _toggle_inventory, self)
	_inventory_button.name = "TownInventoryButton"
	_inventory_button.tooltip_text = "Equipment / Inventory"
	for button in [_stats_button, _inventory_button]:
		button.custom_minimum_size = Vector2(30, 50)
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style := button.get_theme_stylebox(state).duplicate() as StyleBox
			style.content_margin_left = 4
			style.content_margin_right = 4
			button.add_theme_stylebox_override(state, style)

		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if button == _stats_button else Control.PRESET_CENTER_RIGHT)
		button.grow_horizontal = Control.GROW_DIRECTION_END if button == _stats_button else Control.GROW_DIRECTION_BEGIN
		button.offset_top = -25
		button.offset_bottom = 25
		button.offset_left = 0 if button == _stats_button else -30
		button.offset_right = 30 if button == _stats_button else 0

func _build_inventory_drawer() -> void:
	_inventory_drawer = PanelContainer.new()
	_inventory_drawer.name = "TownInventoryDrawer"
	_inventory_drawer.add_theme_stylebox_override("panel", CardStyle.make_stylebox(12))
	add_child(_inventory_drawer)
	_inventory_drawer.hide()

func _set_inventory_location(fixed: bool) -> void:
	if shared_drawers != null:
		_fixed_inventory_space.visible = fixed
		_footer_inventory_space.visible = fixed or (destination == "Shop" and BuildState.shop_intro_beat == 2) or (destination == "Alchemist" and BuildState.alchemist_intro_beat == 3)
		shared_drawers.set_fixed_inventory(fixed)
		return
	_inventory_button.visible = true
	_inventory_button.disabled = fixed
	_inventory_button.tooltip_text = "Equipment / Inventory stays open at this location" if fixed else "Equipment / Inventory"
	var target: Node = _layout_row if fixed else _inventory_drawer
	if _gear_scroll.get_parent() == target:
		return
	if _inventory_tween != null: _inventory_tween.kill()
	_inventory_open = false
	_drawer_order.erase(_inventory_drawer)
	_inventory_drawer.hide()
	_inventory_button.text = ">" if fixed else "<"
	if _gear_scroll.get_parent() != target: _gear_scroll.reparent(target)
	_gear_scroll.visible = fixed

func _toggle_inventory() -> void:
	if shared_drawers != null:
		shared_drawers.toggle_inventory()
		return
	if _required_story_pending(): return
	if _gear_scroll.get_parent() == _layout_row: return
	if _inventory_tween != null: _inventory_tween.kill()
	_inventory_open = not _inventory_open
	_inventory_button.text = ">" if _inventory_open else "<"
	if _inventory_open:
		if not _inventory_drawer.visible:
			_inventory_drawer.position.x = size.x
		_inventory_drawer.show()
		_gear_scroll.show()
		_drawer_order.append(_inventory_drawer)
	else:
		_drawer_order.erase(_inventory_drawer)
		_inventory_button.grab_focus()
	_inventory_tween = UI_MOTION.tween(self)
	var target := size.x - _inventory_drawer.size.x - 32 if _inventory_open else size.x
	_inventory_tween.tween_property(_inventory_drawer, "position:x", target, UI_MOTION.DRAWER)
	if not _inventory_open:
		_inventory_tween.tween_callback(func():
			if not _inventory_open:
				_inventory_drawer.hide()
				_gear_scroll.hide())

func _build_abandon_dialog() -> void:
	_abandon_dialog = preload("res://scripts/ui/compact_confirmation.gd").new()
	_abandon_dialog.title = "Abandon Run"
	_abandon_dialog.dialog_text = "Are you sure you want to abandon this run? Any saved progress will be deleted."
	add_child(_abandon_dialog)
	_abandon_dialog.confirmed.connect(_confirm_abandon)

func _confirm_abandon() -> void:
	if _exit_busy or _leaving: return
	_close_forge_overlays()
	_exit_busy = true
	_set_exit_input_blocked(true)
	await _save_queue.discard_and_wait()
	if not SaveSystem.delete_save():
		_save_queue.resume_after_discard()
		_exit_busy = false
		_set_exit_input_blocked(false)
		_status.text = "Could not abandon run. " + SaveSystem.last_error
		_abandon_dialog.dialog_text = _status.text + "\nYour Adventure was retained. Retry Abandon or Cancel."
		_abandon_dialog.popup_compact.call_deferred()
		return
	_leaving = true
	_stop_forge_anvil()
	abandon_pressed.emit()

func navigation_capabilities() -> Dictionary:
	var available: bool = not _leaving and not _transaction_busy and not _exit_busy and not _dojo_story_transitioning and not _preview_transitioning()
	return {"talents": available and not BuildState.introduction_pending and not _introduction_fading and not _ghit_fading, "save": available, "abandon": available}

func activate_navigation(action: String, opener: Control) -> void:
	if _leaving: return
	_finish_activity_transition()
	match action:
		"talents":
			_talents_button = opener
			if _talents.visible: _talents.close_overlay()
			else: _show_talents()
		"save":
			_save_and_title()
		"abandon":
			_close_forge_overlays()
			_abandon_dialog.popup_compact()


## Only player destination navigation animates. All chrome/drawers stay mounted.
func navigate_destination(value: String) -> void:
	if _contract_map != null and _contract_map.visible: return
	if _required_story_pending() or _introduction_fading: return
	if _navigation_busy or _dojo_story_transitioning or value == destination or (value != "" and value not in DESTINATIONS): return
	if not _ensure_saved() or not BuildState.can_visit_town(): return
	if destination == "Blacksmith": _stop_forge_anvil()
	GEAR_DRAG.cancel_in(get_viewport())
	_close_forge_overlays()
	_navigation_busy = true
	_transition_target = value
	_transition_committed = false
	_body.process_mode = Node.PROCESS_MODE_DISABLED
	_town_map.process_mode = Node.PROCESS_MODE_DISABLED
	if CombatEffectIcons.reduced_motion:
		_commit_activity_transition()
		_complete_activity_transition()
		return
	if value == "Road" or destination == "Road":
		_animate_road_transition(value)
		return
	if value == "" or destination == "":
		_animate_town_location(value)
		return
	_background_blend.texture = _destination_background(value)
	_background_blend.flip_h = value in ["Blacksmith", "Alchemist"]
	_background_blend.modulate.a = 0.0
	_background_blend.hide()
	_activity_tween = UI_MOTION.tween(self)
	_activity_tween.tween_method(_set_activity_opacity, 1.0, 0.0, UI_MOTION.CONTENT)
	_activity_tween.tween_callback(_background_blend.show)
	_activity_tween.tween_property(_background_blend, "modulate:a", 1.0, UI_MOTION.BACKGROUND)
	_activity_tween.tween_callback(_commit_activity_transition)
	_activity_tween.tween_method(_set_activity_opacity, 0.0, 1.0, UI_MOTION.CONTENT)
	_activity_tween.tween_callback(_complete_activity_transition)

func _animate_town_location(value: String) -> void:
	_reset_background_blend()
	_background_blend.texture = _destination_background(value)
	_background_blend.flip_h = value in ["Blacksmith", "Alchemist"]
	_background_blend.modulate.a = 0.0
	var place := destination if value.is_empty() else value
	_activity_tween = UI_MOTION.tween(self)
	_activity_tween.tween_method(_set_activity_opacity, 1.0, 0.0, UI_MOTION.CONTENT)
	if value.is_empty():
		_set_location_zoom(1.0, _background_blend, place)
	else:
		_activity_tween.tween_method(_set_location_zoom.bind(_background, place), 0.0, 1.0, LOCATION_ZOOM_SEC)
	_activity_tween.tween_callback(_background_blend.show)
	_activity_tween.tween_property(_background_blend, "modulate:a", 1.0, UI_MOTION.BACKGROUND)
	if value.is_empty():
		_activity_tween.parallel().tween_method(_set_location_zoom.bind(_background_blend, place),
			1.0, RETURN_ZOOM_AT_CROSSFADE_END, UI_MOTION.BACKGROUND)
	_activity_tween.tween_callback(func():
		_commit_activity_transition()
		if value.is_empty(): _set_location_zoom(RETURN_ZOOM_AT_CROSSFADE_END, _background, place))
	if value.is_empty():
		_activity_tween.tween_method(_set_location_zoom.bind(_background, place),
			RETURN_ZOOM_AT_CROSSFADE_END, 0.0, LOCATION_ZOOM_SEC)
	_activity_tween.tween_method(_set_activity_opacity, 0.0, 1.0, UI_MOTION.CONTENT)
	_activity_tween.tween_callback(_complete_activity_transition)


func _set_location_zoom(progress: float, art: TextureRect, place: String) -> void:
	MOUNTAIN_ROAD_MAP.zoom_into_departure(progress, art, _town_map.marker_position(place))
	if art == _background: _town_lightning.queue_redraw()


func _reset_background_blend() -> void:
	_background_blend.hide()
	_background_blend.scale = Vector2.ONE
	_background_blend.position = Vector2.ZERO


func _commit_activity_transition() -> void:
	if _transition_committed: return
	_transition_committed = true
	_apply_destination(_transition_target, false)
	_set_activity_opacity(0.0)
	_reset_background_blend()

func _complete_activity_transition() -> void:
	_navigation_busy = false
	if is_instance_valid(_gear_panel): _gear_panel.refresh_potion_belt.call_deferred()
	_body.process_mode = Node.PROCESS_MODE_INHERIT
	_town_map.process_mode = Node.PROCESS_MODE_INHERIT
	_set_activity_opacity(1.0)
	if destination == "Road":
		_set_road_zoom(1.0)
		_set_road_reveal(1.0)
		return
	var opener := find_child(_return_destination_focus.replace(" ", "") + "Destination", true, false) as Button if destination == "" and _return_destination_focus != "" else null
	_return_destination_focus = ""
	if opener != null and not opener.disabled: opener.grab_focus.call_deferred()
	elif destination != "":
		var available := _body.find_children("*", "Button", true, false).filter(func(node): return not node.disabled)
		var focus := _destination_focus(available)
		if not _destination_uses_unfocused_selection(): focus.grab_focus.call_deferred()

func _cancel_activity_transition() -> void:
	if not _navigation_busy: return
	if _activity_tween != null: _activity_tween.kill()
	_navigation_busy = false
	if is_instance_valid(_gear_panel): _gear_panel.refresh_potion_belt.call_deferred()
	_transition_committed = false
	_return_destination_focus = ""
	_reset_background_blend()
	_set_activity_opacity(1.0)
	_town_map.process_mode = Node.PROCESS_MODE_INHERIT
	if destination == "Road":
		_set_road_zoom(1.0)
		_set_road_reveal(1.0)
	_body.process_mode = Node.PROCESS_MODE_INHERIT

func _finish_activity_transition() -> void:
	if not _navigation_busy: return
	if _activity_tween != null: _activity_tween.kill()
	_commit_activity_transition()
	_complete_activity_transition()


func _build_introduction() -> void:
	_introduction = preload("res://scenes/combat/story_overlay.tscn").instantiate()
	_introduction.name = "TownIntroduction"
	_introduction.use_parent_background = true
	_introduction.parent_story_top = 0.65
	add_child(_introduction)
	_introduction.proceed_pressed.connect(_on_introduction_proceed)
	if BuildState.introduction_pending:
		_background.resized.connect(_refit_introduction_camera)
		_set_introduction_zoom(1.0)
		_content_margin.hide()
		if shared_drawers == null:
			_stats_button.hide()
			_inventory_button.hide()
		_introduction.show()
		_introduction._proceed_button.grab_focus.call_deferred()

func _on_introduction_proceed() -> void:
	if _introduction_fading or not BuildState.introduction_pending: return
	if not _ensure_saved(): return
	_transaction_busy = true
	var saved: bool = BuildState.acknowledge_introduction()
	_transaction_busy = false
	if not saved:
		_introduction.show_save_error("Could not save your arrival. " + SaveSystem.last_error)
		return
	_introduction_fading = true
	_introduction._proceed_button.disabled = true
	_town_map.modulate.a = 0.0
	_town_map.process_mode = Node.PROCESS_MODE_DISABLED
	if CombatEffectIcons.reduced_motion:
		_set_introduction_zoom(0.0)
		_reveal_introduction_map()
		_finish_introduction()
		return
	_introduction_tween = UI_MOTION.tween(self)
	_introduction_tween.tween_property(_introduction, "modulate:a", 0.0, UI_MOTION.CONTENT)
	_introduction_tween.tween_callback(_introduction.hide)
	_introduction_tween.tween_method(_set_introduction_zoom, 1.0, 0.0, INTRO_ZOOM_SEC)
	_introduction_tween.tween_callback(_reveal_introduction_map)
	_introduction_tween.tween_property(_town_map, "modulate:a", 1.0, UI_MOTION.CONTENT)
	_introduction_tween.tween_callback(_finish_introduction)


func _refit_introduction_camera() -> void:
	if _introduction_zoom > 0.0:
		_set_introduction_zoom(_introduction_zoom)


func _set_introduction_zoom(progress: float) -> void:
	_introduction_zoom = progress
	var viewport := _background.size
	var zoom := lerpf(1.0, INTRO_ZOOM_SCALE, progress)
	var sign := MOUNTAIN_ROAD_MAP.source_point(INTRO_SIGN_UV, viewport)
	var focus := sign.lerp(viewport * INTRO_SIGN_SCREEN, progress)
	_background.scale = Vector2.ONE * zoom
	_background.position = (focus - sign * zoom).clamp(viewport * (1.0 - zoom), Vector2.ZERO)
	_town_lightning.queue_redraw()


func _reveal_introduction_map() -> void:
	_introduction.hide()
	_content_margin.show()
	_town_map.refresh(not BuildState.phase7.first_conquest.is_empty())
	_town_map.show()
	_stats_button.show()
	_inventory_button.show()


func _finish_introduction() -> void:
	_introduction_fading = false
	_town_map.modulate.a = 1.0
	_town_map.process_mode = Node.PROCESS_MODE_INHERIT
	if shared_drawers != null: shared_drawers.refresh_modal_state()
	var first := find_child("TavernDestination", true, false) as Button
	if first != null: first.grab_focus()


func _destination_background(value: String) -> Texture2D:
	if DESTINATION_ART.has(value):
		var texture := _load_town_art(DESTINATION_ART[value])
		if texture != null: return texture
	if value == "Tavern":
		return GHIT_BACKGROUND if BuildState.phase7.tutorial_completed else TAVERN_CONTENT.TAVERN_MAP_ART_TEXTURE
	return preload("res://assets/backgrounds/Ponesville.jpg")

func _load_town_art(path: String) -> Texture2D:
	if not _destination_art_cache.has(path):
		var imported := ResourceLoader.get_resource_uid(path) != ResourceUID.INVALID_ID
		var metadata := ConfigFile.new()
		# Project Manager can run before an editor scan imports new artwork.
		# Do not let a missing generated texture prevent Town from compiling.
		if metadata.load(path + ".import") == OK:
			imported = FileAccess.file_exists(str(metadata.get_value("remap", "path", "")))
		var texture: Texture2D = load(path) if imported else null
		if texture == null:
			var source := Image.load_from_file(ProjectSettings.globalize_path(path))
			if source != null and not source.is_empty(): texture = ImageTexture.create_from_image(source)
		if texture != null: _destination_art_cache[path] = texture
	return _destination_art_cache.get(path)

func _set_activity_opacity(value: float) -> void:
	_main_panel.modulate.a = value
	_title.modulate.a = value
	_back.modulate.a = value
	if _town_map != null: _town_map.modulate.a = value
	if is_instance_valid(_forge_panel) and is_instance_valid(_forge_panel.drawer):
		_forge_panel.drawer.modulate.a = value
	if is_instance_valid(_shop_reroll): _shop_reroll.modulate.a = value
	if is_instance_valid(_potion_reroll): _potion_reroll.modulate.a = value
	if is_instance_valid(_shop_skip): _shop_skip.modulate.a = value
	if is_instance_valid(_shop_sell): _shop_sell.modulate.a = value
	if _shop_story != null: _shop_story.modulate.a = value
	if _alchemist_story != null: _alchemist_story.modulate.a = value
	if _blacksmith_story != null: _blacksmith_story.modulate.a = value
	if _cathedral_story != null: _cathedral_story.modulate.a = value
	if _tavern_story != null: _tavern_story.modulate.a = value
	if _dojo_story != null: _dojo_story.modulate.a = value

func _build_tavern_story() -> void:
	_tavern_story = STORY_SCENE.instantiate()
	_tavern_story.name = "TavernExteriorStory"
	_tavern_story.use_parent_background = true
	_tavern_story.narrative_text = TAVERN_CONTENT.TAVERN_INTRO_TEXT
	_tavern_story.action_text = "Enter"
	add_child(_tavern_story)
	if shared_drawers == null: move_child(_tavern_story, _stats_drawer.get_index())
	_tavern_story.proceed_pressed.connect(_on_tavern_enter)


func _on_tavern_enter() -> void:
	if _tavern_entering or _leaving or BuildState.phase7.tutorial_completed or destination != "Tavern" or not _tavern_story.visible: return
	_tavern_entering = true
	if not _depart("tutorial"): _tavern_entering = false


func uses_adventure_drawers() -> bool:
	return BuildState.selected_class != null and not BuildState.selected_trees.is_empty()

func fixed_inventory_required() -> bool:
	return _destination_locks_inventory(destination) and (_talents == null or not _talents.visible)

func _destination_locks_inventory(value: String) -> bool:
	return (value == "Cathedral" and BuildState.cathedral_intro_beat == CATHEDRAL_STORIES.size()) or (value == "Blacksmith" and BuildState.blacksmith_intro_beat == 3)

func drawer_editing_locked() -> bool:
	return BuildState.introduction_pending or _introduction_fading or _ghit_fading or _exit_busy


func _required_story_pending() -> bool:
	return BuildState.introduction_pending or BuildState.ghit_introduction_pending or _ghit_fading

func _build_ghit_story() -> void:
	var copy = load("res://scenes/combat/contract_overlay.gd")
	_ghit_story = STORY_SCENE.instantiate()
	_ghit_story.name = "GhitIntroduction"
	_ghit_story.use_parent_background = true
	_ghit_story.narrative_text = copy.CONTRACT_GREETING_TEXT
	_ghit_story.action_text = "Hear Him Out"
	add_child(_ghit_story)
	if shared_drawers == null: move_child(_ghit_story, _stats_drawer.get_index())
	_ghit_story.proceed_pressed.connect(_on_ghit_proceed)

func _on_ghit_proceed() -> void:
	if _leaving or _ghit_fading or not BuildState.ghit_introduction_pending: return
	if not _ensure_saved(): return
	if not _ghit_pitch:
		_ghit_pitch = true
		_ghit_story._story_label.text = load("res://scenes/combat/contract_overlay.gd").CONTRACT_PITCH_TEXT
		_ghit_story.action_text = "Accept Contract Work"
		_ghit_story.clear_save_error()
		return
	_transaction_busy = true
	var saved: bool = BuildState.acknowledge_ghit_introduction()
	_transaction_busy = false
	if not saved:
		_ghit_story.show_save_error("Could not save your agreement. " + SaveSystem.last_error)
		return
	_ghit_fading = true
	_ghit_story._proceed_button.disabled = true
	_ghit_tween = UI_MOTION.tween(self)
	_ghit_tween.tween_property(_ghit_story, "modulate:a", 0.0, UI_MOTION.CONTENT)
	_ghit_tween.tween_callback(func():
		show_destination("Tavern", false)
		_main_panel.modulate.a = 0.0)
	_ghit_tween.tween_property(_main_panel, "modulate:a", 1.0, UI_MOTION.CONTENT)
	_ghit_tween.tween_callback(func():
		_ghit_fading = false
		if shared_drawers != null: shared_drawers.refresh_modal_state()
		var buttons := _body.find_children("*", "Button", true, false)
		if not buttons.is_empty(): buttons.front().release_focus())


func _preview_transitioning() -> bool:
	return _contract_preview_tween != null or (_contract_map != null and UI_MOTION.active(_contract_map))

func _on_contract_preview_visibility_changed() -> void:
	if _contract_map.visible:
		if shared_drawers != null: shared_drawers.mark_overlay_open(_contract_map)
	elif not _leaving and destination == "Tavern" and not _talents.visible:
		for button in _body.find_children("ContractOfferCard*", "Button", true, false):
			if button.get_meta("offer_id", "") == _preview_offer_id:
				button.release_focus.call_deferred()
				break

func _change_location_audio(value: String) -> void:
	if value in ["", "Road"]:
		AudioManager.transition_to_town_ambience()
	elif value == "Tavern" and BuildState.phase7.tutorial_completed:
		AudioManager.transition_to_tavern_ambience(LOCATION_AUDIO_FADE)
	else:
		AudioManager.fade_out_all_menu_audio(LOCATION_AUDIO_FADE)
	for cue in ["ShopBell", "RitualBurn"]:
		if _location_audio_players.has(cue): _location_audio_players[cue].stop()
	if _location_audio_fade != null: _location_audio_fade.kill()
	_location_audio_fade = create_tween().set_parallel()
	_location_audio_fade.tween_interval(LOCATION_AUDIO_FADE)
	for player in _location_ambience:
		if player.playing: _location_audio_fade.tween_property(player, "volume_db", -60.0, LOCATION_AUDIO_FADE)
	_location_audio_fade.chain().tween_callback(_start_location_audio.bind(value))
	if value == "Shop": _play_location_sound("ShopBell")


func _start_location_audio(value: String) -> void:
	for player in _location_ambience: player.stop()
	_location_ambience.clear()
	var tracks: Array[String] = []
	match value:
		"Alchemist": tracks = ["AlchemistMusic", "PotionBubbles"]
		"Cathedral": tracks = ["CathedralMusic"]
	if tracks.is_empty(): return
	_location_audio_fade = create_tween().set_parallel()
	for cue in tracks:
		var player := _get_location_audio_player(cue)
		if player.stream == null: continue
		player.volume_db = -60.0
		player.play()
		_location_ambience.append(player)
		_location_audio_fade.tween_property(player, "volume_db", LOCATION_AUDIO[cue][2], LOCATION_AUDIO_FADE)


func _play_location_sound(cue: String) -> void:
	var player := _get_location_audio_player(cue)
	if player.stream != null: player.play()


func _get_location_audio_player(cue: String) -> AudioStreamPlayer:
	if not _location_audio_players.has(cue):
		var settings: Array = LOCATION_AUDIO[cue]
		var path: String = settings[0]
		var stream: AudioStreamMP3
		if ResourceLoader.exists(path): stream = load(path) as AudioStreamMP3
		if stream == null: stream = AudioStreamMP3.load_from_file(ProjectSettings.globalize_path(path))
		if stream != null and settings[3]:
			stream = stream.duplicate()
			stream.loop = true
		var player := AudioStreamPlayer.new()
		player.name = cue
		player.bus = settings[1]
		player.volume_db = settings[2]
		player.stream = stream
		add_child(player)
		_location_audio_players[cue] = player
	return _location_audio_players[cue]


func _start_forge_anvil() -> void:
	if _forge_anvil_cadence != null: return
	if _forge_anvil_players.is_empty():
		var stream: AudioStream
		if ResourceLoader.exists(FORGE_ANVIL_SOUND):
			stream = load(FORGE_ANVIL_SOUND) as AudioStream
		if stream == null:
			stream = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(FORGE_ANVIL_SOUND))
		if stream == null: return
		for level in [-22.0, -25.0]:
			var player := AudioStreamPlayer.new()
			player.bus = AudioManager.EFFECTS_BUS
			player.volume_db = level
			player.stream = stream
			add_child(player)
			_forge_anvil_players.append(player)
		_forge_imbue_player = AudioStreamPlayer.new()
		_forge_imbue_player.name = "ForgeImbue"
		_forge_imbue_player.bus = AudioManager.EFFECTS_BUS
		_forge_imbue_player.volume_db = -12.0
		_forge_imbue_player.stream = stream
		add_child(_forge_imbue_player)
	_schedule_forge_anvil(FORGE_ANVIL_FIRST_DELAY)


func _schedule_forge_anvil(delay: float) -> void:
	_forge_anvil_cadence = create_tween().set_ignore_time_scale(true)
	_forge_anvil_cadence.tween_interval(delay)
	_forge_anvil_cadence.tween_callback(_forge_anvil_players[0].play)
	_forge_anvil_cadence.tween_interval(FORGE_ANVIL_HIT_SPACING)
	_forge_anvil_cadence.tween_callback(_forge_anvil_players[1].play)
	_forge_anvil_cadence.tween_callback(_schedule_forge_anvil.bind(FORGE_ANVIL_PERIOD - FORGE_ANVIL_HIT_SPACING))


func _stop_forge_anvil() -> void:
	if _forge_anvil_cadence != null:
		_forge_anvil_cadence.kill()
		_forge_anvil_cadence = null
	for player in _forge_anvil_players:
		player.stop()
	if _forge_imbue_player != null: _forge_imbue_player.stop()


func _blacksmith() -> void:
	if BuildState.blacksmith_intro_beat < 3:
		_main_panel.hide()
		_title.text = ""
		_blacksmith_story._story_label.text = BLACKSMITH_STORIES[BuildState.blacksmith_intro_beat]
		_blacksmith_story.clear_save_error()
		_blacksmith_story.modulate.a = 0.0 if _navigation_busy else 1.0
		_blacksmith_story.show()
		if shared_drawers != null: shared_drawers.inventory.close_drawer(true)
		return
	_forge_panel = FORGE_PANEL.new()
	_forge_panel.name = "ForgeInterface"
	_forge_panel.drawer_host = _shop_stage
	_forge_panel.selection_changed.connect(_gear_panel.set_service_item)
	_forge_panel.artwork = _load_town_art("res://assets/backgrounds/forge_interface.png")
	_forge_panel.can_transact = _can_confirm_blacksmith
	_forge_panel.commit_transaction = _commit_blacksmith
	_body.add_child(_forge_panel)
	_fit_forge_panel.call_deferred()

func _fit_forge_panel() -> void:
	if destination not in ["Blacksmith", "Cathedral"]: return
	var padding := _main_panel.get_theme_stylebox("panel").get_minimum_size()
	_main_panel.custom_minimum_size.x = CardStyle.SERVICE_ART_WIDTH + padding.x
	_main_panel.custom_minimum_size.y = minf(_body.get_combined_minimum_size().y + padding.y, _layout_row.size.y)
	_main_panel.size = _main_panel.custom_minimum_size
	var service_width := _main_panel.size.x
	if destination == "Blacksmith":
		service_width += FORGE_PANEL.DRAWER_GAP + FORGE_PANEL.DRAWER_WIDTH
	_main_panel.position = Vector2((size.x - service_width) * 0.5, (size.y - _main_panel.size.y) * 0.5)
	if destination == "Blacksmith" and is_instance_valid(_forge_panel):
		_forge_panel.position_drawer(Rect2(_main_panel.position, _main_panel.size))

func _cathedral() -> void:
	if BuildState.cathedral_intro_beat < CATHEDRAL_STORIES.size():
		_main_panel.hide()
		_title.text = ""
		_cathedral_story._story_label.text = CATHEDRAL_STORIES[BuildState.cathedral_intro_beat]
		_cathedral_story.clear_save_error()
		_cathedral_story.modulate.a = 0.0 if _navigation_busy else 1.0
		_cathedral_story.show()
		if shared_drawers != null: shared_drawers.inventory.close_drawer(true)
		return
	_cathedral_panel = CATHEDRAL_OFFERING.new()
	_cathedral_panel.name = "CathedralOffering"
	_cathedral_panel.artwork = _load_town_art("res://assets/backgrounds/church_interface.png")
	_cathedral_panel.hud_host = _shop_stage
	if shared_drawers != null: _cathedral_panel.blessing_target = shared_drawers.blessing_target
	_cathedral_panel.can_select = inventory_service_available
	_cathedral_panel.can_transact = _can_confirm_cathedral
	_cathedral_panel.commit_ritual = _commit_cathedral
	_cathedral_panel.commit_reward = _commit_cathedral_reward
	_cathedral_panel.selection_changed.connect(_gear_panel.set_service_item)
	_body.add_child(_cathedral_panel)
	_fit_forge_panel.call_deferred()

func _close_forge_overlays() -> void:
	GEAR_DRAG.cancel_in(get_viewport())
	if is_instance_valid(_cathedral_panel): _cathedral_panel.close_confirmation()
	if not is_instance_valid(_forge_panel): return
	_forge_panel.dismiss_picker()
	_forge_panel.close_confirmation()

func _can_confirm_blacksmith() -> bool:
	return destination == "Blacksmith" and BuildState.blacksmith_intro_beat == 3 and not _blacksmith_story_transitioning and not _leaving and not _navigation_busy and not _transaction_busy and not _exit_busy and not _talents.visible and _ensure_saved()

func _commit_blacksmith(action: String, item_id: String, token: String, fee: int, revision: int, action_id: String, remember_skip: bool = false) -> bool:
	_transaction_busy = true
	var committed: bool = BuildState.commit_blacksmith(action, item_id, token, fee, revision, action_id, destination, remember_skip)
	_transaction_busy = false
	if committed and action == "forge" and _forge_imbue_player != null: _forge_imbue_player.play()
	return committed

func _can_confirm_cathedral() -> bool:
	return destination == "Cathedral" and is_instance_valid(_cathedral_panel) and not _cathedral_story_transitioning and not _leaving and not _navigation_busy and not _transaction_busy and not _exit_busy and not _talents.visible and _ensure_saved()

func _commit_cathedral(item_id: String, level: int, fee: int, revision: int, action_id: String) -> bool:
	_transaction_busy = true
	var committed: bool = BuildState.commit_cathedral(item_id, level, fee, revision, action_id, destination)
	_transaction_busy = false
	if committed: _play_location_sound("RitualBurn")
	return committed

func _commit_cathedral_reward(item_id: String, claim: bool, revision: int, action_id: String) -> bool:
	_transaction_busy = true
	var committed: bool = BuildState.resolve_cathedral_reward(item_id, claim, revision, action_id)
	_transaction_busy = false
	return committed
