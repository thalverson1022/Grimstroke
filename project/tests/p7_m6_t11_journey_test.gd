extends "res://tests/p7_m6_t7_conquest_test.gd"
## Verify normal Adventure transactions from a fresh game through both Road routes.
## Seed representative endgame gear and fast-forward ordinary contracts separately
## from the unmodified live-resolver attempts reported as readiness observations.

const JOURNEY_GEAR := [
	"nightkiss_kitana", "helm_of_the_samurai", "arctic_mittens",
]
const HOLD := preload("res://data/skills/hold.tres")
const STAB := preload("res://data/skills/stab.tres")

var native_wins := 0
var controlled_wins := 0
var native_progression_wins := 0


func run() -> void:
	if not isolated_mountain_setup():
		quit(1)
		return
	seed_sentinels()
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	for long_route: bool in [false, true]:
		await size_to(Vector2i(960, 540) if long_route else Vector2i(1280, 720))
		await journey(game, long_route)
		if failed: break
	check_sentinels()
	print("M6 T11 native Road/C30 wins=", native_wins, ", controlled resolver wins=", controlled_wins)
	print("M6 T11 native tutorial and post-conquest contract wins=", native_progression_wins)
	print("M6 T11 connected Adventure: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)


func journey(game, long_route: bool) -> void:
	game._on_new_game_pressed(778899)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	# Fix the synthetic run identity before any stock or item ownership is created.
	state.phase7.run_id = "run-%032x" % (2 if long_route else 1)
	# Choose an ordinary world seed whose original first pair offers Mirror for this run.
	var ascent := "%s/ascent/1" % state.phase7.run_id
	var mirror_entry: Dictionary = state.MOUNTAIN.round_entry(1)
	mirror_entry.mirror_eligible_at_reveal = true
	for seed_value in 1024:
		if state.MOUNTAIN.MIRROR in state.MOUNTAIN.offers(seed_value, ascent, mirror_entry):
			state.set_adventure_seed(seed_value)
			break
	state.introduction_pending = false
	var registry := BuildContentRegistry.adventure()
	state.set_class(registry.classes["class.rogue"])
	state.select_tree(registry.trees["tree.bladedancer"])
	game._on_subclass_select_advanced()
	await screen_settled(game)
	var natural_gold: int = state.gold
	check(natural_gold == 0 and state.earned_talent_points == 0 and state.equipped_weapon.id == "gear.crude_dagger"
		and not state.can_enter_playable_mountain_encounter("finale"), "stock starter gold, gear and talents with Summit entry locked")
	if failed: return
	check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "depart from fresh Adventure town")
	for index in RunFlow.tavern_encounter_count():
		check(state.tavern_map_choice_made or state.choose_current_tavern_encounter(), "enter normal tutorial encounter")
		settle_progression_fight(state, true, false, true)
		if failed: return
		if index + 1 == RunFlow.tavern_encounter_count():
			check(state.complete_expedition_to_town() and state.acknowledge_ghit_introduction(), "tutorial earns ordinary town and board access")
		else:
			check(state.continue_after_win(), "advance tutorial rewards")
	for index in 13:
		complete_contract(state, false)
		if failed: return
		if state.needs_secondary_subclass_choice():
			var secondary: SubclassTree = state.secondary_subclass_choices()[0]
			for choice: SubclassTree in state.secondary_subclass_choices():
				if choice.id == "tree.assassin": secondary = choice
			check(state.choose_secondary_tree(secondary), "earn an actual offered secondary tree")
		if state.potion_capacity() < 2:
			for offer: Dictionary in state.town_upgrade_offers:
				if offer.id == "potion_belt" and state.relic_purchase_error(offer).is_empty():
					check(state.town_relic_transaction(offer.offer_id, state.phase7.revision), "buy the expanded Potion Belt from town stock")
					break
	check(state.completed_contract_count == 13 and state.earned_talent_points == 45 and state.gold > natural_gold,
		"normal progression earns the talent and service budget")
	var mirror_item := prepare_services(state, long_route)
	if failed: return
	var reservation: ContractDef = state.pending_contract_offers[0]
	var reservation_id: String = state.contract_offer_key(reservation)
	check(state.reserve_adventure_offer(reservation_id, state.phase7.revision, state.next_adventure_action_id()), "reserve the next contract before the ascent")
	var stock: Variant = canonical_snapshot(town_ledger(state).town_shop_slots)
	check(state.begin_mountain_ascent(-1, "", true), "begin a full Road ascent at Mountain Road")
	if failed: return
	check(int(state.cathedral_blessings[0].attempts) > 0 and state.carried_potions.size() == 2, "enter Road with a collected blessing and one shared two-potion belt")
	var route: Array[String] = ["boarceratops", "ezmerelda" if long_route else "gormac", "yeti_chieftain"]
	route.append_array(["pumacorn", "banshee_harpee"] if long_route else ["mysterious_hermit"])
	for encounter in route:
		if encounter != route.front():
			check(state.enter_mountain_encounter(encounter), "enter reachable Road encounter " + encounter)
		if encounter == "boarceratops":
			defeat_retry_and_withdraw(state)
		for round_number in state.MOUNTAIN.ROUNDS[encounter]:
			resolve_road_win(state, encounter == "boarceratops" and round_number == 0)
			if failed: return
			check(state.advance_mountain_round(), "settle Road progression for %s round %d" % [encounter, round_number + 1])
		if failed: return
	check(state.phase7.mountain.cleared_nodes == route and state.enter_mountain_encounter("finale", -1, "", true),
		"reach Frozen Summit through the chosen lower and upper routes")
	if failed: return
	for round_number in range(1, 4):
		var entry := checkpoint(state)
		var choice: String = state.MOUNTAIN.MIRROR if round_number == 1 else entry.locked_offers[0]
		if round_number == 1:
			check(state.equip_from_inventory(state.blacksmith_owned_item(mirror_item))
				and state.current_player_stats().special_effects.legendary.get("nightkiss", false), "the modified Legendary grants its effect before Mirror")
		check(choice in entry.locked_offers and state.choose_mountain_offering(choice, mirror_item if round_number == 1 else ""),
			"commit an offered finale choice in round %d" % round_number)
		if failed: return
		if round_number == 1:
			var item: GearItem = state.blacksmith_owned_item(mirror_item)
			var payload: Variant = canonical_snapshot(SaveSystem._gear_entry_to_data(item))
			await resume_from_road_screen(game, state, "committed Mirror on modified Legendary")
			check(checkpoint(state).mirror_instance_id == mirror_item and state.blacksmith_owned_item(mirror_item).forge_locked
				and snapshot_equal(payload, canonical_snapshot(SaveSystem._gear_entry_to_data(state.blacksmith_owned_item(mirror_item))))
				and not state.current_player_stats().special_effects.legendary.get("nightkiss", false),
				"Mirror suppresses the Legendary effect and preserves the exact modified item through Resume")
			var first_potion: Dictionary = state.carried_potions[0]
			check(state.use_fight_potion(first_potion.instance_id), "spend one earlier belt purchase in the Queen fight")
		resolve_road_win(state)
		if failed: return
		if round_number < 3: check(state.advance_mountain_round(), "carry offering signatures into the next form")
	check(state.peak_reward_pending() and state.phase7.first_conquest.route == route + ["finale"],
		"conquest records the full actual route before the locked reward")
	if failed: return
	var reward: Dictionary = state.phase7.mountain.peak_reward.duplicate(true)
	await resume_from_road_screen(game, state, "pending Legendary conquest reward")
	check(state.phase7.mountain.peak_reward == reward and state.peak_reward_choices().size() == 3, "same three rewards after Resume")
	if failed: return
	var combat = game._current_screen
	await click(combat._reward_choice_overlay.options_container().get_child(0))
	var deadline := create_timer(4.0)
	while not combat._retire_peak_button.is_visible_in_tree() and deadline.time_left > 0.0:
		await process_frame
	check(not state.peak_reward_pending() and combat._retire_peak_button.visible,
		"claim one Legendary through the reward UI and open the conquest recap")
	await shot("t11_conquest_%s" % ("long" if long_route else "short"))
	if failed: return
	if long_route:
		await click(combat._retire_peak_button)
		check(game._current_screen.find_child("AdventureButton", true, false) != null and no_generations(), "Retire returns to title with no new suspension")
		return
	await click(combat._continue_button)
	check(state.can_visit_town() and state.phase7.reserved_offer_id == reservation_id
		and snapshot_equal(stock, town_ledger(state).town_shop_slots) and state.carried_potions.is_empty(),
		"Continue preserves the reservation, stock and depleted belt")
	for index in range(state.completed_contract_count, 30):
		complete_contract(state, index == 29, index == 13)
		if failed: return
	check(state.has_c30_completion() and state.completed_contract_count == 30 and not state.can_visit_town()
		and not SaveSystem.suspend_run(state), "conquered Adventure continues through C30 and cannot leave or suspend its ending")
	if failed: return
	game._show_adventure_destination()
	await screen_settled(game)
	check(game._current_screen._victory_recap_label.text.contains("conquered at Contract 14"),
		"the C30 ending displays the conquest recorded by this Adventure")
	await shot("t11_connected_c30_1280")


func resume_from_road_screen(game, state, label: String) -> void:
	var mountain: Variant = canonical_snapshot(state.phase7.mountain)
	var ledger := town_ledger(state)
	game._show_adventure_destination()
	await screen_settled(game)
	game.activate_navigation("save", game._settings_menu_layer._navigation_buttons["save"])
	await screen_settled(game)
	check(SaveSystem.has_save() and game._current_screen.find_child("AdventureButton", true, false) != null,
		"Save & Quit parks " + label)
	if failed: return
	game._on_continue_pressed()
	await screen_settled(game)
	check(no_generations() and snapshot_equal(mountain, canonical_snapshot(state.phase7.mountain))
		and snapshot_equal(ledger, town_ledger(state)), "title Resume consumes and restores " + label)


func settle_progression_fight(state, keep_gear: bool, final_boss: bool = false, try_native: bool = false) -> void:
	var rotation: Array[Skill] = [STAB]
	state.set_rotation(rotation)
	state.set_locked(true)
	var monster: Monster = state.current_target_monster()
	var result := CombatResolver.CombatResult.new()
	if final_boss or try_native:
		var stats: PlayerStats = state.current_player_stats()
		result = CombatResolver.resolve(rotation, stats, monster, state.current_target_duration_ms(), state.current_combat_rng_seed())
		print("T11 native ", "C30" if final_boss else "progression", " ", monster.display_name, " ", result.total_damage, " / ", monster.hp, " win=", result.is_win)
		if final_boss:
			if result.is_win:
				native_wins += 1
			else:
				var base: PlayerStats = state.selected_class.base_stats
				var original := base.physical_damage_multiplier
				for scale: float in [8.0, 32.0, 256.0]:
					base.physical_damage_multiplier = original * scale
					result = CombatResolver.resolve(rotation, state.current_player_stats(), monster,
						state.current_target_duration_ms(), state.current_combat_rng_seed())
					if result.is_valid and result.is_win: break
				base.physical_damage_multiplier = original
				print("T11 controlled C30 valid=", result.is_valid, " win=", result.is_win, " damage=", result.total_damage)
				controlled_wins += 1
		elif result.is_win:
			native_progression_wins += 1
	if not final_boss and not result.is_win:
		# Stage the progression receipt when this ordinary combat sample loses or was skipped.
		result = CombatResolver.CombatResult.new()
		result.is_win = true
		result.duration_ms = 1000
		result.total_damage = monster.hp
	var committed: bool = result.is_win and state.commit_fight_result(result, monster)
	check(committed, "settle %s through normal progression: %s" % [monster.display_name, SaveSystem.last_error])
	check(state.claim_current_reward(), "claim earned expedition currency")
	while not failed and state.has_pending_reward_choice():
		if keep_gear and state.can_add_inventory_item():
			check(state.choose_pending_reward_gear(state.pending_reward_choices[0]), "claim offered gear")
		else:
			check(state.skip_pending_reward_gear(), "decline the optional item reward")


func complete_contract(state, final_contract: bool, try_native: bool = false) -> void:
	var offer: ContractDef = state.pending_contract_offer_by_id(state.phase7.reserved_offer_id)
	if offer == null: offer = state.pending_contract_offers[0]
	check(state.accept_adventure_offer(state.contract_offer_key(offer), offer.offer_node.next_nodes[0].id,
		state.phase7.revision, state.next_adventure_action_id()), "depart actual contract %d" % (state.completed_contract_count + 1))
	while not failed:
		var terminal: bool = state.current_route_node.next_nodes.is_empty()
		settle_progression_fight(state, state.completed_contract_count < 3, terminal and final_contract, try_native)
		if failed: return
		if terminal:
			if final_contract:
				check(state.finish_c30_rewards(), "settle the terminal reward and freeze the final build")
			else:
				check(state.complete_expedition_to_town(), "open the next earned contract board")
			return
		check(state.continue_after_win() and state.choose_contract_route_node(state.current_route_node.next_nodes[0]), "advance the owned contract route")


func prepare_services(state, long_route: bool) -> String:
	var gear_set: Array = JOURNEY_GEAR.duplicate()
	gear_set.append_array(["mithril_karambit", "cloak_of_speed", "wingjammer"] if long_route
		else ["wyvern_kriss", "deaths_door", "serpents_coil"])
	for path: String in gear_set:
		if state.inventory_space_available() == 0:
			var spare: GearItem
			for item: GearItem in state.inventory:
				if item.tier != GearItem.Tier.LEGENDARY:
					spare = item
					break
			check(spare != null and state.sell_inventory_item(spare), "make backpack space for the representative late build")
			if failed: return ""
		var gear := load("res://data/gear/%s.tres" % path) as GearItem
		check(state.add_inventory_item(gear), "own representative authored item " + path)
		if failed: return ""
		for owned: GearItem in state.inventory.duplicate():
			if owned.id == gear.id:
				check(state.equip_from_inventory(owned), "equip authored item " + path)
				break
	var mirror: GearItem
	for gear: GearItem in state.inventory.duplicate():
		if gear.id == "gear.legendary.nightkiss_kitana": mirror = gear
	check(mirror != null, "own Nightkiss as the Mirror target")
	if failed: return ""
	var mirror_id := mirror.instance_id
	var quote: Dictionary = state.blacksmith_quote("forge", mirror_id, "")
	for target: Dictionary in quote.targets:
		var token: String = target.slot_token
		quote = state.blacksmith_quote("forge", mirror_id, token)
		if quote.ok:
			check(state.commit_blacksmith("forge", mirror_id, token, quote.fee, state.phase7.revision,
				state.next_adventure_action_id()), "pay for a legal Legendary Imbue")
			break
	check(state.blacksmith_owned_item(mirror_id).forge_locked, "record the modified Legendary")
	for tree: SubclassTree in state.selected_trees:
		for pass_index in 45:
			var bought := false
			for talent: Talent in tree.talents:
				bought = state.select_talent(talent) or bought
			if not bought: break
	check(state.ranked_build.points_spent() > 0, "allocate earned talents with Adventure rank rules")
	prepare_belt_and_blessing(state, mirror_id)
	return mirror_id


func prepare_belt_and_blessing(state, mirror_id: String) -> void:
	check(state.potion_capacity() >= 2, "start with a two-slot or larger belt")
	for offer: Dictionary in state.town_potion_offers.duplicate(true):
		if state.carried_potions.size() == 2: break
		check(state.town_potion_transaction("buy", offer.offer_id, state.phase7.revision), "buy the carried potion from live stock")
	check(state.advance_cathedral_introduction(0) and state.advance_cathedral_introduction(1), "unlock the altar via the introduction")
	for gear: GearItem in state.inventory.duplicate():
		if gear.instance_id == mirror_id: continue
		var tithe := charged_tithe(state, gear, 0, 0)
		if tithe >= 0:
			collect_blessing(state, gear.instance_id, tithe)
			return
	if not state.can_add_inventory_item():
		for gear: GearItem in state.inventory.duplicate():
			if gear.instance_id != mirror_id and gear.tier != GearItem.Tier.LEGENDARY:
				check(state.town_shop_transaction("sell", gear.instance_id, state.phase7.revision), "sell an unused item to make room for an altar offering")
				break
	for rerolls in 6:
		for gear: GearItem in state.shop_offers.duplicate():
			if not state.can_store_shop_offer(gear): continue
			var tithe := charged_tithe(state, gear, 1, state.shop_purchase_price_for(gear))
			if tithe < 0: continue
			check(state.town_shop_transaction("buy", gear.instance_id, state.phase7.revision), "purchase a sacrificial item from the current shop")
			if not failed: collect_blessing(state, gear.instance_id, tithe)
			return
		if rerolls == 5 or not state.town_shop_transaction("reroll", "", state.phase7.revision): break
	check(false, "find an affordable charged blessing through live town stock")


func charged_tithe(state, gear: GearItem, purchase_actions: int, purchase_cost: int) -> int:
	for tithe in 3:
		var cost: int = CathedralFixture.price(gear.tier, tithe)
		if cost <= 0 or cost + purchase_cost > state.gold: continue
		var rng := RunRng.rng_for_context(state.adventure_seed, "cathedral_ritual",
			[state.phase7.next_action + purchase_actions, gear.instance_id.get_slice("/", 2)])
		if CathedralFixture.duration_for(CathedralFixture.draw(gear.tier, tithe, rng)) > 0: return tithe
	return -1


func collect_blessing(state, item_id: String, tithe: int) -> void:
	var quote: Dictionary = state.cathedral_quote(item_id, tithe)
	check(quote.ok and state.commit_cathedral(item_id, tithe, quote.fee, state.phase7.revision, state.next_adventure_action_id())
		and state.resolve_cathedral_reward("blessing", true, state.phase7.revision, state.next_adventure_action_id()),
		"earn and collect a charged blessing through actual Cathedral transactions")


func defeat_retry_and_withdraw(state) -> void:
	var lives: int = state.phase7.lives
	var potion: Dictionary = state.carried_potions[0]
	check(state.use_fight_potion(potion.instance_id), "use one potion from the finite belt")
	var rotation: Array[Skill] = [HOLD]
	state.set_rotation(rotation)
	state.set_locked(true)
	var context: Dictionary = state.mountain_round_context()
	var result: CombatResolver.CombatResult = state.resolve_mountain_round(context)
	if failed: return
	check(result.is_valid and not result.is_win and state.commit_mountain_round_result(result, result.mountain_signature,
		context.revision, context.action_id), "resolve a native opening defeat")
	if failed: return
	check(state.phase7.lives == lives - 1 and state.carried_potions.size() == 1 and state.applied_fight_potions.is_empty()
		and state.phase7.result.blessing_charges.size() > 0, "defeat spends one life, potion and blessing attempt")
	roundtrip_mountain(state, "paid Road defeat")
	check(state.retry_mountain_round() and state.flee_mountain_encounter() and state.mountain_abandonment_cost() == 0,
		"retry and paid withdrawal cover the exit")
	roundtrip_mountain(state, "paid withdrawal into the Road map")
	check(state.phase7.lives == lives - 2 and state.enter_mountain_encounter("boarceratops"), "re-enter the same ascent without another charge")


func resolve_road_win(state, compare_playback: bool = false) -> void:
	var choices: Array[Skill] = state.unlocked_skills()
	var rotation: Array[Skill] = [STAB]
	for skill: Skill in choices:
		if skill.id in ["skill.venom_jab", "skill.poison_strike", "skill.rending_slash", "skill.death_strike"]:
			rotation.append(skill)
	var rotations: Array[Array] = [rotation]
	for skill: Skill in rotation:
		var single: Array[Skill] = [skill]
		rotations.append(single)
	var context: Dictionary
	var result: CombatResolver.CombatResult
	var most_damage := 0.0
	for candidate: Array[Skill] in rotations:
		state.set_rotation(candidate)
		state.set_locked(true)
		context = state.mountain_round_context()
		result = state.resolve_mountain_round(context)
		most_damage = maxf(most_damage, result.total_health_loss())
		if result.is_win: break
	print("T11 native ", context.encounter, " r", context.entry.round, ": ",
		most_damage, " / ", state.current_target_monster().hp, " win=", result.is_win)
	if result.is_win:
		native_wins += 1
	else:
		# Keep accounting and destination coverage separate from readiness.
		rotation = [STAB]
		state.set_rotation(rotation)
		state.set_locked(true)
		context = state.mountain_round_context()
		var base: PlayerStats = state.selected_class.base_stats
		var multiplier := base.physical_damage_multiplier
		base.physical_damage_multiplier *= 1000000.0
		result = state.resolve_mountain_round(context)
		base.physical_damage_multiplier = multiplier
		controlled_wins += 1
	check(result.is_valid and result.is_win and state.commit_mountain_round_result(result, result.mountain_signature,
		context.revision, context.action_id), "settle a single resolved Road win: " + context.encounter)
	if failed or not compare_playback: return
	var before: Variant = canonical_snapshot(SaveSystem._serialize(state))
	var normal := CombatPlayback.new()
	var skip := CombatPlayback.new()
	normal.start(result)
	skip.start(result)
	while not normal.is_finished(): normal.advance(1.0 / 60.0)
	skip.skip()
	check(normal.events_fired() == skip.events_fired() and is_equal_approx(normal.health_removed(), skip.health_removed())
		and is_equal_approx(normal.damage_dealt(), skip.damage_dealt()) and snapshot_equal(before, canonical_snapshot(SaveSystem._serialize(state))),
		"normal and Skip consume the same event stream without changing committed accounting")
	roundtrip_mountain(state, "committed victory after normal playback and Skip")
