"""Stage the T8 early-pressure and preparation hint candidate."""

from pathlib import Path


def apply_early_trial(project: Path):
    def replace(file, old, new):
        path = project / file
        source = path.read_text(encoding="utf-8")
        if source.count(new) == 1:
            return
        if source.count(old) != 1:
            raise ValueError(f"Missing or ambiguous T8 anchor in {file}")
        path.write_text(source.replace(old, new), encoding="utf-8", newline="\n")

    replace("data/encounters/03_tavern_bouncer.tres", "duration_ms = 24000", "duration_ms = 26000")
    replace("data/encounters/04_hired_goon.tres", "duration_ms = 30000", "duration_ms = 34000")
    replace("scripts/systems/contract_route_generator/contract_route_generator.gd",
            '''		draft.target_dps *= opening_relief[depth - 1]
		return''',
            '''		draft.target_dps *= opening_relief[depth - 1]
		if (depth == 1 and role == "boss" and int(draft.defense_overrides.get("armor", 0)) >= 150
				and float(draft.defense_overrides.get("block", 0)) > 5.0):
			draft.defense_overrides["block"] = 5.0
		return''')
    scene = "scenes/combat/combat_screen.gd"
    replace(scene, "var _fight_button_row: HBoxContainer", "var _fight_button_row: HBoxContainer\nvar _early_preparation_hint: Label")
    replace(scene, "\t_fight_button_row = HBoxContainer.new()", '''	_early_preparation_hint = Label.new()
	_early_preparation_hint.name = "EarlyPreparationHint"
	_early_preparation_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_early_preparation_hint.add_theme_font_size_override("font_size", 22)
	_early_preparation_hint.add_theme_color_override("font_color", UIColors.TEXT_GOLD)
	_early_preparation_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_early_preparation_hint.add_theme_constant_override("outline_size", 4)
	_early_preparation_hint.hide()
	content.add_child(_early_preparation_hint)
	_fight_button_row = HBoxContainer.new()''')
    replace(scene, "func _update_header_status() -> void:\n", '''func _update_header_status() -> void:
	_refresh_early_preparation_hint()
''')
    replace(scene, "\t_map_overlay = MAP_OVERLAY_SCENE.instantiate()",
            "\t_map_overlay = MAP_OVERLAY_SCENE.instantiate()\n\t_map_overlay.visibility_changed.connect(_refresh_early_preparation_hint)")
    replace(scene, "\t_tavern_arrival = Control.new()",
            "\t_tavern_arrival = Control.new()\n\t_tavern_arrival.visibility_changed.connect(_refresh_early_preparation_hint)")
    replace(scene, "func _update_combat_background() -> void:", '''func _refresh_early_preparation_hint() -> void:
	if _early_preparation_hint == null: return
	_early_preparation_hint.hide()
	if BuildState.is_test_mode or BuildState.is_mountain_ascent() or BuildState.completed_contract_count >= 3:
		return
	if _playback_active or _fight_start_pending or BuildState.run_phase != BuildState.RunPhase.PLANNING:
		return
	if not BuildState.can_prepare_fight_potions() or BuildState.current_target_monster() == null or _fight_map_is_visible():
		return
	if _tavern_arrival != null and _tavern_arrival.visible:
		return
	var message := ""
	if BuildState.encounter_retry_counts.get(BuildState._current_fight_key(), 0) > 0:
		message = "Try a different skill sequence before retrying."
	elif BuildState.ranked_build != null and BuildState.ranked_build.unspent_points() > 0:
		message = "Open Talents to spend your earned points."
	else:
		for item: GearItem in BuildState.inventory:
			if item != null and not item.is_unidentified and BuildState.equipped_item_for_slot(item.slot) == null:
				message = "Open Inventory to equip gear in an empty slot."
				break
	_early_preparation_hint.text = message
	_early_preparation_hint.visible = not message.is_empty()


func _update_combat_background() -> void:''')
