"""Apply the T5 review candidate to an isolated project copy."""
from pathlib import Path


def apply_loot_trial(project: Path):
    build = project / "scripts/autoload/build_state.gd"
    source = build.read_text(encoding="utf-8")
    if "func _elite_premium_thresholds(" in source:
        return  # The production project already uses the accepted trial odds.
    for basic, legendary in [(54, 2), (41, 3)]:
        old = f"GearItem.Tier.BASIC: {basic},"
        assert source.count(old) == 1
        source = source.replace(old, f"GearItem.Tier.BASIC: {basic + legendary - 1},", 1)
        source = source.replace(f"GearItem.Tier.LEGENDARY: {legendary},", "GearItem.Tier.LEGENDARY: 1,", 1)
    old = "var magic_find_multiplier := maxf(0.0, 1.0 + magic_find)"
    assert source.count(old) == 1
    source = source.replace(old, "var magic_find_multiplier := _trial_find_multiplier(magic_find)")
    start = source.index("func _gear_choices_for_reward(")
    stop = source.index("func _upgraded_reward_tier", start)
    block = source[start:stop]
    marker = "\tfor i in reward.generated_gear_choice_count:"
    assert block.count(marker) == 1
    block = block.replace(marker, '''	var is_elite := is_contract_fight_active() and current_route_node.node_type == ContractRouteNode.NodeType.ELITE
	var is_boss := is_contract_fight_active() and current_route_node.node_type == ContractRouteNode.NodeType.BOSS
	var premium := GearItem.Tier.BASIC
	var premium_by_find := false
	var premium_rng := RunRngSystem.rng_for_context(adventure_seed, RunRngSystem.CONTEXT_REWARD_CHOICE,
		[reward_context, "m8_elite_premium"])
	if is_elite and context_suffix.is_empty():
		var thresholds := _trial_elite_premium_thresholds(completed_contract_count + 1, magic_find)
		var base_thresholds := _trial_elite_premium_thresholds(completed_contract_count + 1, 0.0)
		var ticket := premium_rng.randi_range(1, 10000)
		if ticket <= thresholds.x:
			premium = GearItem.Tier.LEGENDARY
			premium_by_find = ticket > base_thresholds.x
		elif ticket <= thresholds.x + thresholds.y:
			premium = GearItem.Tier.UNIQUE
			premium_by_find = ticket > base_thresholds.x + base_thresholds.y
'''+marker)
    marker = "\t\tvar upgraded_tier := int(upgrade_story[\"final_tier\"])"
    assert block.count(marker) == 1
    block = block.replace(marker, '''		if i == 0 and premium == GearItem.Tier.LEGENDARY:
			var available := _unowned_shop_legendary_paths()
			if not available.is_empty():
				var legendary := _detach_catalog_gear(load(available[premium_rng.randi_range(0, available.size() - 1)]))
				_apply_reward_upgrade_story(legendary, {"base_tier": int(reward.generated_gear_tier),
					"tier_steps": [int(reward.generated_gear_tier), int(GearItem.Tier.LEGENDARY)],
					"magic_find_upgraded": premium_by_find})
				choices.append(legendary)
				continue
			premium = GearItem.Tier.UNIQUE
		var premium_unique := i == 0 and premium == GearItem.Tier.UNIQUE
		var cursed_roll := {}
		if (is_elite or is_boss) and reward.generated_gear_tier == GearItem.Tier.CURSED:
			cursed_roll = _reward_upgrade_roll_result(
				reward_context, i, GearItem.Tier.CURSED, contract_depth, "m8_cursed_to_unique", 200, magic_find)
		if premium_unique or cursed_roll.get("succeeded", false):
			upgrade_story = {"base_tier": int(reward.generated_gear_tier), "final_tier": int(GearItem.Tier.UNIQUE),
				"tier_steps": [int(reward.generated_gear_tier), int(GearItem.Tier.UNIQUE)],
				"magic_find_upgraded": premium_by_find if premium_unique else cursed_roll.get("magic_find_upgraded", false)}
'''+marker)
    source = source[:start] + block + '''func _trial_find_multiplier(magic_find: float) -> float:
	var bonus := maxf(0.0, magic_find)
	return 1.0 + bonus / (1.0 + 0.5 * bonus)


func _trial_elite_premium_thresholds(depth: int, magic_find: float) -> Vector2i:
	var steps := clampi(depth - 1, 0, 17)
	var find_multiplier := _trial_find_multiplier(magic_find)
	return Vector2i(roundi((200 + 23 * steps) * find_multiplier),
		roundi((400 + 25 * steps) * find_multiplier))


''' + source[stop:]
    build.write_text(source, encoding="utf-8", newline="\n")

    potion = project / "scripts/systems/potion_catalog.gd"
    source = potion.read_text(encoding="utf-8")
    old = "var multiplier := 1.0 + magic_find"
    assert source.count(old) == 1
    source = source.replace(old, "var bonus := maxf(0.0, magic_find)\n\tvar multiplier := 1.0 + bonus / (1.0 + 0.5 * bonus)")
    potion.write_text(source, encoding="utf-8", newline="\n")

    knives = project / "data/contract_routes/gilded_serpent/knives.tres"
    source = knives.read_text(encoding="utf-8")
    lines = [line for line in source.splitlines() if not (line.startswith("legendary_choice_pool")
             or line.startswith('legendary_choice_count') or line.startswith('[ext_resource') and '/gear/' in line)]
    source = "\n".join(lines).replace("load_steps=12", "load_steps=7").replace(
        "gold_amount = 42", "gold_amount = 42\ngenerated_gear_choice_count = 2\ngenerated_gear_tier = 5")
    source = source.replace('reward_quality_label = "Legendary Weapon"', 'reward_quality_label = "Elite Gear"')
    source = source.replace('reward_summary = "42g and a choice of 2 of 5 possible Legendary weapons."',
                            'reward_summary = "42g and a choice of two gear rewards."')
    knives.write_text(source + "\n", encoding="utf-8", newline="\n")
