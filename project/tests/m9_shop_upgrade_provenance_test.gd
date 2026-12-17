extends SceneTree

var state: Node


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	state = root.get_node("BuildState")
	state.reset()
	state.phase7.tutorial_completed = true
	assert(state._scaled_reward_upgrade_chance_bp(100, 1, 0.0) == 100)
	assert(state._scaled_reward_upgrade_chance_bp(100, 10, 0.0) == 141)
	assert(state._scaled_reward_upgrade_chance_bp(100, 10, 1.0) == 235)
	for tier in [GearItem.Tier.CHAOS, GearItem.Tier.UNIQUE]:
		check_legendary_step(tier)
	check_shop_offers()
	print("PASS: shop Legendary rates, eligibility, upgrade provenance and save round trip")
	quit()


func check_legendary_step(tier: GearItem.Tier) -> void:
	for seed in 5000:
		state.adventure_seed = seed
		var no_find: Dictionary = state._shop_tier_upgrade_story(tier, "legendary-step", 0, 10, 0.0)
		var with_find: Dictionary = state._shop_tier_upgrade_story(tier, "legendary-step", 0, 10, 1.0)
		if no_find.final_tier == tier and with_find.final_tier == GearItem.Tier.LEGENDARY:
			assert(with_find.tier_steps == [tier, GearItem.Tier.LEGENDARY])
			assert(with_find.magic_find_upgraded)
			return
	assert(false, "Expected to observe a Magic Find-only Legendary upgrade.")


func check_shop_offers() -> void:
	var direct_seed := -1
	var upgraded_seed := -1
	for seed in 5000:
		var offer := offer_for_seed(seed)
		if offer.tier != GearItem.Tier.LEGENDARY:
			continue
		if offer.reward_tier_steps.is_empty():
			direct_seed = seed
		else:
			upgraded_seed = seed
			assert(offer.reward_tier_steps[-1] == GearItem.Tier.LEGENDARY)
			assert(offer.reward_tier_steps[-2] in [GearItem.Tier.CHAOS, GearItem.Tier.UNIQUE])
			assert(offer.source_kind != GearItem.SourceKind.GENERATED)
			var restored := SaveSystem._gear_from_save_entry(SaveSystem._gear_entry_to_data(offer))
			assert(restored != null and restored.id == offer.id)
			assert(restored.reward_tier_steps == offer.reward_tier_steps)
			assert(restored.reward_magic_find_upgraded == offer.reward_magic_find_upgraded)
		if direct_seed >= 0 and upgraded_seed >= 0:
			break
	assert(direct_seed >= 0 and upgraded_seed >= 0)
	var prior_tier := offer_for_seed(upgraded_seed).reward_tier_steps[-2]
	for path in state.shop_legendary_paths():
		state.inventory.append(load(path))
	var direct_fallback := offer_for_seed(direct_seed)
	assert(direct_fallback.tier == GearItem.Tier.CURSED)
	assert(direct_fallback.reward_tier_steps == [GearItem.Tier.CURSED])
	assert(not direct_fallback.reward_magic_find_upgraded)
	var upgrade_fallback := offer_for_seed(upgraded_seed)
	assert(upgrade_fallback.tier == prior_tier)
	assert(upgrade_fallback.reward_tier_steps[-1] == prior_tier)


func offer_for_seed(seed: int) -> GearItem:
	state.adventure_seed = seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return state._generate_unique_shop_offer(rng, "test.shop.provenance.%d" % seed, 12, {}, 2.0)
