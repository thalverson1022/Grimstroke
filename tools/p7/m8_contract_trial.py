"""Stage the T7 trial on newly generated contract rooms."""

from pathlib import Path


def apply_contract_trial(project: Path, variant: str = "a"):
    path = project / "scripts/systems/contract_route_generator/contract_route_generator.gd"
    source = path.read_text(encoding="utf-8")
    live_rule = "static func _apply_contract_progression_pressure("
    if live_rule in source:
        start = source.index(live_rule)
        stop = source.index("static func _select_elite_variant(", start)
        rules = source[start:stop]
        marker = "\tvar original_hp := draft.hp"
        if variant == "a":
            end = rules.index("\tdraft.duration_ms =", rules.index(marker))
            rules = rules[:rules.index(marker)] + "\tdraft.hp = maxi(1, roundi(draft.hp * hp_scale))\n" + rules[end:]
            marker = "\tdraft.hp = maxi(1, roundi(draft.hp * hp_scale))"
        rules = rules.replace(marker, '''	draft.pressure_metadata["trial_original"] = {"hp": draft.hp, "duration_ms": draft.duration_ms,
		"defenses": draft.defense_overrides.duplicate(true)}
''' + marker, 1)
        if variant == "c":
            rules = add_flat_counter_trial(rules)
        path.write_text(source[:start] + rules + source[stop:], encoding="utf-8", newline="\n")
        return
    anchor = "\tvar draft := _generate_with_pressure_retry(seed, node, archetypes, stat_difficulty_id, monster_kind, input_overrides, library)\n"
    assert source.count(anchor) == 1
    source = source.replace(anchor, anchor + '''	_apply_t7_trial_pressure(draft, int(pressure_scale["completed_contract_count"]) + 1, monster_kind)
''')
    location = "static func _select_elite_variant("
    rules = '''## T7 trial changes generated drafts before the game builds previews or commits a route.
static func _apply_t7_trial_pressure(draft: GeneratedMonsterDraft, depth: int, role: String) -> void:
	if depth <= 3:
		var opening_relief := [0.93, 0.96, 0.98]
		draft.hp = maxi(1, roundi(draft.hp * opening_relief[depth - 1]))
		draft.target_dps *= opening_relief[depth - 1]
		return
	if depth < 10:
		return
	var role_weight: float = {"normal": 0.65, "captain": 0.85, "elite": 1.15, "boss": 1.0}.get(role, 0.65)
	var step := 0.12
	if depth > 10:
		step = _interpolated_contract_multiplier(depth, [
			{"contract": 11, "multiplier": 0.10},
			{"contract": 15, "multiplier": 0.04},
			{"contract": 18, "multiplier": 0.09},
			{"contract": 20, "multiplier": 0.18},
			{"contract": 25, "multiplier": 0.48},
			{"contract": 30, "multiplier": 0.90},
		])
	var hp_scale := 1.0 + step * role_weight
	var late_pressure := clampf((depth - 18) / 12.0, 0.0, 1.0)
	var time_scale := 1.0 - (0.08 * late_pressure if role in ["boss", "elite"] else 0.0)
	draft.pressure_metadata["trial_original"] = {"hp": draft.hp, "duration_ms": draft.duration_ms,
		"defenses": draft.defense_overrides.duplicate(true)}
	draft.hp = maxi(1, roundi(draft.hp * hp_scale))
	draft.duration_ms = maxi(1, roundi(draft.duration_ms * time_scale))
	draft.target_dps *= hp_scale / time_scale
	var mechanic_scale := 1.0 + role_weight * (0.05 + 0.12 * late_pressure)
	for field: String in ["armor", "poison_resistance", "block", "absorb"]:
		if not draft.defense_overrides.has(field):
			continue
		var original := float(draft.defense_overrides[field])
		var value := original * mechanic_scale
		draft.defense_overrides[field] = roundi(value) if field == "armor" else maxf(original, minf(value, 0.85))


'''
    if variant in ("b", "c"):
        original = "\tdraft.hp = maxi(1, roundi(draft.hp * hp_scale))"
        assert rules.count(original) == 1
        rules = rules.replace(original, '''	var original_hp := draft.hp
	draft.hp = maxi(1, roundi(original_hp * hp_scale))
	if role == "boss" and depth >= 21:
		var floor_hp := _interpolated_contract_multiplier(depth, [
			{"contract": 20, "multiplier": 0.0},
			{"contract": 25, "multiplier": 115000.0},
			{"contract": 30, "multiplier": 325000.0},
		])
		var extra_cap := roundi(200000.0 * (depth - 20) / 10.0)
		draft.hp = maxi(roundi(floor_hp), mini(draft.hp, original_hp + extra_cap))
		hp_scale = float(draft.hp) / original_hp''')
    if variant == "c":
        rules = add_flat_counter_trial(rules)
    assert source.count(location) == 1
    path.write_text(source.replace(location, rules + location), encoding="utf-8", newline="\n")


def add_flat_counter_trial(rules: str) -> str:
    return rules.rstrip() + '''
	if role in ["captain", "elite", "boss"]:
		var flat_scale := 1.0 + 0.2 * role_weight
		for field: String in ["block", "absorb"]:
			if draft.defense_overrides.has(field):
				draft.defense_overrides[field] = draft.defense_overrides[field] * flat_scale


'''
