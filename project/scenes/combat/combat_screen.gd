extends Control

const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")
const CONTRACT_OFFER_CARD = preload("res://scripts/ui/contract_offer_card.gd")
## Full-screen combat presentation. Drawers/navigation remain owned by GameRoot;
## this screen owns the stage, compact preparation controls and result overlays.

signal town_pressed
var _reward_continue_busy := false
signal main_menu_pressed
signal adventure_restart_pressed
signal save_and_quit_pressed
signal combat_log_ready(result: CombatResolver.CombatResult, monster: Monster)
signal combat_log_preview_changed(enabled: bool)

const CHARACTER_STATS_SCENE := preload("res://scenes/combat/character_stats_panel.tscn")
const ENEMY_SCENE := preload("res://scenes/combat/enemy_panel.tscn")
const ACTIVE_TALENTS_SCENE := preload("res://scenes/combat/active_talents_panel.tscn")
const AVAILABLE_SKILLS_SCENE := preload("res://scenes/combat/available_skills_panel.tscn")
const SKILL_BUILD_SCENE := preload("res://scenes/combat/skill_build_panel.tscn")
const GEAR_SCENE := preload("res://scenes/combat/gear_panel.tscn")
const TALENT_OVERLAY_SCENE := preload("res://scenes/combat/talent_overlay.tscn")
const STORY_OVERLAY_SCENE := preload("res://scenes/combat/story_overlay.tscn")
const SECONDARY_SUBCLASS_OVERLAY_SCENE := preload("res://scenes/combat/secondary_subclass_overlay.tscn")
const REWARD_CHOICE_OVERLAY_SCENE := preload("res://scenes/combat/reward_choice_overlay.tscn")
const SHOP_OVERLAY_SCENE := preload("res://scenes/combat/shop_overlay.tscn")
const CONTRACT_OVERLAY_SCENE := preload("res://scenes/combat/contract_overlay.tscn")
const MAP_OVERLAY_SCENE := preload("res://scenes/combat/map_overlay.tscn")
const COMBAT_STAGE_SCRIPT := preload("res://scripts/ui/combat_stage.gd")
const COMBAT_STATUS_ICONS := preload("res://scripts/ui/combat_status_icons.gd")
const TAVERN_FIREPLACE_GLOW_OVERLAY_SCRIPT := preload("res://scripts/ui/tavern_fireplace_glow_overlay.gd")
const CONTRACT_MOON_BAT_OVERLAY_SCRIPT := preload("res://scripts/ui/contract_moon_bat_overlay.gd")
const FLOW_TEXT := preload("res://scripts/ui/adventure_flow_text.gd")
const COMBAT_STATUS_ICON_SIZE := Vector2(22, 22)
const COMBAT_STATUS_FONT_SIZE := 24
const HUD_HEALTH_ICON := preload("res://assets/combat_ui_icons/enemy_health.png")
static var HUD_ARMOR_ICON: Texture2D = GameIcons.icon_for("defense.armor")
static var HUD_RESISTANCE_ICON: Texture2D = GameIcons.icon_for("defense.resistance")
static var HUD_POISON_ICON: Texture2D = GameIcons.icon_for("status.poison")
static var HUD_SHRED_ICON: Texture2D = GameIcons.icon_for("status.shred")
static var HUD_DECAY_ICON: Texture2D = GameIcons.icon_for("status.decay")
static var MECHANIC_DODGE_ICON: Texture2D = GameIcons.icon_for("defense.dodge")
static var MECHANIC_CRIT_NEGATION_ICON: Texture2D = GameIcons.icon_for("defense.crit_negation")
static var MECHANIC_BLOCK_ICON: Texture2D = GameIcons.icon_for("defense.block")
static var MECHANIC_ABSORB_ICON: Texture2D = GameIcons.icon_for("defense.absorb")
static var MECHANIC_CLEANSE_ICON: Texture2D = GameIcons.icon_for("defense.cleanse")
static var MECHANIC_SUPPRESS_ICON: Texture2D = GameIcons.icon_for("defense.suppress")
static var MECHANIC_SLOW_ICON: Texture2D = GameIcons.icon_for("defense.slow")
static var MECHANIC_STUN_ICON: Texture2D = GameIcons.icon_for("defense.stun")
static var MECHANIC_INTERRUPT_ICON: Texture2D = GameIcons.icon_for("defense.interrupt")
const UI_GOLD_ICON := preload("res://assets/ui/icons/gold.png")
const REWARD_FLIGHT_SEC := 0.28
const REWARD_FLIGHT_ARC := 26.0
const REWARD_FLIGHT_Z_INDEX := 1900
const UI_CLOCK_ICON_PATH := "res://assets/ui/icons/clock.png"
const ENEMY_HEALTH_BAR := preload("res://scripts/ui/enemy_health_bar.gd")
const FIGHT_TIMER_ICON_SIZE := Vector2(28, 28)
const FIGHT_TIMER_FONT_SIZE := 26
const FIGHT_TIMER_BADGE_SIZE := Vector2(112, 46)
const TOP_ACTION_BUTTON_SIZE := Vector2(56, 56)
const SETTINGS_BUTTON_RESERVED_WIDTH := 50.0
const TOP_BAR_CHROME_Z_INDEX := 900
const MAP_OVERLAY_Z_INDEX := TOP_BAR_CHROME_Z_INDEX + 10
const TOP_MODAL_OVERLAY_Z_INDEX := MAP_OVERLAY_Z_INDEX + 20
const REWARD_CHOICE_INITIAL_REVEAL_DELAY_SEC := 0.55

const SIDE_COLUMN_WIDTH := 300
const SCREEN_MARGIN := 16
const PANEL_SEPARATION := 16
const CARD_TITLE_FONT_SIZE := 20
const VICTORY_TITLE_FONT_SIZE := 36
const VICTORY_REWARD_FONT_SIZE := 24
const VICTORY_REWARD_ICON_SIZE := Vector2(34, 34)
const COMBAT_CONTENT_SEPARATION := 8
const COMBAT_BUTTON_BAND_FALLBACK_HEIGHT := 94.0
const RESULT_OVERLAY_Z_INDEX := 20
const CONTRACT_ABANDON_LINES := {
	"Haunted Forest": "The woods can be scary by yourself.",
	"Cave": "Who knew you were claustrophobic.",
	"Ruined Keep": "The dust triggering your allergies?",
	"Ancient Ruins": "Money is overrated.",
	"Swamp": "The swamp was getting under your skin.",
	"Graveyard": "The dead can keep their secrets.",
}
const COMBAT_BUTTON_ROW_DEFAULT_Z_INDEX := 0
const COMBAT_BUTTON_ROW_Z_INDEX := 30
const OUTCOME_TITLE_FONT_SIZE := 24
const OUTCOME_LOSS_COLOR := UIColors.OUTCOME_LOSS
const BACKDROP_COLOR := UIColors.OVERLAY_BACKDROP

# -- Combat playback tuning (user-requested combat-playback addition,
# 2026-07-19). Every knob for the first-draft adjustment round lives here:
# playback speeds, HP-bar tween snappiness, and the comic-book skill-popup
# font sizes/colors/motion. The playback timeline itself is driven by
# CombatPlayback (scripts/ui/combat_playback.gd); these constants only shape
# how each fired event LOOKS. --
## Combat-playback adjustment round 1 (2026-07-19): a short pause between
## the timeline finishing and _reveal_fight_outcome() actually running, so
## the last spawned popup's float+fade (CombatPopupLayer.POPUP_DURATION_SEC
## 1.35s, fading after POPUP_FADE_DELAY_SEC 0.45s) has visibly finished before the
## outcome banner/recap pops in on top of it. Deliberately a little under
## the full 0.9s popup lifetime rather than a full match -- close enough
## that the last popup reads as "done" without adding a full extra second
## of dead air after every fight. Skipped entirely in instant_playback mode
## and when the reveal was reached via the Skip button (no popups spawn
## during a skip flush, so there is nothing left to outlast) -- see
## _on_playback_finished().
const PLAYBACK_OUTCOME_REVEAL_DELAY_SEC := 0.75
const PLAYER_DEFEAT_POSE_HOLD_SEC := 1.0
const TAVERN_BACKGROUND_TEXTURE := preload("res://assets/backgrounds/tavern_dummy_background_2.jpg")
const CONTRACT_BACKGROUND_TEXTURE := preload("res://assets/backgrounds/contract_exterior.jpg")
const MOUNTAIN_ROAD_MAP = preload("res://scripts/ui/mountain_road_preview.gd")
const MOUNTAIN_ROUND_PANEL = preload("res://scripts/ui/mountain_round_panel.gd")
const HERMIT := "mysterious_hermit"
const PUMACORN := "pumacorn"
const HARPEE := "banshee_harpee"
const HARPEE_CURSE_ICON_PATH := "res://assets/combat_ui_icons/harpee_cooldown_hourglass.png"
const HARPEE_CORRUPTED_ICON_PATH := "res://assets/combat_ui_icons/harpee_corrupted_hourglass.png"
const HARPEE_CURSE_ICON_BOUNDS := Rect2(52, 20, 152, 212)
const HARPEE_CORRUPTED_ICON_BOUNDS := Rect2(286, 126, 683, 1024)
const HERMIT_STUDY_ICON_PATH := "res://assets/combat_ui_icons/hermit_study.png"
const HERMIT_ADAPTATION_ICON_PATH := "res://assets/combat_ui_icons/hermit_adaptation.png"
const FINALE_OFFERINGS = preload("res://scripts/systems/finale_offering_catalog.gd")
const BIOME_BACKGROUND_TEXTURE_PATHS := {
	"Swamp": "res://assets/backgrounds/biomes/swamp.jpg",
	"Cave": "res://assets/backgrounds/biomes/cave.jpg",
	"Graveyard": "res://assets/backgrounds/biomes/graveyard.jpg",
	"Haunted Forest": "res://assets/backgrounds/biomes/forest.jpg",
	"Ruined Keep": "res://assets/backgrounds/biomes/keep.jpg",
	"Ancient Ruins": "res://assets/backgrounds/biomes/ruins.jpg",
}
const TAVERN_BACKGROUND_TINT := UIColors.SCRIM_SOFT


var _talents_button: Control
var _map_available := true
var shared_drawers
var _stats_button: Button
var _inventory_button: Button
var _wallet_label: Label
var _character_drawer
var _equipment_drawer
var _talent_suspended_overlays: Array[Control] = []
var _available_skills_panel
var _dismissal_stack: Array[Control] = []
var _overlay_focus := {}
var _status_label: Label
var _outcome_title_label: Label
var _seed_label: Label
var _phase_label: Label
var _lock_label: Label
var _next_action_label: Label
var _fight_button_row: HBoxContainer
var _flee_button: Button
var _retry_button: Button
var _restart_adventure_button: Button
var _skill_cluster: VBoxContainer
var _combat_content: VBoxContainer
var _category_preview
var _map_overlay
var _mountain_overlay: ColorRect
var _mountain_map
var _mountain_round_panel: MOUNTAIN_ROUND_PANEL
var _finale_overlay: ColorRect
var _finale_panel: PanelContainer
var _playback_harpee_curses: Dictionary = {}
var _playback_harpee_rotation: Array[Skill] = []
var _playback_harpee_cooldown_factor := 1.0
var _playback_finale_signature: Dictionary = {}
var _harpee_icons: Dictionary = {}
var _talent_overlay
var _contract_offer_after_talents := false
var _story_overlay
var _tavern_arrival: Control
var _tavern_arrival_story: Control
var _tavern_arrival_tween: Tween
var _tavern_arrival_transitioning := false
var _tavern_arrival_header: Control
var _contract_overlay
var _victory_overlay: Control
var _victory_center: Control
var _victory_combat_dim: ColorRect
var _victory_stack: Control
var _victory_title_label: Label
var _victory_top_rule: ColorRect
var _outcome_message_label: Label
var _victory_recap_label: Label
var _victory_reward_row: HBoxContainer
var _victory_button_row: HBoxContainer
var _outcome_retry_button: Button
var _outcome_restart_button: Button
var _outcome_title_button: Button
var _recap_label: Label
# -- Enemy status HUD (user-requested combat-HUD addition, 2026-07-18):
# compact enemy name/health-bar/status-row/info-line block anchored at the
# top of the black Combat panel, leaving the panel's center free for the
# future fight-action animations that black space is reserved for. --
var _enemy_hud: VBoxContainer
var _fight_timer_badge: PanelContainer
var _fight_timer_label: Label
var _hud_name_label: Label
var _hud_hp_text_label: Label
var _hud_health_bar: ProgressBar
var _hud_effect_row: FlowContainer
var _hud_control_row: FlowContainer
var _potion_defense_restore: Dictionary = {}
var _hud_status_row: FlowContainer
var _hud_status_chips := {}
var _reuse_playback_status_chips := false
var _playback_status_tooltips := {}
var _hud_info_label: Label
var _hud_resist_label: Label
var _hud_armor_icon: TextureRect
var _hud_resist_icon: TextureRect
var _elemental_dodge_tint: ShaderMaterial
## Combat resolves synchronously in one CombatResolver.resolve() call, so
## the HUD can't animate live values mid-fight. Instead it has exactly two
## display states: pre-fight (full HP / base armor / base resist / zero
## stacks, from the current Monster resource) and post-fight (the resolved
## outcome, derived from the stored CombatResult below). _hud_result is
## cleared at every new-fight setup transition, the same call sites that
## clear the T7 recap label. Not persisted across save/load, matching the
## combat log overlay's existing behavior.
var _hud_result: CombatResolver.CombatResult = null
var _hud_result_monster: Monster = null
# -- Real-time combat playback (user-requested combat-playback addition,
# 2026-07-19). Combat still resolves synchronously and BuildState still
# commits gameplay state immediately in _on_fight_pressed() -- ONLY the visual
# reveal (HUD post-fight state, victory banner, outcome presentation, recap)
# waits for the playback timeline to finish. instant_playback collapses the
# whole playback to the pre-playback behavior: it defaults to true under the
# headless display server so every existing headless test keeps observing
# post-fight UI state synchronously, while the real game window gets 1x
# playback; tests that exercise playback itself set it to false explicitly. --
var instant_playback: bool = DisplayServer.get_name() == "headless"
## Raised BEFORE BuildState.finish_fight() runs (see _on_fight_pressed()) so
## a run_state_changed refresh it emits doesn't clobber the animated HUD --
## that ordering need is why this flag stays here instead of being owned or
## mirrored by _playback_presenter. See combat_playback_presenter.gd's
## header for the full rationale.
var _playback_active := false
var _playback_contract_traversal_active := false
var _current_playback_slow := 0.0
var _contract_route_player_entered := false
var _playback_presenter: CombatPlaybackPresenter
var _playback_controls: PlaybackControls
var hud_status_chip_flash_count := 0
var _player_effects: VBoxContainer
var _applied_potion_row: HBoxContainer
var _cathedral_playback_blessings: Variant = null
var _applied_potion_icons: Dictionary = {}
var _effect_icons: CombatEffectIcons
var _skip_playback_on_fight := false
var _skill_build_panel
var _gear_panel
var _active_talents_panel
## Session presentation choice survives the combat scenes recreated by Town.
## It is independent of Adventure and Practice save payloads.
const PLAYBACK_PREFERENCES = preload("res://scripts/ui/combat_playback_preferences.gd")
var _last_playback_speed: float = PLAYBACK_PREFERENCES.speed
var _preparation_warmup_finished := false
var _fight_start_pending := false
var _combat_window: PanelContainer
var _tavern_background: TextureRect
const ROAD_ENCOUNTER_INTRO = preload("res://scripts/ui/road_encounter_intro.gd")
const DRAGON_VICTORY_SEQUENCE = preload("res://scripts/ui/dragon_victory_sequence.gd")
var _dragon_victory_sequence: Control
var _dragon_death_played := false
var _dragon_hit_fade_started := false
var _dragon_finisher_cast: CombatResolver.CastEvent
var _retire_peak_button: Button
signal peak_return_pressed
signal encounter_interface_revealing(duration: float)
signal encounter_interface_revealed
signal encounter_interface_hidden
var road_departure_intro := ""
var _road_intro: ROAD_ENCOUNTER_INTRO
var _queen_offering_ready := false
var _mountain_entry_transitioning := false
var _mountain_victory_handoff := false
var _combat_world: Control
var _tavern_fireplace_overlay
var _contract_moon_bat_overlay
var _tavern_background_tint: ColorRect
var _scenic_texture_cache := {}
var _combat_play_area: Control
var _combat_stage
var _popup_layer: CombatPopupLayer
var _reward_label: Label
var _reward_gold_icon: TextureRect
var _reward_talent_icon: TextureRect
var _continue_button: Button
var _shop_overlay
var _reward_choice_overlay
var _secondary_subclass_overlay
var _enemy_panel
var _confirm_dialog: ConfirmationDialog
var _last_inventory_blocked_source: Control = null
var _reward_choice_reveal_active := false
var _reward_choice_reveal_generation := 0
var _reward_choice_reveal_buttons: Array[Button] = []
var _reward_choice_capacity_warning := false
var _reward_upgrade_effects: Array[Control] = []


func _ready() -> void:
	var canvas := ColorRect.new()
	canvas.name = "ScreenCanvas"
	canvas.color = UIColors.BACKGROUND
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(canvas)

	add_child(_build_combat_window())
	_combat_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Keep both preparation strips compact, centered and independent of drawers.
	# Scaling the existing controls preserves tooltips, slot input and playback.
	_skill_cluster = VBoxContainer.new()
	_skill_cluster.name = "CombatSkillCluster"
	_skill_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_cluster.add_theme_constant_override("separation", 8)
	add_child(_skill_cluster)
	_available_skills_panel = AVAILABLE_SKILLS_SCENE.instantiate()
	_skill_cluster.add_child(_available_skills_panel)
	_skill_build_panel = SKILL_BUILD_SCENE.instantiate()
	_skill_cluster.add_child(_skill_build_panel)
	_skill_build_panel._title_label.add_theme_font_size_override("font_size", 24)
	_skill_cluster.minimum_size_changed.connect(_sync_combat_play_area_reserved_height)

	# Retained metadata APIs live in tooltips instead of a dashboard header.
	for field in ["_phase_label", "_lock_label", "_wallet_label", "_seed_label", "_next_action_label"]:
		var label := Label.new()
		label.hide()
		add_child(label)
		set(field, label)

	_playback_presenter = CombatPlaybackPresenter.new()
	_playback_presenter.cleanse_progress_changed.connect(_set_cleanse_progress)
	_playback_presenter.clock_frost = _fight_timer_badge.get_node("ArcticClockAura")
	_playback_presenter.effect_icons = _effect_icons
	_playback_presenter.set_combat_stage(_combat_stage)
	_playback_presenter.set_skill_build_panel(_skill_build_panel)
	_playback_presenter.set_popup_layer(_popup_layer)
	_playback_presenter.set_hud_widgets(_hud_hp_text_label, _hud_health_bar, _hud_info_label, _hud_resist_label, _clear_hud_status_chips, _add_hud_status_chip, _flash_hud_status_chips, _refresh_defense_tooltips)
	_playback_presenter.finished.connect(_on_playback_finished)
	_playback_presenter.gold_stolen_played.connect(_on_playback_gold_stolen)
	_playback_presenter.cast_played.connect(_on_mountain_cast_played)
	_playback_presenter.finale_damage_played.connect(_on_finale_damage_played)
	_playback_presenter.finale_healing_played.connect(_mountain_round_panel.update_finale_healing)
	add_child(_playback_presenter)

	# Retain its fight-control/presenter API without a permanent setup panel.
	_enemy_panel = ENEMY_SCENE.instantiate()
	_enemy_panel.fight_pressed.connect(_on_fight_requested)
	add_child(_enemy_panel)
	_enemy_panel.hide()

	# enemy_panel.gd builds its Fight button but deliberately never adds it
	# to its own tree -- it lives in the centered row above instead. Reparented
	# via the panel's public fight_button() accessor rather than reaching
	# into its private field.
	var fight_button: Button = _enemy_panel.fight_button()
	_fight_button_row.add_child(fight_button)
	_flee_button.reparent(_fight_button_row)
	# Use the same compact padding in every state so the row stays still.
	for button: Button in [fight_button, _flee_button]:
		CardStyle.use_compact_combat_padding(button)
	var action_size := fight_button.get_combined_minimum_size().max(_flee_button.get_combined_minimum_size())
	fight_button.custom_minimum_size = action_size
	_flee_button.custom_minimum_size = action_size
	# Keep the left-aligned icon and label together within the shared button width.
	var flee_label_width := _flee_button.get_theme_font("font").get_string_size(_flee_button.text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, _flee_button.get_theme_font_size("font_size")).x
	var flee_content_width := flee_label_width + _flee_button.get_theme_constant("icon_max_width") +		+ _flee_button.get_theme_constant("h_separation")
	CardStyle.use_compact_combat_padding(_flee_button, maxf(5.0, floorf((action_size.x - flee_content_width) * 0.5)))
	_sync_combat_play_area_reserved_height()
	call_deferred("_sync_combat_play_area_reserved_height")

	_gear_panel = shared_drawers.gear_panel if shared_drawers != null else GEAR_SCENE.instantiate()
	_gear_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_drawers()


	_build_confirm_dialog()
	_build_victory_overlay()
	_shop_overlay = SHOP_OVERLAY_SCENE.instantiate()
	_shop_overlay.buy_pressed.connect(_on_shop_buy_pressed)
	_shop_overlay.reroll_pressed.connect(_on_shop_reroll_pressed)
	_shop_overlay.continue_pressed.connect(_on_shop_continue_pressed)
	add_child(_shop_overlay)
	_shop_overlay._focus_dimmer.clear_control = _gear_panel
	preload("res://scripts/ui/play_area_focus.gd").fit_below(_shop_overlay, _combat_window)
	_reward_choice_overlay = REWARD_CHOICE_OVERLAY_SCENE.instantiate()
	_reward_choice_overlay.skip_pressed.connect(_on_reward_choice_skip_pressed)
	add_child(_reward_choice_overlay)
	resized.connect(_fit_reward_inventory_layout)
	_reward_choice_overlay.visibility_changed.connect(func():
		if not _reward_choice_overlay.visible:
			_cancel_reward_upgrade_effects()
			_reward_choice_reveal_generation += 1
			_reward_choice_reveal_active = false
			AudioManager.cancel_magic_find_sfx()
	)
	_map_overlay = MAP_OVERLAY_SCENE.instantiate()
	_map_overlay.tavern_proceed_pressed.connect(_on_tavern_proceed_pressed)
	_map_overlay.contract_offer_pressed.connect(_on_contract_map_pressed)
	_map_overlay.contract_back_requested.connect(_on_contract_back_requested)
	_map_overlay.contract_abandon_requested.connect(_on_contract_abandon_requested)
	_map_overlay.route_node_pressed.connect(_on_contract_route_node_pressed)
	add_child(_map_overlay)
	_map_overlay.z_index = MAP_OVERLAY_Z_INDEX
	if BuildState.is_mountain_ascent():
		_build_mountain_overlay()
		_build_finale_overlay()
		for control in [_combat_window, _hud_health_bar, _fight_button_row]:
			control.item_rect_changed.connect(_sync_mountain_result_layout, CONNECT_DEFERRED)
	_talent_overlay = TALENT_OVERLAY_SCENE.instantiate()
	_talent_overlay.secondary_tree_chosen.connect(_on_talent_secondary_tree_chosen)
	_talent_overlay.visibility_changed.connect(_on_talent_overlay_visibility_changed)
	add_child(_talent_overlay)
	_talent_overlay.z_index = TOP_MODAL_OVERLAY_Z_INDEX

	_story_overlay = STORY_OVERLAY_SCENE.instantiate()
	_story_overlay.proceed_pressed.connect(_on_intro_story_proceed_pressed)
	add_child(_story_overlay)
	_build_tavern_arrival()
	_contract_overlay = CONTRACT_OVERLAY_SCENE.instantiate()
	_contract_overlay.accept_requested.connect(_on_contract_accept_requested)
	_contract_overlay.route_requested.connect(_on_contract_route_requested)
	add_child(_contract_overlay)
	_secondary_subclass_overlay = SECONDARY_SUBCLASS_OVERLAY_SCENE.instantiate()
	_secondary_subclass_overlay.tree_chosen.connect(_on_secondary_tree_pressed)
	add_child(_secondary_subclass_overlay)
	for overlay in [_map_overlay, _talent_overlay]:
		overlay.visibility_changed.connect(_track_overlay_visibility.bind(overlay))
	if _mountain_overlay != null:
		_mountain_overlay.visibility_changed.connect(_track_overlay_visibility.bind(_mountain_overlay))
		_mountain_overlay.visibility_changed.connect(func(): _gear_panel.refresh_potion_belt.call_deferred())
	_category_preview = preload("res://scripts/ui/skill_category_preview.gd").new()
	_category_preview.screen = self
	add_child(_category_preview)
	BuildState.build_changed.connect(_on_build_state_changed)
	BuildState.run_state_changed.connect(_on_run_state_changed)
	BuildState.lock_changed.connect(_update_header_status)
	# A loaded save can resume directly into a terminal outcome (e.g. a
	# do-over still pending, or a contract already failed/won at save time).
	# _apply_outcome_presentation() no-ops for RunOutcome.NONE, so this is
	# safe for the normal fresh-run case too.
	_apply_outcome_presentation(BuildState.run_outcome)
	_update_header_status()
	resized.connect(_sync_combat_header_layout)
	_sync_combat_header_layout()
	_refresh_enemy_hud()
	if not road_departure_intro.is_empty(): _stage_road_intro(road_departure_intro)
	# Warm first-use sprite frames during preparation, then advance playback.
	_combat_stage.begin_preparation_warmup()
	_playback_controls.set_active_speed(_last_playback_speed)
	set_process(not instant_playback)
	call_deferred("_show_initial_map_if_needed")
	call_deferred("_show_pending_finale_choice")


## Kept here (not moved to a _process() on _playback_presenter) specifically
## so headless tests can keep driving frame advancement by calling
## combat_screen._process(delta) directly in single-shot scripts with no
## real running game loop -- see combat_playback_presenter.gd's header.
func _process(delta: float) -> void:
	if not _playback_active:
		if not _preparation_warmup_finished and _combat_stage != null:
			_preparation_warmup_finished = _combat_stage.advance_preparation_warmup(2000)
			if _preparation_warmup_finished: set_process(false)
		return
	_playback_presenter.advance(delta)
	if _playback_active and not _potion_defense_restore.is_empty() and _playback_presenter.elapsed_ms() >= _potion_defense_restore.time_ms:
		_refresh_enemy_effect_chips(_potion_defense_restore.enemy, _potion_defense_restore.reductions)
		_potion_defense_restore.clear()
	_update_playback_time_label()


## An unframed full-screen stage, with HUD and controls above the artwork.
func _build_combat_window() -> PanelContainer:
	var window := PanelContainer.new()
	window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	window.name = "FullScreenCombat"
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var layers := Control.new()
	layers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(layers)
	_combat_window = window
	_combat_world = Control.new()
	_combat_world.name = "CombatWorld"
	_combat_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layers.add_child(_combat_world)
	_combat_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_tavern_background = TextureRect.new()
	_tavern_background.texture = TAVERN_BACKGROUND_TEXTURE
	_tavern_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tavern_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_tavern_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tavern_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tavern_background.visible = false
	_combat_world.add_child(_tavern_background)

	_tavern_fireplace_overlay = TAVERN_FIREPLACE_GLOW_OVERLAY_SCRIPT.new()
	_tavern_fireplace_overlay.name = "TavernFireplaceGlowOverlay"
	_tavern_fireplace_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tavern_fireplace_overlay.bind_background(_tavern_background)
	_tavern_fireplace_overlay.visible = false
	_combat_world.add_child(_tavern_fireplace_overlay)

	_contract_moon_bat_overlay = CONTRACT_MOON_BAT_OVERLAY_SCRIPT.new()
	_contract_moon_bat_overlay.name = "ContractMoonBatOverlay"
	_contract_moon_bat_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_contract_moon_bat_overlay.bind_background(_tavern_background)
	_contract_moon_bat_overlay.visible = false
	_combat_world.add_child(_contract_moon_bat_overlay)

	_tavern_background_tint = ColorRect.new()
	_tavern_background_tint.color = TAVERN_BACKGROUND_TINT
	_tavern_background_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tavern_background_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tavern_background_tint.visible = false
	_combat_world.add_child(_tavern_background_tint)

	_combat_play_area = Control.new()
	_combat_play_area.name = "CombatPlayArea"
	_combat_play_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat_play_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_world.add_child(_combat_play_area)

	_combat_stage = COMBAT_STAGE_SCRIPT.new()
	_combat_stage.name = "CombatStage"
	_combat_stage.safe_top_px = 180.0
	_combat_stage.player_stage_grid = Vector2(-0.65, 2.8)
	_combat_stage.enemy_stage_grid = Vector2(0.65, 2.45)
	_combat_stage.safe_bottom_px = 28.0
	_combat_stage.actor_names_visible = false
	_combat_play_area.add_child(_combat_stage)

	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.anchor_left = 0.06
	content.anchor_right = 0.94
	content.offset_top = 74
	content.add_theme_constant_override("separation", COMBAT_CONTENT_SEPARATION)
	layers.add_child(content)
	_combat_content = content

	_playback_controls = PlaybackControls.new()
	_playback_controls.name = "PlaybackControls"
	_playback_controls.speed_selected.connect(_set_playback_speed)
	_playback_controls.skip_pressed.connect(_on_playback_skip_pressed)

	# Enemy status HUD, pinned directly under the panel title so the black
	# center of the window stays clear for future fight-action animations.
	content.add_child(_build_enemy_hud())

	_outcome_title_label = Label.new()
	_outcome_title_label.visible = false
	_outcome_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outcome_title_label.theme_type_variation = &"PanelHeader"
	_outcome_title_label.add_theme_font_size_override("font_size", OUTCOME_TITLE_FONT_SIZE)
	content.add_child(_outcome_title_label)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.text = "Assemble your build and press FIGHT!"
	_status_label.visible = false
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(_status_label)

	# Kept for non-overlay outcome checks and legacy direct presentation calls;
	# live fight results now use the combat-window overlay built below.
	_recap_label = Label.new()
	_recap_label.visible = false
	_recap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_recap_label)

	_retry_button = Button.new()
	_retry_button.text = FLOW_TEXT.ACTION_RETRY_ENCOUNTER
	_retry_button.visible = false
	_retry_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_retry_button.pressed.connect(_on_retry_pressed)
	content.add_child(_retry_button)
	_flee_button = Button.new()
	_flee_button.name = "FleeEncounterButton"
	_flee_button.text = "Flee"
	_flee_button.icon = GameIcons.load_texture("res://assets/ui/icons/flee_speed_lines.png")
	_flee_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_flee_button.expand_icon = true
	_flee_button.add_theme_constant_override("icon_max_width", 32)
	_flee_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_flee_button.pressed.connect(_on_flee_pressed)
	# Reparented into the centered Fight/Flee row in _ready.
	content.add_child(_flee_button)

	_restart_adventure_button = Button.new()
	_restart_adventure_button.text = FLOW_TEXT.ACTION_RESTART_ADVENTURE
	_restart_adventure_button.visible = false
	_restart_adventure_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_restart_adventure_button.pressed.connect(func(): adventure_restart_pressed.emit())
	content.add_child(_restart_adventure_button)

	var combat_content_spacer := Control.new()
	combat_content_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(combat_content_spacer)

	# Fight and Flee live inside the combat window's lower band. The
	# band is reserved out of the combat play area, so sprites/HUD/outcome
	# presentation stay anchored where they were before the panel grew.
	_fight_button_row = HBoxContainer.new()
	_fight_button_row.name = "FightButtonRow"
	_fight_button_row.add_theme_constant_override("separation", 8)
	_fight_button_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fight_button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_fight_button_row.z_index = COMBAT_BUTTON_ROW_DEFAULT_Z_INDEX
	content.add_child(_fight_button_row)

	var combat_button_bottom_spacer := Control.new()
	combat_button_bottom_spacer.custom_minimum_size = Vector2(0, PANEL_SEPARATION)
	content.add_child(combat_button_bottom_spacer)

	# Popup layer: a full-panel, mouse-transparent layer the comic-book skill
	# popups spawn into (scripts/ui/combat_popup_layer.gd). Added after the
	# stage inside the play area, so popups follow the same reserved combat
	# rectangle as the actors instead of drifting into the button band.
	_popup_layer = CombatPopupLayer.new()
	_popup_layer.set_combat_stage(_combat_stage)
	_popup_layer.set_meta("actor_near_combat_text", true)
	_popup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_play_area.add_child(_popup_layer)

	window.resized.connect(_sync_combat_play_area_reserved_height)

	return window


func _build_fight_timer_badge() -> PanelContainer:
	var badge := PanelContainer.new()
	badge.name = "FightTimerBadge"
	badge.visible = false
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = FIGHT_TIMER_BADGE_SIZE
	var badge_style := CardStyle.make_stylebox(8)
	badge_style.bg_color = UIColors.BADGE_BACKDROP
	badge_style.border_color = UIColors.PANEL_BORDER
	badge_style.content_margin_left = 10
	badge_style.content_margin_right = 12
	badge_style.content_margin_top = 4
	badge_style.content_margin_bottom = 6
	badge.add_theme_stylebox_override("panel", badge_style)
	_fight_timer_badge = badge
	var frost := preload("res://scripts/ui/combat_clock_frost.gd").new()
	badge.add_child(frost)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	badge.add_child(row)

	var icon := CardStyle.make_pixel_icon(_clock_icon_texture(), FIGHT_TIMER_ICON_SIZE)
	icon.name = "ClockIcon"
	row.add_child(icon)

	_fight_timer_label = Label.new()
	_fight_timer_label.name = "FightTimerLabel"
	_fight_timer_label.text = "0s"
	_fight_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fight_timer_label.add_theme_font_size_override("font_size", FIGHT_TIMER_FONT_SIZE)
	_fight_timer_label.add_theme_color_override("font_color", UIColors.TEXT_NORMAL)
	_fight_timer_label.add_theme_color_override("font_outline_color", UIColors.TEXT_OUTLINE_STRONG)
	_fight_timer_label.add_theme_constant_override("outline_size", 4)
	row.add_child(_fight_timer_label)
	return badge


func _clock_icon_texture() -> Texture2D:
	return _icon_texture_from_path(UI_CLOCK_ICON_PATH)


func _icon_texture_from_path(path: String) -> Texture2D:
	return load(path) as Texture2D


func _sync_combat_play_area_reserved_height() -> void:
	if _combat_play_area == null:
		return
	if _skill_cluster == null:
		return
	var logical_width := maxf(900.0, _skill_cluster.get_combined_minimum_size().x)
	var cluster_width := minf(size.x - 100.0, maxf(620.0, size.x * 0.62))
	var zoom := minf(0.9, cluster_width / logical_width)
	_skill_cluster.scale = Vector2.ONE * zoom
	_skill_cluster.size = Vector2(logical_width, _skill_cluster.get_combined_minimum_size().y)
	if _player_effects != null:
		_player_effects.position = Vector2(size.x * 0.06, 188)
	_skill_cluster.position = Vector2((size.x - logical_width * zoom) * 0.5, size.y - _skill_cluster.size.y * zoom - 14.0)
	_combat_content.offset_bottom = -(_skill_cluster.size.y * zoom + 28.0)
	# The play area is shortened once; the stage must not reserve this twice.
	_combat_play_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_play_area.offset_bottom = _combat_content.offset_bottom - 68.0
	if _combat_stage != null:
		_combat_stage.reserved_bottom_px = 0.0



## The enemy status HUD (user-requested combat-HUD addition, 2026-07-18):
## a compact block at the top of the black Combat panel -- enemy name + HP
## text over a health bar, a small status-chip row (poison stacks / armor
## shredded / resist shredded, post-fight only), and a one-line info readout
## of current armor / resistance. Intended to sit beside
## the enemy animations once those exist in a later phase; for now it's the
## HUD alone, anchored to the top edge so the panel center stays free.
## Presentation-only: every value comes from the current Monster resource
## (pre-fight) or the stored CombatResult (post-fight) -- no combat math is
## reimplemented here, per docs/Conventions.md's UI architecture principle.
func _build_enemy_hud() -> VBoxContainer:
	_enemy_hud = VBoxContainer.new()
	_enemy_hud.visible = false
	_enemy_hud.add_theme_constant_override("separation", 4)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	var name_cell := Control.new()
	name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_cell)

	_hud_name_label = Label.new()
	_hud_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_cell.add_child(_hud_name_label)

	var timer_lane := Control.new()
	timer_lane.custom_minimum_size.y = FIGHT_TIMER_BADGE_SIZE.y
	timer_lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_hud.add_child(timer_lane)
	var timer_row := CenterContainer.new()
	timer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer_lane.add_child(timer_row)
	timer_row.add_child(_build_fight_timer_badge())

	var values_row := HBoxContainer.new()
	values_row.name = "CombatValuesRow"
	values_row.add_theme_constant_override("separation", 14)
	values_row.alignment = BoxContainer.ALIGNMENT_END
	values_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	values_row.anchor_left = 1.0
	values_row.anchor_right = 1.0
	values_row.anchor_top = 0.0
	values_row.anchor_bottom = 0.0
	values_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	values_row.offset_left = -560.0
	values_row.offset_right = 0.0
	values_row.offset_top = 18.0
	values_row.offset_bottom = FIGHT_TIMER_BADGE_SIZE.y
	name_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var playback_holder := CenterContainer.new()
	playback_holder.name = "CenteredPlaybackControls"
	playback_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	playback_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	playback_holder.add_child(_playback_controls)
	name_row.add_child(values_row)

	var hp_icon := TextureRect.new()
	hp_icon.name = "HealthIcon"
	hp_icon.texture = HUD_HEALTH_ICON
	hp_icon.custom_minimum_size = COMBAT_STATUS_ICON_SIZE
	hp_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hp_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	values_row.add_child(hp_icon)
	_hud_hp_text_label = Label.new()
	_hud_hp_text_label.add_theme_font_size_override("font_size", COMBAT_STATUS_FONT_SIZE)
	values_row.add_child(_hud_hp_text_label)

	var armor_icon := TextureRect.new()
	_hud_armor_icon = armor_icon
	armor_icon.name = "ArmorIcon"
	armor_icon.texture = HUD_ARMOR_ICON
	armor_icon.custom_minimum_size = COMBAT_STATUS_ICON_SIZE
	armor_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	armor_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	armor_icon.mouse_filter = Control.MOUSE_FILTER_STOP
	armor_icon.tooltip_text = COMBAT_STATUS_ICONS.armor_tooltip(0)
	values_row.add_child(armor_icon)
	_hud_info_label = Label.new()
	_hud_info_label.tooltip_text = armor_icon.tooltip_text
	_hud_info_label.add_theme_font_size_override("font_size", COMBAT_STATUS_FONT_SIZE)
	values_row.add_child(_hud_info_label)

	var poison_resist_icon := TextureRect.new()
	_hud_resist_icon = poison_resist_icon
	poison_resist_icon.name = "PoisonResistIcon"
	poison_resist_icon.texture = HUD_RESISTANCE_ICON
	poison_resist_icon.custom_minimum_size = COMBAT_STATUS_ICON_SIZE
	poison_resist_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	poison_resist_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	poison_resist_icon.mouse_filter = Control.MOUSE_FILTER_STOP
	poison_resist_icon.tooltip_text = COMBAT_STATUS_ICONS.resistance_tooltip(0.0)
	values_row.add_child(poison_resist_icon)
	if BuildState.is_mountain_ascent():
		preload("res://scripts/ui/focus_tooltip.gd").bind_text(armor_icon)
		preload("res://scripts/ui/focus_tooltip.gd").bind_text(poison_resist_icon)
	_hud_resist_label = Label.new()
	_hud_resist_label.name = "ResistText"
	_hud_resist_label.tooltip_text = poison_resist_icon.tooltip_text
	_hud_resist_label.add_theme_font_size_override("font_size", COMBAT_STATUS_FONT_SIZE)
	values_row.add_child(_hud_resist_label)

	var values_lane := Control.new()
	values_lane.name = "CombatValuesLane"
	values_lane.custom_minimum_size.y = maxf(42, _playback_controls.get_combined_minimum_size().y)
	values_lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_hud.add_child(values_lane)
	name_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	values_lane.add_child(name_row)
	values_lane.add_child(playback_holder)

	_hud_health_bar = ENEMY_HEALTH_BAR.create()
	_enemy_hud.add_child(_hud_health_bar)

	var enemy_effects := VBoxContainer.new()
	enemy_effects.add_theme_constant_override("separation", COMBAT_STATUS_ICONS.ROW_GAP)
	_enemy_hud.add_child(enemy_effects)

	_hud_effect_row = FlowContainer.new()
	_hud_effect_row.name = "EnemyEffectRow"
	_hud_effect_row.alignment = FlowContainer.ALIGNMENT_END
	_hud_effect_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_effect_row.custom_minimum_size = Vector2(0, 24)
	_hud_effect_row.add_theme_constant_override("h_separation", 8)
	_hud_effect_row.add_theme_constant_override("v_separation", COMBAT_STATUS_ICONS.ROW_GAP)
	enemy_effects.add_child(_hud_effect_row)
	_hud_control_row = COMBAT_STATUS_ICONS.add_enemy_control_row(enemy_effects)

	_hud_status_row = FlowContainer.new()
	_hud_status_row.alignment = FlowContainer.ALIGNMENT_END
	_hud_status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_status_row.custom_minimum_size = Vector2(0, 26)
	_hud_status_row.add_theme_constant_override("h_separation", 8)
	_hud_status_row.add_theme_constant_override("v_separation", COMBAT_STATUS_ICONS.ROW_GAP)
	enemy_effects.add_child(_hud_status_row)
	_mountain_round_panel = MOUNTAIN_ROUND_PANEL.new()
	_mountain_round_panel.z_index = RESULT_OVERLAY_Z_INDEX + 1
	_enemy_hud.add_child(_mountain_round_panel)
	_effect_icons = CombatEffectIcons.new()
	_effect_icons.name = "TemporaryEffectIcons"
	_player_effects = VBoxContainer.new()
	_player_effects.name = "PlayerEffectArea"
	_player_effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_effects.z_index = RESULT_OVERLAY_Z_INDEX - 1
	_player_effects.position = Vector2(size.x * 0.06, 188)
	_player_effects.add_theme_constant_override("separation", 4)
	_combat_play_area.add_child(_player_effects)
	_applied_potion_row = HBoxContainer.new()
	_applied_potion_row.name = "AppliedPotionRow"
	_applied_potion_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_applied_potion_row.add_theme_constant_override("separation", 8)
	_applied_potion_row.hide()
	_player_effects.add_child(_applied_potion_row)
	_player_effects.add_child(_effect_icons)
	return _enemy_hud


## Single refresh for both HUD display states. Hidden whenever there is no
## enemy to show: the shop/reward overlays own the combat window in their
## states, and the pre-fight gating mirrors enemy_panel.gd::_refresh()'s
## own empty-state checks so the two enemy displays agree about when a
## target exists.
func _refresh_enemy_hud() -> void:
	if _enemy_hud == null or _mountain_victory_handoff:
		return
	# During a playback the timeline drives the HUD directly (per fired
	# event); signal-driven refreshes must not overwrite the animated values
	# or leak the already-resolved outcome early.
	if _playback_active:
		return
	if _skill_build_panel != null:
		_skill_build_panel.set_cooldown_skills_interrupted(FINALE_OFFERINGS.SONG in BuildState.finale_effect_context().get("selected_offerings", []))
	_set_applied_potion_icons([])
	if _shop_overlay != null and _shop_overlay.visible:
		_enemy_hud.visible = false
		_set_fight_timer_visible(false)
		return
	if _reward_choice_overlay != null and _reward_choice_overlay.visible:
		_enemy_hud.visible = false
		_set_fight_timer_visible(false)
		return
	if _hud_result != null and _hud_result_monster != null:
		_render_enemy_hud_post_fight()
		return
	var enemy := _hud_pre_fight_monster()
	if enemy == null:
		_refresh_finale_choices()
		_enemy_hud.visible = false
		_set_fight_timer_visible(false)
		_update_combat_stage_target(null)
		return
	if BuildState.is_mountain_ascent() and BuildState.run_phase == BuildState.RunPhase.RESULT:
		_render_mountain_receipt(enemy)
		return
	var potions: Array = BuildState.applied_fight_potions if BuildState.can_prepare_fight_potions() else []
	var opening := {"opening_health_removed": 0.0, "armor": enemy.armor, "poison_resistance": enemy.poison_resistance,
		"poison": 0, "shred": 0, "decay": 0}
	var display_enemy := enemy
	var reductions := Vector2.ZERO
	var finale: Dictionary = BuildState.finale_effect_context() if enemy.id == "finale" else {}
	var offerings: Array = finale.get("selected_offerings", [])
	var crown: bool = "frozen_crown" in offerings
	var effects: Dictionary = BuildState.POTION_CATALOG.attempt_effects(potions)
	var stats: PlayerStats = BuildState.current_player_stats() if crown or not potions.is_empty() else null
	if not potions.is_empty():
		opening = CombatResolver.potion_opening_state(stats, enemy, effects, FINALE_OFFERINGS.POEM in offerings)
		display_enemy = CombatResolver.potion_suppressed_target(enemy) if effects.tears_ms > 0 else enemy.duplicate() as Monster
		reductions = Vector2(effects.block, effects.absorb)
		if effects.tears_ms <= 0 and reductions.x != 0.0:
			display_enemy.block = CombatResolver._effective_enemy_block(stats, enemy) * (1.0 - 0.5 * stats.finders_keepers_rank)
		if effects.tears_ms <= 0 and reductions.y != 0.0:
			display_enemy.absorb = CombatResolver._effective_enemy_absorb(stats, enemy)
		if effects.holy:
			display_enemy.stun_duration_ms = 0
			display_enemy.cleanse_threshold = 0
			display_enemy.interrupt_skip_count = 0
	if crown:
		if display_enemy == enemy:
			display_enemy = enemy.duplicate() as Monster
		display_enemy.block = 0.0
		display_enemy.absorb = 0.0
		if effects.tears_ms <= 0 and not stats.cathedral_defense_suppression:
			var gain := CombatResolver.crown_defense_gain(int(finale.entry_signature.get("crown", 0)))
			display_enemy.block = enemy.block + gain
			display_enemy.absorb = enemy.absorb + gain
			display_enemy.block = CombatResolver._effective_enemy_block(stats, display_enemy) * (1.0 - 0.25 * stats.finders_keepers_rank)
			display_enemy.absorb = CombatResolver._effective_enemy_absorb(stats, display_enemy)
	_set_enemy_hud_display(enemy.display_name, float(enemy.hp) - float(opening.opening_health_removed), enemy.hp, opening.armor, opening.poison_resistance)
	_refresh_enemy_effect_chips(display_enemy, reductions)
	_clear_hud_status_chips()
	COMBAT_STATUS_ICONS.add_timed_defense_chips(null, _add_hud_status_chip)
	_add_hud_status_chip("x%d" % opening.poison, UIColors.TEXT_POISON, HUD_POISON_ICON)
	_add_hud_status_chip("x%d" % opening.shred, UIColors.TEXT_WARNING, HUD_SHRED_ICON, _shred_status_tooltip())
	_add_hud_status_chip("x%d" % opening.decay, UIColors.TEXT_MAGIC, HUD_DECAY_ICON)
	_add_interrupt_status_chip(display_enemy, 0)
	_set_applied_potion_icons(potions)
	_refresh_mountain_round_panel(enemy)
	_enemy_hud.visible = true
	_refresh_fight_timer_badge()
	_update_combat_stage_target(enemy)
	if _combat_stage != null and _should_stage_generated_contract_enemy_only():
		_combat_stage.show_enemy_waiting_for_player()


func _set_applied_potion_icons(potions: Array) -> void:
	_applied_potion_icons.clear()
	for child in _applied_potion_row.get_children():
		_applied_potion_row.remove_child(child)
		child.queue_free()
	var catalog = BuildState.POTION_CATALOG
	for potion in potions:
		var texture := preload("res://scripts/ui/potion_card.gd").icon_texture(potion.id)
		if texture == null: continue
		var icon := CardStyle.make_pixel_icon(texture, COMBAT_STATUS_ICON_SIZE)
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.tooltip_text = "%s — %s" % [catalog.ENTRIES[potion.id].name, catalog.description(potion.id, potion.rarity)]
		_applied_potion_row.add_child(icon)
		_applied_potion_icons[potion.id] = icon
	_applied_potion_row.visible = _applied_potion_row.get_child_count() > 0


## The monster the HUD should show before a fight, or null when the current
## state has no fightable target -- the same gating enemy_panel.gd's
## _refresh() uses for its own empty state.
func _hud_pre_fight_monster() -> Monster:
	if BuildState.run_phase == BuildState.RunPhase.RUN_ENDED:
		return null
	if BuildState.run_phase == BuildState.RunPhase.CONTRACT_OFFER:
		return null
	if BuildState.run_phase == BuildState.RunPhase.CONTRACT_ROUTE and not BuildState.is_contract_fight_active():
		return null
	if BuildState.needs_tavern_map_choice():
		return null
	return BuildState.current_target_monster()


func _render_enemy_hud_post_fight() -> void:
	var monster := _hud_result_monster
	var result := _hud_result
	var remaining := _hud_post_fight_hp(result, monster)
	var final_armor := _hud_final_armor(result, monster)
	var final_resist := _hud_final_poison_resist(result, monster)
	var peak_stacks := _hud_peak_poison_stacks(result.tick_events)
	var shred_stacks := _hud_armor_reduction_cast_count(result.cast_events)
	var decay_stacks := _hud_poison_resistance_reduction_cast_count(result.cast_events)
	var interrupt_repeats := _hud_interrupt_repeat_count(result.cast_events)
	_set_enemy_hud_display(monster.display_name, remaining, monster.hp, final_armor, final_resist)
	_refresh_enemy_effect_chips(monster)
	_set_cleanse_progress(_hud_cleanse_counter(result.cast_events),monster.cleanse_threshold)
	_clear_hud_status_chips()
	COMBAT_STATUS_ICONS.add_timed_defense_chips(null, _add_hud_status_chip)
	_add_hud_status_chip("x%d" % peak_stacks, UIColors.TEXT_POISON, HUD_POISON_ICON)
	_add_hud_status_chip("x%d" % shred_stacks, UIColors.TEXT_WARNING, HUD_SHRED_ICON, _shred_status_tooltip())
	_add_hud_status_chip("x%d" % decay_stacks, UIColors.TEXT_MAGIC, HUD_DECAY_ICON)
	_add_interrupt_status_chip(monster, interrupt_repeats)
	_refresh_mountain_round_panel(monster)
	_enemy_hud.visible = true
	_refresh_fight_timer_badge()


func _render_mountain_receipt(enemy: Monster) -> void:
	var receipt: Dictionary = BuildState.phase7.result
	var metrics: Dictionary = receipt.metrics
	var won: bool = receipt.outcome == "win"
	var net_loss := float(metrics.total_damage) + float(metrics.total_health_removed) - float(metrics.get("enemy_healing", 0.0))
	var remaining := 0.0 if won else clampf(float(enemy.hp) - net_loss, 0.0, float(enemy.hp))
	_enemy_hud.show()
	_set_enemy_hud_display(enemy.display_name, remaining, enemy.hp, enemy.armor, enemy.poison_resistance)
	_hud_info_label.text = "—"
	_hud_resist_label.text = "—"
	_clear_enemy_effect_chips()
	for indicator: Dictionary in _enemy_effect_indicators(enemy):
		if indicator.id in ["harpee_time", "elemental_dodge", "hermit_defense"]:
			_add_enemy_effect_chip(indicator)
	_clear_hud_status_chips()
	_refresh_mountain_round_panel(enemy)
	_set_fight_timer_visible(false)
	_update_combat_stage_target(enemy)
	_combat_stage.play_outcome_pose(won, false)


func _refresh_mountain_round_panel(enemy: Monster) -> void:
	_refresh_finale_choices()
	if BuildState.is_mountain_ascent() and enemy.id == "finale":
		var entry: Dictionary = BuildState.phase7.mountain.checkpoints.finale
		var receipt: Dictionary = BuildState.phase7.result
		if BuildState.run_phase == BuildState.RunPhase.RESULT and receipt.get("encounter", "") == "finale":
			var phase := MOUNTAIN_ROUND_PANEL.Phase.WON if receipt.outcome == "win" else MOUNTAIN_ROUND_PANEL.Phase.LOST
			var healed := float(receipt.metrics.get("enemy_healing", -1.0))
			if _hud_result != null:
				healed = _hud_result.enemy_healing
			_mountain_round_panel.present_finale(enemy, receipt.entry, receipt.signature, phase,
				_finale_song_sequence(receipt.entry), _finale_mirror_name(receipt.entry), healed, 1, false)
		else:
			_mountain_round_panel.present_finale(enemy, entry, entry.entry_signature,
				MOUNTAIN_ROUND_PANEL.Phase.PREPARING, _finale_song_sequence(entry), _finale_mirror_name(entry),
				-1.0, 1, false)
		return
	_mountain_round_panel.hide()
	if enemy.id == HARPEE: _refresh_harpee_tooltip()


func _on_mountain_cast_played(cast: CombatResolver.CastEvent) -> void:
	if cast.mountain_curse_stacks <= 0: return
	_playback_harpee_curses[cast.skill.id] = cast.mountain_curse_stacks
	_refresh_harpee_tooltip()


func _refresh_harpee_tooltip() -> void:
	for chip: Control in _hud_effect_row.get_children():
		if chip.get_meta("effect_id", "") == "harpee_time":
			chip.tooltip_text = _harpee_tooltip(BuildState.phase7.mountain.checkpoints.get(HARPEE, {}))
			return


func _harpee_tooltip(entry: Dictionary) -> String:
	var round_number := int(entry.get("round", 1))
	if _playback_active:
		return MOUNTAIN_ROUND_PANEL.harpee_tooltip(_playback_harpee_curses, _playback_harpee_rotation, round_number, _playback_harpee_cooldown_factor)
	var receipt: Dictionary = BuildState.phase7.result
	var signature: Dictionary = entry.get("entry_signature", {})
	if BuildState.run_phase == BuildState.RunPhase.RESULT and receipt.get("encounter", "") == HARPEE:
		signature = receipt.signature
	var rotation := BuildResolver.resolve_rotation(BuildState.rotation, BuildState.unlocked_skills())
	return MOUNTAIN_ROUND_PANEL.harpee_tooltip(signature.get("harpee_curses", {}), rotation,
		round_number, BuildState.current_player_stats().cooldown_factor)


func _on_finale_damage_played(signature: Dictionary, defenses: Dictionary) -> void:
	_playback_finale_signature = signature
	_mountain_round_panel.update_finale_signature(signature)
	var entry: Dictionary = BuildState.phase7.result.get("entry", {})
	for chip: Control in _hud_effect_row.get_children():
		var id: String = chip.get_meta("effect_id", "")
		if id in [BuildState.MOUNTAIN.VIAL, BuildState.MOUNTAIN.CROWN]:
			chip.tooltip_text = _finale_offering_tooltip(id, entry, signature)
	if not defenses.is_empty() and _mountain_round_panel.has_offering("frozen_crown"):
		_set_finale_defense_chips(defenses)


func _finale_song_sequence(entry: Dictionary) -> Array[Skill]:
	if FINALE_OFFERINGS.SONG in entry.selected_offerings:
		return BuildResolver.resolve_rotation(BuildState.rotation, BuildState.unlocked_skills())
	return []


func _finale_mirror_name(entry: Dictionary) -> String:
	var item := BuildState.blacksmith_owned_item(entry.get("mirror_instance_id", ""))
	return item.display_name if item != null else ""


func _set_enemy_hud_display(display_name: String, hp_remaining: float, hp_max: int, armor: int, poison_resistance: float) -> void:
	_hud_name_label.text = display_name
	# Round up so an enemy with positive fractional health does not display zero.
	_hud_hp_text_label.text = "%d/%d" % [ceili(hp_remaining), hp_max]
	_hud_health_bar.max_value = hp_max
	_hud_health_bar.value = hp_remaining
	var depth_overlay := _hud_health_bar.get_node_or_null("HealthBarDepthOverlay") as Control
	if depth_overlay != null:
		depth_overlay.queue_redraw()
	_hud_info_label.text = "%d" % armor
	if _hud_resist_label != null:
		var finale: bool = BuildState.is_mountain_ascent() and BuildState.phase7.mountain.active_encounter == "finale"
		_hud_resist_label.text = ("%.1f%%" if finale else "%.0f%%") % (poison_resistance * 100.0)
	_refresh_defense_tooltips(armor, poison_resistance)
	_refresh_fight_timer_badge()


func _refresh_defense_tooltips(armor: int, resistance: float) -> void:
	var armor_tip := COMBAT_STATUS_ICONS.armor_tooltip(armor)
	var resistance_tip := COMBAT_STATUS_ICONS.resistance_tooltip(resistance)
	if BuildState.is_mountain_ascent() and BuildState.phase7.mountain.active_encounter == PUMACORN:
		var entry: Dictionary = BuildState.phase7.mountain.checkpoints.get(PUMACORN, {})
		if entry.get("round", 0) == 2:
			var dodges := int(entry.entry_signature.get("pumacorn_dodges", 0))
			var adaptation_armor: int = dodges * BuildState.MOUNTAIN_ENCOUNTERS.PUMACORN_ARMOR_PER_DODGE
			var adaptation_resistance: int = BuildState.MOUNTAIN_ENCOUNTERS.pumacorn_resistance_percent(dodges)
			armor_tip += "\nHardened Adaptation · %d dodges granted +%d armor." % [dodges, adaptation_armor]
			resistance_tip += "\nHardened Adaptation · %d dodges granted +%d%% resistance." % [dodges, adaptation_resistance]
	_hud_armor_icon.tooltip_text = armor_tip
	_hud_info_label.tooltip_text = armor_tip
	_hud_resist_icon.tooltip_text = resistance_tip
	_hud_resist_label.tooltip_text = resistance_tip


func _refresh_enemy_effect_chips(monster: Monster, reductions: Vector2 = Vector2.ZERO) -> void:
	if _hud_effect_row == null:
		return
	_clear_enemy_effect_chips()
	if monster == null:
		return
	for indicator in _enemy_effect_indicators(monster, reductions):
		_add_enemy_effect_chip(indicator)
	var interrupt: Control = _hud_status_chips.get(MECHANIC_INTERRUPT_ICON.get_instance_id())
	if is_instance_valid(interrupt):
		_hud_control_row.move_child(interrupt, -1)


func _clear_enemy_effect_chips() -> void:
	if _hud_effect_row == null:
		return
	for child in _hud_effect_row.get_children():
		_hud_effect_row.remove_child(child)
		child.queue_free()
	for child in _hud_control_row.get_children():
		if child.has_meta("effect_id"):
			_hud_control_row.remove_child(child)
			child.queue_free()


func _add_enemy_effect_chip(indicator: Dictionary) -> void:
	var row := _hud_control_row if indicator["id"] in COMBAT_STATUS_ICONS.CONTROL_MECHANICS else _hud_effect_row
	var chip: HBoxContainer = COMBAT_STATUS_ICONS.add_icon_label(
		row,
		indicator["icon"],
		String(indicator["text"]),
		indicator["color"],
		"EnemyEffectChip"
	)
	chip.set_meta("effect_id", indicator["id"])
	chip.tooltip_text = String(indicator["tooltip"])
	var icon := chip.get_node("Icon") as TextureRect
	if BuildState.is_mountain_ascent():
		# The standard defense art is larger than the generic icon-only minimum.
		var defense_size := _hud_armor_icon.get_combined_minimum_size()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = defense_size
		if indicator["id"] == "harpee_time" and icon.texture != null:
			# Give the tall hourglass room to use the same visible width.
			icon.custom_minimum_size.y = ceilf(defense_size.x * icon.texture.get_height() / icon.texture.get_width())
		preload("res://scripts/ui/focus_tooltip.gd").bind_text(chip)
	COMBAT_STATUS_ICONS.set_chip_activity(chip, indicator["color"], indicator.get("active", true))
	if indicator["id"] == "elemental_dodge":
		icon.material = _pumacorn_dodge_material()


func _pumacorn_dodge_material() -> ShaderMaterial:
	if _elemental_dodge_tint == null:
		_elemental_dodge_tint = ShaderMaterial.new()
		_elemental_dodge_tint.shader = preload("res://scripts/ui/elemental_dodge_icon.gdshader")
	return _elemental_dodge_tint


func _set_finale_defense_chips(defenses: Dictionary) -> void:
	var pending := defenses.duplicate()
	for chip: Control in _hud_effect_row.get_children():
		var id: String = chip.get_meta("effect_id", "")
		if not pending.has(id):
			continue
		var value := float(pending[id])
		var label: Label = chip.get_node("Text")
		label.text = "%.0f" % value
		chip.tooltip_text = _defense_tooltip(id.capitalize(), "physical" if id == "block" else "elemental", value)
		var color := UIColors.TEXT_WARNING if id == "block" else UIColors.TEXT_MAGIC
		COMBAT_STATUS_ICONS.set_chip_activity(chip, color, not is_zero_approx(value))
		pending.erase(id)
	if not is_zero_approx(float(pending.get("block", 0.0))):
		_add_finale_defense_chip("block", float(pending.block), MECHANIC_BLOCK_ICON, UIColors.TEXT_WARNING, "physical")
	if not is_zero_approx(float(pending.get("absorb", 0.0))):
		_add_finale_defense_chip("absorb", float(pending.absorb), MECHANIC_ABSORB_ICON, UIColors.TEXT_MAGIC, "elemental")


func _add_finale_defense_chip(id: String, value: float, icon: Texture2D, color: Color, damage_type: String) -> void:
	_add_enemy_effect_chip({"id": id, "icon": icon, "text": "%.0f" % value, "color": color,
		"tooltip": _defense_tooltip(id.capitalize(), damage_type, value)})


func _enemy_effect_indicators(monster: Monster, reductions: Vector2 = Vector2.ZERO) -> Array:
	if monster == null:
		return []
	var indicators := []
	var dodge_id := "elemental_dodge" if monster.id == PUMACORN and monster.dodge_chance > 0.0 and BuildState.is_mountain_ascent() else "dodge_chance"
	var block := monster.block - reductions.x
	var absorb := monster.absorb - reductions.y
	_add_enemy_effect_indicator(indicators, "block", block != 0.0, MECHANIC_BLOCK_ICON, "%.0f" % block, UIColors.TEXT_WARNING, _defense_tooltip("Block", "physical", block))
	_add_enemy_effect_indicator(indicators, dodge_id, monster.dodge_chance > 0.0, MECHANIC_DODGE_ICON, "%.0f%%" % (monster.dodge_chance * 100.0), UIColors.TEXT_WARNING, _enemy_mechanic_tooltip(dodge_id, monster))
	_add_enemy_effect_indicator(indicators, "crit_negation", monster.crit_negation > 0.0, MECHANIC_CRIT_NEGATION_ICON, "%.0f%%" % (monster.crit_negation * 100.0), UIColors.TEXT_WARNING, _enemy_mechanic_tooltip("crit_negation", monster))
	_add_enemy_effect_indicator(indicators, "absorb", absorb != 0.0, MECHANIC_ABSORB_ICON, "%.0f" % absorb, UIColors.TEXT_MAGIC, _defense_tooltip("Absorb", "elemental", absorb))
	_add_enemy_effect_indicator(indicators, "suppress", monster.suppress > 0.0, MECHANIC_SUPPRESS_ICON, "%.0f%%" % (monster.suppress * 100.0), UIColors.TEXT_MAGIC, _enemy_mechanic_tooltip("suppress", monster))
	_add_enemy_effect_indicator(indicators, "slow", monster.slow > 0.0, MECHANIC_SLOW_ICON, "%.0f%%" % (monster.slow * 100.0), UIColors.TEXT_MAGIC, _enemy_mechanic_tooltip("slow", monster))
	_add_enemy_effect_indicator(indicators, "cleanse_threshold", monster.cleanse_threshold > 0, MECHANIC_CLEANSE_ICON, "0/%d" % monster.cleanse_threshold, UIColors.TEXT_POISON, _enemy_mechanic_tooltip("cleanse_threshold", monster))
	_add_enemy_effect_indicator(indicators, "stun_duration_ms", monster.stun_duration_ms > 0, MECHANIC_STUN_ICON, _format_stun_duration(monster.stun_duration_ms), UIColors.TEXT_MAGIC, _enemy_mechanic_tooltip("stun_duration_ms", monster))
	if monster.id == HERMIT and BuildState.is_mountain_ascent():
		var entry: Dictionary = BuildState.phase7.mountain.checkpoints.get(HERMIT, {})
		if not entry.is_empty():
			var adapted: bool = entry.round == 2
			var icon_path := HERMIT_ADAPTATION_ICON_PATH if adapted else HERMIT_STUDY_ICON_PATH
			_add_enemy_effect_indicator(indicators, "hermit_defense", true, _cached_scenic_texture(icon_path), "", UIColors.TEXT_MAGIC,
				MOUNTAIN_ROUND_PANEL.hermit_tooltip(adapted, entry.entry_signature.get("hermit_learning", {})))
	elif monster.id == HARPEE and BuildState.is_mountain_ascent():
		var entry: Dictionary = BuildState.phase7.mountain.checkpoints.get(HARPEE, {})
		if not entry.is_empty():
			_add_enemy_effect_indicator(indicators, "harpee_time", true, _harpee_icon(entry.round == 2), "", UIColors.TEXT_MAGIC, _harpee_tooltip(entry))
	if BuildState.is_mountain_ascent() and BuildState.phase7.mountain.active_encounter == "finale":
		var entry: Dictionary = BuildState.phase7.mountain.checkpoints.get("finale", {})
		var signature: Dictionary = _playback_finale_signature if _playback_active else entry.get("result", {}).get("signature", entry.get("entry_signature", {}))
		for id: String in entry.get("selected_offerings", []):
			_add_enemy_effect_indicator(indicators, id, true, FINALE_OFFERINGS.offering_icon(id), "", UIColors.TEXT_MAGIC,
				_finale_offering_tooltip(id, entry, signature, monster.hp))
	return indicators


func _finale_offering_tooltip(id: String, entry: Dictionary, signature: Dictionary, max_hp: int = 0) -> String:
	var tooltip := "%s\n%s" % [FINALE_OFFERINGS.hover_title(id), FINALE_OFFERINGS.HOVER_EFFECTS[id]]
	match id:
		BuildState.MOUNTAIN.CROWN:
			var added := CombatResolver.crown_defense_gain(int(signature.get("crown", 0)))
			tooltip += "\n+%d Block\n+%d Absorb" % [added, added]
		BuildState.MOUNTAIN.VIAL:
			tooltip += "\n%.1f%% physical damage reduction\n%.1f%% elemental damage reduction" % [
				CombatResolver.vial_reduction_percent(int(signature.get("vial_physical", 0))), CombatResolver.vial_reduction_percent(int(signature.get("vial_elemental", 0)))]
		FINALE_OFFERINGS.MIRROR:
			var item_name := _finale_mirror_name(entry)
			if not item_name.is_empty(): tooltip += "\n" + item_name
		FINALE_OFFERINGS.KISS:
			if max_hp > 0: tooltip += "\n%.0f HP/s while regenerating" % (max_hp * CombatResolver.KISS_HEAL_PER_SECOND)
	return tooltip


func _harpee_icon(corrupted: bool) -> Texture2D:
	if _harpee_icons.has(corrupted): return _harpee_icons[corrupted]
	var source := _cached_scenic_texture(HARPEE_CORRUPTED_ICON_PATH if corrupted else HARPEE_CURSE_ICON_PATH)
	if source == null: return null
	# The source sprites leave transparent space outside their hourglasses.
	var icon := AtlasTexture.new()
	icon.atlas = source
	icon.region = HARPEE_CORRUPTED_ICON_BOUNDS if corrupted else HARPEE_CURSE_ICON_BOUNDS
	icon.filter_clip = true
	_harpee_icons[corrupted] = icon
	return icon


func _add_enemy_effect_indicator(indicators: Array, id: String, active: bool, icon: Texture2D, text: String, color: Color, tooltip: String) -> void:
	indicators.append({
		"active": active,
		"id": id,
		"icon": icon,
		"text": text,
		"color": color,
		"tooltip": tooltip,
	})


func _set_fight_timer_visible(is_visible: bool) -> void:
	if _fight_timer_badge != null:
		_fight_timer_badge.visible = is_visible


func _refresh_fight_timer_badge() -> void:
	if _fight_timer_badge == null or _fight_timer_label == null:
		return
	var has_target := _enemy_panel != null and _enemy_panel.monster() != null
	if not has_target:
		_set_fight_timer_visible(false)
		return
	var duration: int = _enemy_panel.duration_ms() + BuildState.cathedral_extra_fight_time_ms()
	if BuildState.can_prepare_fight_potions() and not BuildState.applied_fight_potions.is_empty():
		duration += int(BuildState.POTION_CATALOG.attempt_effects(BuildState.applied_fight_potions).extra_ms)
	_fight_timer_label.text = _format_fight_timer_ms(duration, false)
	_set_fight_timer_visible(_enemy_hud != null and _enemy_hud.visible)

func _update_fight_timer_countdown(elapsed_ms: float, window_ms: int) -> void:
	if _fight_timer_badge == null or _fight_timer_label == null:
		return
	var remaining_ms := _playback_presenter.countdown_remaining_ms() if _playback_presenter != null else maxf(0.0, float(window_ms) - elapsed_ms)
	_fight_timer_label.text = _format_fight_timer_ms(roundi(remaining_ms), true)
	_set_fight_timer_visible(true)


func _format_fight_timer_ms(time_ms: int, show_decimal: bool) -> String:
	var seconds := maxf(0.0, float(time_ms) / 1000.0)
	if show_decimal:
		return "%.1fs" % seconds
	return "%ds" % ceili(seconds)


func _clear_hud_status_chips() -> void:
	if _reuse_playback_status_chips:
		return
	var interrupt: Control = _hud_status_chips.get(MECHANIC_INTERRUPT_ICON.get_instance_id())
	if is_instance_valid(interrupt):
		_hud_control_row.remove_child(interrupt)
		interrupt.queue_free()
	_hud_status_chips.clear()
	# remove_child() before queue_free() so the chip row's child list is
	# accurate immediately -- several HUD refreshes happen in the same frame
	# during a synchronous fight resolution, and stale queued-free chips
	# would otherwise coexist with the fresh ones until end of frame (the
	# same stale-child class of bug P2:R7:T4's _refresh() note documents).
	for child in _hud_status_row.get_children():
		_hud_status_row.remove_child(child)
		child.queue_free()


func _add_hud_status_chip(text: String, color: Color, icon: Texture2D = null, tooltip: String = "", countdown: float = -1.0) -> void:
	if tooltip == "":
		tooltip = _status_chip_tooltip(icon)
	if icon != null:
		var key := icon.get_instance_id()
		if _reuse_playback_status_chips and _hud_status_chips.has(key):
			var existing: HBoxContainer = _hud_status_chips[key]
			COMBAT_STATUS_ICONS.update_status_chip(existing, text, color)
			existing.tooltip_text = tooltip
			var art: TextureRect = existing.get_node("Icon")
			var clock = art.get_node_or_null("Countdown")
			if countdown >= 0.0 and clock == null:
				art.clip_contents = true
				clock = preload("res://scripts/ui/combat_radial_countdown.gd").new()
				clock.name = "Countdown"
				art.add_child(clock)
				clock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			if clock != null:
				clock.visible = countdown >= 0.0
				if countdown >= 0.0: clock.progress = countdown
			return
		var row := _hud_control_row if icon == MECHANIC_INTERRUPT_ICON else _hud_status_row
		var icon_chip: HBoxContainer = COMBAT_STATUS_ICONS.add_status_icon_label(row, icon, text, color, countdown)
		_hud_status_chips[key] = icon_chip
		if tooltip != "":
			icon_chip.tooltip_text = tooltip
		return
	var chip := Label.new()
	chip.name = "StatusChip"
	chip.text = text
	chip.add_theme_color_override("font_color", color)
	chip.add_theme_font_size_override("font_size", COMBAT_STATUS_FONT_SIZE)
	_hud_status_row.add_child(chip)


func _shred_status_tooltip() -> String:
	return "Shred: Each stack reduces armor by %d" % _current_shred_value()


func _status_chip_tooltip(icon: Texture2D) -> String:
	if icon != null and _playback_status_tooltips.has(icon.get_instance_id()):
		return _playback_status_tooltips[icon.get_instance_id()]
	if icon == HUD_POISON_ICON:
		var text := "Poison: Deals %s damage every 1.0s" % _current_base_poison_damage_text()
		var finale: Dictionary = BuildState.finale_effect_context()
		if FINALE_OFFERINGS.POEM in finale.get("selected_offerings", []):
			var cap := CombatResolver._poison_stack_cap(_current_player_stats())
			cap = preload("res://scripts/systems/combat_effect_state.gd").stack_amount(cap, true)
			text += "\nCryptic Poem · %d maximum stacks" % cap
		return text
	if icon == HUD_SHRED_ICON:
		return _shred_status_tooltip()
	if icon == HUD_DECAY_ICON:
		return "Decay: Each stack reduces resistance by %.0f%%" % (_current_player_stats().decay_value * 100.0)
	if icon == MECHANIC_INTERRUPT_ICON:
		var monster := _hud_result_monster
		if monster == null:
			monster = _hud_pre_fight_monster()
		return _interrupt_status_tooltip(monster)
	return ""


func _current_base_poison_damage_text() -> String:
	var stats := _current_player_stats()
	var base_damage := stats.base_poison_damage + stats.bonus_base_elemental_damage
	if stats.base_poison_damage > 0.0 or stats.bonus_base_elemental_damage != 0.0:
		base_damage = maxf(PlayerStats.MIN_DAMAGE_BASE, base_damage)
	return "%.1f" % base_damage


func _current_shred_value() -> int:
	return _current_player_stats().shred_value


func _current_player_stats() -> PlayerStats:
	if BuildState.selected_class == null:
		return PlayerStats.new()
	return BuildState.current_player_stats()


func _interrupt_status_tooltip(monster: Monster) -> String:
	var prevented := monster.interrupt_skip_count if monster != null else 0
	return COMBAT_STATUS_ICONS.interrupt_tooltip(prevented)


func _set_cleanse_progress(counter: int, threshold: int) -> void:
	if _hud_control_row == null: return
	for chip in _hud_control_row.get_children():
		if chip.get_meta("effect_id", "") != "cleanse_threshold": continue
		var label := chip.get_node_or_null("Text") as Label
		if label != null: label.text = "%d/%d" % [counter,threshold]
		return

func _hud_cleanse_counter(events: Array) -> int:
	var counter := 0
	for cast in events:
		if cast.cleanse_triggered or cast.cleanse_counter > 0: counter = cast.cleanse_counter
	return counter

func _defense_tooltip(label: String, damage_type: String, value: float) -> String:
	if value < 0.0:
		return "%s: %.0f. Increases incoming %s damage." % [label, value, damage_type]
	return "%s: Prevents %.0f %s damage" % [label, value, damage_type]


func _enemy_mechanic_tooltip(effect_id: String, monster: Monster) -> String:
	match effect_id:
		"block":
			return "Block: Prevents %.0f physical damage" % monster.block
		"dodge_chance":
			return "Dodge: %.0f%% chance for cast to miss" % (monster.dodge_chance * 100.0)
		"elemental_dodge":
			return "Elemental Dodge: %.0f%% chance to dodge both physical and elemental attacks." % (monster.dodge_chance * 100.0)
		"crit_negation":
			return "Crit Negation: Reduces crits by %.0f%%" % (monster.crit_negation * 100.0)
		"absorb":
			return "Absorb: Prevents %.0f elemental damage" % monster.absorb
		"suppress":
			return "Suppress: Damage over time ticks %.0f%% slower" % (monster.suppress * 100.0)
		"slow":
			return "Slow: Reduces attack speed by %.0f%%" % (monster.slow * 100.0)
		"cleanse_threshold":
			return "Cleanse: Removes all debuffs after %d casts" % monster.cleanse_threshold
		"stun_duration_ms":
			return "Stun: Hitting for %.0f%% of total health in a single hit stuns for %s" % [CombatResolver.STUN_TRIGGER_HIT_PERCENT * 100.0, _format_stun_duration(monster.stun_duration_ms)]
	return ""


func _flash_hud_status_chips() -> void:
	hud_status_chip_flash_count += 1
	_flash_status_chip_row(_hud_status_row)


func _flash_status_chip_row(row: Container) -> void:
	if row == null:
		return
	for child in row.find_children("*", "HBoxContainer", true, false):
		var icon := child.get_node_or_null("Icon") as TextureRect
		if icon == null or not [HUD_POISON_ICON, HUD_SHRED_ICON, HUD_DECAY_ICON].has(icon.texture):
			continue
		child.modulate = Color(1.0, 1.0, 1.0, 1.0)
		child.scale = Vector2.ONE
		child.pivot_offset = child.size * 0.5
		var tween := child.create_tween()
		tween.set_parallel(true)
		tween.tween_property(child, "scale", Vector2(1.2, 1.2), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(child, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.1)
		tween.chain().tween_property(child, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(child, "modulate", Color.WHITE, 0.18)


func _add_interrupt_status_chip(monster: Monster, repeat_count: int) -> void:
	var strength := monster.interrupt_skip_count if monster != null else 0
	_add_hud_status_chip(COMBAT_STATUS_ICONS.interrupt_counter(repeat_count, strength),
		UIColors.TEXT_MAGIC, MECHANIC_INTERRUPT_ICON, COMBAT_STATUS_ICONS.interrupt_tooltip(strength))


func _format_stun_duration(duration_ms: int) -> String:
	var seconds := float(duration_ms) / 1000.0
	if is_equal_approx(seconds, roundf(seconds)):
		return "%ds" % int(roundf(seconds))
	return "%.1fs" % seconds


## Stores a resolved fight for the HUD's post-fight display state and
## refreshes immediately. Called from _on_fight_pressed() for both outcomes.
func _show_enemy_hud_post_fight(result: CombatResolver.CombatResult, monster: Monster) -> void:
	_hud_result = result
	_hud_result_monster = monster
	_refresh_enemy_hud()
	_update_combat_stage_target(monster)


## Drops the stored post-fight result so the HUD returns to its pre-fight
## display for whatever target the run state now points at. Called at every
## new-fight setup transition, the same call sites that clear the T7 recap.
func _reset_enemy_hud() -> void:
	_hud_result = null
	_hud_result_monster = null
	_refresh_enemy_hud()


func _update_combat_stage_target(monster: Monster) -> void:
	if _combat_stage == null:
		return
	if monster == null:
		_combat_stage.clear_target()
		return
	_combat_stage.configure("Rogue", monster.display_name, _combat_stage_visual_name(monster), _combat_stage_visual_role(monster), BuildState.is_mountain_ascent())
	if _road_intro != null and _road_intro.holds_enemy_pose:
		_combat_stage.enemy_actor_anchor.hide()


func _combat_stage_visual_name(monster: Monster) -> String:
	if monster == null:
		return ""
	if monster.id == "finale" and BuildState.is_mountain_ascent() and BuildState.phase7.expedition.round == 3:
		return CombatStage.FIRE_DRAGON_VISUAL_NAME
	if BuildState.current_route_node == null:
		return monster.display_name
	var biome := BuildState.current_route_node.biome
	if biome == "" and BuildState.active_contract != null:
		biome = BuildState.active_contract.selected_biome
	var biome_name := "%s %s" % [biome, monster.display_name]
	if CombatStage.enemy_visual_key_for(biome_name) != "":
		return biome_name
	return monster.display_name


func _combat_stage_visual_role(monster: Monster) -> String:
	if BuildState.current_route_node != null:
		match BuildState.current_route_node.node_type:
			ContractRouteNode.NodeType.CAPTAIN:
				return CombatStage.ENEMY_COMBAT_ROLE_CAPTAIN
			ContractRouteNode.NodeType.ELITE:
				return CombatStage.ENEMY_COMBAT_ROLE_ELITE
			ContractRouteNode.NodeType.BOSS:
				return CombatStage.ENEMY_COMBAT_ROLE_BOSS
	if monster != null:
		return monster.combat_role
	return CombatStage.ENEMY_COMBAT_ROLE_NORMAL


func _should_use_contract_traversal_animation() -> bool:
	return (
		BuildState.is_contract_fight_active()
		and BuildState.active_contract != null
		and BuildState.active_contract.has_generated_route_state()
	)


## Called once when the screen has finished its handoff from Town.
## The committed entry predates this scene and bypasses its route-click handler.
func preparation_presentation_ready() -> void:
	if _road_intro != null:
		_road_intro.start()
		return
	if not _should_stage_generated_contract_enemy_only() or _combat_stage == null: return
	_contract_route_player_entered = true
	var duration: float = _combat_stage.play_player_run_in(not instant_playback and not CombatEffectIcons.reduced_motion)
	if duration > 0.0: AudioManager.play_footsteps_sfx(duration)


func _stage_road_intro(encounter_id: String, fade_out_hud: bool = false) -> void:
	if not fade_out_hud:
		_combat_content.modulate.a = 0.0
		_skill_cluster.modulate.a = 0.0
	_road_intro = ROAD_ENCOUNTER_INTRO.new()
	add_child(_road_intro)
	_road_intro.stage_scene(_combat_world, _combat_stage, encounter_id)
	if encounter_id in ["finale", ROAD_ENCOUNTER_INTRO.QUEEN_TRANSFORM, ROAD_ENCOUNTER_INTRO.DRAGON_FIRE]:
		_road_intro.offering_requested.connect(_on_road_story_offering.bind(encounter_id))
	encounter_interface_hidden.emit()
	_road_intro.reveal_interface.connect(func():
		if fade_out_hud and encounter_id not in [ROAD_ENCOUNTER_INTRO.QUEEN_TRANSFORM, ROAD_ENCOUNTER_INTRO.DRAGON_FIRE]:
			_prepare_after_phase_reveal(encounter_id)
		_fade_in_road_hud(ROAD_ENCOUNTER_INTRO.HUD_FADE)
		encounter_interface_revealing.emit(ROAD_ENCOUNTER_INTRO.HUD_FADE))
	_road_intro.finished.connect(func():
		_road_intro.queue_free()
		_road_intro = null
		_queen_offering_ready = false
		_combat_content.modulate.a = 1.0
		_skill_cluster.modulate.a = 1.0
		if fade_out_hud:
			_set_combat_editing_locked(false)
		encounter_interface_revealed.emit()
		AudioManager.transition_to_road_music())


func _on_road_story_offering(cue: String) -> void:
	if cue in [ROAD_ENCOUNTER_INTRO.QUEEN_TRANSFORM, ROAD_ENCOUNTER_INTRO.DRAGON_FIRE]:
		if not _prepare_after_phase_reveal(cue):
			_road_intro.restore_stage_enemy()
			_road_intro.finished.emit()
			return
		if cue == ROAD_ENCOUNTER_INTRO.DRAGON_FIRE:
			_road_intro.capture_fire_pose()
		else:
			_road_intro.capture_dragon_pose()
	_queen_offering_ready = true
	_show_pending_finale_choice()


func _pending_phase_reveal() -> String:
	var receipt: Dictionary = BuildState.phase7.result
	if not BuildState.is_mountain_ascent() or BuildState.run_phase != BuildState.RunPhase.RESULT:
		return ""
	if receipt.get("outcome", "") != "win": return ""
	var round_number: int = receipt.get("entry", {}).get("round", 0)
	if receipt.get("encounter", "") == "finale" and round_number == 2:
		return ROAD_ENCOUNTER_INTRO.DRAGON_FIRE
	if round_number != 1: return ""
	return ROAD_ENCOUNTER_INTRO.PHASE_REVEALS.get(receipt.get("encounter", ""), "")


func _start_phase_reveal(cue: String) -> void:
	if _road_intro != null: return
	UI_MOTION.settle_visibility(_victory_overlay, false)
	_set_result_button_layer_active(false)
	_set_combat_editing_locked(true)
	_stage_road_intro(cue, true)
	var fade := UI_MOTION.tween(self).set_parallel()
	fade.tween_property(_combat_content, "modulate:a", 0.0, UI_MOTION.CONTENT)
	fade.tween_property(_skill_cluster, "modulate:a", 0.0, UI_MOTION.CONTENT)
	fade.finished.connect(_road_intro.start)


func _prepare_after_phase_reveal(cue: String) -> bool:
	var animate_defenses := cue == ROAD_ENCOUNTER_INTRO.PUMACORN_REVEAL and not CombatEffectIcons.reduced_motion
	var origin_uv := Vector2.ZERO
	if animate_defenses:
		for chip: Control in _hud_effect_row.get_children():
			if chip.get_meta("effect_id", "") == "elemental_dodge":
				var icon: TextureRect = chip.get_node("Icon")
				origin_uv = (get_global_transform().affine_inverse() * icon.get_global_rect().get_center()) / size
				break
	if BuildState.advance_mountain_round(BuildState.phase7.revision, BuildState.next_adventure_action_id()):
		_prepare_mountain_combat()
		if animate_defenses and origin_uv != Vector2.ZERO:
			var split = ROAD_ENCOUNTER_INTRO.PUMACORN_DEFENSE_REVEAL.new()
			add_child(split)
			var defense_icons: Array[TextureRect] = [_hud_armor_icon, _hud_resist_icon]
			var defense_labels: Array[Label] = [_hud_info_label, _hud_resist_label]
			split.start(MECHANIC_DODGE_ICON, _pumacorn_dodge_material(), origin_uv, defense_icons, defense_labels)
		return true
	_show_mountain_result(true, "Could not continue the ascent. Try again.")
	return false


func _fade_in_road_hud(duration: float) -> void:
	var fade := UI_MOTION.tween(self).set_parallel()
	fade.tween_property(_combat_content, "modulate:a", 1.0, duration)
	fade.tween_property(_skill_cluster, "modulate:a", 1.0, duration)


func _should_stage_generated_contract_enemy_only() -> bool:
	return (
		_should_use_contract_traversal_animation()
		and BuildState.run_phase == BuildState.RunPhase.PLANNING
		and not _playback_active
		and _hud_result == null
		and not _contract_route_player_entered
	)


## Enemy HP left after the resolved fight, clamped to [0, monster.hp] --
## exactly 0 on a win (CombatResolver sets is_win when total damage reaches
## HP), positive on a loss where the damage fell short.
func _hud_post_fight_hp(result: CombatResolver.CombatResult, monster: Monster) -> float:
	if monster == null or result == null:
		return 0.0
	return clampf(float(monster.hp) - result.total_health_loss(), 0.0, float(monster.hp))


## Active armor reduction at fight end, replaying cleanse resets from the
## resolved event timeline.
func _hud_total_armor_reduction(cast_events: Array) -> int:
	var total := 0
	for event in cast_events:
		total += event.armor_reduction_applied
		if event.cleanse_triggered:
			total = 0
	return total


func _hud_armor_reduction_cast_count(cast_events: Array) -> int:
	var total := 0
	for event in cast_events:
		total += event.shred_stacks_applied
		if event.cleanse_triggered:
			total = 0
	return total


func _hud_poison_resistance_reduction_cast_count(cast_events: Array) -> int:
	var total := 0
	for event in cast_events:
		if event.poison_resistance_reduction_applied > 0.0:
			total += event.decay_stacks_applied
		if event.cleanse_triggered:
			total = 0
	return total


func _hud_interrupt_repeat_count(cast_events: Array) -> int:
	var repeat_count := 0
	for event in cast_events:
		if not event.cooldown_blocked and not event.resource_unavailable:
			repeat_count = event.interrupt_repeat_count_after
	return repeat_count


## The monster's armor at fight end: base armor minus active reduction after
## replaying any cleanse resets. Not new combat math -- just replaying the
## recorded events.
func _hud_final_armor(result: CombatResolver.CombatResult, monster: Monster) -> int:
	if monster == null or result == null:
		return 0
	return monster.armor - _hud_total_armor_reduction(result.cast_events)


## The monster's resistance at fight end: the base value with active
## reductions replayed and cleanse resets honored.
func _hud_final_poison_resist(result: CombatResolver.CombatResult, monster: Monster) -> float:
	if monster == null or result == null:
		return 0.0
	var resist := monster.poison_resistance
	for event in result.cast_events:
		if event.poison_resistance_reduction_applied > 0.0:
			resist *= 1.0 - clampf(event.poison_resistance_reduction_applied, 0.0, 1.0)
		if event.cleanse_triggered:
			resist = monster.poison_resistance
	return resist


## Highest concurrent poison stack count observed across the fight's ticks
## -- the same stacks_remaining + 1 read that CombatRecap uses
## (TickEvent records the count after its own decrement).
func _hud_peak_poison_stacks(tick_events: Array) -> int:
	var peak := 0
	for tick in tick_events:
		if tick.damage <= 0.0:
			continue
		var stacks_before_tick: int = tick.stacks_remaining + 1
		if stacks_before_tick > peak:
			peak = stacks_before_tick
	return peak


## Victory banner: shown automatically after a winning fight, with a compact
## recap (total damage, biggest hit, physical/poison damage split from
## CombatRecap). A true full-rect overlay added at the screen root -- same
## shape as the combat log overlay -- not a normal flow child of
## _combat_content (bug fix: it used to be a CenterContainer added straight
## into _combat_content's VBoxContainer, so becoming visible immediately grew
## that VBox's required height by the whole reward panel's worth of content,
## pushing every later sibling down and, with no ScrollContainer anywhere in
## this screen, off the bottom of the viewport with no way to reach it).
## Deliberately non-modal: the visible result content sits over the combat
## window, but dashboard controls such as View Combat Log remain usable.
func _build_victory_overlay() -> void:
	_victory_overlay = Control.new()
	_victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_overlay.z_index = RESULT_OVERLAY_Z_INDEX
	_victory_overlay.hide()
	add_child(_victory_overlay)

	var backdrop := ColorRect.new()
	backdrop.name = "VictoryClickBlocker"
	backdrop.color = UIColors.RESULT_DIM
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.add_child(backdrop)

	# Deliberately positioned over the combat window only: the screen-level
	# overlay is non-modal, and the visible result state belongs to the fight
	# stage instead of reading as a separate full-screen modal.
	var center := Control.new()
	center.name = "VictoryCombatWindowOverlay"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_victory_center = center
	_victory_overlay.add_child(center)

	var combat_dim := ColorRect.new()
	combat_dim.name = "VictoryCombatDim"
	combat_dim.color = Color.TRANSPARENT
	combat_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_combat_dim = combat_dim
	center.add_child(combat_dim)

	var content_center := CenterContainer.new()
	content_center.name = "VictoryContentCenter"
	content_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(content_center)

	var stack := VBoxContainer.new()
	stack.name = "VictoryStack"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.custom_minimum_size = Vector2(430, 0)
	stack.add_theme_constant_override("separation", 10)
	_victory_stack = stack
	content_center.add_child(stack)

	var banner_title := Label.new()
	_victory_title_label = banner_title
	banner_title.text = "VICTORY!"
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.theme_type_variation = &"PanelHeader"
	banner_title.add_theme_font_size_override("font_size", VICTORY_TITLE_FONT_SIZE)
	banner_title.add_theme_color_override("font_color", CardStyle.ACCENT_COLOR)
	stack.add_child(banner_title)

	var top_rule := ColorRect.new()
	top_rule.name = "VictoryTopRule"
	_victory_top_rule = top_rule
	top_rule.color = Color(CardStyle.ACCENT_COLOR.r, CardStyle.ACCENT_COLOR.g, CardStyle.ACCENT_COLOR.b, 0.72)
	top_rule.custom_minimum_size = Vector2(0, 2)
	stack.add_child(top_rule)

	_outcome_message_label = Label.new()
	_outcome_message_label.visible = false
	_outcome_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outcome_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_outcome_message_label)

	_victory_recap_label = Label.new()
	_victory_recap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_victory_recap_label)

	var reward_row := HBoxContainer.new()
	_victory_reward_row = reward_row
	reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
	reward_row.add_theme_constant_override("separation", 9)
	_reward_label = Label.new()
	_reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_label.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	reward_row.add_child(_reward_label)
	stack.add_child(reward_row)

	var button_row := HBoxContainer.new()
	_victory_button_row = button_row
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 12)

	var continue_button := Button.new()
	continue_button.text = "Claim Rewards"
	continue_button.pressed.connect(_on_continue_pressed)
	_continue_button = continue_button
	button_row.add_child(_continue_button)
	_retire_peak_button = Button.new()
	_retire_peak_button.text = "Retire"
	_retire_peak_button.hide()
	_retire_peak_button.pressed.connect(_retire_after_peak)
	button_row.add_child(_retire_peak_button)

	_outcome_retry_button = Button.new()
	_outcome_retry_button.text = FLOW_TEXT.ACTION_RETRY_ENCOUNTER
	_outcome_retry_button.visible = false
	_outcome_retry_button.pressed.connect(_on_retry_pressed)
	button_row.add_child(_outcome_retry_button)

	_outcome_restart_button = Button.new()
	_outcome_restart_button.text = FLOW_TEXT.ACTION_RESTART_ADVENTURE
	_outcome_restart_button.visible = false
	_outcome_restart_button.pressed.connect(func():
		if process_mode == Node.PROCESS_MODE_DISABLED: return
		if _is_failed_adventure(): _on_failed_adventure_exit_pressed()
		elif BuildState.has_c30_completion(): _confirm_c30_restart()
		else: adventure_restart_pressed.emit())
	button_row.add_child(_outcome_restart_button)
	_outcome_title_button = Button.new()
	_outcome_title_button.text = "Return to Title"
	_outcome_title_button.visible = false
	_outcome_title_button.pressed.connect(_on_save_and_quit_pressed)
	button_row.add_child(_outcome_title_button)

	stack.add_child(button_row)


func _show_victory_banner(result: CombatResolver.CombatResult, monster: Monster) -> void:
	if BuildState.is_mountain_ascent():
		_show_mountain_result(true, "\n".join(_build_victory_recap_lines(result, monster)))
		return
	_outcome_title_button.hide()
	_victory_recap_label.remove_theme_font_size_override("font_size")
	_set_result_button_layer_active(true)
	_status_label.visible = false
	_outcome_title_label.visible = false
	_recap_label.visible = false
	_retry_button.visible = false
	_restart_adventure_button.visible = false
	_victory_title_label.text = "Contract XXX Complete" if BuildState.has_c30_completion() else "VICTORY!"
	_continue_button.text = "Claim Rewards"
	_victory_title_label.add_theme_color_override("font_color", CardStyle.ACCENT_COLOR)
	_victory_top_rule.color = Color(CardStyle.ACCENT_COLOR.r, CardStyle.ACCENT_COLOR.g, CardStyle.ACCENT_COLOR.b, 0.72)
	_outcome_message_label.visible = false
	_victory_recap_label.text = "\n".join(_build_victory_recap_lines(result, monster))
	_victory_reward_row.visible = true
	_populate_reward_row()
	_continue_button.disabled = BuildState.has_claimed_current_reward()
	_continue_button.tooltip_text = _claim_reward_tooltip()
	_continue_button.visible = true
	_outcome_retry_button.visible = false
	_outcome_restart_button.visible = false
	_position_victory_center_over_combat_window()
	_prepare_victory_reveal_animation()
	UI_MOTION.show(_victory_overlay)
	_play_victory_reveal_animation()


func _show_defeat_banner(result: CombatResolver.CombatResult, monster: Monster) -> void:
	if _is_failed_adventure():
		_show_run_summary()
		return
	if BuildState.is_mountain_ascent():
		_show_mountain_result(false, "\n".join(_build_defeat_recap_lines(result, monster)))
		return
	_outcome_title_button.hide()
	_victory_recap_label.remove_theme_font_size_override("font_size")
	_flee_button.visible = true
	_flee_button.disabled = _fight_start_pending or _playback_active or not BuildState.can_flee_encounter()
	_set_result_button_layer_active(true)
	var presentation := _outcome_presentation(BuildState.run_outcome)
	_status_label.visible = false
	_outcome_title_label.visible = false
	_recap_label.visible = false
	_retry_button.visible = false
	_restart_adventure_button.visible = false
	var title_color: Color = presentation["color"]
	_victory_title_label.text = String(presentation["title"])
	_victory_title_label.add_theme_color_override("font_color", title_color)
	_victory_top_rule.color = Color(title_color.r, title_color.g, title_color.b, 0.72)
	_outcome_message_label.visible = false
	_victory_recap_label.text = "\n".join(_build_defeat_recap_lines(result, monster))
	_victory_reward_row.visible = false
	_continue_button.visible = false
	_outcome_retry_button.visible = bool(presentation["show_retry"])
	_outcome_retry_button.disabled = false
	_outcome_restart_button.visible = bool(presentation["show_restart"])
	_outcome_restart_button.disabled = false
	_outcome_restart_button.text = String(presentation["restart_text"])
	_position_victory_center_over_combat_window()
	_prepare_victory_reveal_animation()
	UI_MOTION.show(_victory_overlay)
	_play_victory_reveal_animation()


func _set_result_button_layer_active(active: bool) -> void:
	if _fight_button_row == null:
		return
	_fight_button_row.z_index = COMBAT_BUTTON_ROW_Z_INDEX if active else COMBAT_BUTTON_ROW_DEFAULT_Z_INDEX


## Recomputes _victory_center's rect from the combat window's current global
## rect -- done live (not just once at build time) so the banner still lands
## in the right place after any window resize between fights.
func _position_victory_center_over_combat_window() -> void:
	if _combat_window == null or _victory_center == null:
		return
	if _victory_overlay != null:
		_victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _victory_overlay.has_node("FullScreenResultBackdrop"):
		_victory_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		(_victory_center.get_node("VictoryContentCenter") as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var target_rect := _combat_window.get_global_rect()
	var overlay_origin := _victory_overlay.get_global_rect().position
	_victory_center.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_victory_center.position = target_rect.position - overlay_origin
	_victory_center.size = target_rect.size
	# Center the recap inside the fighting area, below health and above actions.
	var content_center := _victory_center.get_node("VictoryContentCenter") as Control
	content_center.offset_top = maxf(0.0, _hud_health_bar.get_global_rect().end.y - target_rect.position.y + 20.0)
	var button_top := _fight_button_row.get_global_rect().position.y
	content_center.offset_bottom = -maxf(0.0, target_rect.end.y - button_top + PANEL_SEPARATION)
	if _victory_combat_dim != null:
		_victory_combat_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _victory_overlay != null:
		var click_blocker := _victory_overlay.find_child("VictoryClickBlocker", true, false) as ColorRect
		if click_blocker != null:
			click_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _sync_mountain_result_layout() -> void:
	# Resume can reveal a result before the combat and action containers finish sorting.
	if _victory_overlay.visible:
		_position_victory_center_over_combat_window()


func _prepare_victory_reveal_animation() -> void:
	if _victory_combat_dim != null:
		_victory_combat_dim.modulate.a = 0.0
	if _victory_stack != null:
		_victory_stack.modulate.a = 0.0
		_victory_stack.scale = Vector2.ONE * 0.96
		_victory_stack.pivot_offset = _victory_stack.size * 0.5


func _play_victory_reveal_animation() -> void:
	if _victory_combat_dim != null:
		var dim_tween := create_tween()
		dim_tween.tween_property(_victory_combat_dim, "modulate:a", 1.0, 0.18)
	if _victory_stack != null:
		var stack_tween := create_tween()
		stack_tween.set_parallel(true)
		stack_tween.tween_property(_victory_stack, "modulate:a", 1.0, 0.22)
		stack_tween.tween_property(_victory_stack, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## P2:R7:T7 -- compact, buildcraft-focused fight recap shared by the win
## banner (_victory_recap_label, inside _victory_overlay) and the loss path
## (_recap_label, shown inline in the main _combat_content column since a
## loss has no overlay of its own). Two always-present headline lines
## restate the actual result next to the target's required number (per the
## task's "needed X, did Y" framing), followed by a short list of secondary
## highlight lines; armor-reduction and poison lines are omitted entirely
## when that mechanic didn't come up in the fight, keeping a build with
## neither poison nor armor shred from reading a wall of "0"/"N/A" lines.
## Every field is read directly off the already-resolved CombatResult's
## CastEvent/TickEvent arrays -- no combat math is reimplemented here, per
## docs/Conventions.md's UI architecture principle.
func _build_recap_lines(result: CombatResolver.CombatResult, monster: Monster) -> PackedStringArray:
	var lines: PackedStringArray = []
	var summary := CombatRecap.summarize(result, monster)
	lines.append("Elapsed combat: %ss" % LegendaryCatalog.number_text(result.duration_ms / 1000.0))
	if result.countdown_rate != 1.0:
		lines.append("Encounter countdown: %ss at %.0f%% speed" % [LegendaryCatalog.number_text(result.nominal_duration_ms / 1000.0), result.countdown_rate * 100.0])
	if result.enemy_healing > 0.0:
		_add_regeneration_recap(lines, result, monster)
	elif result.total_health_removed > 0:
		lines.append("Health lost: %.1f (needed %d)" % [result.total_health_loss(), monster.hp])
		lines.append("Damage: %.1f; health removed: %.1f" % [result.total_damage, result.total_health_removed])
	else:
		lines.append("Total Damage: %.1f (needed %d)" % [summary["total_damage"], summary["damage_required"]])
	lines.append("DPS: %.1f (damage only)" % summary["actual_dps"] if result.total_health_removed > 0 or result.enemy_healing > 0.0 else "DPS: %.1f (needed %.1f)" % [summary["actual_dps"], summary["required_dps"]])
	lines.append(_biggest_hit_text(summary))
	lines.append(_damage_split_text(summary))
	lines.append(_crit_count_text(summary))
	var armor_line := _armor_reduction_summary(summary)
	if armor_line != "":
		lines.append(armor_line)
	var poison_line := _poison_summary_text(summary)
	if poison_line != "":
		lines.append(poison_line)
	return lines


## Result overlays should show the proof result without handing the player
## every diagnostic. Deeper stack, crit, DPS, and armor behavior stays
## discoverable through playback and the Combat Log.
func _build_victory_recap_lines(result: CombatResolver.CombatResult, monster: Monster) -> PackedStringArray:
	var lines: PackedStringArray = []
	var summary := CombatRecap.summarize(result, monster)
	if result.enemy_healing > 0.0:
		_add_regeneration_recap(lines, result, monster)
	elif result.total_health_removed > 0:
		lines.append("Health lost: %.1f (needed %d)" % [result.total_health_loss(), monster.hp])
		lines.append("Damage: %.1f; health removed: %.1f" % [result.total_damage, result.total_health_removed])
	else:
		lines.append("Total Damage: %.1f (needed %d)" % [summary["total_damage"], summary["damage_required"]])
	lines.append(_biggest_hit_text(summary))
	lines.append(_damage_split_text(summary))
	return lines


func _add_regeneration_recap(lines: PackedStringArray, result: CombatResolver.CombatResult, monster: Monster) -> void:
	var health_lost := clampf(result.total_health_loss(), 0.0, float(monster.hp))
	lines.append("Health lost: %.1f / %d · Regenerated: %.1f" % [health_lost, monster.hp, result.enemy_healing])
	if result.total_health_removed > 0:
		lines.append("Damage: %.1f · Health removed: %.1f" % [result.total_damage, result.total_health_removed])
	else:
		lines.append("Damage: %.1f" % result.total_damage)


func _build_defeat_recap_lines(result: CombatResolver.CombatResult, monster: Monster) -> PackedStringArray:
	var lines := _build_victory_recap_lines(result, monster)
	if not BuildState.is_test_mode:
		lines.append("Lives: %d/%d. %s" % [BuildState.phase7.lives, BuildState.phase7.max_lives, (BuildState.phase7.cause + ". Adventure ended.") if BuildState.phase7.lives == 0 else "Retry preparation is free. Fleeing costs 1 additional life."])
	lines.append("Contracts Completed: %d" % BuildState.completed_contract_count)
	lines.append("Highest DPS This Run: %.1f" % BuildState.highest_run_dps)
	return lines


## Largest single direct cast (poison ticks are damage-over-time, not a
## "hit"), naming the skill and whether that specific cast crit -- e.g.
## "Biggest Hit: Heavy Slash for 84.0 (crit)".
func _biggest_hit_text(summary: Dictionary) -> String:
	if String(summary["biggest_hit_skill"]) == "":
		return "Biggest Hit: none."
	var crit_note := " (crit)" if bool(summary["biggest_hit_was_crit"]) else ""
	return "Biggest Hit: %s for %.1f%s" % [summary["biggest_hit_skill"], summary["biggest_hit"], crit_note]


## Physical (direct cast damage) vs. poison (tick damage) split, both as raw
## amounts and as a share of total damage -- Rogue's Assassin/Bladedancer/Shadow/Thief
## identity hinges on this split per the Phase 1 reference docs.
func _damage_split_text(summary: Dictionary) -> String:
	return "Physical: %.0f (%.0f%%) / Poison: %.0f (%.0f%%)" % [
		summary["physical_damage"], summary["physical_pct"], summary["poison_damage"], summary["poison_pct"]
	]


## Counts crit occurrences across every direct cast (a triggered skill's own
## hit can also crit independently of its source cast).
func _crit_count_text(summary: Dictionary) -> String:
	return "Crits: %d" % summary["crit_count"]


## Only returns a non-empty line when at least one cast actually applied
## armor reduction (Rending Slash, Sunder, etc. via ArmorReductionEffect) --
## omitted entirely otherwise so a build with no armor shred doesn't show a
## dead "0" line.
func _armor_reduction_summary(summary: Dictionary) -> String:
	var casts: int = summary["armor_reduction_casts"]
	if casts == 0:
		return ""
	return "Armor reduced by %d (%d cast%s)" % [
		summary["armor_reduction_total"], casts, "" if casts == 1 else "s"
	]


## Only returns a non-empty line when poison actually ticked this fight --
## omitted entirely for a build with no poison stacks applied. "Peak stacks"
## reads the stack count immediately before each tick consumed one (i.e.
## TickEvent.stacks_remaining + 1 for any tick that actually dealt damage),
## since TickEvent only records the count left *after* the tick.
func _poison_summary_text(summary: Dictionary) -> String:
	var ticks: int = summary["poison_tick_count"]
	if ticks == 0:
		return ""
	return "Poison: %d ticks, peak %d stacks, %.1f tick damage" % [
		ticks, summary["peak_poison_stacks"], summary["poison_tick_damage"]
	]


func _reward_text() -> String:
	var reward := BuildState.current_reward()
	if reward == null:
		return "Rewards: none."
	var parts: PackedStringArray = []
	var total_gold := BuildState.current_modified_reward_gold()
	var overkill_gold := BuildState.current_overkill_gold()
	if total_gold > 0:
		var gold_text := "%dg" % total_gold
		if overkill_gold > 0:
			gold_text += " (%dg overkill)" % overkill_gold
		parts.append(gold_text)
	if reward.talent_points > 0:
		parts.append("%d talent point%s" % [
			reward.talent_points,
			"" if reward.talent_points == 1 else "s",
		])
	for gear in reward.fixed_gear_rewards:
		if gear != null:
			parts.append(gear.display_name)
	if reward.unlocks_shop:
		parts.append("shop access")
	if reward.gear_choice_rewards.size() > 0:
		var gear_names: PackedStringArray = []
		for gear in reward.gear_choice_rewards:
			if gear != null:
				gear_names.append(gear.display_name)
		if not gear_names.is_empty():
			parts.append("choose %s" % " or ".join(gear_names))
	var generated_choice_text := _generated_reward_choice_text(reward)
	if generated_choice_text != "":
		parts.append(generated_choice_text)
	if parts.is_empty():
		return "Rewards: none."
	return "Rewards: %s." % ", ".join(parts)


func _populate_reward_row() -> void:
	if _victory_reward_row == null:
		return
	_reward_label = null
	_reward_gold_icon = null
	_reward_talent_icon = null
	for child in _victory_reward_row.get_children():
		_victory_reward_row.remove_child(child)
		child.queue_free()

	var reward := BuildState.current_reward()
	if reward == null:
		_victory_reward_row.add_child(_make_reward_label("No rewards.", UIColors.TEXT_DISABLED))
		return

	var added_reward_piece := false
	var text_parts: PackedStringArray = []
	for gear in reward.fixed_gear_rewards:
		if gear != null:
			if not BuildState.is_test_mode and not BuildState.is_contract_fight_active():
				_add_reward_piece_separator(added_reward_piece)
				var icon := CardStyle.make_pixel_icon(preload("res://assets/ui/icons/gear_drop_helm_basic.png"), VICTORY_REWARD_ICON_SIZE)
				icon.name = "TutorialGearRewardIcon"
				_victory_reward_row.add_child(icon)
				_victory_reward_row.add_child(_make_reward_label("x 1", UIColors.TEXT_POISON))
				added_reward_piece = true
			else: text_parts.append(gear.display_name)
	if reward.unlocks_shop:
		text_parts.append("shop access")
	if reward.gear_choice_rewards.size() > 0:
		var gear_names: PackedStringArray = []
		for gear in reward.gear_choice_rewards:
			if gear != null:
				gear_names.append(gear.display_name)
		if not gear_names.is_empty():
			text_parts.append("choose %s" % " or ".join(gear_names))
	if BuildState.active_contract != null and reward.generated_gear_choice_count > 0:
		var badge := CONTRACT_OFFER_CARD.gear_reward_badge(reward)
		_add_reward_piece_separator(added_reward_piece)
		var icon := CardStyle.make_pixel_icon(badge["icon"], VICTORY_REWARD_ICON_SIZE)
		icon.name = "ContractGearRewardIcon"
		icon.accessibility_name = "%s gear choices" % GearGenerator.tier_name(reward.generated_gear_tier)
		_victory_reward_row.add_child(icon)
		var count := _make_reward_label(badge["text"], badge["color"])
		count.name = "ContractGearRewardCount"
		_victory_reward_row.add_child(count)
		added_reward_piece = true
	else:
		var generated_choice_text := _generated_reward_choice_text(reward)
		if generated_choice_text != "":
			text_parts.append(generated_choice_text)

	var text_absorbs_next_separator := false
	if not text_parts.is_empty():
		_add_reward_piece_separator(added_reward_piece)
		var text_label := ", ".join(text_parts)
		if reward.talent_points > 0 or BuildState.current_base_reward_gold() > 0:
			text_label += ","
			text_absorbs_next_separator = true
		_victory_reward_row.add_child(_make_reward_label(text_label, UIColors.TEXT_GOLD))
		added_reward_piece = true
	if reward.talent_points > 0:
		if text_absorbs_next_separator:
			text_absorbs_next_separator = false
		else:
			_add_reward_piece_separator(added_reward_piece)
		_reward_talent_icon = CardStyle.make_pixel_icon(CardStyle.talent_point_icon(), VICTORY_REWARD_ICON_SIZE)
		_victory_reward_row.add_child(_reward_talent_icon)
		_victory_reward_row.add_child(_make_reward_label("x %d" % reward.talent_points, UIColors.TEXT_GOLD))
		added_reward_piece = true
	var total_gold := BuildState.current_modified_reward_gold()
	var overkill_gold := BuildState.current_overkill_gold()
	if total_gold > 0:
		if text_absorbs_next_separator:
			text_absorbs_next_separator = false
		else:
			_add_reward_piece_separator(added_reward_piece)
		_reward_gold_icon = CardStyle.make_pixel_icon(UI_GOLD_ICON, VICTORY_REWARD_ICON_SIZE)
		_victory_reward_row.add_child(_reward_gold_icon)
		var gold_label := ": %dg" % total_gold
		if overkill_gold > 0:
			gold_label += " (%dg overkill)" % overkill_gold
		_victory_reward_row.add_child(_make_reward_label(gold_label, UIColors.TEXT_GOLD))
		added_reward_piece = true
	if not added_reward_piece:
		_victory_reward_row.add_child(_make_reward_label("No rewards.", UIColors.TEXT_DISABLED))


func _generated_reward_choice_text(reward: EncounterReward) -> String:
	if reward == null:
		return ""
	if reward.generated_gear_choice_count > 0:
		return "Choice of %s Gear" % GearGenerator.tier_name(reward.generated_gear_tier)
	if reward.legendary_choice_count > 0:
		return "Choice of Legendary Gear"
	return ""


func _add_reward_piece_separator(has_previous: bool) -> void:
	if not has_previous:
		return
	_victory_reward_row.add_child(_make_reward_label(","))


func _make_reward_label(text: String, color: Color = UIColors.TEXT_NORMAL) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", UIColors.TEXT_OUTLINE)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_font_size_override("font_size", VICTORY_REWARD_FONT_SIZE)
	if _reward_label == null:
		_reward_label = label
	return label


## Shared "full-screen modal" shell used by every blocking overlay except
## Victory (which deliberately overlays only the combat window, not a
## generic centered card) and Shop (which is intentionally not a blocking
## modal at all -- see shop_overlay.gd's own comment). Builds the
## full-rect root, backdrop, and centered bare PanelContainer that all seven
## overlays built identically before this refactor; each caller still styles
## its own panel (content margin, border width, bg color) and builds its own
## content inside it, since those genuinely differ per overlay.
##
## `dismissable` preserves each overlay's existing, deliberate behavior
## exactly -- this refactor changes no overlay's dismiss behavior. Log and
## Talent Trees are pure informational views and already close on an outside
## click. Story/Map/Contract/Reward-Choice/Secondary-Subclass each gate a
## real decision (accept a contract, choose a reward, pick a route) with no
## defined "cancel" semantics, so they stay locked exactly as they were.
func _build_modal_shell(dismissable: bool) -> Dictionary:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	add_child(overlay)
	var panel := CardStyle.build_modal_panel(overlay, dismissable)
	return {"overlay": overlay, "panel": panel}


func _on_talent_overlay_visibility_changed() -> void:
	if not _talent_overlay.visible:
		for overlay in _talent_suspended_overlays:
			if is_instance_valid(overlay): UI_MOTION.show(overlay)
		_talent_suspended_overlays.clear()
	if _talent_overlay.visible or not _contract_offer_after_talents:
		return
	_contract_offer_after_talents = false
	# Defer until the dismissal input and talent focus restoration finish.
	_show_contract_offer_overlay.call_deferred()


func _show_talent_overlay() -> void:
	if _reward_continue_busy: return
	if _playback_active or BuildState.run_phase == BuildState.RunPhase.RUN_ENDED:
		return
	if _talent_overlay == null or _talent_overlay.visible:
		return
	_talent_suspended_overlays.clear()
	for overlay in [_map_overlay, _mountain_overlay, _finale_overlay]:
		if overlay != null and overlay.visible:
			if UI_MOTION.target_open(overlay): _talent_suspended_overlays.append(overlay)
			UI_MOTION.settle_visibility(overlay, false)
	# Input follows sibling order even when Talents draws above the story.
	move_child(_talent_overlay, get_child_count() - 1)
	if _talent_overlay.has_method("show_overlay"):
		_talent_overlay.show_overlay("Combat", _talents_button)
	else:
		UI_MOTION.show(_talent_overlay)


## Resumes into whichever overlay a loaded save left mid-transition -- the
## intro story only ever gates the very first Tavern choice (encounter index
## 0; once proceeded past, tavern_map_choice_made or a higher
## current_encounter_index means that branch is never hit again, so no
## separate "already shown" flag is needed), and the three Contract-sequence
## checks below cover a save made mid-conversation, mid-subclass-choice, or
## between choosing the subclass and confirming Vyra's contract card --
## none of these steps persist their own "which screen was showing" state,
## so this reconstructs it from the BuildState fields that do persist.
func _show_initial_map_if_needed() -> void:
	if BuildState.phase7.c30_completion.get("stage", "") == "summary":
		_show_c30_summary()
		return
	if BuildState.is_mountain_ascent():
		if BuildState.run_phase == BuildState.RunPhase.CONTRACT_ROUTE:
			_show_mountain_map()
		elif BuildState.run_phase == BuildState.RunPhase.RESULT:
			var receipt: Dictionary = BuildState.phase7.result
			var metrics: Dictionary = receipt.metrics
			var won: bool = receipt.outcome == "win"
			var target := BuildState.current_target_monster()
			var name_text := target.display_name if target != null else "Mountain encounter"
			var detail := "%s cleared." % name_text if won else "%s held the road." % name_text
			if not _pending_phase_reveal().is_empty():
				detail = "%s falls." % name_text
			elif won and _mountain_has_next_round():
				detail = "%s’s round %d is won." % [name_text, receipt.entry.round]
			detail += "\nDamage %.1f · DPS %.1f · %.1fs" % [metrics.total_damage, metrics.dps, float(metrics.duration_ms) / 1000.0]
			if float(metrics.get("enemy_healing", 0.0)) > 0.0:
				detail += "\nRegenerated: %.1f" % float(metrics.enemy_healing)
			if not won: detail += "\nRetry preparation is free. Fleeing costs 1 life."
			_show_mountain_result(won, detail + "\nLives: %d/%d" % [BuildState.phase7.lives, BuildState.phase7.max_lives])
		return
	if not BuildState.is_test_mode and BuildState.adventure_resume_destination() == "result":
		if BuildState.has_pending_reward_choice():
			_show_reward_choice_overlay()
		elif BuildState.last_fight_won:
			_set_result_button_layer_active(true)
			_status_label.visible = false
			_outcome_title_label.visible = false
			_retry_button.visible = false
			_restart_adventure_button.visible = false
			_victory_title_label.text = "VICTORY!"
			var claimed: bool = BuildState.has_claimed_current_reward()
			var terminal: bool = BuildState.is_last_tavern_reward() or BuildState._is_terminal_contract_victory_pending()
			_continue_button.text = ("Return to town" if terminal else "Continue") if claimed else "Claim Rewards"
			_victory_recap_label.text = "Your rewards are settled. Continue your Adventure." if claimed else "Your encounter is resolved. Claim your rewards to proceed."
			_victory_reward_row.visible = not BuildState.has_claimed_current_reward()
			if _victory_reward_row.visible: _populate_reward_row()
			_continue_button.visible = true
			_continue_button.disabled = false
			_outcome_retry_button.visible = false
			_outcome_restart_button.visible = false
			_position_victory_center_over_combat_window()
			UI_MOTION.show(_victory_overlay)
		else:
			_apply_outcome_presentation(BuildState.run_outcome)
		return
	if BuildState.run_phase == BuildState.RunPhase.CONTRACT_OFFER:
		_show_contract_offer_overlay()
		return
	if _is_awaiting_contract_choice():
		_contract_overlay.show_contract_choice()
		return
	if BuildState.run_phase == BuildState.RunPhase.CONTRACT_ROUTE and not BuildState.is_contract_fight_active():
		_show_map_overlay(false)
		return
	if not BuildState.needs_tavern_map_choice():
		return
	if BuildState.current_encounter_index == 0 and not BuildState.phase7.expedition.get("withdrawal_covered", false):
		if BuildState.is_test_mode: _show_story_overlay()
		else:
			AudioManager.transition_to_tavern_intro_ambience()
			_show_tavern_arrival()
	else:
		_show_map_overlay(false)


## True once the accepted contract has moved to the contract-choice hub.
## `current_route_node` only moves off the SUBCLASS_CHOICE node when a real
## route node is chosen, so sitting on it means the contract picker should
## own the flow. The second subclass can now be chosen later in Talents.
func _is_awaiting_contract_choice() -> bool:
	var node := BuildState.current_route_node
	return (
		BuildState.run_phase == BuildState.RunPhase.CONTRACT_ROUTE
		and node != null
		and node.node_type == ContractRouteNode.NodeType.SUBCLASS_CHOICE
	)


func _show_contract_offer_overlay() -> void:
	if _should_show_contract_intro_before_generated_offers():
		_contract_overlay.show_greeting()
	elif BuildState.pending_contract_offers.size() > 1:
		_contract_overlay.show_offer_choice()
	else:
		_contract_overlay.show_greeting()


func _should_show_contract_intro_before_generated_offers() -> bool:
	return (
		BuildState.run_phase == BuildState.RunPhase.CONTRACT_OFFER
		and BuildState.active_contract != null
		and BuildState.active_contract.has_generated_route_state()
		and BuildState.completed_contract_count == 0
		and BuildState.contract_offer_index == 0
		and BuildState.current_encounter_index == RunFlow.tavern_encounter_count() - 1
	)


func _on_map_button_pressed() -> void:
	if BuildState.run_phase == BuildState.RunPhase.RUN_ENDED: return
	if BuildState.is_mountain_ascent():
		if UI_MOTION.target_open(_mountain_overlay):
			if BuildState.run_phase != BuildState.RunPhase.CONTRACT_ROUTE: UI_MOTION.hide(_mountain_overlay)
		else:
			_show_mountain_map()
		return
	if UI_MOTION.target_open(_map_overlay):
		_map_overlay.close()
	else:
		_map_overlay.move_to_front()
		_map_overlay.z_index = TOP_MODAL_OVERLAY_Z_INDEX + 1
		# Reopening a pending route restores its selection controls.
		_show_map_overlay(not _map_overlay._map_requires_choice())


func _show_map_overlay(manual_open: bool = false) -> void:
	if not BuildState.is_test_mode and BuildState.active_contract == null and BuildState.phase7.expedition.get("kind", "") == "tutorial":
		if BuildState.needs_tavern_map_choice(): _show_tavern_arrival(true)
		return
	if _story_overlay != null:
		UI_MOTION.hide(_story_overlay)
	_map_overlay.show_map(manual_open)


func _build_mountain_overlay() -> void:
	_mountain_overlay = ColorRect.new()
	_mountain_overlay.name = "MountainRoadOverlay"
	_mountain_overlay.color = Color(0.048, 0.042, 0.06, 0.94)
	_mountain_overlay.z_index = TOP_MODAL_OVERLAY_Z_INDEX + 1
	_mountain_overlay.hide()
	add_child(_mountain_overlay)
	_mountain_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := TextureRect.new()
	background.texture = preload("res://assets/backgrounds/Ponesville.jpg")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mountain_overlay.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mountain_map = MOUNTAIN_ROAD_MAP.new()
	_mountain_overlay.add_child(_mountain_map)
	_mountain_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := func():
		background.scale = Vector2.ONE * MOUNTAIN_ROAD_MAP.ZOOM
		background.position = MOUNTAIN_ROAD_MAP.camera_offset(_mountain_map.size, 1.0)
		_mountain_map.set_frame(1.0)
	_mountain_map.resized.connect(frame)
	frame.call_deferred()
	_mountain_map.encounter_requested.connect(_on_mountain_encounter_requested)
	_mountain_map.town_requested.connect(_on_mountain_abandon_requested)
	_mountain_map.close_requested.connect(func(): UI_MOTION.hide(_mountain_overlay))


func _refresh_mountain_map() -> void:
	var enterable: Array[String] = []
	for id: String in MOUNTAIN_ROAD_MAP.NODES:
		if BuildState.can_enter_playable_mountain_encounter(id): enterable.append(id)
	_mountain_map.show_route(BuildState.phase7.mountain, enterable)


func _show_mountain_map() -> void:
	if _mountain_overlay == null or _playback_active or BuildState.run_phase == BuildState.RunPhase.RUN_ENDED: return
	_prepare_mountain_map_display()
	UI_MOTION.show(_mountain_overlay)


func _prepare_mountain_map_display() -> void:
	_refresh_mountain_map()
	_mountain_map.select_entry()
	_mountain_map.report_error("")
	_mountain_overlay.move_to_front()


func _show_mountain_map_after_victory(encounter: String) -> void:
	_prepare_mountain_map_display()
	if CombatEffectIcons.reduced_motion:
		UI_MOTION.show(_mountain_overlay, _finish_mountain_victory_handoff)
		return
	var marker: Vector2 = _mountain_map.get_transform() * _mountain_map.marker_position(encounter)
	UI_MOTION.settle_visibility(_mountain_overlay, true)
	_mountain_overlay.modulate.a = 0.0
	MOUNTAIN_ROAD_MAP.zoom_into_departure(1.0, _mountain_overlay, marker)
	_shield_mountain_map()
	var transition := UI_MOTION.tween(self)
	_mountain_overlay.set_meta("ui_motion_tween", transition)
	transition.tween_property(_mountain_overlay, "modulate:a", 1.0, UI_MOTION.BACKGROUND)
	transition.tween_method(MOUNTAIN_ROAD_MAP.zoom_into_departure.bind(_mountain_overlay, marker), 1.0, 0.0,
		MOUNTAIN_ROAD_MAP.ENTRY_TRANSITION_SEC - MOUNTAIN_ROAD_MAP.ENTRY_FADE_DELAY)
	transition.finished.connect(_finish_mountain_victory_handoff)


func _finish_mountain_victory_handoff() -> void:
	UI_MOTION.settle_visibility(_mountain_overlay, true)
	_mountain_victory_handoff = false
	UI_MOTION.settle_visibility(_victory_overlay, false)
	_set_result_button_layer_active(false)
	_reset_enemy_hud()


func _on_mountain_encounter_requested(encounter: String) -> void:
	if _fight_start_pending or _playback_active or _mountain_entry_transitioning or _mountain_victory_handoff or not UI_MOTION.target_open(_mountain_overlay): return
	if encounter == BuildState.phase7.mountain.active_encounter:
		UI_MOTION.hide(_mountain_overlay)
		return
	if not BuildState.can_enter_playable_mountain_encounter(encounter): return
	var marker: Vector2 = _mountain_map.get_transform() * _mountain_map.marker_position(encounter)
	var has_intro: bool = encounter in ROAD_ENCOUNTER_INTRO.STORY_BEATS and not BuildState.phase7.mountain.checkpoints.has(encounter) and not instant_playback
	_mountain_entry_transitioning = true
	if not BuildState.enter_mountain_encounter(encounter, BuildState.phase7.revision, BuildState.next_adventure_action_id(), true):
		_mountain_entry_transitioning = false
		_mountain_map.report_error("Could not enter this encounter. Try again.")
		return
	_prepare_mountain_combat()
	if has_intro: _stage_road_intro(encounter)
	if instant_playback:
		_finish_mountain_entry()
		return
	_combat_content.modulate.a = 0.0
	_skill_cluster.modulate.a = 0.0
	UI_MOTION.settle_visibility(_mountain_overlay, true)
	_shield_mountain_map()
	var transition := UI_MOTION.tween(self).set_parallel()
	_mountain_overlay.set_meta("ui_motion_target", false)
	_mountain_overlay.set_meta("ui_motion_tween", transition)
	if CombatEffectIcons.reduced_motion:
		transition.tween_property(_mountain_overlay, "modulate:a", 0.0, UI_MOTION.CONTENT)
	else:
		transition.tween_method(MOUNTAIN_ROAD_MAP.zoom_into_departure.bind(_mountain_overlay, marker), 0.0, 1.0, MOUNTAIN_ROAD_MAP.ENTRY_TRANSITION_SEC)
		transition.tween_property(_mountain_overlay, "modulate:a", 0.0,
			MOUNTAIN_ROAD_MAP.ENTRY_TRANSITION_SEC - MOUNTAIN_ROAD_MAP.ENTRY_FADE_DELAY).set_delay(MOUNTAIN_ROAD_MAP.ENTRY_FADE_DELAY)
	transition.finished.connect(_finish_mountain_entry)


func _shield_mountain_map() -> void:
	var shield := UI_MOTION.InputShield.new()
	shield.name = "UiMotionInputShield"
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	shield.z_index = 32
	_mountain_overlay.add_child(shield)
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _finish_mountain_entry() -> void:
	UI_MOTION.settle_visibility(_mountain_overlay, false)
	_mountain_overlay.scale = Vector2.ONE
	_mountain_overlay.position = Vector2.ZERO
	_mountain_entry_transitioning = false
	if _road_intro != null:
		_road_intro.start()
	else:
		if not instant_playback: _fade_in_road_hud(UI_MOTION.CONTENT)
		_show_pending_finale_choice()


func _prepare_mountain_combat() -> void:
	_status_label.hide()
	_recap_label.hide()
	_reset_enemy_hud()
	_combat_stage.begin_preparation_warmup()
	_preparation_warmup_finished = false
	set_process(not instant_playback)
	_show_pending_finale_choice.call_deferred()


func _build_finale_overlay() -> void:
	_finale_overlay = ColorRect.new()
	_finale_overlay.name = "FinaleOfferingsOverlay"
	_finale_overlay.color = Color(0.025, 0.03, 0.045, 0.94)
	_finale_overlay.z_index = TOP_MODAL_OVERLAY_Z_INDEX + 1
	_finale_overlay.hide()
	add_child(_finale_overlay)
	_finale_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_finale_overlay.offset_top = 76
	var scroll := ScrollContainer.new()
	scroll.name = "FinaleOfferingsScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_finale_overlay.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.anchor_left = 0.5
	scroll.anchor_right = 0.5
	var fit := func():
		var compact: bool = _finale_panel != null and _finale_panel._cinematic_cards
		var half_width := minf(282.0 if compact else 430.0, (_finale_overlay.size.x - 48.0) * 0.5)
		scroll.offset_left = -half_width
		scroll.offset_right = half_width
		scroll.offset_top = maxf(12.0, (_finale_overlay.size.y - _finale_panel.get_combined_minimum_size().y) * 0.5) if compact else 12.0
	_finale_overlay.resized.connect(fit)
	fit.call_deferred()
	scroll.offset_top = 12
	scroll.offset_bottom = -20
	_finale_panel = preload("res://scripts/ui/finale_offering_panel.gd").new()
	_finale_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_finale_panel)
	_finale_panel.minimum_size_changed.connect(fit)
	_finale_panel.choice_requested.connect(_on_finale_choice_requested)
	_finale_panel.mirror_item_staged.connect(_gear_panel.set_service_item)
	_finale_panel.mirror_inventory_requested.connect(func():
		if shared_drawers != null and not UI_MOTION.target_open(shared_drawers.inventory):
			shared_drawers.toggle_inventory())
	_finale_overlay.visibility_changed.connect(_track_overlay_visibility.bind(_finale_overlay))
	_finale_overlay.visibility_changed.connect(func():
		if _enemy_panel != null: _enemy_panel._update_fight_button())


func _refresh_finale_choices() -> void:
	if _finale_overlay == null: return
	var active: bool = BuildState.is_mountain_ascent() and BuildState.phase7.mountain.active_encounter == "finale"
	if not active:
		_finale_panel._return_mirror_item()
		UI_MOTION.settle_visibility(_finale_overlay, false)
		return
	var entry: Dictionary = BuildState.phase7.mountain.checkpoints.finale
	_finale_overlay.color.a = 0.64
	_finale_overlay.offset_top = 0.0
	var attack_speed: float = BuildState.current_player_stats().attack_speed if FINALE_OFFERINGS.BERRIES in entry.locked_offers else 0.0
	_finale_panel.present(entry, BuildState.equipped_gear() + BuildState.inventory,
		attack_speed,
		BuildState.run_phase == BuildState.RunPhase.PLANNING and not _playback_active and not _fight_start_pending,
		BuildState.preview_mountain_mirror, 1, true)
	_finale_panel.close_button.hide()


func _show_pending_finale_choice() -> void:
	if _mountain_entry_transitioning or (_road_intro != null and not _queen_offering_ready): return
	_refresh_finale_choices()
	if _finale_overlay == null or not BuildState.is_mountain_ascent(): return
	if BuildState.phase7.mountain.active_encounter != "finale" or BuildState.run_phase != BuildState.RunPhase.PLANNING: return
	var entry: Dictionary = BuildState.phase7.mountain.checkpoints.finale
	if entry.selected_offerings.size() < entry.round:
		if FINALE_OFFERINGS.MIRROR in entry.locked_offers and shared_drawers != null:
			shared_drawers.show()
			shared_drawers.modulate.a = 1.0
			shared_drawers.process_mode = Node.PROCESS_MODE_INHERIT
		_finale_overlay.move_to_front()
		UI_MOTION.show(_finale_overlay)


func _on_finale_choice_requested(offering_id: String, mirror_instance_id: String) -> void:
	if _playback_active or _fight_start_pending or not _finale_overlay.visible: return
	if BuildState.choose_mountain_offering(offering_id, mirror_instance_id,
			BuildState.phase7.revision, BuildState.next_adventure_action_id()):
		if offering_id == FINALE_OFFERINGS.MIRROR:
			_finale_panel._return_mirror_item()
		if not instant_playback and BuildState.phase7.mountain.checkpoints.finale.round == 1:
			if _road_intro == null: _stage_road_intro("finale")
			encounter_interface_hidden.emit()
			_queen_offering_ready = false
			UI_MOTION.hide(_finale_overlay, _road_intro.play_queen_reveal)
		elif _road_intro != null and _queen_offering_ready:
			encounter_interface_hidden.emit()
			_queen_offering_ready = false
			UI_MOTION.hide(_finale_overlay, _road_intro.resume_after_offering)
		else:
			UI_MOTION.hide(_finale_overlay)
		_reset_enemy_hud()
	else:
		_refresh_finale_choices()


func _on_mountain_abandon_requested() -> void:
	if _playback_active or _fight_start_pending or _mountain_victory_handoff or not UI_MOTION.target_open(_mountain_overlay): return
	if not BuildState.can_abandon_mountain_ascent() or get_node_or_null("AbandonMountainConfirmation") != null: return
	var revision: int = BuildState.phase7.revision
	var action_id: String = BuildState.next_adventure_action_id()
	var cost: int = BuildState.mountain_abandonment_cost()
	if cost == 0:
		if BuildState.abandon_mountain_ascent(revision, action_id):
			UI_MOTION.hide(_mountain_overlay, func(): town_pressed.emit())
		else: _mountain_map.report_error("Could not leave the ascent. Try again.")
		return
	var dialog := preload("res://scripts/ui/compact_confirmation.gd").new()
	dialog.name = "AbandonMountainConfirmation"
	dialog.title = "Return to town?"
	dialog.dialog_text = "Your ascent will reset."
	if cost == 1:
		dialog.dialog_text += " Returning costs 1 life."
		if BuildState.phase7.lives == 1: dialog.dialog_text += " This is your final life. Your Adventure will end."
	else:
		dialog.dialog_text += " There is no additional life cost."
	dialog.ok_button_text = "Return to town"
	dialog.cancel_button_text = "Cancel"
	dialog.confirmed.connect(func():
		dialog.queue_free()
		if not BuildState.abandon_mountain_ascent(revision, action_id):
			_mountain_map.report_error("Could not leave the ascent. Try again.")
			return
		UI_MOTION.hide(_mountain_overlay, func():
			if _is_failed_adventure(): _show_run_summary()
			else: town_pressed.emit())
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_compact()


func _mountain_has_next_round() -> bool:
	var encounter: String = BuildState.phase7.mountain.active_encounter
	return BuildState.phase7.expedition.round < BuildState.MOUNTAIN.ROUNDS.get(encounter, 1)


func _add_full_screen_result_backdrop(texture: Texture2D, shade: Color) -> void:
	var backdrop := TextureRect.new()
	backdrop.name = "FullScreenResultBackdrop"
	backdrop.texture = texture
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_overlay.add_child(backdrop)
	_victory_overlay.move_child(backdrop, 0)
	_victory_overlay.z_index = 40
	_victory_overlay.get_node("VictoryClickBlocker").color = shade


func _confirm_c30_restart() -> void:
	if has_node("C30RestartConfirmation"): return
	var dialog := preload("res://scripts/ui/compact_confirmation.gd").new()
	dialog.name = "C30RestartConfirmation"
	dialog.title = "Start new Adventure?"
	dialog.dialog_text = "Leave this completed Adventure and start a new one?"
	dialog.ok_button_text = "Start new Adventure"
	add_child(dialog)
	dialog.confirmed.connect(func():
		if BuildState.phase7.c30_completion.get("stage", "") == "summary":
			adventure_restart_pressed.emit()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_compact()


func _show_c30_summary() -> void:
	if _victory_overlay.has_node("FullScreenResultBackdrop"): return
	UI_MOTION.settle_visibility(_reward_choice_overlay, false)
	_add_full_screen_result_backdrop(preload("res://assets/backgrounds/Ponesville.jpg"), Color(0.04, 0.025, 0.02, 0.75))
	for control in [_fight_button_row, _victory_reward_row, _continue_button, _outcome_retry_button, _outcome_message_label]:
		control.hide()
	_set_combat_editing_locked(true)
	_victory_title_label.text = "Contract XXX Complete"
	_victory_title_label.add_theme_font_size_override("font_size", 36)
	_victory_recap_label.add_theme_font_size_override("font_size", 24)
	var final_build: Dictionary = BuildState.phase7.c30_completion.final_build
	var roles := " · ".join(PackedStringArray(final_build.specializations))
	var conquest: Dictionary = BuildState.phase7.first_conquest
	var dragon := "The White Dragon remains undefeated."
	if not conquest.is_empty(): dragon = "White Dragon conquered at Contract %d." % conquest.contract_level
	var lives: int = BuildState.phase7.lives
	var lives_remaining := "%d %s remaining" % [lives, "life" if lives == 1 else "lives"]
	_victory_recap_label.text = "Adventure Complete\n\nThe last contract is fulfilled. Ponesville can rest.\n\n%s\n%d contracts completed   ·   %s\n%s" % [
		roles, BuildState.completed_contract_count, lives_remaining, dragon]
	_outcome_title_button.text = "Return to title"
	_outcome_title_button.disabled = false
	_outcome_title_button.show()
	_outcome_restart_button.text = "Start new Adventure"
	_outcome_restart_button.disabled = false
	_outcome_restart_button.show()
	_position_victory_center_over_combat_window()
	UI_MOTION.show(_victory_overlay)
	_outcome_title_button.grab_focus()
	AudioManager.play_menu_intro_audio()


func _show_mountain_conquest() -> void:
	if _victory_overlay.has_node("FullScreenResultBackdrop"): return
	if not BuildState.ensure_peak_victory_result():
		_status_label.text = "Could not prepare the conquest result. Save and resume to retry."
		_status_label.show()
		return
	AudioManager.play_peak_victory_ambience()
	if BuildState.peak_reward_pending():
		_show_peak_reward()
		return
	var backdrop := null if _dragon_death_played else _road_background_texture("finale")
	_add_full_screen_result_backdrop(backdrop, Color(0.01, 0.025, 0.05, 0.68))
	for control in [_mountain_round_panel, _fight_button_row, _outcome_retry_button,
		_outcome_restart_button, _outcome_title_button, _victory_reward_row, _outcome_message_label]:
		control.hide()
	_victory_title_label.text = "Peak Deeps Conquered"
	_victory_title_label.add_theme_font_size_override("font_size", 36)
	_victory_recap_label.add_theme_font_size_override("font_size", 24)
	var totals: Dictionary = BuildState.run_recap_totals
	_victory_recap_label.text = "\n".join([
		"The mountain has fallen silent, but your story continues.", "",
		"Contracts Completed: %d" % BuildState.completed_contract_count,
		"Monsters Slain: %d" % totals.slain,
		"Peak DPS: %.1f" % BuildState.highest_run_dps,
		"Biggest Hit: %.1f" % totals.biggest_hit,
		"Legendaries Collected: %d" % totals.legendaries,
		"Shop Rerolls: %d" % totals.rerolls,
		"Items Imbued: %d" % totals.imbued,
		"Items Sacrificed: %d" % totals.sacrificed, "",
		"More adventure awaits you back in Ponesville.",
	])
	_continue_button.text = "Continue"
	_retire_peak_button.show()
	_continue_button.tooltip_text = ""
	_continue_button.disabled = false
	_continue_button.show()
	if _continue_button.has_focus(): _continue_button.release_focus()
	_position_victory_center_over_combat_window()
	UI_MOTION.show(_victory_overlay)


func _show_peak_reward() -> void:
	if _reward_choice_overlay.visible: return
	var options: HBoxContainer = _reward_choice_overlay.options_container()
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()
	for gear: GearItem in BuildState.peak_reward_choices():
		options.add_child(_make_reward_choice_button(gear))
	_reward_choice_overlay.set_skip_available(false)
	var backpack_full := not BuildState.can_add_inventory_item()
	_set_reward_choice_status("Backpack full. Make room for your Legendary." if backpack_full else "", backpack_full)
	UI_MOTION.show(_reward_choice_overlay)


func _retire_after_peak() -> void:
	if not BuildState.peak_victory_pending() or BuildState.peak_reward_pending(): return
	if BuildState.advance_mountain_round(BuildState.phase7.revision, BuildState.next_adventure_action_id()):
		main_menu_pressed.emit()


func _show_mountain_result(won: bool, recap: String) -> void:
	if won and BuildState.peak_victory_pending():
		_show_mountain_conquest()
		return
	_set_result_button_layer_active(true)
	for control in [_status_label, _outcome_title_label, _recap_label, _retry_button,
		_restart_adventure_button, _victory_reward_row, _outcome_message_label,
		_outcome_restart_button, _outcome_title_button]:
		control.hide()
	_victory_recap_label.remove_theme_font_size_override("font_size")
	var encounter: String = BuildState.phase7.mountain.active_encounter
	var round_count: int = BuildState.MOUNTAIN.ROUNDS.get(encounter, 1)
	var round_number: int = BuildState.phase7.expedition.round
	var next_round := won and _mountain_has_next_round()
	var reveal_pending := not _pending_phase_reveal().is_empty()
	var show_round := round_count > 1 and (not ROAD_ENCOUNTER_INTRO.PHASE_REVEALS.has(encounter) or round_number > 1)
	_victory_recap_label.text = "Round %d of %d\n%s" % [round_number, round_count, recap] if show_round else recap
	var title_color := CardStyle.ACCENT_COLOR if won else OUTCOME_LOSS_COLOR
	_victory_title_label.text = "VICTORY!" if won else "DEFEATED"
	if next_round and not reveal_pending: _victory_title_label.text = "ROUND %d WON" % round_number
	_victory_title_label.add_theme_color_override("font_color", title_color)
	_victory_top_rule.color = title_color
	_continue_button.text = "Prepare round %d" % (round_number + 1) if next_round and not reveal_pending else "Continue"
	if won and encounter == "finale" and not next_round: _continue_button.text = "Return to town"
	_continue_button.tooltip_text = ""
	_continue_button.visible = won
	_continue_button.disabled = false
	_outcome_retry_button.visible = not won
	_outcome_retry_button.disabled = false
	_position_victory_center_over_combat_window()
	_prepare_victory_reveal_animation()
	UI_MOTION.show(_victory_overlay)
	_play_victory_reveal_animation()


func _show_story_overlay() -> void:
	UI_MOTION.show(_story_overlay)


func _on_intro_story_proceed_pressed() -> void:
	UI_MOTION.hide(_story_overlay)
	AudioManager.transition_to_tavern_intro_ambience()
	_show_map_overlay(false)


func _on_tavern_proceed_pressed() -> void:
	if not BuildState.is_test_mode and BuildState.current_encounter_index == 0:
		_on_tavern_arrival_proceed()
		return
	if BuildState.choose_current_tavern_encounter():
		_map_overlay.clear_tavern_preview()
		_map_overlay.close()
		_status_label.visible = false
		_recap_label.visible = false
		_reset_enemy_hud()
		var encounter := BuildState.current_encounter()
		if encounter != null:
			_status_label.text = FLOW_TEXT.selected_encounter_status(encounter.monster.display_name)


func _on_contract_map_pressed() -> void:
	if BuildState.accept_contract_offer():
		_map_overlay.close()
		_contract_overlay.show_contract_choice()


func _on_contract_route_node_pressed(node: ContractRouteNode) -> void:
	if node == null:
		return
	if BuildState.choose_contract_route_node(node):
		var audio_biome := _contract_audio_biome_for_node(node)
		if audio_biome != "":
			AudioManager.transition_to_contract_biome_ambience(audio_biome)
		else:
			AudioManager.transition_to_contract_ambience()
		_status_label.visible = false
		_recap_label.visible = false
		_contract_route_player_entered = false
		_reset_enemy_hud()
		_combat_stage.begin_preparation_warmup()
		_preparation_warmup_finished = false
		set_process(not instant_playback)
		_map_overlay.close(func():
			if _combat_stage != null and _should_use_contract_traversal_animation() and not _contract_route_player_entered:
				_contract_route_player_entered = true
				var run_in_sec: float = _combat_stage.play_player_run_in(not instant_playback)
				if run_in_sec > 0.0: AudioManager.play_footsteps_sfx(run_in_sec))
		_status_label.text = FLOW_TEXT.selected_route_status(node.display_name)
	else:
		_map_overlay.report_route_error("Could not enter the encounter. Try Fight again. " + SaveSystem.last_error)



func _on_contract_back_requested() -> void:
	if BuildState.return_to_contract_offer():
		_contract_route_player_entered = false
		_map_overlay.close()
		_status_label.visible = false
		_recap_label.visible = false
		_reset_enemy_hud()
		if BuildState.pending_contract_offers.size() > 1:
			_contract_overlay.show_offer_choice()
		else:
			_show_contract_offer_overlay()



## The real commit point: contract_overlay.gd's PITCH step hands off here
## rather than mutating BuildState itself. On failure the overlay correctly
## stays on PITCH, since only a success path hides it.
func _on_contract_accept_requested(contract_id: String = "") -> void:
	if BuildState.accept_contract_offer(contract_id):
		_contract_route_player_entered = false
		UI_MOTION.hide(_contract_overlay)
		if _is_awaiting_contract_choice():
			_contract_overlay.show_contract_choice()
		else:
			_status_label.visible = false
			_recap_label.visible = false
			_reset_enemy_hud()
			_show_map_overlay(false)


## contract_overlay.gd's VYRA_DETAIL step: the contract is accepted, so hand
## the player to the (unchanged) interactive route schematic.
func _on_contract_route_requested() -> void:
	_contract_route_player_entered = false
	UI_MOTION.hide(_contract_overlay)
	_status_label.visible = false
	_recap_label.visible = false
	_reset_enemy_hud()
	_status_label.text = FLOW_TEXT.contract_accepted_status(_contract_overlay.CONTRACT_VYRA_NAME)
	_show_map_overlay(false)


func _show_shop_overlay() -> void:
	if _map_overlay != null:
		_map_overlay.close()
	_status_label.visible = false
	_recap_label.visible = false
	_retry_button.visible = false
	_outcome_title_label.visible = false
	_restart_adventure_button.visible = false
	_shop_overlay.refresh()
	UI_MOTION.show(_shop_overlay)
	# The shop owns the combat window in this state; _refresh_enemy_hud()
	# keeps the HUD hidden while the overlay is visible.
	_refresh_enemy_hud()


func _show_reward_choice_overlay() -> void:
	_reward_choice_overlay.set_skip_available(true)
	_cancel_reward_upgrade_effects()
	AudioManager.cancel_magic_find_sfx()
	if _map_overlay != null:
		_map_overlay.close()
	_status_label.visible = false
	_recap_label.visible = false
	_retry_button.visible = false
	_restart_adventure_button.visible = false
	var options_container: HBoxContainer = _reward_choice_overlay.options_container()
	for child in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()
	_set_reward_choice_status("")
	_reward_choice_reveal_generation += 1
	_reward_choice_reveal_active = false
	_reward_choice_reveal_buttons.clear()
	for gear in BuildState.visible_pending_reward_choices():
		var placeholder := _make_reward_choice_placeholder()
		options_container.add_child(placeholder)
		_reward_choice_reveal_buttons.append(placeholder)
	UI_MOTION.show(_reward_choice_overlay)
	_fit_reward_inventory_layout()
	if DisplayServer.get_name() == "headless":
		_finish_reward_choice_reveal()
	else:
		_play_reward_choice_reveal(_reward_choice_reveal_generation)
	# Same overlay-owns-the-window rule as _show_shop_overlay().
	_refresh_enemy_hud()


func _make_reward_choice_placeholder() -> Button:
	var item_box := GearCompareButton.new()
	item_box.custom_minimum_size = Vector2(88, 88)
	item_box.disabled = true
	item_box.focus_mode = Control.FOCUS_NONE
	item_box.modulate.a = 0.62
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		item_box.add_theme_stylebox_override(state, CardStyle.make_gear_item_stylebox(null, false, state))
	return item_box


func _make_reward_choice_button(gear: GearItem) -> Button:
	var item_box := GearCompareButton.new()
	item_box.custom_minimum_size = Vector2(88, 88)
	_populate_reward_choice_button(item_box, gear)
	return item_box


func _populate_reward_choice_button(item_box: Button, gear: GearItem) -> void:
	for child in item_box.get_children():
		child.queue_free()
	item_box.tooltip_text = _reward_choice_text(gear)
	item_box.tooltip_builder = func(): return CardStyle.build_gear_tooltip(self, gear, _reward_choice_text(gear))
	item_box.set_meta("reward_choice_gear", gear)
	if not bool(item_box.get_meta("reward_choice_configured", false)):
		item_box.pressed.connect(_on_reward_choice_pressed.bind(gear, item_box))
		item_box.set_meta("reward_choice_configured", true)
	CardStyle.style_shop_item_box(item_box, gear)
	CardStyle.add_shop_slot_bevel(item_box)
	CardStyle.build_gear_box_content(item_box, gear)
	var art := item_box.get_node("Icon") as TextureRect
	art.offset_left = 12
	art.offset_top = 12
	art.offset_right = -12
	art.offset_bottom = -12


func _play_reward_choice_reveal(generation: int) -> void:
	_reward_choice_reveal_active = true
	_set_reward_choice_status("")
	await get_tree().create_timer(REWARD_CHOICE_INITIAL_REVEAL_DELAY_SEC).timeout
	if generation != _reward_choice_reveal_generation or not _reward_choice_reveal_active:
		return
	for i in BuildState.visible_pending_reward_choices().size():
		if generation != _reward_choice_reveal_generation or not _reward_choice_reveal_active:
			return
		if i >= _reward_choice_reveal_buttons.size():
			break
		var button := _reward_choice_reveal_buttons[i]
		var gear := BuildState.visible_pending_reward_choices()[i]
		_reveal_reward_choice_button(button, gear)
		await get_tree().create_timer(0.18).timeout
		var steps := _reward_reveal_tier_steps(gear)
		for step_index in range(1, steps.size()):
			if generation != _reward_choice_reveal_generation or not _reward_choice_reveal_active:
				return
			_apply_reward_choice_visual_tier(button, gear, int(steps[step_index]))
			_play_reward_choice_upgrade(button, int(steps[step_index]))
			await get_tree().create_timer(0.42).timeout
		await get_tree().create_timer(0.12).timeout
	if generation == _reward_choice_reveal_generation:
		_complete_reward_choice_reveal()


func _finish_reward_choice_reveal() -> void:
	_cancel_reward_upgrade_effects()
	AudioManager.cancel_magic_find_sfx()
	_reward_choice_reveal_generation += 1
	for i in BuildState.visible_pending_reward_choices().size():
		if i >= _reward_choice_reveal_buttons.size():
			break
		_reveal_reward_choice_button(_reward_choice_reveal_buttons[i], BuildState.visible_pending_reward_choices()[i], true)
	_complete_reward_choice_reveal()


func _complete_reward_choice_reveal() -> void:
	_reward_choice_reveal_active = false
	var pending_tutorial := not BuildState.is_test_mode and not BuildState.is_contract_fight_active() and BuildState.has_pending_reward_choice()
	var backpack_full := pending_tutorial and not BuildState.can_add_inventory_item()
	_set_reward_choice_status("Backpack full. Make room and choose the item,\nor use Skip Reward to decline it." if backpack_full else "", backpack_full)
	for button in _reward_choice_reveal_buttons:
		if button != null:
			button.disabled = false
			button.focus_mode = Control.FOCUS_ALL
			button.modulate.a = 1.0


func _reveal_reward_choice_button(button: Button, gear: GearItem, final_visual: bool = false) -> void:
	if button == null or gear == null:
		return
	_populate_reward_choice_button(button, gear)
	button.disabled = true
	button.focus_mode = Control.FOCUS_NONE
	button.modulate.a = 1.0
	var steps := _reward_reveal_tier_steps(gear)
	var display_tier := gear.tier if final_visual else int(steps[0])
	_apply_reward_choice_visual_tier(button, gear, display_tier)
	if not final_visual:
		button.scale = Vector2(0.88, 0.88)
		var tween := create_tween()
		tween.tween_property(button, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _reward_reveal_tier_steps(gear: GearItem) -> Array[int]:
	var steps: Array[int] = []
	if gear != null:
		for tier in gear.reward_tier_steps:
			steps.append(int(tier))
	if steps.is_empty() and gear != null:
		steps.append(gear.tier)
	return steps


func _apply_reward_choice_visual_tier(button: Button, gear: GearItem, tier: int) -> void:
	var display_gear := GearItem.new()
	display_gear.id = gear.id
	display_gear.slot = gear.slot
	display_gear.tier = tier
	display_gear.item_family = gear.item_family
	display_gear.class_family = gear.class_family
	display_gear.source_kind = gear.source_kind
	display_gear.is_unidentified = gear.is_unidentified and tier == GearItem.Tier.CHAOS
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, CardStyle.make_gear_item_stylebox(display_gear, false, state))
	var icon := button.get_node_or_null("Icon") as TextureRect
	if icon != null:
		icon.texture = GearIcons.icon_for(display_gear)


func _play_reward_choice_upgrade(button: Button, tier: int) -> void:
	_reward_upgrade_effects.append(preload("res://scripts/ui/gear_upgrade_effect.gd").play(button, tier))


func _cancel_reward_upgrade_effects() -> void:
	for effect in _reward_upgrade_effects:
		if is_instance_valid(effect): effect.cancel()
	_reward_upgrade_effects.clear()


## Reward item details and the current choice/capacity hint share one card.
## Button.tooltip_text also retains this plain-text accessibility fallback.
func _reward_choice_text(gear: GearItem) -> String:
	var lines := CardStyle.gear_tooltip_lines(gear)
	var reason: String = preload("res://scripts/ui/gear_action_feedback.gd").legendary_reason(BuildState, gear)
	var current := _current_reward_choice(gear)
	if reason != "":
		lines.append(reason)
	elif current != null and not BuildState.can_add_inventory_item() and not BuildState.can_choose_pending_reward_gear(current):
		lines.append("Inventory full -- make space before choosing.")
	else:
		lines.append("Click to choose.")
	return "\n".join(lines)


func _current_reward_choice(gear: GearItem) -> GearItem:
	if gear == null: return null
	# Adventure transactions can replace the resources while the cards stay open.
	for current in BuildState.visible_pending_reward_choices():
		if current == gear or (not gear.instance_id.is_empty() and current.instance_id == gear.instance_id):
			return current
	return null


func _set_reward_choice_status(message: String, capacity_warning: bool = false) -> void:
	_reward_choice_capacity_warning = capacity_warning
	_reward_choice_overlay.set_status_text(message)


func _claim_reward_tooltip() -> String:
	if BuildState.can_claim_current_reward() or BuildState.has_claimed_current_reward():
		return ""
	return "Inventory full -- make space before claiming this reward."


func _on_build_state_changed() -> void:
	# A committed departure publishes Town state before GameRoot crossfades.
	# Keep the outgoing contract presentation intact until it is freed.
	if not BuildState.is_test_mode and BuildState.can_visit_town(): return
	if _shop_overlay != null and _shop_overlay.visible:
		_shop_overlay.refresh()
	if is_instance_valid(_reward_choice_overlay) and _reward_choice_overlay.visible:
		if _reward_choice_capacity_warning and BuildState.can_add_inventory_item():
			_set_reward_choice_status("")
		for button in _reward_choice_overlay.options_container().get_children():
			if button.has_meta("reward_choice_gear"):
				button.tooltip_text = _reward_choice_text(button.get_meta("reward_choice_gear"))
	_update_header_status()
	if _playback_active:
		return
	_refresh_enemy_hud()
	_update_combat_background()


func _on_run_state_changed() -> void:
	if is_instance_valid(_gear_panel): _gear_panel.refresh_potion_belt.call_deferred()
	if not BuildState.is_test_mode and BuildState.can_visit_town(): return
	if _mountain_map != null and _mountain_overlay.visible and BuildState.is_mountain_ascent():
		if not _mountain_entry_transitioning: _refresh_mountain_map()
	elif _map_overlay != null:
		_map_overlay.refresh()
	_update_header_status()
	if _playback_active:
		return
	_refresh_enemy_hud()
	_update_combat_background()




func _build_confirm_dialog() -> void:
	_confirm_dialog = preload("res://scripts/ui/compact_confirmation.gd").new()
	_confirm_dialog.title = "Abandon Run"
	_confirm_dialog.dialog_text = "Are you sure you want to abandon this run? Any saved progress will be deleted."
	if BuildState.is_test_mode:
		_confirm_dialog.dialog_text = "End this Test Mode session? Adventure and Practice saves will be preserved."
	_confirm_dialog.confirmed.connect(_on_abandon_confirmed)
	add_child(_confirm_dialog)


func _on_abandon_confirmed() -> void:
	if BuildState.has_c30_completion(): return
	if not SaveSystem.delete_save():
		_status_label.text = "Could not abandon run. " + SaveSystem.last_error
		return
	main_menu_pressed.emit()


func _on_save_and_quit_pressed() -> void:
	if process_mode == Node.PROCESS_MODE_DISABLED: return
	if BuildState.has_c30_completion():
		if BuildState.phase7.c30_completion.stage == "summary": save_and_quit_pressed.emit()
		return
	if _outcome_title_button.visible and not _is_failed_adventure(): return
	if _is_failed_adventure(): return
	if not SaveSystem.suspend_run(BuildState):
		var message := "Could not save Adventure. " + SaveSystem.last_error
		if _mountain_overlay != null and _mountain_overlay.visible:
			_mountain_map.report_error(message)
		elif BuildState.is_mountain_ascent() and _victory_overlay.visible:
			_victory_recap_label.text = message
		else:
			_status_label.text = message
			_status_label.show()
		return
	save_and_quit_pressed.emit()


func _on_failed_adventure_exit_pressed() -> void:
	if process_mode == Node.PROCESS_MODE_DISABLED or not _is_failed_adventure(): return
	# This signal requests the root's guarded Title transition. No snapshot is
	# created for an ended Adventure, even if the writer would fail.
	save_and_quit_pressed.emit()


func _on_playback_gold_stolen(amount: int) -> void:
	# Ranked Adventure credits the complete theft total in the result commit.
	if BuildState.is_test_mode: return


## Give the click a rendered acknowledgement before the in-memory transaction.
## The transaction remains synchronous and precedes every playback event.
func _on_fight_requested() -> void:
	if _road_intro != null: return
	if _fight_start_pending or _playback_active or not BuildState.can_start_current_fight(): return
	if _fight_map_is_visible(): return
	_fight_start_pending = true
	_update_header_status()
	_set_combat_editing_locked(true)
	_enemy_panel.fight_button().disabled = true
	# Keep the centered action row stationary while Fight is disabled.
	var shield := UI_MOTION.InputShield.new()
	shield.name = "FightStartInputShield"
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	shield.z_index = 4090
	add_child(shield)
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
	await get_tree().process_frame
	_on_fight_pressed()
	_fight_start_pending = false
	shield.queue_free()
	if not _playback_active:
		_set_combat_editing_locked(false)
		_enemy_panel._update_fight_button()
	_update_header_status()
	_gear_panel.refresh_potion_belt.call_deferred()


func _on_fight_pressed() -> void:
	if _road_intro != null: return
	if _playback_active or _fight_map_is_visible(): return
	if _tavern_arrival != null and _tavern_arrival.visible: return
	if not BuildState.can_start_current_fight(): return
	if BuildState.is_test_mode and not BuildState.start_fight(): return
	if _map_overlay != null:
		_map_overlay.close()
	var monster: Monster = _enemy_panel.monster()
	var potions: Array = [] if BuildState.is_test_mode else BuildState.applied_fight_potions.duplicate(true)
	var mountain := BuildState.is_mountain_ascent()
	var context: Dictionary = BuildState.mountain_round_context() if mountain else {}
	var result: CombatResolver.CombatResult
	if mountain:
		if monster.id == HARPEE:
			_playback_harpee_rotation = BuildResolver.resolve_rotation(BuildState.rotation, BuildState.unlocked_skills())
			_playback_harpee_cooldown_factor = BuildState.current_player_stats().cooldown_factor
		result = BuildState.resolve_mountain_round(context)
	else:
		var stats := BuildState.current_player_stats()
		var rotation := BuildResolver.resolve_rotation(BuildState.rotation, BuildState.unlocked_skills())
		_apply_shadow_export_fallback(rotation)
		var duration_ms: int = _enemy_panel.duration_ms()
		var seed_value := BuildState.current_combat_rng_seed()
		if potions.is_empty():
			result = CombatResolver.resolve(rotation, stats, monster, duration_ms, seed_value)
		else:
			result = CombatResolver.resolve_with_potions(rotation, stats, monster, duration_ms, seed_value, false, potions)
	if not result.is_valid:
		if BuildState.is_test_mode: BuildState.cancel_invalid_fight(result)
		_status_label.text = CombatResultFormatter.invalid_simulation_message(result)
		combat_log_ready.emit(result, monster)
		return
	_current_playback_slow = float(result.presentation_initial.get("slow", 0.0))
	_cathedral_playback_blessings = BuildState.cathedral_blessings.duplicate(true)
	_playback_active = not instant_playback and result.duration_ms > 0
	if BuildState.is_test_mode:
		BuildState.record_combat_stolen_gold(result.gold_stolen)
		BuildState.record_fight_result(result, monster)
		BuildState.finish_fight(result.is_win)
	else:
		var committed := BuildState.commit_mountain_round_result(result, result.mountain_signature, context.revision, context.action_id) if mountain else BuildState.commit_fight_result(result, monster, potions)
		if not committed:
			_playback_active = false
			_cathedral_playback_blessings = null
			_status_label.visible = true
			_status_label.text = "Could not record fight result. Try again. " + SaveSystem.last_error
			return
	if _playback_active:
		_playback_contract_traversal_active = _should_use_contract_traversal_animation()
		_contract_route_player_entered = false
		# The complete result and theft are committed before playback begins.
		_playback_active = true
		if _enemy_panel != null and _enemy_panel.has_method("show_presented_target"):
			_enemy_panel.show_presented_target(monster, result.nominal_duration_ms)
		_update_combat_stage_target(monster)
		_begin_playback(result, monster)
		return
	# Stored before finish_fight() so the run_state_changed refresh it emits
	# already renders the HUD's post-fight state, not a pre-fight flicker.
	_show_enemy_hud_post_fight(result, monster)
	if _combat_stage != null:
		_combat_stage.play_outcome_pose(result.is_win, false)
	_reveal_fight_outcome(result, monster)


func _apply_shadow_export_fallback(rotation: Array[Skill]) -> void:
	# Ranked content supplies its own intrinsic and talent augments. The old
	# guaranteed-Poison export fallback belongs only to legacy binary builds.
	if BuildState.ranked_build != null:
		return
	if not _has_selected_tree("tree.shadow"):
		return
	for skill in rotation:
		if skill == null:
			continue
		if skill.id == "skill.stab" or skill.id == "skill.heavy_slash":
			skill.poison_stacks_applied = max(skill.poison_stacks_applied, 1)


func _has_selected_tree(tree_id: String) -> bool:
	for tree in BuildState.selected_trees:
		if tree != null and tree.id == tree_id:
			return true
	return false


func _equipped_gear_has_id(gear_id: String) -> bool:
	for gear in BuildState.equipped_gear():
		if gear != null and gear.id == gear_id:
			return true
	return false


## The full post-fight presentation reveal -- everything that used to happen
## inline the moment a fight resolved: status line, log access, and the
## win/loss outcome UI (victory banner or outcome title + retry/restart +
## inline recap). Instant mode calls this synchronously from
## _on_fight_pressed(); playback calls it once from _on_playback_finished().
func _reveal_fight_outcome(result: CombatResolver.CombatResult, monster: Monster) -> void:
	combat_log_ready.emit(result, monster)
	var phase_reveal := _pending_phase_reveal()
	if not instant_playback and not phase_reveal.is_empty():
		_start_phase_reveal(phase_reveal)
		return
	_status_label.text = "Fight complete: %s" % ("WIN" if result.is_win else "LOSS")
	_status_label.visible = false
	if result.is_win:
		_outcome_title_label.visible = false
		_retry_button.visible = false
		_restart_adventure_button.visible = false
		_show_victory_banner(result, monster)
	else:
		_show_defeat_banner(result, monster)


## Starts the real-time visual playback of an already-resolved fight. Locks
## every outcome-revealing dashboard control, sets the pre-fight HUD state,
## and hands off to _playback_presenter for the actual timeline/animation
## mechanics -- it reports back exactly once via its `finished` signal (see
## _on_playback_finished() below).
func _begin_playback(result: CombatResolver.CombatResult, monster: Monster) -> void:
	_playback_active = true
	_dragon_hit_fade_started = false
	_reuse_playback_status_chips = false
	_playback_status_tooltips.clear()
	# The build is locked throughout playback. Resolve its tooltip values once
	# per attempt, rather than resolving the full build several times per frame.
	for icon in [HUD_POISON_ICON, HUD_SHRED_ICON, HUD_DECAY_ICON]:
		_playback_status_tooltips[icon.get_instance_id()] = _status_chip_tooltip(icon)
	_set_combat_editing_locked(true)
	_update_combat_stage_target(monster)
	# Lock out everything that would reveal or act on the outcome early. The
	# build panels are already locked (build_locked stays true through the
	# fight), and the enemy panel's FIGHT! button is already disabled because
	# can_start_current_fight() is false in the post-fight run state.
	_status_label.visible = false
	_recap_label.visible = false
	# Stays visible (P2:R7 playtest feedback: it shouldn't disappear mid-fight)
	# but disabled -- the log overlay already holds the new fight's full
	# result at this point (set synchronously before playback starts), so
	# leaving it clickable here would let the log spoil the outcome before
	# the animation finishes.
	_retry_button.visible = false
	_restart_adventure_button.visible = false
	_outcome_title_label.visible = false
	UI_MOTION.hide(_victory_overlay)
	_set_result_button_layer_active(false)
	_map_available = false
	# Pre-fight HUD state, driven directly (signal refreshes are suspended
	# while _playback_active).
	var initial: Dictionary = result.presentation_initial
	_set_enemy_hud_display(monster.display_name, float(monster.hp) - float(initial.get("opening_health_removed", 0.0)), monster.hp,
		int(initial.get("armor", monster.armor)), float(initial.get("poison_resistance", monster.poison_resistance)))
	if BuildState.is_mountain_ascent() and monster.id == HARPEE:
		var entry: Dictionary = BuildState.phase7.result.entry
		_playback_harpee_curses = entry.entry_signature.get("harpee_curses", {}).duplicate()
	elif monster.id == "finale":
		var entry: Dictionary = BuildState.phase7.result.entry
		_playback_finale_signature = initial.get("finale_signature", entry.entry_signature)
		_mountain_round_panel.present_finale(monster, entry, initial.get("finale_signature", entry.entry_signature),
			MOUNTAIN_ROUND_PANEL.Phase.PLAYING, _finale_song_sequence(entry), _finale_mirror_name(entry),
			0.0, 1, false)
	_potion_defense_restore.clear()
	var reductions := Vector2(result.potion_block, result.potion_absorb)
	if reductions == Vector2.ZERO:
		_refresh_enemy_effect_chips(monster)
	else:
		var adjusted := monster.duplicate() as Monster
		if reductions.x != 0.0: adjusted.block = result.defense_debuffs.starting_block
		if reductions.y != 0.0: adjusted.absorb = result.defense_debuffs.starting_absorb
		var first := adjusted
		if result.potion_duration_ms > 0:
			first = adjusted.duplicate() as Monster
			if reductions.x != 0.0: first.block = 0.0
			if reductions.y != 0.0: first.absorb = 0.0
			_potion_defense_restore = {"time_ms": result.potion_duration_ms, "enemy": adjusted, "reductions": reductions}
		_refresh_enemy_effect_chips(first, reductions)
	if result.crown_enabled:
		_set_finale_defense_chips(initial.get("finale_defenses", {}))
	_clear_hud_status_chips()
	COMBAT_STATUS_ICONS.add_timed_defense_chips(null, _add_hud_status_chip)
	_add_hud_status_chip("x%d" % int(initial.get("poison", 0)), UIColors.TEXT_POISON, HUD_POISON_ICON)
	_add_hud_status_chip("x%d" % int(initial.get("shred", 0)), UIColors.TEXT_WARNING, HUD_SHRED_ICON, _shred_status_tooltip())
	_add_hud_status_chip("x%d" % int(initial.get("decay", 0)), UIColors.TEXT_MAGIC, HUD_DECAY_ICON)
	_add_interrupt_status_chip(monster, 0)
	_reuse_playback_status_chips = true
	_enemy_hud.visible = true
	# Full window always plays on both a win and a loss (adjustment round 1,
	# 2026-07-19) -- a win used to truncate at the recorded kill moment; the
	# user wants the "overkill" feel of watching every remaining cast/tick
	# still land on the corpse. The HUD's HP bar clamps at 0 in the
	# presenter's own event handler so it never dips below dead or un-dies.
	var wyvern_visual := _equipped_gear_has_id("gear.legendary.wyvern_kriss")
	var bandit_visual := _combat_stage != null and _equipped_gear_has_id(_combat_stage.BANDIT_BLADE_ID)
	if FINALE_OFFERINGS.MIRROR in result.finale_offerings:
		var legendary: Dictionary = BuildState.current_player_stats().special_effects.get("legendary", {})
		wyvern_visual = legendary.get("wyvern", false)
		bandit_visual = legendary.get("bandit", false)
	_playback_presenter.start(
		result,
		monster,
		wyvern_visual,
		bandit_visual,
		not instant_playback and not _playback_contract_traversal_active,
		false,
		_current_playback_slow
	)
	# Session-persistent speed (adjustment round 2, 2026-07-19): initialize
	# from the last speed the player chose instead of always defaulting back
	# to 1x -- see _last_playback_speed's declaration.
	_set_playback_speed(_last_playback_speed, false)
	_dragon_finisher_cast = null
	if not instant_playback and BuildState.peak_victory_pending():
		_dragon_finisher_cast = _find_dragon_finisher(result)
		_playback_presenter.reserve_dragon_finisher(_dragon_finisher_cast)
	_playback_controls.visible = true
	_update_playback_time_label()
	_update_header_status()
	_playback_presenter.begin_visual_frames()
	set_process(true)
	if _skip_playback_on_fight:
		_skip_playback()


## Remembers the choice (_last_playback_speed, adjustment round 2,
## 2026-07-19) so the next fight's playback starts at this speed instead of
## always resetting to 1x -- called both from a real speed-button press and
## from _begin_playback() initializing a fresh playback from the remembered
## speed, so recording it here covers both without a second call site.
func _set_playback_speed(speed: float, clear_skip_mode: bool = true) -> void:
	_last_playback_speed = speed
	PLAYBACK_PREFERENCES.speed = speed
	if clear_skip_mode:
		_skip_playback_on_fight = false
	_playback_presenter.set_speed(speed)
	_playback_controls.set_active_speed(speed)
	if _skip_playback_on_fight and not clear_skip_mode:
		_playback_controls.set_skip_mode_active(true)


func _on_playback_skip_pressed() -> void:
	if _playback_active:
		_skip_playback()
		return
	_skip_playback_on_fight = true
	_playback_controls.set_skip_mode_active(true)


## Fires every remaining timeline event instantly -- the Skip button's
## action, and the path the playback-enabled headless checks drive.
func _skip_playback() -> void:
	if not _playback_active:
		return
	_playback_presenter.skip()


func _update_playback_time_label() -> void:
	if not _playback_active or _playback_presenter == null:
		return
	var elapsed_ms := _playback_presenter.elapsed_ms()
	var window_ms := _playback_presenter.window_ms()
	if _playback_controls != null:
		_playback_controls.set_time_text("%.1fs / %ss" % [elapsed_ms / 1000.0, LegendaryCatalog.number_text(window_ms / 1000.0)])
	_update_fight_timer_countdown(elapsed_ms, window_ms)


## The dashboard-level end of a playback (natural or skipped): unlocks the
## controls the playback froze, snaps the HUD to the exact resolved
## post-fight state, and runs the deferred outcome reveal.
## _playback_presenter's `finished` signal guarantees this fires exactly
## once per fight.
func _on_playback_finished(result: CombatResolver.CombatResult, monster: Monster, was_skipped: bool) -> void:
	_set_applied_potion_icons([])
	_cathedral_playback_blessings = null
	if shared_drawers != null: shared_drawers.refresh_blessings()
	_potion_defense_restore.clear()
	set_process(not instant_playback and not _preparation_warmup_finished)
	_reuse_playback_status_chips = false
	_playback_status_tooltips.clear()
	_update_playback_time_label()
	_playback_controls.visible = true
	# Exact final HUD state (bar value, chips, info line) from the stored
	# result -- the same rendering the instant path uses.
	_show_enemy_hud_post_fight(result, monster)
	var dragon_victory: bool = not instant_playback and _combat_stage != null and BuildState.is_mountain_ascent() \
		and BuildState.MOUNTAIN.is_final_victory(BuildState.phase7.result)
	if dragon_victory:
		await _play_dragon_victory_sequence()
	elif _combat_stage != null:
		var should_animate_outcome := not instant_playback and (not was_skipped or not result.is_win or not _pending_phase_reveal().is_empty())
		_combat_stage.play_outcome_pose(result.is_win, should_animate_outcome)
	# Brief pause so the last popup's float+fade finishes before the outcome
	# reveal pops in on top of it (adjustment round 1). Skip cuts the attack
	# timeline, but still preserves the authored victory/defeat pose beat so
	# the outcome does not feel like it appears on the same frame.
	if not instant_playback and not dragon_victory:
		var reveal_delay_sec := PLAYBACK_OUTCOME_REVEAL_DELAY_SEC
		if not result.is_win and _combat_stage != null and _combat_stage.has_method("player_defeat_animation_duration_sec"):
			reveal_delay_sec = maxf(reveal_delay_sec, _combat_stage.player_defeat_animation_duration_sec() + PLAYER_DEFEAT_POSE_HOLD_SEC)
		await get_tree().create_timer(reveal_delay_sec).timeout
	if result.is_win and _playback_contract_traversal_active and _combat_stage != null:
		var run_out_sec: float = _combat_stage.play_player_run_out(not instant_playback and not was_skipped)
		if run_out_sec > 0.0:
			AudioManager.play_footsteps_sfx(run_out_sec)
			await get_tree().create_timer(run_out_sec).timeout
	_playback_contract_traversal_active = false
	BuildState.clear_combat_stolen_gold()
	_playback_active = false
	_set_combat_editing_locked(false)
	_refresh_mountain_round_panel(monster)
	_reveal_fight_outcome(result, monster)
	if _enemy_panel != null and _enemy_panel.has_method("clear_presented_target"):
		_enemy_panel.clear_presented_target()
	_map_available = true
	_update_header_status()


func _play_dragon_victory_sequence() -> void:
	_dragon_victory_sequence = DRAGON_VICTORY_SEQUENCE.new()
	add_child(_dragon_victory_sequence)
	if not _dragon_hit_fade_started: _fade_dragon_fight_hud()
	await _dragon_victory_sequence.play(_combat_world, _combat_stage, _dragon_finisher_cast)
	_dragon_victory_sequence.queue_free()
	_dragon_victory_sequence = null
	_dragon_death_played = true
	encounter_interface_revealed.emit()


func _fade_dragon_fight_hud() -> void:
	_dragon_hit_fade_started = true
	_playback_controls.hide()
	encounter_interface_hidden.emit()
	var fade := UI_MOTION.tween(self).set_parallel()
	fade.tween_property(_combat_content, "modulate:a", 0.0, UI_MOTION.CONTENT)
	fade.tween_property(_skill_cluster, "modulate:a", 0.0, UI_MOTION.CONTENT)


func _find_dragon_finisher(result: CombatResolver.CombatResult) -> CombatResolver.CastEvent:
	for index in range(result.cast_events.size() - 1, -1, -1):
		var cast: CombatResolver.CastEvent = result.cast_events[index]
		if cast.time_ms != result.duration_ms: break
		if cast.total_health_loss() > 0.0: return cast
	return null


func _on_continue_pressed() -> void:
	if _reward_continue_busy or _road_intro != null or _mountain_victory_handoff or _dragon_victory_sequence != null: return
	if BuildState.is_mountain_ascent():
		var continuing_from_peak: bool = BuildState.peak_victory_pending()
		var phase_reveal := _pending_phase_reveal()
		if not instant_playback and not phase_reveal.is_empty():
			_start_phase_reveal(phase_reveal)
			return
		var cleared_encounter: String = BuildState.phase7.mountain.active_encounter
		# Committing a clear removes the current encounter immediately. Hold
		# its presentation until the map has faded over the result.
		_mountain_victory_handoff = not _mountain_has_next_round() and not BuildState.MOUNTAIN.is_final_victory(BuildState.phase7.result)
		if not BuildState.advance_mountain_round(BuildState.phase7.revision, BuildState.next_adventure_action_id()):
			_mountain_victory_handoff = false
			_victory_recap_label.text = "Could not continue the ascent. Try again."
			return
		if _mountain_victory_handoff:
			_show_mountain_map_after_victory(cleared_encounter)
			return
		_set_result_button_layer_active(false)
		if not BuildState.is_mountain_ascent():
			if continuing_from_peak: peak_return_pressed.emit()
			else: town_pressed.emit()
			return
		if BuildState.run_phase == BuildState.RunPhase.PLANNING:
			_prepare_mountain_combat()
			UI_MOTION.hide(_victory_overlay)
		return
	if not BuildState.is_test_mode and BuildState.has_claimed_current_reward():
		if BuildState.has_pending_reward_choice(): _show_reward_choice_overlay()
		else: _advance_after_reward_or_shop()
		return
	var should_return_to_tavern_audio := _is_terminal_contract_reward_pending()
	var reward_gold := 0
	var reward_talent_points := 0
	var reward_gold_source_rect := Rect2()
	var reward_talent_source_rect := Rect2()
	var reward := BuildState.current_reward()
	if reward != null:
		reward_gold = BuildState.current_modified_reward_gold()
		reward_talent_points = reward.talent_points
		reward_gold_source_rect = _global_rect_for(_reward_gold_icon)
		reward_talent_source_rect = _global_rect_for(_reward_talent_icon)
	_reward_continue_busy = true
	var claimed := BuildState.claim_current_reward(true)
	if claimed:
		reward_gold = BuildState.committed_reward_gold
		if reward != null and not reward.fixed_gear_rewards.is_empty():
			_notify_gear_reward_received()
	if not claimed:
		_reward_continue_busy = false
		_status_label.visible = true
		_status_label.text = SaveSystem.last_error
		_pulse_inventory_blocked_control(_continue_button)
		_continue_button.tooltip_text = _claim_reward_tooltip()
		return
	UI_MOTION.hide(_victory_overlay)
	_set_result_button_layer_active(false)
	var pending_reward_deposits := [0]
	if reward_talent_points > 0:
		pending_reward_deposits[0] += 1
		_deposit_talent_reward_after_animation(reward_talent_source_rect, reward_talent_points, pending_reward_deposits)
	if reward_gold > 0:
		pending_reward_deposits[0] += 1
		_deposit_gold_reward_after_animation(reward_gold_source_rect, reward_gold, pending_reward_deposits)
	while pending_reward_deposits[0] > 0:
		await get_tree().process_frame
	_reward_continue_busy = false
	if claimed and BuildState.has_pending_reward_choice():
		_show_reward_choice_overlay()
		return
	# Skip the shop for the Hired Goon -> Contract Offer transition
	# (user-requested story pass): head straight into Ghit Gudd's Contract
	# Window instead. `and` short-circuits before open_shop_round() runs, so
	# it never mutates shop_round_pending/shop_offers for this one
	# transition -- the shop still opens normally everywhere else.
	if claimed and not BuildState.is_last_tavern_reward() and BuildState.open_shop_round():
		_status_label.text = FLOW_TEXT.STATUS_SHOP_DECISION
		_show_shop_overlay()
		return
	if should_return_to_tavern_audio:
		AudioManager.transition_to_tavern_ambience()
	_advance_after_reward_or_shop()


func _deposit_talent_reward_after_animation(source_rect: Rect2, amount: int, pending_reward_deposits: Array) -> void:
	var played := await _animate_claimed_reward_flight(source_rect, amount, "talent")
	if not played and _active_talents_panel != null:
		await _active_talents_panel.animate_talent_points_from_rect(source_rect, amount, true)
	# Talent points were committed atomically by claim_current_reward().
	pending_reward_deposits[0] -= 1


func _deposit_gold_reward_after_animation(source_rect: Rect2, amount: int, pending_reward_deposits: Array) -> void:
	var played := await _animate_claimed_reward_flight(source_rect, amount, "gold")
	if not played and _gear_panel != null:
		await _gear_panel.animate_gold_from_rect(source_rect, amount, true)
	# Adventure currency is already committed; the flight is presentation only.
	if BuildState.is_test_mode: BuildState.add_gold(amount)
	pending_reward_deposits[0] -= 1


func _claimed_reward_target_rect(kind: String) -> Rect2:
	var game := get_parent()
	if game == null: return Rect2()
	var presenter = game.get("_drawer_layer" if kind == "gold" else "_settings_menu_layer")
	var method := "gold_reward_target_rect" if kind == "gold" else "talent_reward_target_rect"
	return presenter.call(method) if is_instance_valid(presenter) and presenter.has_method(method) else Rect2()


func _animate_claimed_reward_flight(source_rect: Rect2, amount: int, kind: String) -> bool:
	if amount <= 0 or source_rect.size == Vector2.ZERO: return false
	await get_tree().process_frame
	var destination := _claimed_reward_target_rect(kind)
	if destination.size == Vector2.ZERO: return false
	# Screen-owned flight remains visible above shared drawers and navigation,
	# including when the former destination panels are hidden.
	var ghost := HBoxContainer.new()
	ghost.name = "GoldRewardFlight" if kind == "gold" else "TalentRewardFlight"
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.top_level = true
	ghost.z_as_relative = false
	ghost.z_index = REWARD_FLIGHT_Z_INDEX
	ghost.add_theme_constant_override("separation", 4)
	var icon := CardStyle.make_pixel_icon(UI_GOLD_ICON if kind == "gold" else CardStyle.talent_point_icon(), Vector2(22, 22))
	icon.name = "Icon"
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.add_child(icon)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = "+%dg" % amount if kind == "gold" else "x %d" % amount
	label.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	label.add_theme_color_override("font_outline_color", UIColors.TEXT_OUTLINE)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_font_size_override("font_size", 18)
	ghost.add_child(label)
	add_child(ghost)
	ghost.reset_size()
	# Scale around the flying icon, so its center lands on the real target.
	ghost.pivot_offset = Vector2(11, ghost.size.y * 0.5)
	var start := source_rect.get_center()
	var motion := func(t: float) -> void:
		if not is_instance_valid(ghost): return
		if icon.size.x > 0.0: ghost.pivot_offset = icon.position + icon.size * 0.5
		# Drawer motion/toggling and viewport changes can happen during a flight.
		var current := _claimed_reward_target_rect(kind)
		if current.size == Vector2.ZERO: current = destination
		ghost.set_meta("reward_target_rect", current)
		var finish := current.get_center()
		var middle := (start + finish) * 0.5 + Vector2(0, -REWARD_FLIGHT_ARC)
		ghost.global_position = start.lerp(middle, t).lerp(middle.lerp(finish, t), t) - ghost.pivot_offset
	ghost.set_meta("reward_source_rect", source_rect)
	motion.call(0.0)
	var tween := create_tween().set_parallel(true)
	ghost.set_meta("reward_flight_tween", tween)
	tween.tween_method(motion, 0.0, 1.0, REWARD_FLIGHT_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ghost, "scale", Vector2.ONE * 0.85, REWARD_FLIGHT_SEC).from(Vector2.ONE * 1.12)
	ghost.modulate.a = 0.88
	tween.tween_property(ghost, "modulate:a", 0.0, REWARD_FLIGHT_SEC * 0.42).set_delay(REWARD_FLIGHT_SEC * 0.58)
	await tween.finished
	ghost.queue_free()
	await get_tree().create_timer(0.22 if kind == "gold" else 0.10).timeout
	return true


func _global_rect_for(node: Control) -> Rect2:
	if node == null or not node.is_inside_tree():
		return Rect2()
	return node.get_global_rect()


func _on_shop_buy_pressed(offer: GearItem, source: Control = null) -> void:
	if not _shop_overlay.visible or _shop_overlay.is_busy():
		return
	if BuildState.buy_shop_offer(offer):
		_shop_overlay.set_status_text("")
		if _gear_panel != null:
			await _gear_panel.animate_gain_from_source(offer, source)
	elif not BuildState.can_store_shop_offer(offer):
		_pulse_inventory_blocked_control(source)
		_shop_overlay.set_status_text("Inventory full -- make space first.")
		return
	else:
		_shop_overlay.set_status_text("")
	_shop_overlay.refresh()


func _on_shop_reroll_pressed() -> void:
	if not _shop_overlay.visible or _shop_overlay.is_busy():
		return
	if not BuildState.can_reroll_shop_offers():
		_shop_overlay.refresh()
		_shop_overlay.set_status_text("Not enough gold.")
		_shop_overlay.pulse_reroll_blocked()
		return
	var reroll_cost := BuildState.shop_reroll_cost
	var reroll_target_rect: Rect2 = _shop_overlay.reroll_action_rect()
	var generation: int = _shop_overlay.begin_reroll()
	if _gear_panel != null:
		await _gear_panel.animate_gold_to_rect(reroll_target_rect, reroll_cost, true)
	if not is_instance_valid(_shop_overlay) or not _shop_overlay.is_reroll_current(generation):
		return
	if BuildState.reroll_shop_offers():
		_shop_overlay.refresh()
	else:
		_shop_overlay.refresh()
	_shop_overlay.end_reroll(generation)


func _on_shop_continue_pressed() -> void:
	_shop_overlay.skip_reveal()
	if not BuildState.close_shop_round():
		return
	UI_MOTION.hide(_shop_overlay)
	_set_result_button_layer_active(false)
	_status_label.visible = false
	_advance_after_reward_or_shop()


func _on_secondary_tree_pressed(tree: SubclassTree) -> void:
	if BuildState.choose_secondary_tree(tree):
		UI_MOTION.hide(_secondary_subclass_overlay)
		_status_label.visible = false
		_recap_label.visible = false
		_reset_enemy_hud()
		_status_label.text = "Second tree chosen: %s." % tree.display_name
		_show_initial_map_if_needed()


func _on_talent_secondary_tree_chosen(tree: SubclassTree) -> void:
	_status_label.visible = false
	_recap_label.visible = false
	_reset_enemy_hud()
	_status_label.text = "Second tree chosen: %s." % tree.display_name


func _on_reward_choice_pressed(gear: GearItem, source: Control = null) -> void:
	if _reward_continue_busy: return
	if BuildState.peak_reward_pending():
		var peak_source := source.get_global_rect() if is_instance_valid(source) else Rect2()
		if BuildState.claim_peak_reward(gear):
			_reward_continue_busy = true
			_notify_gear_reward_received()
			var awarded: GearItem = BuildState.inventory.back()
			if _gear_panel != null: await _gear_panel.animate_gain_from_rect(awarded, peak_source)
			UI_MOTION.hide(_reward_choice_overlay, func():
				_reward_continue_busy = false
				_show_mountain_conquest())
		else:
			var backpack_full := not BuildState.can_add_inventory_item()
			_set_reward_choice_status("Backpack full. Make room for your Legendary." if backpack_full else SaveSystem.last_error, backpack_full)
		return
	var source_rect := source.get_global_rect() if is_instance_valid(source) else Rect2()
	_set_reward_choice_status("")
	_reward_continue_busy = true
	for button in _reward_choice_reveal_buttons: button.disabled = true
	if source != null: source.modulate = Color(1.3,1.3,1.3)
	# Render immediate acknowledgement before the synchronous in-memory commit.
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
	var game := get_parent()
	if game != null and game.has_method("request_talent_exit") and game.get("_current_screen") != self:
		_reward_continue_busy = false
		return
	var commit_started := Time.get_ticks_usec()
	var should_return_to_tavern_audio := _is_terminal_contract_reward_pending()
	var current := _current_reward_choice(gear)
	var eligible := BuildState.can_choose_pending_reward_gear(current)
	if eligible and BuildState.choose_pending_reward_gear(current):
		set_meta("reward_choice_commit_us",Time.get_ticks_usec()-commit_started)
		_notify_gear_reward_received()
		_reward_continue_busy = true
		if _gear_panel != null:
			await _gear_panel.animate_gain_from_rect(current, source_rect)
		if game != null and game.has_method("request_talent_exit") and game.get("_current_screen") != self:
			_reward_continue_busy = false
			return
		_reward_continue_busy = false
		if BuildState.has_pending_reward_choice():
			_show_reward_choice_overlay()
			return
		UI_MOTION.hide(_reward_choice_overlay)
		if BuildState.open_shop_round():
			_status_label.text = FLOW_TEXT.STATUS_SHOP_DECISION
			_show_shop_overlay()
			return
		_status_label.visible = false
		if should_return_to_tavern_audio:
			AudioManager.transition_to_tavern_ambience()
		_advance_after_reward_or_shop()
	else:
		_reward_continue_busy = false
		_complete_reward_choice_reveal()
		if source != null: source.modulate = Color.WHITE
		_pulse_inventory_blocked_control(source)
		var reason: String = preload("res://scripts/ui/gear_action_feedback.gd").legendary_reason(BuildState, gear)
		var backpack_full := current != null and not eligible and reason.is_empty() and not BuildState.can_add_inventory_item()
		if backpack_full:
			_set_reward_choice_status("Inventory full -- make space before choosing.", true)
		elif eligible and not SaveSystem.last_error.is_empty():
			_set_reward_choice_status(SaveSystem.last_error)
		else:
			_set_reward_choice_status(reason if not reason.is_empty() else "Could not claim this reward. Try again.")


func _notify_gear_reward_received() -> void:
	var game = get_parent()
	if game == null: return
	var layer = game.get("_drawer_layer")
	if is_instance_valid(layer) and layer.has_method("notify_gear_reward"):
		layer.notify_gear_reward()


func _on_reward_choice_skip_pressed() -> void:
	if _reward_continue_busy: return
	if _reward_choice_reveal_active:
		_finish_reward_choice_reveal()
		return
	var should_return_to_tavern_audio := _is_terminal_contract_reward_pending()
	if not BuildState.skip_pending_reward_gear():
		_set_reward_choice_status(SaveSystem.last_error)
		return
	if BuildState.has_pending_reward_choice():
		_show_reward_choice_overlay()
		return
	UI_MOTION.hide(_reward_choice_overlay)
	if BuildState.open_shop_round():
		_status_label.text = FLOW_TEXT.STATUS_SHOP_DECISION
		_show_shop_overlay()
		return
	_status_label.visible = false
	if should_return_to_tavern_audio:
		AudioManager.transition_to_tavern_ambience()
	_advance_after_reward_or_shop()


func _contract_audio_biome_for_node(node: ContractRouteNode) -> String:
	if node != null and _has_biome_contract_audio(node.biome):
		return node.biome
	if BuildState.active_contract != null:
		if _has_biome_contract_audio(BuildState.active_contract.selected_biome):
			return BuildState.active_contract.selected_biome
	return ""


func _has_biome_contract_audio(biome: String) -> bool:
	return (
		AudioManager.BIOME_MUSIC_PATHS.has(biome)
		or biome in ["Forest", "Keep", "Ancient Keep", "Ruins"]
	)


func _is_terminal_contract_reward_pending() -> bool:
	return (
		BuildState.is_contract_fight_active()
		and BuildState.run_phase == BuildState.RunPhase.RESULT
		and BuildState.last_fight_won
		and BuildState.current_route_node != null
		and BuildState.current_route_node.next_nodes.is_empty()
	)


func _pulse_inventory_blocked_control(control: Control) -> void:
	if control == null or not control.is_inside_tree():
		return
	_last_inventory_blocked_source = control
	CardStyle.pulse_blocked_control(control, "inventory_blocked_pulse")


func _on_retry_pressed() -> void:
	var retry := BuildState.retry_mountain_round(BuildState.phase7.revision, BuildState.next_adventure_action_id()) if BuildState.is_mountain_ascent() else BuildState.retry_current_encounter()
	if retry:
		# The Rogue has already entered this room. Retry skips the route entrance.
		_contract_route_player_entered = _should_use_contract_traversal_animation()
		UI_MOTION.hide(_victory_overlay)
		_update_header_status()
		_set_result_button_layer_active(false)
		_outcome_title_label.visible = false
		_retry_button.visible = false
		_restart_adventure_button.visible = false
		_recap_label.visible = false
		if BuildState.is_mountain_ascent(): _prepare_mountain_combat()
		else: _reset_enemy_hud()
		_status_label.hide()

	elif not BuildState.is_test_mode and (BuildState.is_mountain_ascent() or BuildState.can_retry_current_encounter()):
		var message := "Could not save retry preparation. Select Retry encounter to retry. " + SaveSystem.last_error
		_status_label.text = message
		_status_label.visible = not _victory_overlay.visible
		_victory_recap_label.text = "Could not save retry preparation.\nSelect Retry encounter to retry."


func _advance_after_reward_or_shop() -> void:
	if BuildState.has_c30_completion():
		if BuildState.phase7.c30_completion.stage == "summary" or BuildState.finish_c30_rewards():
			_show_c30_summary()
		else:
			_victory_recap_label.text = "Could not complete the reward review. Select Continue to retry."
			_continue_button.text = "Continue"
			_continue_button.disabled = false
			_continue_button.show()
			UI_MOTION.show(_victory_overlay)
		return
	if not BuildState.is_test_mode and BuildState.run_phase == BuildState.RunPhase.RESULT and BuildState.last_fight_won and (BuildState.is_last_tavern_reward() or BuildState._is_terminal_contract_victory_pending()):
		if BuildState.complete_expedition_to_town():
			town_pressed.emit()
		else:
			_status_label.visible = false
			_victory_recap_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_victory_recap_label.text = "Could not save your return to town. Select Return to town to retry."
			_continue_button.text = "Return to town"
			UI_MOTION.show(_victory_overlay)
			_continue_button.disabled = false
			_set_result_button_layer_active(true)
		return
	# The finished fight is behind us -- drop its stored HUD result so the
	# HUD reads the next target (or hides in map/offer states).
	_contract_route_player_entered = false
	_reset_enemy_hud()
	var advanced := BuildState.continue_after_win()
	if not advanced and not BuildState.is_test_mode and BuildState.run_phase == BuildState.RunPhase.RESULT:
		_victory_recap_label.text = "Could not save progress. Select Continue to retry. " + SaveSystem.last_error
		_continue_button.text = "Continue"
		_victory_reward_row.visible = false
		_continue_button.disabled = false
		UI_MOTION.show(_victory_overlay)
		_set_result_button_layer_active(true)
		return
	if BuildState.run_phase == BuildState.RunPhase.CONTRACT_OFFER:
		if BuildState.is_test_mode:
			_show_contract_offer_overlay()
		else:
			_contract_offer_after_talents = true
			if _talent_overlay.visible: _talent_overlay.close_overlay()
			else: _show_talent_overlay()
	elif BuildState.run_phase == BuildState.RunPhase.CONTRACT_ROUTE:
		_status_label.text = FLOW_TEXT.NEXT_ROUTE_ON_MAP
		_show_map_overlay(false)
	elif advanced:
		_status_label.text = FLOW_TEXT.NEXT_TAVERN_OPPONENT_ON_MAP
		_show_map_overlay(false)
	else:
		_apply_outcome_presentation(BuildState.run_outcome)


func _seed_label_text() -> String:
	if BuildState.is_test_mode:
		return "Test Mode | Seed: %d" % BuildState.adventure_seed
	return "Seed: %d" % BuildState.adventure_seed


## Refreshes every status field in the top bar from BuildState. Called from
## every signal the dashboard already listens to (build_changed,
## run_state_changed, lock_changed) so no call site needs to remember to
## refresh the header on top of its own work (P2:R7:T3). Target and Gold
## were dropped from this readout in the P2:R7 playtest-feedback pass --
## both were redundant with the enemy panel's own "Target:" line and the
## Gear panel's stash readout.
func _update_header_status() -> void:
	if _flee_button != null:
		_flee_button.visible = true
		_flee_button.disabled = _fight_start_pending or _playback_active or not _can_flee_encounter()
	if _wallet_label != null:
		_wallet_label.text = "%d gold • %d/%d lives" % [BuildState.gold, BuildState.phase7.lives, BuildState.phase7.max_lives]
	# During a playback the run state has ALREADY advanced to the resolved
	# outcome (state mutates instantly; only presentation waits), so the
	# normal phase/next-action lookups would spoil the result mid-fight.
	# Freeze the header on "Fighting" until the reveal.
	if _playback_active:
		if _seed_label != null:
			_seed_label.text = _seed_label_text()
		if _phase_label != null:
			_phase_label.text = "Phase: Fighting"
		if _lock_label != null:
			_lock_label.text = "Build: %s" % _build_lock_text()
		if _next_action_label != null:
			_next_action_label.text = "Next: Watch the fight play out."
		return
	if _seed_label != null:
		_seed_label.text = _seed_label_text()
	if _phase_label != null:
		_phase_label.text = "Phase: %s" % _run_phase_text()
	if _lock_label != null:
		_lock_label.text = "Build: %s" % _build_lock_text()
	if _next_action_label != null:
		_next_action_label.text = "Next: %s" % _next_action_text()
	_update_combat_background()


func _update_combat_background() -> void:
	if _tavern_background == null or _tavern_background_tint == null or _mountain_victory_handoff:
		return
	var background_texture := _combat_background_texture()
	if background_texture == null and not BuildState.is_test_mode and BuildState.can_visit_town(): return
	_tavern_background.texture = background_texture
	_tavern_background.flip_h = BuildState.is_mountain_ascent() and BuildState.phase7.mountain.active_encounter == "mysterious_hermit"
	var show_background := background_texture != null
	_tavern_background.visible = show_background
	if _tavern_fireplace_overlay != null:
		_tavern_fireplace_overlay.visible = show_background and background_texture == TAVERN_BACKGROUND_TEXTURE
	if _contract_moon_bat_overlay != null:
		_contract_moon_bat_overlay.visible = show_background and background_texture == CONTRACT_BACKGROUND_TEXTURE
	_tavern_background_tint.visible = show_background


func _combat_background_texture() -> Texture2D:
	if BuildState.is_mountain_ascent():
		return _road_background_texture(BuildState.phase7.mountain.active_encounter)
	match BuildState.run_phase:
		BuildState.RunPhase.CONTRACT_ROUTE, BuildState.RunPhase.PLANNING, BuildState.RunPhase.FIGHTING, BuildState.RunPhase.RESULT, BuildState.RunPhase.RUN_ENDED:
			var biome_texture := _current_route_biome_background_texture()
			if biome_texture != null:
				return biome_texture
			return CONTRACT_BACKGROUND_TEXTURE if BuildState.active_contract != null else TAVERN_BACKGROUND_TEXTURE
	return null


const ROAD_BACKGROUNDS = preload("res://scripts/systems/mountain_encounter_catalog.gd").BACKGROUNDS


func _road_background_texture(encounter: String) -> Texture2D:
	return _cached_scenic_texture("res://assets/backgrounds/road/" + String(ROAD_BACKGROUNDS.get(encounter, "mountain_road.jpg")))


func _cached_scenic_texture(path: String) -> Texture2D:
	if _scenic_texture_cache.has(path): return _scenic_texture_cache[path]
	var texture := GameIcons.load_texture(path)
	if texture != null: _scenic_texture_cache[path] = texture
	return texture


func _current_route_biome_background_texture() -> Texture2D:
	if BuildState.active_contract == null:
		return null
	var biome := BuildState.active_contract.selected_biome
	if BuildState.current_route_node != null and BuildState.current_route_node.biome != "":
		biome = BuildState.current_route_node.biome
	return _biome_background_texture(biome)


func _biome_background_texture(biome: String) -> Texture2D:
	var resource_path := String(BIOME_BACKGROUND_TEXTURE_PATHS.get(biome, ""))
	if resource_path == "":
		return null
	return _cached_scenic_texture(resource_path)


## Pure BuildState -> label lookup for the current run phase, matching the
## priority order a player actually experiences: an open shop round or
## pending reward/subclass choice always takes precedence over the
## underlying RunPhase, since RunPhase itself doesn't change while those
## overlays are open (see BuildState.open_shop_round()/claim_current_reward()
## /choose_secondary_tree()).
func _run_phase_text() -> String:
	if BuildState.shop_round_pending:
		return FLOW_TEXT.PHASE_SHOP
	if BuildState.has_pending_reward_choice():
		return FLOW_TEXT.PHASE_REWARD_CHOICE
	match BuildState.run_phase:
		BuildState.RunPhase.PLANNING:
			if BuildState.is_mountain_ascent(): return "Mountain preparation"
			return FLOW_TEXT.PHASE_CONTRACT_ROUTE_PLANNING if BuildState.is_contract_fight_active() else FLOW_TEXT.PHASE_TAVERN_PLANNING
		BuildState.RunPhase.FIGHTING:
			return FLOW_TEXT.PHASE_FIGHTING
		BuildState.RunPhase.RESULT:
			if BuildState.is_mountain_ascent(): return "Mountain result"
			if not BuildState.is_test_mode and BuildState.last_fight_won and BuildState.has_claimed_current_reward(): return "Victory - Rewards settled"
			return FLOW_TEXT.PHASE_VICTORY_CLAIM_REWARD if BuildState.last_fight_won else FLOW_TEXT.PHASE_FIGHT_RESULT
		BuildState.RunPhase.CONTRACT_OFFER:
			return FLOW_TEXT.PHASE_CONTRACT_OFFER
		BuildState.RunPhase.CONTRACT_ROUTE:
			if BuildState.is_mountain_ascent(): return "Mountain Road"
			return FLOW_TEXT.PHASE_CONTRACT_ROUTE_CHOOSE
		BuildState.RunPhase.RUN_ENDED:
			if BuildState.run_outcome == BuildState.RunOutcome.ALL_BOSSES_DEFEATED or BuildState.run_outcome == BuildState.RunOutcome.CONTRACT_VICTORY or BuildState.run_outcome == BuildState.RunOutcome.FIGHT_WIN:
				return FLOW_TEXT.PHASE_CONTRACT_VICTORY
			return FLOW_TEXT.PHASE_RUN_FAILED
	return "Unknown"


## Pure BuildState -> label lookup for the build lock state.
func _build_lock_text() -> String:
	return "Locked" if BuildState.build_locked else "Unlocked"


## Pure BuildState -> short instruction lookup: "what should the player do
## right now." Priority mirrors _run_phase_text() -- an open shop round or
## pending reward/subclass choice takes precedence over the underlying
## RunPhase for the same reason. Kept as a single small function so the next
## action is easy to reason about and test in isolation (P2:R7:T3), separate
## from _apply_outcome_presentation()'s richer loss/victory body text.
func _next_action_text() -> String:
	if BuildState.shop_round_pending:
		return FLOW_TEXT.NEXT_BUY_OR_LEAVE_SHOP
	if BuildState.has_pending_reward_choice():
		return FLOW_TEXT.NEXT_CHOOSE_REWARD
	match BuildState.run_phase:
		BuildState.RunPhase.RUN_ENDED:
			match BuildState.run_outcome:
				BuildState.RunOutcome.CONTRACT_FAILED, BuildState.RunOutcome.ADVENTURE_RESTART_REQUIRED:
					return "Restart Test Mode." if BuildState.is_test_mode else FLOW_TEXT.NEXT_RESTART_ADVENTURE
				BuildState.RunOutcome.ALL_BOSSES_DEFEATED, BuildState.RunOutcome.CONTRACT_VICTORY, BuildState.RunOutcome.FIGHT_WIN:
					return "Start a fresh Test Mode session." if BuildState.is_test_mode else FLOW_TEXT.NEXT_START_NEW_ADVENTURE
			return FLOW_TEXT.NEXT_CHOOSE_NEXT_STEP
		BuildState.RunPhase.RESULT:
			if BuildState.is_mountain_ascent() and BuildState.last_fight_won:
				return "Prepare for the next round." if _mountain_has_next_round() else "Return to the Mountain Road map."
			if not BuildState.is_test_mode and BuildState.last_fight_won and BuildState.has_claimed_current_reward():
				return "Return to town." if BuildState.is_last_tavern_reward() or BuildState._is_terminal_contract_victory_pending() else "Continue to the expedition map."
			if BuildState.last_fight_won:
				return FLOW_TEXT.NEXT_CLAIM_REWARD
			if BuildState.run_outcome == BuildState.RunOutcome.FIGHT_LOSS_RETRY:
				return FLOW_TEXT.NEXT_RETRY_FIGHT
			return FLOW_TEXT.NEXT_REVIEW_FIGHT_RESULT
		BuildState.RunPhase.CONTRACT_OFFER:
			return FLOW_TEXT.NEXT_HEAR_CONTRACT_WINDOW
		BuildState.RunPhase.CONTRACT_ROUTE:
			return FLOW_TEXT.NEXT_ROUTE_ON_MAP
		BuildState.RunPhase.PLANNING:
			if BuildState.needs_tavern_map_choice():
				return FLOW_TEXT.NEXT_TAVERN_OPPONENT_ON_MAP
			if not BuildState.build_locked:
				return FLOW_TEXT.NEXT_LOCK_BUILD_THEN_FIGHT
			if BuildState.can_start_current_fight():
				return FLOW_TEXT.NEXT_FIGHT_WHEN_READY
			return FLOW_TEXT.NEXT_FINISH_BUILD_TO_FIGHT
		BuildState.RunPhase.FIGHTING:
			return FLOW_TEXT.PHASE_FIGHTING + "..."
	return ""


## Central mapping from BuildState.RunOutcome to a headline, body text, and
## available actions, so every loss/do-over/restart/victory state is
## explicit instead of scattered inline status text (P2:R5:T8). Called both
## right after a losing fight and after claiming the final contract/Tavern
## reward, since a terminal win outcome is only known post-claim.
func _apply_outcome_presentation(outcome: int) -> void:
	if _is_failed_adventure():
		_show_run_summary()
		return
	if BuildState.is_mountain_ascent(): return
	_outcome_title_button.hide()
	_status_label.visible = false
	var presentation := _outcome_presentation(outcome)
	if String(presentation["title"]) == "":
		_outcome_title_label.visible = false
		_retry_button.visible = false
		_restart_adventure_button.visible = false
		return
	_set_outcome_title(String(presentation["title"]), presentation["color"])
	_status_label.text = String(presentation["body"])
	if not BuildState.is_test_mode and BuildState.phase7.status == "failed":
		_status_label.text += "\nContracts Completed: %d | Highest DPS This Run: %.1f" % [BuildState.completed_contract_count, BuildState.highest_run_dps]
	_status_label.visible = _status_label.text != ""
	_retry_button.visible = bool(presentation["show_retry"])
	_retry_button.disabled = false
	_restart_adventure_button.visible = bool(presentation["show_restart"])
	_restart_adventure_button.disabled = false
	_restart_adventure_button.text = String(presentation["restart_text"])


func _is_failed_adventure() -> bool:
	return not BuildState.is_test_mode and BuildState.phase7.status == "failed"


## All zero-life paths and Resume share the existing result surface. The
## committed state owns the recap; presentation cannot restore lives or retry.
func _show_run_summary() -> void:
	_set_result_button_layer_active(true)
	for control in [_status_label, _outcome_title_label, _recap_label, _retry_button,
		_restart_adventure_button, _continue_button, _outcome_retry_button,
		_victory_reward_row, _outcome_message_label]:
		control.hide()
	_flee_button.show()
	_flee_button.disabled = true
	_victory_title_label.text = "ADVENTURE ENDED"
	_victory_title_label.add_theme_color_override("font_color", OUTCOME_LOSS_COLOR)
	_victory_top_rule.color = OUTCOME_LOSS_COLOR
	_victory_recap_label.add_theme_font_size_override("font_size", 20)
	_victory_recap_label.text = "%s.\nLives: %d/%d\nContracts Completed: %d\nHighest DPS This Run: %.1f\nSeed: %d" % [
		BuildState.phase7.cause, BuildState.phase7.lives, BuildState.phase7.max_lives,
		BuildState.completed_contract_count, BuildState.highest_run_dps, BuildState.adventure_seed]
	var conquest: Dictionary = BuildState.phase7.first_conquest
	if not conquest.is_empty():
		_victory_recap_label.text += "\nWhite Dragon conquered at Contract %d" % conquest.contract_level
	_outcome_restart_button.text = "New Adventure"
	_outcome_restart_button.disabled = false
	_outcome_restart_button.show()
	_outcome_title_button.hide()
	_enemy_panel.fight_button().hide()
	_position_victory_center_over_combat_window()
	UI_MOTION.show(_victory_overlay)
	_outcome_restart_button.grab_focus()


func _outcome_presentation(outcome: int) -> Dictionary:
	match outcome:
		BuildState.RunOutcome.FIGHT_LOSS_RETRY:
			var body := "One life lost. %s. Retry preparation is free; fleeing costs one additional life." % BuildState.current_attempts_text() if not BuildState.is_test_mode else "Adjust your build, then retry this encounter."
			return _make_outcome_presentation("DEFEATED", OUTCOME_LOSS_COLOR, body, true, false, FLOW_TEXT.ACTION_RESTART_ADVENTURE)
		BuildState.RunOutcome.CONTRACT_FAILED:
			return _make_outcome_presentation(
				"CONTRACT FAILED",
				OUTCOME_LOSS_COLOR,
				"This contract route has no retries remaining. Restart begins a fresh Adventure and preserves Seed %d." % BuildState.adventure_seed,
				false,
				true,
				FLOW_TEXT.ACTION_RESTART_ADVENTURE
			)
		BuildState.RunOutcome.ADVENTURE_RESTART_REQUIRED:
			return _make_outcome_presentation(
				"ADVENTURE OVER",
				OUTCOME_LOSS_COLOR,
				"%s. No lives remain. Start a new Adventure or return to title. Seed %d." % [BuildState.phase7.cause, BuildState.adventure_seed] if not BuildState.is_test_mode else "No retries remain.",
				false,
				true,
				FLOW_TEXT.ACTION_RESTART_ADVENTURE
			)
		BuildState.RunOutcome.CONTRACT_VICTORY:
			return _make_outcome_presentation(
				"CONTRACT COMPLETE",
				CardStyle.ACCENT_COLOR,
				"Vyra is defeated. Seed %d is preserved if you start a new Adventure." % BuildState.adventure_seed,
				false,
				true,
				FLOW_TEXT.ACTION_START_NEW_ADVENTURE
			)
		BuildState.RunOutcome.ALL_BOSSES_DEFEATED:
			return _make_outcome_presentation(
				"YOU KILLED ALL BOSSES",
				CardStyle.ACCENT_COLOR,
				"Every boss in the Monster Manual is defeated. Seed %d is preserved if you start a new Adventure." % BuildState.adventure_seed,
				false,
				true,
				FLOW_TEXT.ACTION_START_NEW_ADVENTURE
			)
		BuildState.RunOutcome.FIGHT_WIN:
			# Only reached if the Tavern ladder ends without an active contract.
			return _make_outcome_presentation(
				"RUN COMPLETE",
				CardStyle.ACCENT_COLOR,
				"Tavern sequence cleared. Seed %d is preserved if you start a new Adventure." % BuildState.adventure_seed,
				false,
				true,
				FLOW_TEXT.ACTION_START_NEW_ADVENTURE
			)
	return _make_outcome_presentation("", Color.WHITE, "", false, false, FLOW_TEXT.ACTION_RESTART_ADVENTURE)


func _make_outcome_presentation(
	title: String,
	color: Color,
	body: String,
	show_retry: bool,
	show_restart: bool,
	restart_text: String
) -> Dictionary:
	if BuildState.is_test_mode and show_restart:
		restart_text = "Restart Test Mode"
		body = "Restart begins a fresh Test Mode session and preserves Seed %d. Adventure and Practice saves are preserved." % BuildState.adventure_seed
	return {
		"title": title,
		"color": color,
		"body": body,
		"show_retry": show_retry,
		"show_restart": show_restart,
		"restart_text": restart_text,
	}


func _set_outcome_title(text: String, color: Color) -> void:
	_outcome_title_label.text = text
	_outcome_title_label.add_theme_color_override("font_color", color)
	_outcome_title_label.visible = true


func _build_drawers() -> void:
	if shared_drawers != null:
		_stats_button = shared_drawers.stats_button
		_inventory_button = shared_drawers.inventory_button
		_character_drawer = shared_drawers.character
		_equipment_drawer = shared_drawers.inventory
		_connect_drawer_navigation()
		return
	var toggles := HBoxContainer.new()
	toggles.name = "DrawerToggles"
	toggles.z_index = TOP_BAR_CHROME_Z_INDEX
	toggles.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toggles.offset_top = 74
	toggles.offset_bottom = 108
	toggles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toggles)
	_stats_button = Button.new()
	_stats_button.name = "CharacterDrawerButton"
	_stats_button.text = "Character"
	toggles.add_child(_stats_button)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggles.add_child(spacer)
	_inventory_button = Button.new()
	_inventory_button.name = "EquipmentDrawerButton"
	_inventory_button.text = "Equipment / Inventory"
	toggles.add_child(_inventory_button)
	var drawer_script := preload("res://scripts/ui/combat_drawer.gd")
	_character_drawer = drawer_script.new()
	_character_drawer.name = "CharacterDrawer"
	add_child(_character_drawer)
	var character_stats = CHARACTER_STATS_SCENE.instantiate()
	_character_drawer.configure("Character", character_stats, false, _stats_button)
	_equipment_drawer = drawer_script.new()
	_equipment_drawer.name = "EquipmentDrawer"
	add_child(_equipment_drawer)
	_equipment_drawer.configure("Equipment / Inventory", _gear_panel, true, _inventory_button)
	_stats_button.pressed.connect(_character_drawer.toggle)
	_inventory_button.pressed.connect(_equipment_drawer.toggle)
	_connect_drawer_navigation()

func _connect_drawer_navigation() -> void:
	for drawer in [_character_drawer, _equipment_drawer]:
		drawer.opened.connect(_on_drawer_opened.bind(drawer))
		drawer.closed.connect(_on_drawer_closed.bind(drawer))
	var initial_order: Array = shared_drawers._order if shared_drawers != null else [_character_drawer, _equipment_drawer]
	for drawer in initial_order:
		if drawer.is_open: _on_drawer_opened(drawer)
	_equipment_drawer.opened.connect(_fit_reward_inventory_layout)
	_equipment_drawer.closed.connect(_fit_reward_inventory_layout)

func _on_drawer_opened(drawer: Control) -> void:
	_dismissal_stack.erase(drawer)
	_dismissal_stack.append(drawer)

func _on_drawer_closed(drawer: Control) -> void:
	_dismissal_stack.erase(drawer)

func _set_combat_editing_locked(locked: bool) -> void:
	if _available_skills_panel != null:
		_available_skills_panel.set_combat_interaction_locked(locked)
	if _skill_build_panel != null:
		_skill_build_panel.set_combat_interaction_locked(locked)
	if shared_drawers != null: shared_drawers.set_editing_locked(locked)
	elif _gear_panel != null: _gear_panel.set_combat_interaction_locked(locked)

func _track_overlay_visibility(overlay: Control) -> void:
	_dismissal_stack.erase(overlay)
	if overlay.visible:
		_overlay_focus[overlay.get_instance_id()] = get_viewport().gui_get_focus_owner()
		_dismissal_stack.append(overlay)
		if overlay in [_mountain_overlay, _finale_overlay] and shared_drawers != null: shared_drawers.mark_overlay_open(overlay)
	else:
		var focus = _overlay_focus.get(overlay.get_instance_id())
		_overlay_focus.erase(overlay.get_instance_id())
		if is_instance_valid(focus) and focus.is_visible_in_tree(): focus.grab_focus.call_deferred()

## Pending decisions are intentionally excluded. Escape cannot spend a life,
## abandon an expedition, claim/decline rewards, or return to town.
func dismiss_latest_overlay() -> bool:
	if _fight_start_pending or _mountain_entry_transitioning or _mountain_victory_handoff or _road_intro != null or _dragon_victory_sequence != null: return true
	if _reward_choice_overlay.visible and BuildState.peak_reward_pending():
		if shared_drawers != null: shared_drawers.dismiss_drawer_above(_reward_choice_overlay)
		return true
	for i in range(_dismissal_stack.size() - 1, -1, -1):
		var overlay := _dismissal_stack[i]
		if not is_instance_valid(overlay) or not overlay.visible: continue
		if overlay == _map_overlay and overlay._map_requires_choice() and not overlay._map_manual_open: continue
		if overlay == _mountain_overlay:
			if shared_drawers != null and shared_drawers.dismiss_drawer_above(overlay): return true
			if BuildState.run_phase == BuildState.RunPhase.CONTRACT_ROUTE: continue
		if overlay == _finale_overlay:
			if shared_drawers != null: shared_drawers.dismiss_drawer_above(overlay)
			return true
		if overlay.has_method("close_drawer"): overlay.close_drawer()
		elif overlay.has_method("close_overlay"): overlay.close_overlay()
		elif overlay.has_method("close"): overlay.close()
		else: UI_MOTION.hide(overlay)
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and dismiss_latest_overlay():
		get_viewport().set_input_as_handled()


func _fit_reward_inventory_layout() -> void:
	if _reward_choice_overlay == null or _equipment_drawer == null: return
	# Rewards remain centered on the screen while independent drawers slide.
	_reward_choice_overlay.offset_right = 0.0


func _sync_combat_header_layout() -> void:
	# Keep navigation and the wallet reachable on the compact supported layout.
	_seed_label.hide()
	_lock_label.hide()
	_phase_label.hide()
	_wallet_label.hide()
	_next_action_label.hide()
	_wallet_label.tooltip_text = "%s | %s | %s" % [_seed_label_text(), _run_phase_text(), _build_lock_text()]


func navigation_pressed(action: String) -> bool:
	if action != "map": return false
	var map: Control = _mountain_overlay if BuildState.is_mountain_ascent() else _map_overlay
	return is_instance_valid(map) and UI_MOTION.target_open(map)


func allows_adventure_log() -> bool:
	return not _fight_start_pending and not _playback_active


func navigation_capabilities() -> Dictionary:
	if _road_intro != null or _mountain_entry_transitioning or _mountain_victory_handoff or _dragon_victory_sequence != null: return {}
	if BuildState.has_c30_completion():
		return {"talents": false, "map": false, "save": false, "abandon": false}
	if BuildState.peak_victory_pending() and not _playback_active:
		return {"talents": false, "map": false, "save": true, "abandon": false}
	return {
		"talents": not _fight_start_pending and not _reward_continue_busy and not _playback_active and BuildState.run_phase != BuildState.RunPhase.RUN_ENDED,
		"map": not _fight_start_pending and _map_available and BuildState.run_phase != BuildState.RunPhase.RUN_ENDED and (BuildState.is_test_mode or BuildState.phase7.expedition.get("kind", "") != "tutorial"),
		"save": not _fight_start_pending and not _playback_active and BuildState.run_phase != BuildState.RunPhase.RUN_ENDED,
		"abandon": not _fight_start_pending and not _playback_active and not _is_failed_adventure(),
	}

func activate_navigation(action: String, opener: Control) -> void:
	match action:
		"talents":
			_talents_button = opener
			if _talent_overlay.visible: _talent_overlay.close_overlay()
			else: _show_talent_overlay()
		"map":
			_on_map_button_pressed()
		"save": _on_save_and_quit_pressed()
		"abandon": _confirm_dialog.popup_compact()


## Full-screen first-opponent story, reconstructed from the existing saved
## Tavern choice. The presentation layer stays below shared drawers/chrome.
func _build_tavern_arrival() -> void:
	_tavern_arrival = Control.new()
	_tavern_arrival.name = "TavernRoomActivity"
	_tavern_arrival.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tavern_arrival.mouse_filter = Control.MOUSE_FILTER_STOP
	_tavern_arrival.z_index = 100
	add_child(_tavern_arrival)
	var art := TextureRect.new()
	art.name = "TavernRoomBackground"
	art.texture = TAVERN_BACKGROUND_TEXTURE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tavern_arrival.add_child(art)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.025, 0.02, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tavern_arrival.add_child(shade)
	_tavern_arrival_story = STORY_OVERLAY_SCENE.instantiate()
	_tavern_arrival_story.name = "TavernFirstOpponentStory"
	_tavern_arrival_story.use_parent_background = true
	_tavern_arrival_story.narrative_text = preload("res://scenes/combat/map_overlay.gd").TAVERN_ENCOUNTER_FLAVOR_TEXT["Mouthy Drunk"]
	_tavern_arrival.add_child(_tavern_arrival_story)
	_tavern_arrival_story.proceed_pressed.connect(_on_tavern_arrival_proceed)
	_tavern_arrival_header = _skill_cluster
	_tavern_arrival.hide()

func _show_tavern_arrival(animate: bool = false) -> void:
	if _tavern_arrival_transitioning: return
	var encounter := BuildState.current_encounter()
	if encounter == null: return
	_tavern_arrival_story._story_label.text = preload("res://scenes/combat/map_overlay.gd").TAVERN_ENCOUNTER_FLAVOR_TEXT.get(encounter.monster.display_name, "")
	_tavern_arrival_story.clear_save_error()
	_tavern_arrival_story.show()
	if animate and not _tavern_arrival.visible:
		_tavern_arrival_transitioning = true
		_tavern_arrival_story._proceed_button.disabled = true
		UI_MOTION.show(_tavern_arrival, _finish_tavern_arrival)
	else:
		_tavern_arrival.modulate.a = 1.0
		_tavern_arrival.show()
		_finish_tavern_arrival()


func _finish_tavern_arrival() -> void:
	_tavern_arrival_transitioning = false
	_tavern_arrival_story._proceed_button.disabled = false
	_tavern_arrival_header.hide()
	if not _talent_overlay.visible:
		_tavern_arrival_story._proceed_button.grab_focus.call_deferred()

func _on_tavern_arrival_proceed() -> void:
	if _tavern_arrival_transitioning or BuildState.is_test_mode or not BuildState.needs_tavern_map_choice(): return
	if not (BuildState.commit_first_tavern_encounter() if BuildState.current_encounter_index == 0 else BuildState.choose_current_tavern_encounter()):
		_map_overlay.close()
		_show_tavern_arrival()
		_tavern_arrival_story.show_save_error("Could not save this encounter. " + SaveSystem.last_error)
		return
	_tavern_arrival_transitioning = true
	_tavern_arrival_story.clear_save_error()
	_tavern_arrival_story._proceed_button.disabled = true
	_map_overlay.clear_tavern_preview()
	_map_overlay.close()
	_status_label.visible = false
	_recap_label.visible = false
	_reset_enemy_hud()
	_tavern_arrival_header.modulate.a = 0.0
	_tavern_arrival_header.show()
	_tavern_arrival_tween = UI_MOTION.tween(self)
	_tavern_arrival_tween.tween_property(_tavern_arrival, "modulate:a", 0.0, UI_MOTION.CONTENT)
	_tavern_arrival_tween.parallel().tween_property(_tavern_arrival_header, "modulate:a", 1.0, UI_MOTION.CONTENT)
	_tavern_arrival_tween.tween_callback(func():
		_tavern_arrival.hide()
		_tavern_arrival_transitioning = false)


func potion_use_commit(id: String) -> bool:
	if not potion_use_available(): return false
	for potion in BuildState.carried_potions:
		if potion.instance_id != id: continue
		var kind: String = potion.id
		if not BuildState.use_fight_potion(id): return false
		_play_potion_use_cue(kind)
		return true
	return false


func _play_potion_use_cue(id: String) -> void:
	if not is_instance_valid(_combat_stage) or _combat_stage.player_actor_anchor == null or _combat_stage.enemy_actor_anchor == null:
		return
	var cue := preload("res://scripts/ui/potion_use_cue.gd").new()
	cue.name = "PotionUseCue"
	cue.z_index = 24
	_combat_stage.add_child(cue)
	var player_rect: Rect2 = _combat_stage.player_potion_global_bounds()
	var local_transform := cue.get_global_transform().affine_inverse()
	cue.set_profile(id)
	cue.flask = preload("res://scripts/ui/potion_card.gd").icon_texture(id)
	cue.reduced_motion = CombatEffectIcons.reduced_motion
	cue.origin = local_transform * (player_rect.position + player_rect.size * Vector2(0.86, 0.58))
	var mouth := player_rect.position + player_rect.size * Vector2(0.61, 0.30)
	cue.destination = local_transform * (_combat_stage.enemy_potion_impact_global_position() if cue.thrown else mouth)
	cue.feet = local_transform * (player_rect.position + player_rect.size * Vector2(0.50, 0.97))
	cue.impact = _pulse_potion_hud.bind(id)
	cue.play()


func _pulse_potion_hud(id: String) -> void:
	if _playback_active or CombatEffectIcons.reduced_motion: return
	var affected: Control
	match id:
		"chrono_potion": affected = _fight_timer_badge
		"death_potion": affected = _hud_health_bar
		"poison_potion": affected = _hud_status_chips.get(HUD_POISON_ICON.get_instance_id())
		"blood_vile": affected = _hud_status_chips.get(HUD_SHRED_ICON.get_instance_id())
		"vile_of_ichor": affected = _hud_status_chips.get(HUD_DECAY_ICON.get_instance_id())
		"smoke_bomb", "shatter_bomb":
			var mechanic := "absorb" if id == "smoke_bomb" else "block"
			for chip in _hud_effect_row.get_children():
				if chip.get_meta("effect_id", "") == mechanic: affected = chip
	_pulse_potion_indicator(_applied_potion_icons.get(id))
	_pulse_potion_indicator(affected)


func _pulse_potion_indicator(indicator: Control) -> void:
	if not is_instance_valid(indicator): return
	indicator.modulate = Color(1.4, 1.4, 1.4)
	indicator.create_tween().tween_property(indicator, "modulate", Color.WHITE, 0.19)


func potion_use_available() -> bool:
	return not _fight_start_pending and not _playback_active and BuildState.can_prepare_fight_potions() and not _fight_map_is_visible()

func _fight_map_is_visible() -> bool:
	return (_map_overlay != null and _map_overlay.visible) or (_mountain_overlay != null and _mountain_overlay.visible) or (_finale_overlay != null and _finale_overlay.visible)


func uses_adventure_drawers() -> bool:
	return BuildState.selected_class != null and not BuildState.selected_trees.is_empty()

func cathedral_blessings_for_display() -> Array:
	if _playback_active and _cathedral_playback_blessings != null:
		return _cathedral_playback_blessings
	return BuildState.cathedral_blessings

func fixed_inventory_required() -> bool:
	return false

func drawer_editing_locked() -> bool:
	return _playback_active or _fight_start_pending or BuildState.phase7.c30_completion.get("stage", "") == "summary"


func _on_contract_abandon_requested() -> void:
	if _fight_start_pending or _playback_active or BuildState.contract_abandonment_reason() != "" or get_node_or_null("AbandonContractConfirmation") != null: return
	var expected_revision: int = BuildState.phase7.revision
	var expedition_id: String = BuildState.phase7.expedition.id
	var dialog := preload("res://scripts/ui/compact_confirmation.gd").new()
	dialog.name = "AbandonContractConfirmation"
	dialog.title = "Abandon contract?"
	dialog.dialog_text = _contract_abandon_text(BuildState.active_contract.selected_biome, BuildState.contract_abandonment_cost(), BuildState.phase7.lives)
	dialog.ok_button_text = "Abandon"
	dialog.cancel_button_text = "Cancel"
	dialog.confirmed.connect(func():
		if not _playback_active and BuildState.abandon_contract_to_town(expected_revision, expedition_id):
			if BuildState.phase7.status == "failed":
				_map_overlay.close()
				_apply_outcome_presentation(BuildState.run_outcome)
			else: town_pressed.emit()
		else:
			_map_overlay.report_route_error("Could not abandon this contract. Select Abandon to retry. " + SaveSystem.last_error)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_compact()


func _contract_abandon_text(biome: String, cost: int, lives: int) -> String:
	var opening: String = CONTRACT_ABANDON_LINES.get(biome, "This contract got the better of you.")
	var cost_text := "This will cost you 1 life." if cost > 0 else "No additional life cost."
	var message := "%s Git will not be happy that you failed. %s Are you sure?" % [opening, cost_text]
	if cost > 0 and lives == 1:
		message += "\nThis is your final life: your Adventure will end."
	return message

func _can_flee_encounter() -> bool:
	return BuildState.can_flee_mountain_encounter() if BuildState.is_mountain_ascent() else BuildState.can_flee_encounter()

func _on_flee_pressed() -> void:
	if _fight_start_pending or _playback_active or _fight_map_is_visible() or not _can_flee_encounter() or get_node_or_null("FleeConfirmation") != null: return
	var revision: int = BuildState.phase7.revision
	var expedition_id: String = BuildState.phase7.expedition.id
	var mountain := BuildState.is_mountain_ascent()
	var action_id: String = BuildState.next_adventure_action_id()
	var dialog := preload("res://scripts/ui/compact_confirmation.gd").new()
	dialog.name = "FleeConfirmation"
	dialog.title = "Flee to map?"
	dialog.dialog_text = "The coward's way out. This will cost you 1 life. Are you sure you want to runaway?"
	if mountain and BuildState.phase7.lives == 1: dialog.dialog_text += "\nThis is your final life. Your Adventure will end."
	dialog.ok_button_text = "Flee"
	dialog.confirmed.connect(func():
		var fled := false
		if not _playback_active and not _fight_start_pending and expedition_id == BuildState.phase7.expedition.get("id", ""):
			fled = BuildState.flee_mountain_encounter(revision, action_id) if mountain else BuildState.flee_encounter(revision, expedition_id)
		if fled:
			UI_MOTION.hide(_victory_overlay)
			_set_result_button_layer_active(false)
			if BuildState.phase7.status == "failed": _apply_outcome_presentation(BuildState.run_outcome)
			elif mountain:
				_reset_enemy_hud()
				_show_mountain_map()
			else: _show_map_overlay(false)
		else:
			_status_label.visible = not _victory_overlay.visible
			_status_label.text = "Withdrawal was not saved. Retry Flee to map. " + SaveSystem.last_error
			if _victory_overlay.visible: _victory_recap_label.text = "Withdrawal was not saved.\nRetry Flee (1 life)."
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_compact()
