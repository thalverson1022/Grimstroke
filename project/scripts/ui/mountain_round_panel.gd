extends PanelContainer
## Shows only the active upper-mountain encounter and its current attempt.

const MOUNTAIN = preload("res://scripts/systems/mountain_adventure_state.gd")
const ENCOUNTERS = preload("res://scripts/systems/mountain_encounter_catalog.gd")
const OFFERINGS = preload("res://scripts/systems/finale_offering_catalog.gd")
const UPPER_ENCOUNTERS := ["pumacorn", "banshee_harpee"]

enum Phase { PREPARING, PLAYING, WON, LOST }

var heading: Label
var description: Label
var rows: Label
var _scroll: ScrollContainer
var _round_number := 0
var _phase := Phase.PREPARING
var _cooldown_factor := 1.0
var _sequence_skills: Dictionary = {}
var _finale_rows: VBoxContainer
var _offering_rows: Dictionary = {}
var _song_skills: Dictionary = {}
var _song_locks: Dictionary = {}
var _kiss_rate := 0.0


class OfferingLabel extends Label:
	func _make_custom_tooltip(for_text: String) -> Object:
		var tooltip := CardStyle.build_text_tooltip(self, for_text)
		tooltip.name = "FinaleOfferingTooltip"
		return tooltip


func _ready() -> void:
	name = "MountainRoundPanel"
	custom_minimum_size.x = 352.0
	size_flags_horizontal = Control.SIZE_SHRINK_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := CardStyle.make_stylebox(10)
	frame.bg_color = Color(0.078, 0.063, 0.094, 0.94)
	frame.border_color = Color("#9a7c54")
	add_theme_stylebox_override("panel", frame)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 3)
	add_child(content)
	heading = _label(content, "MountainRoundHeading", 19, Color("#ead7ae"))
	description = _label(content, "MountainRoundDescription", 16, Color("#d2c9d9"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll = ScrollContainer.new()
	_scroll.name = "MountainMechanicDetails"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	content.add_child(_scroll)
	rows = _label(_scroll, "MountainMechanicRows", 16, Color("#f1e9dd"))
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_finale_rows = VBoxContainer.new()
	_finale_rows.name = "ActiveOfferings"
	_finale_rows.add_theme_constant_override("separation", 2)
	_finale_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finale_rows.hide()
	content.add_child(_finale_rows)
	hide()


func present(target: Monster, round_number: int, signature: Dictionary, phase: Phase,
		sequence: Array[Skill] = [], cooldown_factor: float = 1.0) -> void:
	if target == null or target.id not in UPPER_ENCOUNTERS:
		hide()
		return
	_round_number = round_number
	_phase = phase
	_finale_rows.hide()
	_scroll.scroll_vertical = 0
	match target.id:
		"pumacorn":
			_show_pumacorn(target, signature)
		"banshee_harpee":
			_cooldown_factor = cooldown_factor
			_sequence_skills.clear()
			for skill in sequence:
				if skill.cooldown_ms > 0: _sequence_skills[skill.id] = skill
			_set_heading("Harpee’s curse")
			description.text = "+5s per cooldown start · Zero-cooldown skills exempt"
			if _round_number == 2: description.text = "+5s per start · Round 2 cooldowns ×1.2\nZero-cooldown skills exempt"
			if _phase == Phase.LOST: description.text = "Retry discards stacks gained in this attempt."
			update_harpee_curses(signature.get("harpee_curses", {}))
	show()


func update_harpee_curses(curses: Dictionary) -> void:
	var active := _phase in [Phase.PREPARING, Phase.PLAYING]
	var sequence := _sequence_skills if active else {}
	var lines := _harpee_curse_rows(curses, sequence, _round_number, _cooldown_factor)
	if lines.is_empty():
		lines.append("No cooldown skills in the sequence." if active else "0 curse stacks")
	_set_rows(lines)


static func harpee_tooltip(curses: Dictionary, rotation: Array[Skill], round_number: int,
		cooldown_factor: float) -> String:
	if round_number == 1:
		return "Harpee's Curse\nUsing a skill adds +5 sec to the cooldown"
	var body := PackedStringArray(["Corrupted Time", "The call of the harpee's song slows your mind"])
	var shown_skills := {}
	for skill in rotation:
		if skill.cooldown_ms <= 0 or shown_skills.has(skill.id): continue
		shown_skills[skill.id] = true
		var duration := CombatResolver.harpee_cooldown_ms(skill, int(curses.get(skill.id, 0)), round_number, cooldown_factor)
		if duration >= 0:
			body.append("%s | %s sec." % [skill.display_name, str(float(duration) / 1000.0)])
	return "\n".join(body)


static func _harpee_curse_rows(curses: Dictionary, sequence: Dictionary, round_number: int, cooldown_factor: float) -> PackedStringArray:
	var lines: PackedStringArray = []
	var skill_ids := curses.keys()
	for id: String in sequence:
		if id not in skill_ids: skill_ids.append(id)
	skill_ids.sort()
	for id: String in skill_ids:
		var stacks := int(curses.get(id, 0))
		var count_text := "1 stack" if stacks == 1 else "%d stacks" % stacks
		var line := "%s · %s" % [_source_name(id), count_text]
		if sequence.has(id):
			var duration := CombatResolver.harpee_cooldown_ms(sequence[id], stacks, round_number, cooldown_factor)
			if duration >= 0: line += " · next %ss" % str(float(duration) / 1000.0)
		lines.append(line)
	return lines


func present_finale(target: Monster, entry: Dictionary, signature: Dictionary, phase: Phase,
		sequence: Array[Skill] = [], mirror_name: String = "", healed: float = -1.0,
		song_locks: Array = [], starting_round: int = 1, show_panel: bool = true) -> void:
	heading.text = "Round %d of 3 · %s" % [entry.round, target.display_name]
	_phase = phase
	_kiss_rate = target.hp * 0.03
	_song_skills.clear()
	_song_locks.clear()
	for skill: Skill in sequence:
		if skill.cooldown_ms > 0:
			_song_skills[skill.id] = skill.display_name
	for id: String in song_locks:
		_song_locks[id] = _song_skills.get(id, _source_name(id))
	description.text = ""
	if entry.selected_offerings.size() < entry.round - starting_round + 1:
		description.text = "Choose an offering before fighting."
	elif phase == Phase.LOST:
		description.text = "Retry restores round-entry counters."
	description.visible = not description.text.is_empty()
	_scroll.hide()
	if _offering_rows.keys() != entry.selected_offerings:
		for child in _finale_rows.get_children():
			_finale_rows.remove_child(child)
			child.queue_free()
		_offering_rows.clear()
		for id: String in entry.selected_offerings:
			var label := OfferingLabel.new()
			label.name = id
			label.mouse_filter = Control.MOUSE_FILTER_STOP
			label.add_theme_font_size_override("font_size", 16)
			label.add_theme_color_override("font_color", Color("#f1e9dd"))
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_finale_rows.add_child(label)
			_offering_rows[id] = label
	for id: String in entry.selected_offerings:
		var detail := ""
		match id:
			OFFERINGS.POOL:
				detail = "Weapon affixes disabled"
			OFFERINGS.BERRIES:
				detail = "0% increased attack speed"
			OFFERINGS.MIRROR:
				detail = mirror_name
			OFFERINGS.POEM:
				detail = "Half applications and finite caps"
		_set_offering_row(id, detail)
	update_finale_signature(signature)
	update_finale_healing(healed, false)
	_update_song_row()
	_finale_rows.visible = not _offering_rows.is_empty()
	visible = show_panel


func update_finale_signature(signature: Dictionary) -> void:
	if _offering_rows.has(MOUNTAIN.VIAL):
		var physical := float(signature.get("vial_physical", 0)) / 10.0
		var elemental := float(signature.get("vial_elemental", 0)) / 10.0
		_set_offering_row(MOUNTAIN.VIAL, "Phys %.1f%% · Elem %.1f%%" % [physical, elemental],
			"Physical reduction %.1f%% · Elemental reduction %.1f%%" % [physical, elemental])
	if _offering_rows.has(MOUNTAIN.CROWN):
		var crown := int(signature.get("crown", 0))
		_set_offering_row(MOUNTAIN.CROWN, "+%d block and absorb" % crown)


func has_offering(id: String) -> bool:
	return _finale_rows.visible and _offering_rows.has(id)


func update_finale_healing(healed: float, regenerating: bool) -> void:
	if not _offering_rows.has(OFFERINGS.KISS):
		return
	var status := "%d HP/s" % roundi(_kiss_rate)
	if healed >= 0.0:
		var total_text := "%d HP restored" % roundi(healed)
		status = "Regenerating · %s" % total_text if regenerating else total_text
	var rate_text := "%d HP/s while active" % roundi(_kiss_rate)
	_set_offering_row(OFFERINGS.KISS, status, "%s\n%s" % [rate_text, status] if healed >= 0.0 else rate_text)


func lock_finale_skill(skill: Skill) -> void:
	if skill == null or not _offering_rows.has(OFFERINGS.SONG) or _song_locks.has(skill.id):
		return
	_song_locks[skill.id] = skill.display_name
	_update_song_row()


func _update_song_row() -> void:
	if not _offering_rows.has(OFFERINGS.SONG):
		return
	var states := PackedStringArray()
	for id: String in _song_skills:
		states.append("%s · %s" % [_song_skills[id], "Locked" if _song_locks.has(id) else "Ready"])
	for id: String in _song_locks:
		if not _song_skills.has(id):
			states.append("%s · Locked" % _song_locks[id])
	var detail := ""
	if _phase in [Phase.PREPARING, Phase.PLAYING]:
		detail = "%d/%d locked" % [_song_locks.size(), states.size()] if not states.is_empty() else "No cooldown skills"
	elif not _song_locks.is_empty():
		detail = "%d locked this round" % _song_locks.size()
	_set_offering_row(OFFERINGS.SONG, detail, "\n".join(states))


func _set_offering_row(id: String, detail: String, tooltip_detail: String = "") -> void:
	var label: Label = _offering_rows[id]
	var offering_name := OFFERINGS.offering_name(id)
	var text := offering_name if detail.is_empty() else "%s · %s" % [offering_name, detail]
	var current := detail if tooltip_detail.is_empty() else tooltip_detail
	var tooltip := "%s\n%s" % [offering_name, OFFERINGS.RULES[id]]
	if not current.is_empty():
		tooltip += "\n" + current
	if label.text != text:
		label.text = text
	if label.tooltip_text != tooltip:
		label.tooltip_text = tooltip


static func hermit_tooltip(adapted: bool, learning: Dictionary) -> String:
	if not adapted:
		return "Studying\nThe Hermit watches how you attack."
	var lines := PackedStringArray(["Learned Defenses", "Each observed use reduces that source’s damage by 1%, up to 50%.",
		"Unused sources deal full damage."])
	var source_ids := learning.keys()
	source_ids.sort()
	for id: String in source_ids:
		var count: int = learning[id]
		var count_text := "1 use" if count == 1 else "%d uses" % count
		var reduction := CombatResolver.hermit_reduction_percent(count)
		lines.append("%s · %s · −%d%% damage" % [_source_name(id), count_text, reduction])
	if learning.is_empty(): lines.append("No sources learned.")
	return "\n".join(lines)


func _show_pumacorn(target: Monster, signature: Dictionary) -> void:
	_set_heading("Pumacorn’s adaptation")
	var lines: PackedStringArray = []
	if _round_number == 1 and _phase in [Phase.PREPARING, Phase.PLAYING]:
		description.text = "%.0f%% dodge · Includes elemental damage" % (100.0 * target.dodge_chance)
	else:
		var dodges := int(signature.get("pumacorn_dodges", 0))
		description.text = "1 dodge in round 1" if dodges == 1 else "%d dodges in round 1" % dodges
		if _phase == Phase.LOST and _round_number == 1:
			lines.append("Attempt dodges are discarded on retry.")
		else:
			var adapted := target if _round_number == 2 else ENCOUNTERS.monster(target.id, 2, signature)
			lines.append("%d armor · %.0f%% resistance · No dodge" % [adapted.armor, adapted.poison_resistance * 100.0])
	_set_rows(lines)


func _set_heading(mechanic: String) -> void:
	heading.text = "Round %d of 2  ·  %s" % [_round_number, mechanic]
	description.show()


func _set_rows(lines: PackedStringArray) -> void:
	rows.text = "\n".join(lines)
	_scroll.visible = not lines.is_empty()
	_scroll.custom_minimum_size.y = minf(lines.size() * 23.0, 92.0)
	_scroll.focus_mode = Control.FOCUS_ALL if lines.size() > 4 else Control.FOCUS_NONE


static func _source_name(id: String) -> String:
	if id == "poison": return "Poison"
	var skill := MOUNTAIN.authored_skill(id)
	return skill.display_name if skill != null else id.trim_prefix("skill.").capitalize()


func _label(parent: Control, node_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
