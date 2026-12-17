extends "res://tests/p7_town_abandon_test.gd"

const CATHEDRAL := preload("res://scripts/systems/cathedral_service.gd")


func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH and Phase7AdventureBoundary.paths_valid(), "isolated blessing display profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var state = root.get_node("BuildState")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		await size_to(dimensions)
		var town = await prepare_town(game, false, false)
		var candidate = SaveSystem.detached_candidate(state)
		candidate.shop_intro_beat = 2
		candidate.cathedral_intro_beat = 2
		var expiring := CATHEDRAL.blessing_record("damage_3", GearItem.Tier.BASIC)
		expiring.attempts = 1
		candidate.cathedral_blessings = [expiring, CATHEDRAL.blessing_record("damage_3", GearItem.Tier.BASIC)]
		candidate.cathedral_pending_blessing = CATHEDRAL.blessing_record("legendary_discount", GearItem.Tier.LEGENDARY)
		check(SaveSystem.commit_candidate(state, candidate, state.phase7.revision, state.next_adventure_action_id()),
			"publish distinct timed and pending permanent blessings: " + SaveSystem.last_error)
		candidate.free()
		check(state.resolve_cathedral_reward("blessing", true, state.phase7.revision, state.next_adventure_action_id()), "collect the permanent discount")
		var bar: HFlowContainer = game._drawer_layer.blessing_bar
		await settle()
		check_bar(bar, ["1", "3", ""], "Town")
		await shot("town_blessings_%d" % dimensions.x)
		town.show_destination("Shop")
		await settle()
		check(town.destination == "Shop", "enter the Shop")
		check_bar(bar, ["1", "3", ""], "Shop")
		await shot("shop_blessings_%d" % dimensions.x)
		town.show_destination("")
		await settle()
		check(state.depart_adventure("tutorial", state.phase7.revision, state.next_adventure_action_id()), "depart for the Tavern fight")
		state.choose_current_tavern_encounter()
		game._show_combat_screen()
		await screen_settled(game)
		check_bar(bar, ["1", "3", ""], "Combat")
		check(game._current_screen.find_child("CathedralPlayerBlessings", true, false) == null, "combat has no duplicate blessing row")
		await shot("combat_blessings_%d" % dimensions.x)
		var loss := CombatResolver.CombatResult.new()
		loss.is_valid = true
		state.rotation.assign([state.unlocked_skills()[0]])
		state.set_locked(true)
		check(state.commit_fight_result(loss, state.current_target_monster()), "resolve a fight attempt: " + SaveSystem.last_error)
		await settle()
		check_bar(bar, ["2", ""], "Combat result")
		if failed: break
	game.queue_free()
	await process_frame
	print("Cathedral blessing bar: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)


func check_bar(bar: HFlowContainer, expected: Array, screen_name: String) -> void:
	fits(bar, screen_name + " blessing row")
	check(bar.global_position == Vector2(16, 82), screen_name + " places blessings below the top navigation")
	var counts: Array = []
	var has_discount := false
	for icon in bar.get_children():
		var badge := icon.get_node_or_null("FightsRemaining") as Label
		counts.append(badge.text if badge != null else "")
		has_discount = has_discount or icon.tooltip_text.contains("+10% Shop Discount")
	check(counts == expected and has_discount, screen_name + " shows distinct counters and the permanent discount tooltip")
