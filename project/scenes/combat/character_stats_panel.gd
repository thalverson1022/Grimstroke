extends PanelContainer
## Combat dashboard panel: displays grouped resolved PlayerStats live. This
## didn't exist as a visible display anywhere before -- the UI mockups
## surfaced it as a real gap, not just a cosmetic one.
##
## Root is PanelContainer (card look via CardStyle) wrapping an inner
## VBoxContainer for content -- matches the card pattern established on
## title/class_select/subclass_select.

const CARD_TITLE_FONT_SIZE := 20
const LIVES_ICON := preload("res://assets/ui/icons/rogue_lives.tres")
const CONTRACT_ICON := preload("res://assets/ui/icons/contract.png")
const CONTRACT_BADGE_ICON_SIZE := Vector2(20, 20)
const CONTRACT_BADGE_FONT_SIZE := 26
const CONTRACT_BADGE_SIZE := Vector2(64, 26)
const FINALE_OFFERINGS := preload("res://scripts/systems/finale_offering_catalog.gd")
const COMBAT_EFFECT_STATE := preload("res://scripts/systems/combat_effect_state.gd")

## P2:R10: see talent_panel.gd's `state` comment -- same pattern, same
## default, same untyped declaration reason.
var state = BuildState
## Town opts in; shared Practice/combat panels retain their existing badges.
var show_adventure_lives := false
var flat_content := false
var body_font_size := 14
var section_font_size := 14
var title_font_size := CARD_TITLE_FONT_SIZE
var _lives_badge: PanelContainer
var _lives_label: Label

var _stats_label: RichTextLabel
var _title_label: Label
var _contract_badge: PanelContainer
var _contract_label: Label
var _signet_display_active := false
var _presentation_signature := ""


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new() if flat_content else CardStyle.make_stylebox())

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	add_child(content)

	var title_row := HBoxContainer.new()
	title_row.name = "CharacterStatsTitleRow"
	title_row.add_theme_constant_override("separation", 8)
	content.add_child(title_row)

	_title_label = Label.new()
	_title_label.text = "Character Stats"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_label.theme_type_variation = &"PanelHeader"
	_title_label.add_theme_font_size_override("font_size", title_font_size)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.clip_text = true
	title_row.add_child(_title_label)

	var counters := VBoxContainer.new()
	counters.name = "CharacterCounters"
	counters.add_theme_constant_override("separation", 4)
	title_row.add_child(counters)
	counters.add_child(_build_contract_badge())
	if show_adventure_lives:
		_lives_badge = _build_counter_badge("AdventureLives", LIVES_ICON)
		_lives_label = _lives_badge.find_child("AdventureLivesLabel", true, false)
		counters.add_child(_lives_badge)

	# RichTextLabel (not Label) so the poison-damage lines can carry the
	# semantic poison-text color (P2:R7:T2) without a second label node.
	_stats_label = RichTextLabel.new()
	_stats_label.bbcode_enabled = true
	_stats_label.name = "CharacterStatsReadout"
	_stats_label.fit_content = false
	_stats_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_label.custom_minimum_size.y = 120
	_stats_label.add_theme_font_size_override("normal_font_size", body_font_size)
	_stats_label.add_theme_font_size_override("bold_font_size", body_font_size)
	_stats_label.scroll_active = true
	_stats_label.scroll_following = false
	_stats_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_stats_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stats_label.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_show_stat_details()
	)
	content.add_child(_stats_label)

	state.build_changed.connect(_refresh)
	if state.has_signal("stats_preview_changed"):
		state.stats_preview_changed.connect(_refresh)
	if state.has_signal("run_state_changed"):
		state.run_state_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_refresh_contract_badge()
	if state == null or state.selected_class == null:
		_stats_label.text = ""
		_signet_display_active = false
		return
	var stats := _display_stats()
	_signet_display_active = stats.legendary_signet
	var lines: PackedStringArray = []
	lines.append(_section_heading("Physical Damage"))
	lines.append("Weapon Damage: " + _weapon_damage_text(stats))
	lines.append("Bonus Physical Damage: %+.0f" % stats.bonus_physical_damage)
	lines.append("Physical Damage Increase: %+.0f%%" % ((stats.physical_damage_multiplier - 1.0) * 100.0))
	var attack_speed_line := "Attack Speed: %.0f%%" % (stats.attack_speed * 100.0)
	lines.append(CardStyle.suppressed_text(attack_speed_line) if FINALE_OFFERINGS.BERRIES in _selected_finale_offerings() else attack_speed_line)
	var crit_chance_text := "0%" if stats.legendary_signet else "%.0f%%" % (stats.crit_chance * 100.0)
	if stats.crit_chance_per_stolen_gold > 0.0 and not stats.legendary_signet:
		crit_chance_text += " " + _gold_bonus_text("+%.0f%%" % (float(_state_combat_stolen_gold()) * stats.crit_chance_per_stolen_gold * 100.0))
	lines.append("Crit Chance: " + crit_chance_text)
	var crit_multiplier_text := "0%" if stats.legendary_signet else "%.1fx" % stats.crit_multiplier
	if stats.crit_multiplier_per_current_gold > 0.0 and not stats.legendary_signet:
		crit_multiplier_text += " " + _gold_bonus_text("+%.1fx" % (stats.current_gold * stats.crit_multiplier_per_current_gold))
	lines.append("Crit Damage: " + crit_multiplier_text)
	lines.append("Retrigger Chance: %.0f%%" % (stats.retrigger_chance * 100.0))
	lines.append("Crits Apply Penetration: %.0f%%" % (stats.crit_applies_penetration * 100.0))
	lines.append("Shred Chance: %.0f%%" % (stats.shred_chance * 100.0))
	lines.append("Shred Value: %d" % stats.shred_value)
	lines.append("")
	lines.append(_section_heading("Elemental Damage"))
	lines.append("Elemental Damage Increase: %+.0f%%" % ((stats.elemental_damage_multiplier - 1.0) * 100.0))
	lines.append(_stat_line("Base Poison Damage", _base_poison_damage_text(stats), 0.0, "", true, UIColors.TEXT_POISON))
	lines.append(_stat_line("Base Tick Rate", "every %.1fs" % (preload("res://scripts/systems/poison_cadence.gd").interval(stats, 0.0) / 1000.0), 0.0, "", false, UIColors.TEXT_POISON))
	var poison_cap := COMBAT_EFFECT_STATE.stack_amount(stats.poison_stack_cap, FINALE_OFFERINGS.POEM in _selected_finale_offerings())
	lines.append(_stat_line("Poison Stack Cap", "%d" % poison_cap, 0.0, "", false, UIColors.TEXT_POISON))
	lines.append(_stat_line("Crits Apply Poison", "%.0f%%" % (stats.elemental_proc_chance * 100.0), 0.0, "", false, UIColors.TEXT_POISON))
	lines.append("Crits Apply Potency: %.0f%%" % (stats.crit_applies_potency * 100.0))
	lines.append("Decay Chance: %.0f%%" % (stats.decay_chance * 100.0))
	lines.append("Decay Value: %.0f%%" % (stats.decay_value * 100.0))
	lines.append("")
	lines.append(_section_heading("Utility"))
	lines.append("Increased Stacks: %+d" % stats.bonus_poison_stacks)
	lines.append("Cooldown Reduction: %.0f%%" % (stats.cooldown_reduction * 100.0))
	lines.append("Increased Buff Duration: %+.0f%%" % (stats.increased_buff_duration * 100.0))
	lines.append("")
	lines.append(_section_heading("Rewards"))
	lines.append("Increased Gold: %+.0f%%" % ((stats.gold_reward_multiplier - 1.0) * 100.0))
	lines.append("Magic Find: %+.0f%%" % (stats.magic_find * 100.0))
	lines.append("Shop Discount: %+.0f%%" % (stats.shop_discount * 100.0))
	if stats.derivation_error != "": lines.append("Invalid stats: " + stats.derivation_error)
	_stats_label.text = "\n".join(lines)


func _section_heading(title: String) -> String:
	return "[font_size=%d][b][color=#%s]%s[/color][/b][/font_size]" % [section_font_size, UIColors.TEXT_GOLD.to_html(false), title]


func _build_contract_badge() -> PanelContainer:
	_contract_badge = _build_counter_badge("ContractNumber", CONTRACT_ICON)
	_contract_label = _contract_badge.find_child("ContractNumberLabel", true, false)
	return _contract_badge


func _build_counter_badge(prefix: String, texture: Texture2D) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.name = prefix + "Badge"
	badge.mouse_filter = Control.MOUSE_FILTER_STOP
	badge.custom_minimum_size = CONTRACT_BADGE_SIZE
	var badge_style := CardStyle.make_stylebox(8)
	badge_style.bg_color = UIColors.BADGE_BACKDROP
	badge_style.border_color = UIColors.PANEL_BORDER
	badge_style.content_margin_left = 6
	badge_style.content_margin_right = 7
	badge_style.content_margin_top = 0
	badge_style.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", badge_style)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	badge.add_child(row)

	var icon := CardStyle.make_pixel_icon(texture, CONTRACT_BADGE_ICON_SIZE)
	icon.name = prefix + "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	var counter_label := Label.new()
	counter_label.name = prefix + "Label"
	counter_label.text = "0"
	counter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	counter_label.add_theme_font_size_override("font_size", CONTRACT_BADGE_FONT_SIZE)
	counter_label.add_theme_color_override("font_color", UIColors.TEXT_NORMAL)
	counter_label.add_theme_color_override("font_outline_color", UIColors.TEXT_OUTLINE_STRONG)
	counter_label.add_theme_constant_override("outline_size", 3)
	row.add_child(counter_label)
	return badge


func _refresh_contract_badge() -> void:
	if _contract_badge == null or _contract_label == null:
		return
	var contract_count := _current_contract_count()
	_contract_label.text = str(contract_count)
	if _lives_badge != null:
		_lives_label.text = "%d/%d" % [state.phase7.lives, state.phase7.max_lives]



func _current_contract_count() -> int:
	if state == null:
		return 0
	var value = state.get("completed_contract_count")
	if value == null:
		return 0
	return maxi(0, int(value))


func _weapon_damage_text(stats: PlayerStats) -> String:
	var range_text := "%d" % stats.weapon_damage_min if stats.weapon_damage_min == stats.weapon_damage_max else "%d-%d" % [stats.weapon_damage_min, stats.weapon_damage_max]
	if stats.weapon_damage_uses_fallback and stats.weapon_damage_fallback_reason == "missing_weapon":
		return "%s (unarmed)" % range_text
	return range_text


func _base_poison_damage_text(stats: PlayerStats) -> String:
	var base_damage := stats.base_poison_damage + stats.bonus_base_elemental_damage
	if stats.base_poison_damage > 0.0 or stats.bonus_base_elemental_damage != 0.0:
		base_damage = maxf(PlayerStats.MIN_DAMAGE_BASE, base_damage)
	return "%.1f" % base_damage


## Renders one "Label: value" stat line, optionally color-wrapped.
func _stat_line(label: String, value_text: String, _delta: float, _suffix: String, _one_decimal: bool = false, color: Variant = null, _show_plus_sign: bool = true) -> String:
	var text := "%s: %s" % [label, value_text]
	if color != null:
		text = "[color=#%s]%s[/color]" % [color.to_html(false), text]
	return text


func _gold_bonus_text(text: String) -> String:
	return "[color=#%s]%s[/color]" % [UIColors.TEXT_GOLD.to_html(false), text]


func _state_combat_stolen_gold() -> int:
	if state == null:
		return 0
	return int(state.get("combat_stolen_gold"))


func _stat_delta_text(delta: float, suffix: String, one_decimal: bool = false, show_plus_sign: bool = true) -> String:
	if absf(delta) < 0.05:
		return ""
	var sign := "+" if (delta > 0 and show_plus_sign) else ""
	if one_decimal:
		return " (%s%.1f%s)" % [sign, delta, suffix]
	return " (%s%d%s)" % [sign, roundi(delta), suffix]


## Exact factors and sources stay in detail to keep the M7 card compact.
static func stat_detail_text(stats: PlayerStats) -> String:
	var lines: PackedStringArray = []
	lines.append_array(CardStyle.legendary_stat_lines(stats))
	var flags: Dictionary = stats.special_effects.get("legendary", {})
	for item in LegendaryCatalog.all_items():
		if flags.get(item.legendary_effect_id, false):
			lines.append(item.display_name + ": " + LegendaryCatalog.effect_text(item))
			var detail := LegendaryCatalog.effect_detail_text(item)
			if detail != "": lines.append(detail)
	if flags.get("locket", false):
		lines.append("Locket includes Poison critical hits. Reduces running skill cooldowns only, to zero; no stored credit.")
	if stats.legendary_signet:
		lines.append("Signet converts all uncapped sources once, including temporary and gold bonuses. 150% Crit Chance gives +225% Attack Speed; x2.5 Crit Damage gives +225% Increased Physical Damage.")
	lines.append("Combined cooldown reduction %.6f%%; factor %.9f. Per-affix factors multiply." % [stats.cooldown_reduction * 100.0, stats.cooldown_factor])
	lines.append("Positive cooldowns use ceil(authored x factor), minimum 1ms; authored zero stays zero.")
	lines.append("Duration is additive, with no aggregate cap; Pact extends base before scaling.")
	lines.append("Crit procs: independent chance per critical direct contribution; base 1 stack, then bonus stacks, doubling and cap 50.")
	var timer_math = preload("res://scripts/systems/combat_timer_math.gd")
	var durations := {"Master of Poisons": 5000, "Beguiling Presence": 10000, "Penetration / Potency (Pact included)": 3000 + 1000 * stats.death_pact_rank, "Bypass": 3000, "Touch of Darkness": 12000, "Fancy Footwork": 3000}
	if flags.get("samurai", false): durations["Meditation (all stacks refresh)"] = 3000
	if flags.get("wingjammer", false): durations["Dash (all stacks refresh)"] = 3000
	for label in durations:
		var timer: Dictionary = timer_math.scaled_duration(durations[label], stats.increased_buff_duration)
		lines.append("%s: %s" % [label, str(timer.duration_ms) + "ms" if timer.error == "" else "invalid timer: " + str(timer.error)])
	if stats.dance_duration_ms > 0:
		var dance: Dictionary = timer_math.scaled_duration(stats.dance_duration_ms, stats.increased_buff_duration)
		lines.append("Dance of Death: " + (str(dance.duration_ms) + "ms" if dance.error == "" else "invalid timer"))
	lines.append("Untimed Precision, Readiness and Virulent charges retain their authored lifetime.")
	for detail in stats.derivation_details:
		lines.append("Derived combat output: " + str(detail))
	for source in stats.stat_sources:
		if source.get("stat_id", "") != "":
			var stat_id := String(source.stat_id)
			var raw := float(source.get("value", 0.0))
			var name := "%s [%s] %s" % [source.get("source_id", ""), source.get("source_kind", ""), stat_id]
			lines.append("%s: raw %.6f" % [name, raw])
		elif source.get("source_kind", "") == "gear_aggregate":
			for contribution in source.get("cooldown_contributions", []):
				lines.append("CDR %s slot %s affix %s: raw %.6f, effective %.6f, retained factor %.9f" % [contribution.get("source_item", ""), contribution.get("source_slot", ""), contribution.get("affix_index", ""), contribution.get("raw_value", 0.0), contribution.get("effective_reduction", 0.0), contribution.get("retained_factor", 1.0)])
			for contribution in source.get("contribution_sources", []):
				lines.append("%s index %s slot %s affix %s: %s raw %.6f" % [contribution.get("source_kind", ""), contribution.get("source_index", -1), contribution.get("source_slot", ""), contribution.get("affix_index", ""), contribution.get("stat_id", ""), contribution.get("raw_value", 0.0)])
			lines.append("Gear raw buckets: " + str(source.get("raw_values", {})))
			lines.append("Gear effective buckets (All Stats once): " + str(source.get("values", {})))
		elif source.get("source_kind", "") == "derivation":
			lines.append("Derived: " + str(source))
	return "\n".join(lines)


func _show_stat_details() -> Control:
	var overlay := Control.new()
	overlay.name = "StatDetailsOverlay"
	get_tree().root.add_child(overlay)
	var panel := CardStyle.build_modal_panel(overlay, true)
	overlay.visibility_changed.connect(func():
		if not overlay.visible: overlay.queue_free()
	)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Timing and Owned Stat Sources"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Done"
	close.pressed.connect(func(): overlay.hide())
	header.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(minf(740, get_viewport_rect().size.x - 80), minf(460, get_viewport_rect().size.y - 120))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 16)
	var stats := _display_stats()
	text.text = stat_detail_text(stats)
	scroll.add_child(text)
	return overlay


## The shared replay already owns gold and temporary-buff lifetimes. Observe it
## without advancing it or writing converted values back into the build.
func _process(_delta: float) -> void:
	if not _signet_display_active:
		return
	var input := _signet_presentation_inputs()
	var signature := str(input)
	if signature != _presentation_signature:
		_presentation_signature = signature
		_refresh()


func _signet_presentation_inputs() -> Dictionary:
	var input := {"stash": int(state.gold), "stolen": _state_combat_stolen_gold(), "crit_chance": 0.0}
	var model = state.get_meta("combat_presentation") if state.has_meta("combat_presentation") else null
	if model == null or not model.running:
		return input
	input.stash = model.stash
	input.stolen = model.stolen
	for entry in model.active.values():
		input.crit_chance += float(entry.get("state", {}).get("crit_chance_bonus", 0.0))
	return input


func _display_stats() -> PlayerStats:
	var stats: PlayerStats = state.current_player_stats()
	var input := _signet_presentation_inputs()
	var live := preload("res://scripts/systems/legendary_live_stats.gd").resolve(
		stats, input.stash, input.stolen, {"crit_chance": input.crit_chance})
	if FINALE_OFFERINGS.BERRIES in _selected_finale_offerings():
		live.suppress_attack_speed()
	return live


func _selected_finale_offerings() -> Array:
	var finale: Dictionary = state.finale_effect_context() if state.has_method("finale_effect_context") else {}
	return finale.get("selected_offerings", [])
