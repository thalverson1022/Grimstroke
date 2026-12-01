extends "res://tests/p7_subclass_pointer_test.gd"
const PREFS := preload("res://scripts/ui/shop_reveal_preferences.gd")

func run() -> void:
	check(SaveSystem.save_path != SaveSystem.SAVE_PATH, "isolated reveal profile")
	var game = load("res://scenes/game_root.tscn").instantiate()
	root.add_child(game)
	await screen_settled(game)
	var town = await prepare_town(game, false, false)
	var state = root.get_node("BuildState")
	state.gold = 5000
	check(SaveSystem.save_run(state), "save disposable wallet")
	state.build_changed.emit()
	await settle()
	check(await town._save_queue.drain(false), "finish synthetic wallet presentation save")
	PREFS.save_skip_animations(false)
	CombatEffectIcons.reduced_motion = false
	for dimensions in [Vector2i(1280,720), Vector2i(960,540)]:
		await size_to(dimensions)
		town.show_destination("Shop", false)
		var reveal = town._shop_reveal
		check(reveal.active and town._shop_reroll.disabled, "new committed batch starts locked reveal")
		var before: int = state.gold
		var stock: Array = state.town_shop_slots.duplicate(true)
		var potions: Array = state.town_potion_offers.duplicate(true)
		var revision: int = state.phase7.revision
		var first_id: String = state.shop_offers[0].instance_id
		check(not town._transact("buy", first_id, revision) and not town._transact("reroll", "", revision), "in-flight duplicate/stale handlers reject without charges")
		await create_timer(0.25).timeout
		await shot("shop_reveal_running_" + str(dimensions.x))
		check(state.gold == before and state.town_shop_slots == stock and state.town_potion_offers == potions and state.phase7.revision == revision, "reveal consumes no RNG rewards gold or stock writes")
		# Skip acts on the active queue and remains a session preference.
		town._shop_skip.button_pressed = true
		check(not reveal.active and PREFS.load_skip_animations(), "skip settles active queue")
		for entry in town._shop_cards:
			check(entry.card.get_node_or_null("Icon") != null and entry.card.tooltip_text.contains("Buy:"), "skip restores authoritative final item affordance")
		await shot("shop_reveal_skipped_" + str(dimensions.x))
		var fee: int = state.shop_reroll_cost
		check(town._transact("reroll", "", revision), "single committed reroll")
		check(not reveal.active and state.gold == before - fee, "skip preference skips future paid batch")
		var current_revision: int = state.phase7.revision
		check(not town._transact("buy", first_id, revision) and state.phase7.revision == current_revision, "old batch callback remains inert")
		PREFS.save_skip_animations(false)
		# A failed paid transaction cannot start a cosmetic reveal.
		SaveSystem.write_fault = func(stage): return stage == "write"
		before = state.gold
		var batch_key: String = town._shop_reveal_key
		check(not town._transact("reroll", "", current_revision) and not reveal.active and town._shop_reveal_key == batch_key and state.gold == before, "failed save publishes no batch/reveal or charge")
		SaveSystem.write_fault = Callable()
		check(town._transact("reroll", "", current_revision), "retry commits next exact batch")
		check(reveal.active, "normal preference restores sequential reveal")
		await process_frame
		town.show_destination("", false)
		check(not reveal.active, "navigation cancels incomplete reveal queue")
		await create_timer(0.5).timeout
		town.show_destination("Shop", false)
		check(not reveal.active, "reopening interrupted committed batch shows exact final stock")
		CombatEffectIcons.reduced_motion = true
		check(town._transact("reroll", "", state.phase7.revision), "reduced-motion reroll commits")
		check(not reveal.active, "reduced motion presents final stock without animation queue")
		await shot("shop_reveal_reduced_" + str(dimensions.x))
		CombatEffectIcons.reduced_motion = false
		# Remount the same committed stock at the next size for presentation QA.
		await process_frame
		town.show_destination("", false)
		town._shop_reveal_key = ""
	# Finish one whole ordinary reveal without Skip or cancellation.
	town.show_destination("Shop", false)
	var final_gold: int = state.gold
	var final_revision: int = state.phase7.revision
	var final_stock: Array = state.town_shop_slots.duplicate(true)
	var final_potions: Array = state.town_potion_offers.duplicate(true)
	var frames := 0
	while town._shop_reveal.active and frames < 1800:
		await process_frame
		frames += 1
	check(not town._shop_reveal.active and not town._shop_reroll.disabled, "natural full queue completion unlocks reroll")
	for entry in town._shop_cards:
		check(not entry.card.disabled and entry.card.get_node_or_null("Icon") != null and entry.card.tooltip_text.contains("Buy:"), "natural completion restores final icons and purchase affordances")
	check(state.gold == final_gold and state.phase7.revision == final_revision and state.town_shop_slots == final_stock and state.town_potion_offers == final_potions, "full cosmetic queue leaves committed stock and resources exact")
	await shot("shop_reveal_natural_completion_960")
	game.queue_free()
	await process_frame
	print("Shop reveal followup: ", "FAIL" if failed else "PASS", " (", checks, " checks)")
	quit(1 if failed else 0)
